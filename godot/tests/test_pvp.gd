extends SceneTree
## One player in a PvP game, played through the real pages and the real network.
## Start one host and the guests at the same time, each in its own process:
## godot --headless --script res://tests/test_pvp.gd -- <role> <players> <seed> [quit] [folder]
## The role is host, guest1, guest2 and so on, up to guest7. With "quit", guest1 leaves after
## a few turns and a bot takes over. Then everyone plays a second match, in which
## the host leaves. The RESULT lines of all players must be the same.

const SPEED := 6.0
const GAME_TITLE := "test%d"

var _role := "host"
var _players := 2
var _seed := 7
var _quits := false
var _shots := ""
var _shot_count := 0
var _failures := 0


func _init() -> void:
	var arguments := OS.get_cmdline_user_args()
	_role = arguments[0]
	_players = int(arguments[1])
	_seed = int(arguments[2])
	_quits = "quit" in arguments
	if arguments.size() > 3 and arguments[-1] != "quit":
		_shots = arguments[-1]
	_run.call_deferred()


func _run() -> void:
	seed(_seed + _role.hash())
	Sounds.settings_path = "user://test_%d.cfg" % OS.get_process_id()
	Engine.time_scale = SPEED
	change_scene_to_file("res://menu/menu.tscn")
	await create_timer(1.0).timeout
	var page: PvpMenu = current_scene.get_node("PvpMenu")
	await _enter_name(page)
	if _role == "host":
		await _set_up(page)
	else:
		await _join(page)
	await _wait_until(func() -> bool: return Room.node.members.size() == _players, "a full lobby")
	await _shot("lobby")
	var names := Room.node.members.map(func(member: Dictionary) -> String: return member.name)
	if page.get_node("Lobby/Slots").get_children().filter(
			func(slot: Control) -> bool: return slot.visible).size() != _players:
		_fail("the lobby shows the wrong number of seats")
	if names.count("Mimi") != 1 or (_players > 2 and "Mimi 2" not in names):
		_fail("the names are %s" % [names])
	if _role == "host":
		await create_timer(9.0).timeout # guests look at the lobby, late ones are refused
		await _click(page.get_node("Go"))
	elif page.get_node("Go").visible:
		_fail("a guest can start the match")
	await _wait_until(func() -> bool: return current_scene is Match, "the match")
	var quitting := _quits and _role == "guest1"
	var game: Match = current_scene
	_check_deal(game)
	await _play(game, 3 if quitting else 1000)
	if quitting:
		await _leave(game)
		return
	await _wait_until(func() -> bool: return game.get_node("HUD/End").visible, "the end panel")
	await create_timer(1.5).timeout
	await _shot("end")
	print("RESULT %d %s %s" % [_seed, game.state.rankings, hash(game.state)])
	await _click(game.get_node("HUD/End/Box/Buttons/Again"))
	await _wait_until(func() -> bool: return current_scene is Menu, "the lobby")
	page = current_scene.get_node("PvpMenu")
	var left := _players - (1 if _quits else 0)
	if not page.get_node("Lobby").visible or Room.node.members.size() != left:
		_fail("back in the lobby there are %d players" % Room.node.members.size())
	await _shot("lobby_again")
	if left == 1:
		if not page.get_node("Go").disabled:
			_fail("the host can start alone")
		await _finish()
		return
	if _role == "host":
		await create_timer(20.0).timeout
		await _click(page.get_node("Go"))
	await _wait_until(func() -> bool: return current_scene is Match, "the second match")
	game = current_scene
	if _role == "host":
		await _play(game, 2)
		await _leave(game)
		return
	_play(game, 1000)
	await _wait_until(func() -> bool: return current_scene is Menu, "the host to leave")
	page = current_scene.get_node("PvpMenu")
	await _shot("host_left")
	if not page.get_node("Find").visible or page.get_node("Prompt").text != "The host has left":
		_fail("after the host left it says: " + page.get_node("Prompt").text)
	await _finish()


