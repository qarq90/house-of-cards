extends SceneTree
## Plays the guided first match with the mouse and checks that everything the
## texts say is true.
## godot --headless --script res://tests/test_tutorial.gd -- <seed> [folder] [phone]
## An even seed starts it from PvE, an odd one from How to Play. With a folder it
## saves screenshots there, which needs a window: no --headless.

const SPEED := 6.0

var _failures := 0
var _shots := ""
var _shot_count := 0
var _places := []


func _init() -> void:
	_run.call_deferred()


func _run() -> void:
	var arguments := Array(OS.get_cmdline_user_args())
	if "phone" in arguments:
		DisplaySettings.on_phone = true
		arguments.erase("phone")
		root.size = Vector2i(1600, 720)
	var number := int(arguments[0]) if arguments.size() > 0 else 0
	_shots = arguments[1] if arguments.size() > 1 else ""
	seed(number)
	Sounds.settings_path = "user://test_%d.cfg" % OS.get_process_id()
	Engine.time_scale = SPEED
	change_scene_to_file("res://menu/menu.tscn")
	await create_timer(1.0).timeout
	if number % 2 == 0:
		await _click(_center("Modes/PvE"))
		await create_timer(1.0).timeout
		await _shot("first_time")
		await _click(_center("FirstTime/Yes"))
	else:
		await _click(_center("Modes/HowTo"))
		await create_timer(1.0).timeout
		await _shot("rules")
		await _click(_center("HowToPlay/Screen/Bar/Row/Tutorial"))
	await process_frame
	await process_frame
	_check(current_scene is Match and Match.mode == "tutorial", "the tutorial did not start")
	var game: Match = current_scene
	for turn in Tutorial.FREE_FROM:
		await _play_turn(game, turn)
	await _until(func() -> bool: return game._tutorial.visible)
	await _show_page(game, "ready")
	_check_sum(game, Tutorial.FREE_FROM)
	var you: Dictionary = game.state.players[0]
	_check(you.hand.size() + you.deck.size() == 3, "you don't have 3 cards left")
	await _click(_center("HUD/Tutorial/Panel/Box/Next"))
	await _finish(game, number)
	await _click(_center("HUD/End/Box/Buttons/Again"))
	await process_frame
	await process_frame
	_check(current_scene is Menu and current_scene.get_node("Choices").visible,
		"it does not go on to a real match")
	print("tutorial, seed %d: places %s, %d failures" % [number, _places, _failures])
	DirAccess.remove_absolute(Sounds.settings_path)
	quit(1 if _failures > 0 else 0)


func _play_turn(game: Match, turn: int) -> void:
	var yours: bool = turn in Tutorial.YOUR_TURNS
	if not yours:
		if Tutorial.PAGES.has(turn):
			await _until(func() -> bool: return game._turn == turn and game._tutorial.visible)
			_check_sum(game, turn)
			await _show_page(game, "turn_%d" % turn)
			await _click(_center("HUD/Tutorial/Panel/Box/Next"))
		await _until(func() -> bool: return game._turn > turn)
		return
	await _until(func() -> bool: return game._turn == turn and game._tutorial.visible)
	_check_sum(game, turn)
	for page in Tutorial.PAGES[turn].size() - 1:
		await _show_page(game, "turn_%d" % turn)
		await _click(_center("HUD/Tutorial/Panel/Box/Next"))
	await _show_page(game, "turn_%d" % turn)
	if turn == 13:
		await _click(_center("HUD/Reshuffle/Box/Buttons/Yes"))
		_check(game._turn == turn, "the hand can be shuffled although it should be kept")
		await _click(_center("HUD/Reshuffle/Box/Buttons/No"))
		return
	_check(game._my_turn, "it is not your turn on turn %d" % turn)
	var hand: Array = game._hands.you
	for view: CardView in hand.duplicate():
		if view.card.id != Tutorial.MOVES[turn]:
			await _click(view.position)
			await _key(KEY_1 + hand.find(view))
			_check(game._turn == turn and game._my_turn, "turn %d takes the wrong card" % turn)
	await create_timer(12.0 if turn == 6 else 0.6).timeout # there is no clock yet
	_check(game._turn == turn and game._my_turn, "turn %d did not wait for you" % turn)
	for view: CardView in hand.duplicate():
		if view.card.id == Tutorial.MOVES[turn]:
			await _click(view.position)
	_check(game._turn == turn + 1, "turn %d does not take the right card" % turn)


## A real match from here, with a clock and either answer about shuffling.
func _finish(game: Match, number: int) -> void:
	await _until(func() -> bool: return game.get_node("HUD/Reshuffle").visible)
	_check(game._time_left > 0 and game._timed == "you", "the clock did not start")
	await _click(_center("HUD/Reshuffle/Box/Buttons/" + ("Yes" if number % 4 < 2 else "No")))
	while not game.get_node("HUD/End").visible:
		await process_frame
		if game._tutorial.visible:
			_check(false, "the tutorial still says something")
			return
		if game.get_node("HUD/Reshuffle").visible:
			await _click(_center("HUD/Reshuffle/Box/Buttons/No"))
		elif game._my_turn:
			await create_timer(0.6).timeout
			var id: String = Bot.choose_action(game.state).card_id
			for view: CardView in game._hands.you.duplicate():
				if view.card.id == id:
					await _click(view.position)
	await create_timer(1.0).timeout
	await _shot("end")
	_places = game.state.rankings


func _check_sum(game: Match, turn: int) -> void:
	if Tutorial.SUMS.has(turn):
		var shown := int(game.get_node("HUD/Sum").text)
		_check(shown == Tutorial.SUMS[turn], "the sum is %d on turn %d, not %d" % [
			shown, turn, Tutorial.SUMS[turn]])


func _show_page(game: Match, label: String) -> void:
	await create_timer(1.5).timeout
	var panel: Rect2 = game._tutorial.get_node("Panel").get_global_rect()
	_check(ScreenLayout.area.encloses(panel), "%s does not fit: %s" % [label, panel])
	for view: CardView in game._hands.you:
		var card := Rect2(view.position - CardView.SIZE * view.scale / 2, CardView.SIZE * view.scale)
		_check(not panel.intersects(card), "%s covers a card" % label)
	await _shot(label)


func _until(done: Callable) -> void:
	for i in 20000:
		if done.call():
			return
		await process_frame
	_check(false, "waited too long")
	print("tutorial: gave up, %d failures" % _failures)
	quit(1)
	await create_timer(1000).timeout


func _check(ok: bool, message: String) -> void:
	if not ok:
		_failures += 1
		printerr(message)


func _center(path: String) -> Vector2:
	return current_scene.get_node(path).get_global_rect().get_center()


func _click(at: Vector2) -> void:
	var event := InputEventMouseMotion.new()
	event.position = at + root.canvas_transform.origin
	event.global_position = event.position
	root.push_input(event, true)
	for pressed: bool in [true, false]:
		var button := InputEventMouseButton.new()
		button.button_index = MOUSE_BUTTON_LEFT
		button.pressed = pressed
		button.position = event.position
		button.global_position = event.position
		root.push_input(button, true)
	await process_frame


func _key(code: int) -> void:
	for pressed: bool in [true, false]:
		var event := InputEventKey.new()
		event.keycode = code
		event.pressed = pressed
		root.push_input(event)
	await process_frame


func _shot(label: String) -> void:
	if _shots == "":
		return
	await RenderingServer.frame_post_draw
	_shot_count += 1
	root.get_texture().get_image().save_png("%s/%02d_%s.png" % [_shots, _shot_count, label])
