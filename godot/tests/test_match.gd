extends SceneTree
## Plays a whole match through the real scene, using mouse, keyboard and buttons,
## and checks that the cards on screen agree with the rules after every move.
## godot --headless --script res://tests/test_match.gd -- <bots> <seed> [folder]
## With a folder it saves screenshots there, which needs a window: no --headless.

const SPEED := 6.0
const MAX_MOVES := 1000

var _failures := 0
var _bots := 1
var _seed := 7
var _shots := ""
var _shot_count := 0


func _init() -> void:
	var arguments := OS.get_cmdline_user_args()
	if arguments.size() > 1:
		_bots = int(arguments[0])
		_seed = int(arguments[1])
	if arguments.size() > 2:
		_shots = arguments[2]
	_run.call_deferred()


func _run() -> void:
	seed(_seed)
	Engine.time_scale = SPEED
	change_scene_to_file("res://menu/menu.tscn")
	await create_timer(1.0).timeout
	await _shot("menu")
	await _check_mute()
	await _click(current_scene.get_node("Choices").get_child(_bots - 1) \
		.get_global_rect().get_center())
	await process_frame
	await process_frame
	if Match.bot_count != _bots:
		_fail("the menu did not start a match against %d bots" % _bots)
	var game: Node = current_scene
	game.turn_started.connect(_check.bind(game))
	var moves := 0
	while game.state.phase != "over" and moves < MAX_MOVES:
		await process_frame
		if game.get_node("HUD/Reshuffle").visible:
			await _shot("reshuffle")
			var wanted: bool = Bot.choose_action(game.state).reshuffle
			var button: Button = game.get_node(
				"HUD/Reshuffle/Box/Buttons/" + ("Yes" if wanted else "No"))
			await _click(button.get_global_rect().get_center())
			moves += 1
		elif game.get_node("HUD/Skip").visible and _seed % 2 == 0:
			await _shot("skip") # odd seeds watch the bots finish instead
			await _click(game.get_node("HUD/Skip").get_global_rect().get_center())
		elif game._my_turn:
			await _make_move(game, moves)
			moves += 1
	for i in 100000:
		if game.get_node("HUD/End").visible:
			break
		await process_frame
	if not game.get_node("HUD/End").visible:
		_fail("the end panel never appeared")
	if game.get_node("HUD/End/Box/Places").get_child_count() != 4 * game.state.players.size():
		_fail("the end panel does not list everyone")
	await create_timer(1.5).timeout
	await _shot("end")
	var rankings: Array = game.state.rankings
	await _check_play_again(game)
	print("%d bots, seed %d: %d moves, places: %s, %d failures" % [
		Match.bot_count, _seed, moves, rankings, _failures])
	Engine.time_scale = 1.0
	Sounds._player.free() # still playing the new match
	await create_timer(0.5).timeout
	quit(1 if _failures > 0 else 0)


func _check_play_again(game: Node) -> void:
	var button: Button = game.get_node("HUD/End/Box/Buttons/Again")
	await _click(button.get_global_rect().get_center())
	await process_frame
	await process_frame
	if current_scene == null or current_scene.state.phase == "over":
		_fail("Play again did not start a new match")


func _check_mute() -> void:
	var before := Sounds.is_muted()
	await _click(current_scene.get_node("SoundButton").get_global_rect().get_center())
	if Sounds.is_muted() == before:
		_fail("the sound button did nothing")
	await _shot("muted")
	var key := InputEventKey.new()
	key.keycode = KEY_M
	key.pressed = true
	root.push_input(key)
	await process_frame
	if Sounds.is_muted() != before:
		_fail("the M key did nothing")


func _make_move(game: Node, move: int) -> void:
	var id: String = Bot.choose_action(game.state).card_id
	var index: int = game._hands.you.find_custom(
		func(view: CardView) -> bool: return view.card.id == id)
	await create_timer(0.5).timeout # let the hand settle
	var from: Vector2 = game._hands.you[index].position
	var before: int = game.state.discard.size()
	var round_before: int = game.state.round
	match move % 3:
		0: # drag to the ring
			_mouse_move(from)
			await create_timer(0.3).timeout
			await _shot("hover")
			_mouse_button(from, true)
			_mouse_move(from + Vector2(0, -150))
			await process_frame
			_mouse_move(Vector2(960, 560))
			await _shot("drag")
			_mouse_button(Vector2(960, 560), false)
		1: # drop it short first, which must not play it, then use the keyboard
			_mouse_button(from, true)
			_mouse_move(from + Vector2(0, 60))
			_mouse_button(from + Vector2(0, 60), false)
			await process_frame
			if not game._my_turn or game.state.discard.size() != before:
				_fail("a card dropped away from the ring was played")
			var key := InputEventKey.new()
			key.keycode = KEY_1 + index
			key.pressed = true
			root.push_input(key)
		2:
			_mouse_button(from, true, true)
			_mouse_button(from, false)
	await process_frame
	if game._my_turn and game.state.round == round_before and game.state.discard.size() == before:
		_fail("move %d was not played" % move)
	for i in 5:
		await create_timer(0.35).timeout
		await _shot("play")


func _check(game: Node) -> void:
	for player in game.state.players:
		var shown: Array = game._hands[player.id].map(
			func(view: CardView) -> String: return view.card.id)
		var held: Array = player.hand.map(
			func(card: Dictionary) -> String: return card.id)
		if shown != held:
			_fail("%s shows %s but holds %s" % [player.id, shown, held])
		if game._card_counts[player.id] != player.hand.size() + player.deck.size():
			_fail("wrong card count for %s" % player.id)
	if game.state.phase == "play" and game._sum != game.state.sum:
		_fail("shows sum %d, not %d" % [game._sum, game.state.sum])
	if game._leftover.count != game.state.leftover.size() and game.state.phase == "play":
		_fail("wrong leftover count")


func _fail(message: String) -> void:
	_failures += 1
	printerr(message)


func _click(at: Vector2) -> void:
	_mouse_move(at)
	_mouse_button(at, true)
	_mouse_button(at, false)
	await process_frame


func _mouse_move(at: Vector2) -> void:
	var event := InputEventMouseMotion.new()
	event.position = at
	event.global_position = at
	root.push_input(event, true)


func _mouse_button(at: Vector2, pressed: bool, double := false) -> void:
	var event := InputEventMouseButton.new()
	event.button_index = MOUSE_BUTTON_LEFT
	event.position = at
	event.global_position = at
	event.pressed = pressed
	event.double_click = double
	root.push_input(event, true)


func _shot(label: String) -> void:
	if _shots.is_empty() or _shot_count >= 300:
		return
	await RenderingServer.frame_post_draw
	_shot_count += 1
	root.get_texture().get_image().save_jpg(
		"%s/%03d_%s.jpg" % [_shots, _shot_count, label], 0.85)