func _finish() -> void:
	print("%s of %d, seed %d: %d failures" % [_role, _players, _seed, _failures])
	Engine.time_scale = 1.0
	Room.node.leave()
	DirAccess.remove_absolute(Sounds.settings_path)
	Sounds._player.free()
	await create_timer(0.5).timeout
	quit(1 if _failures > 0 else 0)


func _enter_name(page: PvpMenu) -> void:
	await _click(current_scene.get_node("Modes/PvP"))
	var field: LineEdit = page.get_node("Name/Card/Field")
	if not page.get_node("Go").disabled:
		_fail("you can go on without a name")
	var muted := Sounds.is_muted()
	for letter in ["M", "i", "m", "i"]:
		for pressed: bool in [true, false]:
			var event := InputEventKey.new()
			event.keycode = OS.find_keycode_from_string(letter.to_upper())
			event.unicode = letter.unicode_at(0)
			event.pressed = pressed
			root.push_input(event)
		await process_frame
	if field.text != "Mimi" or Sounds.is_muted() != muted:
		_fail("typing Mimi gives " + field.text)
	await _shot("name")
	await _key(KEY_ESCAPE)
	if page.visible or not current_scene.get_node("Modes").visible:
		_fail("Esc did not go back from the name")
	await _click(current_scene.get_node("Modes/PvP"))
	field.text = "Mimi"
	field.text_changed.emit("Mimi")
	await _key(KEY_ENTER)
	if not page.get_node("Find").visible:
		_fail("Enter did not open Find a Game")
	await _shot("find_empty")


func _set_up(page: PvpMenu) -> void:
	await _click(page.get_node("Go"))
	page.get_node("Setup/Title/Field").text = GAME_TITLE % _seed
	await _shot("setup")
	while page.get_node("Setup/Size/State").text != str(_players):
		await _click(page.get_node("Setup/Size"))
	for i in _seed % 4:
		await _click(page.get_node("Setup/Limit"))
	await _click(page.get_node("Go"))
	if not page.get_node("Lobby").visible or not Room.node.is_host():
		_fail("the game was not set up")


func _find_game(finder: GameFinder) -> String:
	for id: String in finder.games:
		if finder.games[id].title == GAME_TITLE % _seed:
			return id
	return ""


func _join(page: PvpMenu) -> void:
	var finder: GameFinder = page.get_node("Finder")
	var find := _find_game.bind(finder)
	await _wait_until(func() -> bool: return find.call() != "", "the game in the list")
	await process_frame
	await _shot("find")
	await _click(page._rows[find.call()])
	await _wait_until(func() -> bool: return page.get_node("Lobby").visible, "the lobby")


## Plays your turns, now and then by doing nothing until the clock runs out.
func _play(game: Match, moves: int) -> void:
	game.turn_started.connect(_check.bind(game))
	var played := 0
	while is_instance_valid(game) and game.state.phase != "over" and played < moves:
		await process_frame
		if not is_instance_valid(game) or current_scene != game:
			return
		if game._timed != game._viewer or game._timed == "":
			continue
		var turn: int = game._turn
		played += 1
		if played % 5 != 4:
			await create_timer(0.5).timeout
			if not is_instance_valid(game) or game._turn != turn:
				continue
			if game.state.phase == "reshuffle":
				await _shot("reshuffle")
				await _click(game.get_node("HUD/Reshuffle/Box/Buttons/No"))
			else:
				var id: String = Bot.choose_action(game.state).card_id
				await _shot("turn")
				var view: CardView = game._hands[game._viewer][game._hands[game._viewer].find_custom(
					func(other: CardView) -> bool: return other.card.id == id)]
				await _click_at(view.position)
		elif played == 4: # the menu doesn't stop the match
			await _key(KEY_ESCAPE)
			await _shot("menu")
			if paused:
				_fail("the menu paused a match with others")
		while is_instance_valid(game) and game._turn == turn:
			await process_frame
		if is_instance_valid(game) and played == 4 and game.get_node("HUD/PauseMenu").visible:
			await _key(KEY_ESCAPE)


func _leave(game: Match) -> void:
	await _key(KEY_ESCAPE)
	await _click(game.get_node("HUD/PauseMenu/Panel/Box/Buttons/Leave"))
	await _wait_until(func() -> bool: return current_scene is Menu, "the menu")
	if not current_scene.get_node("PvpMenu/Find").visible or Room.node.is_open():
		_fail("leaving did not go back to Find a Game")
	await create_timer(12.0).timeout
	await _shot("find_playing")
	if _role == "guest1": # its row is disabled, so go around it
		var game_id: String = _find_game(current_scene.get_node("PvpMenu/Finder"))
		if game_id == "":
			_fail("the running match is not in the list")
		else:
			var details: Dictionary = current_scene.get_node("PvpMenu/Finder").games[game_id]
			var reasons := []
			Room.node.closed.connect(func(reason: String) -> void: reasons.append(reason))
			Room.node.join("Mimi", details.address, details.port)
			await _wait_until(func() -> bool: return not reasons.is_empty(), "a refusal")
			if reasons != ["That match has already started"]:
				_fail("joining a running match says %s" % [reasons])
	await _finish()


func _check_deal(game: Match) -> void:
	if game.players.size() != _players or game._seats.size() != _players:
		_fail("%d players got %d seats" % [game.players.size(), game._seats.size()])
	for player in game.state.players:
		var cards: int = player.hand.size() + player.deck.size()
		if cards != Rules.DEFAULT_CARDS[_players]:
			_fail("%s got %d cards" % [player.id, cards])
	var most: int = {2: 20, 3: 20, 4: 20, 5: 18, 6: 16, 7: 14, 8: 12}[_players]
	if game.state.max_cards != most:
		_fail("the most you can hold is %d" % game.state.max_cards)
	if _seed % 4 == 0 and game.state.limit != Rules.DEFAULT_LIMITS[_players]:
		_fail("the limit is %d" % game.state.limit)


func _check(game: Match) -> void:
	for player in game.state.players:
		for view: CardView in game._hands[player.id]:
			if view.face_up != (player.id == Room.node.my_player()):
				_fail("%s's cards face the wrong way" % player.id)
			if view.visible != (player.id == Room.node.my_player()):
				_fail("%s's cards should%s be visible" % [player.id, " not" if view.visible else ""])
		if game._hands[player.id].size() != player.hand.size():
			_fail("%s shows the wrong number of cards" % player.id)
		if player.hand.size() + player.deck.size() > game.state.max_cards:
			_fail("%s holds too many cards" % player.id)


func _wait_until(condition: Callable, what: String) -> void:
	var start := Time.get_ticks_msec()
	while not condition.call():
		await process_frame
		if Time.get_ticks_msec() - start > 100000:
			_fail("waited too long for " + what)
			await _finish()
			return


func _fail(message: String) -> void:
	_failures += 1
	printerr("%s: %s" % [_role, message])


func _click(control: Control) -> void:
	await _click_at(control.get_global_rect().get_center())


func _click_at(at: Vector2) -> void:
	at += root.canvas_transform.origin # not zero below 100% zoom
	var motion := InputEventMouseMotion.new()
	motion.position = at
	motion.global_position = at
	root.push_input(motion, true)
	for pressed: bool in [true, false]:
		var event := InputEventMouseButton.new()
		event.button_index = MOUSE_BUTTON_LEFT
		event.position = at
		event.global_position = at
		event.pressed = pressed
		root.push_input(event, true)
	await process_frame


func _key(code: Key) -> void:
	for pressed: bool in [true, false]:
		var event := InputEventKey.new()
		event.keycode = code
		event.pressed = pressed
		root.push_input(event)
	await process_frame


func _shot(label: String) -> void:
	if _shots.is_empty() or _shot_count >= 60:
		return
	await RenderingServer.frame_post_draw
	_shot_count += 1
	root.get_texture().get_image().save_jpg(
		"%s/%s_%03d_%s.jpg" % [_shots, _role, _shot_count, label], 0.85)
