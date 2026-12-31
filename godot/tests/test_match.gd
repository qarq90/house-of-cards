extends SceneTree
## Plays a whole match through the real scene, using mouse, keyboard and buttons,
## and checks that the cards on screen agree with the rules after every move.
## godot --headless --script res://tests/test_match.gd -- <mode> <players> <seed> [folder] [phone]
## The mode is pve or simulation, with 2 to 4 players. For PvP see test_pvp.gd.
## With "web" added at the end as well, it acts as it does in a browser.
## With "phone" the game acts as it does on Android.
## With a folder it saves screenshots there, which needs a window: no --headless.

const SPEED := 6.0
const MAX_MOVES := 1000

var _failures := 0
var _mode := "pve"
var _players := 2
var _seed := 7
var _shots := ""
var _shot_count := 0


func _init() -> void:
	var arguments := Array(OS.get_cmdline_user_args())
	if "web" in arguments:
		DisplaySettings.in_browser = true
		arguments.erase("web")
	if "phone" in arguments:
		DisplaySettings.on_phone = true
		arguments.erase("phone")
	if arguments.size() > 2:
		_mode = arguments[0]
		_players = int(arguments[1])
		_seed = int(arguments[2])
	if arguments.size() > 3:
		_shots = arguments[3]
	_run.call_deferred()


func _run() -> void:
	seed(_seed)
	# Leaves your own sound setting alone. One file per run: they can overlap.
	Sounds.settings_path = "user://test_%d.cfg" % OS.get_process_id()
	Engine.time_scale = SPEED
	if DisplaySettings.on_phone:
		root.size = Vector2i(1600, 720)
	change_scene_to_file("res://menu/menu.tscn")
	await create_timer(1.0).timeout
	await _shot("menu")
	if current_scene.get_node("Modes/PvP").visible == DisplaySettings.in_browser:
		_fail("PvP should only be missing in a browser")
	await _check_mute()
	await _check_settings()
	await _check_rules_page()
	await _start_match()
	await _check_pause()
	if Match.mode != _mode or Match.players.size() != _players:
		_fail("the menu started %s with %s" % [Match.mode, Match.players])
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
		elif game.get_node("HUD/Skip").visible and _seed % 2 == 0 and (
				_mode == "pve" or game.state.round > 3):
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
	await _check_change_players()
	print("%s, %d players, seed %d: %d moves, places: %s, %d failures" % [
		_mode, _players, _seed, moves, rankings, _failures])
	Engine.time_scale = 1.0
	DirAccess.remove_absolute(Sounds.settings_path)
	Sounds._player.free() # still playing the new match
	await create_timer(0.5).timeout
	quit(1 if _failures > 0 else 0)


## The end panel's other button goes straight to this mode's choices.
func _check_change_players() -> void:
	current_scene.get_node("HUD/End/Box/Buttons/Menu").pressed.emit()
	await process_frame
	await process_frame
	if not current_scene is Menu or not current_scene.get_node(
			"SimulationSetup" if _mode == "simulation" else "Choices").visible:
		_fail("Change players did not open the choices")
	if Engine.time_scale != SPEED:
		_fail("the simulation speed was left on")
	await _key(KEY_ESCAPE)
	if not current_scene.get_node("Modes").visible:
		_fail("Esc did not go back to the modes")


func _check_play_again(game: Node) -> void:
	var button: Button = game.get_node("HUD/End/Box/Buttons/Again")
	await _click(button.get_global_rect().get_center())
	await process_frame
	await process_frame
	if current_scene == null or current_scene.state.phase == "over":
		_fail("Play again did not start a new match")


func _start_match() -> void:
	var tile: String = {"pve": "PvE", "simulation": "Simulation"}[_mode]
	await _click(_center(current_scene.get_node("Modes/" + tile)))
	await process_frame # the row of choices lays itself out
	if _mode == "pve" and not Tutorial.was_offered():
		await _shot("first_time")
		await _click(_center(current_scene.get_node("FirstTime/No")))
		await process_frame
		if current_scene.get_node("FirstTime").visible or not Tutorial.was_offered():
			_fail("the tutorial can't be turned down")
	await _shot("choices")
	if _mode == "simulation":
		await _set_up_simulation(current_scene.get_node("SimulationSetup"))
	else:
		var limit := await _pick_limit(current_scene.get_node("LimitPicker"))
		await _shot("limits")
		var choice: Button = current_scene.get_node("Choices").get_child(_players - 2)
		if choice.get_node("Limit").text != "Limit %d" % limit:
			_fail("the choice says %s, not %d" % [choice.get_node("Limit").text, limit])
		await _click(_center(choice))
		await process_frame
		await process_frame
		if current_scene.state.limit != limit:
			_fail("asked for limit %d, got %d" % [limit, current_scene.state.limit])
	await process_frame
	await process_frame


## Checks the usual limit, then picks one that keeps the match short.
func _pick_limit(picker: LimitPicker) -> int:
	var buttons := picker.get_children().filter(
		func(node: Node) -> bool: return node.has_meta("limit"))
	await _click(_center(buttons[0]))
	var usual: int = Rules.DEFAULT_LIMITS[_players]
	if picker.limit_for(_players) != usual:
		_fail("Usual gives %d" % picker.limit_for(_players))
	var slowest: Button = buttons[1]
	if _mode == "simulation" and _players > 2:
		if slowest.visible:
			_fail("limit %s is offered to %d players" % [slowest.text, _players])
	else:
		await _click(_center(slowest))
		var expected: int = 19 if _players == 2 else usual
		if picker.limit_for(_players) != expected:
			_fail("picking 19 gives %d players %d" % [_players, picker.limit_for(_players)])
		await _shot("too_slow")
	await _click(_center(buttons[0]))
	if _seed % 3 == 0:
		return usual
	var short := buttons.filter(
		func(button: Button) -> bool: return button.get_meta("limit") >= usual)
	var button: Button = short[_seed % short.size()]
	await _click(_center(button))
	return button.get_meta("limit")


## Turns every bot off, then picks the last few and a limit.
func _set_up_simulation(setup: SimulationSetup) -> void:
	for id in SimulationSetup.BOTS:
		if id in SimulationSetup._picked:
			await _click(_center(setup.get_node("Bots/" + id.capitalize())))
	if not setup.get_node("Start").disabled:
		_fail("a simulation can start without bots")
	var bots := SimulationSetup.BOTS.slice(-_players)
	for id in bots:
		await _click(_center(setup.get_node("Bots/" + id.capitalize())))
	var limit := await _pick_limit(setup.get_node("LimitPicker"))
	await _shot("setup")
	await _click(_center(setup.get_node("Start")))
	await process_frame
	await process_frame
	if Match.players != bots or current_scene.state.limit != limit:
		_fail("asked for %s to %d, got %s to %d" % [
			bots, limit, Match.players, current_scene.state.limit])


func _check_rules_page() -> void:
	var page: Control = current_scene.get_node("HowToPlay")
	await _click(_center(current_scene.get_node("Modes/HowTo")))
	if not page.visible:
		_fail("How to play did not open")
	await process_frame
	var scroll: ScrollContainer = page.get_node("Screen/Scroll")
	var end: int = int(scroll.get_v_scroll_bar().max_value - scroll.size.y)
	for band: Control in scroll.get_node("Page").get_children():
		if band.size.x > scroll.size.x:
			_fail("a section of the rules page is %d wide" % band.size.x)
	if end < 5000:
		_fail("the rules page is only %d long" % end)
	await _shot("rules")
	while scroll.scroll_vertical < end:
		var before := scroll.scroll_vertical
		await _key(KEY_PAGEDOWN)
		await _glide(page)
		await _shot("rules")
		if scroll.scroll_vertical == before:
			_fail("Page Down does not scroll the rules")
			break
	await _key(KEY_HOME)
	await _glide(page)
	var wheel := InputEventMouseButton.new()
	wheel.button_index = MOUSE_BUTTON_WHEEL_DOWN
	wheel.pressed = true
	wheel.position = Vector2(960, 700) + root.canvas_transform.origin # over a picture
	wheel.global_position = wheel.position
	root.push_input(wheel, true)
	wheel = wheel.duplicate()
	wheel.pressed = false
	root.push_input(wheel, true)
	await _glide(page)
	if scroll.scroll_vertical == 0:
		_fail("the mouse wheel does not scroll the rules")
	for link: Button in page.get_node("Screen/Bar/Row/Links").get_children():
		await _click(link.get_global_rect().get_center())
		await _glide(page)
		if not link.has_meta("current"):
			_fail("the link %s does not go to its section" % link.text)
	await _key(KEY_HOME)
	await _glide(page)
	if scroll.scroll_vertical != 0:
		_fail("Home does not go back to the top of the rules")
	await _click(_center(page.get_node("Screen/Bar/Row/Back")))
	if page.visible:
		_fail("Back did not close the rules")
		quit(1) # it covers everything else


## The page scrolls smoothly, so wait until it is there.
func _glide(page: Control) -> void:
	for i in 1000:
		await process_frame
		if not page._gliding:
			return
	_fail("the rules page never stops scrolling")


## Pauses while cards are being dealt, then restarts, then during your turn
## with a card in hand, then leaves and starts over.
func _check_pause() -> void:
	var game: Node = current_scene
	var menu: Control = game.get_node("HUD/PauseMenu")
	await create_timer(1.0).timeout
	await _click(_center(game.get_node("HUD/PauseButton")))
	await _shot("paused")
	if not menu.visible:
		_fail("the pause button did nothing")
	var before := _snapshot(game)
	await create_timer(6.0).timeout
	if _snapshot(game) != before:
		_fail("the match went on while paused")
	await _click(_center(menu.get_node("Panel/Box/Buttons/Rules")))
	await _key(KEY_ESCAPE)
	if menu.get_node("HowToPlay").visible or not menu.visible:
		_fail("Esc should close only the rules")
	await _key(KEY_ESCAPE)
	if menu.visible or paused:
		_fail("Esc did not resume")
	await create_timer(2.0).timeout
	if _snapshot(game) == before:
		_fail("the match did not go on after the pause")

	await _key(KEY_ESCAPE)
	await _click(_center(menu.get_node("Panel/Box/Buttons/Restart")))
	await process_frame
	await process_frame
	if current_scene == game or paused:
		_fail("Restart did not start a new match")
	game = current_scene
	menu = game.get_node("HUD/PauseMenu")
	if _mode == "simulation":
		var speed: Button = game.get_node("HUD/Speed")
		for label: String in ["Speed: Fast", "Speed: Slow", "Speed: Normal"]:
			await _click(_center(speed))
			if speed.text != label:
				_fail("the speed button shows %s, not %s" % [speed.text, label])
	else:
		await _check_pause_while_dragging(game, menu)
	await _key(KEY_ESCAPE)
	await _click(_center(menu.get_node("Panel/Box/Buttons/Leave")))
	await process_frame
	await process_frame
	if paused or not current_scene is Menu:
		_fail("Leave did not open the start screen")
	await create_timer(1.0).timeout
	await _start_match()


func _check_pause_while_dragging(game: Node, menu: Control) -> void:
	while not game._my_turn:
		await process_frame
	await create_timer(0.5).timeout
	var card: CardView = game._hands[game._viewer][0]
	var home := card.position
	_mouse_button(home, true)
	_mouse_move(home + Vector2(0, -200))
	await _key(KEY_ESCAPE)
	_mouse_button(home + Vector2(0, -200), false)
	await _key(KEY_1)
	if not game._my_turn:
		_fail("a card was played while paused")
	await _click(_center(menu.get_node("Panel/Box/Buttons/Resume")))
	_mouse_move(Vector2(960, 500))
	await create_timer(1.0).timeout
	if game._held or card.position.distance_to(home) > 40:
		_fail("a card held while pausing did not go back")


## Everything that should stand still while paused.
func _snapshot(game: Node) -> Array:
	return [game.state.round, game.state.current, game.state.discard.size(),
		game.get_node("Table/Cards").get_children().map(
			func(view: Node2D) -> Transform2D: return view.transform)]


func _check_mute() -> void:
	var before := Sounds.is_muted()
	await _click(current_scene.get_node("SoundButton").get_global_rect().get_center())
	if Sounds.is_muted() == before:
		_fail("the sound button did nothing")
	await _shot("muted")
	await _key(KEY_M)
	if Sounds.is_muted() != before:
		_fail("the M key did nothing")


func _check_settings() -> void:
	for group: String in Sounds.GROUPS:
		for sound: String in Sounds.GROUPS[group]:
			if not ResourceLoader.exists("res://assets/sounds/%s.wav" % sound):
				_fail("there is no sound called " + sound)
	var before := Sounds.is_muted()
	await _click(_center(current_scene.get_node("Modes/Settings")))
	await process_frame
	var page: SettingsPage = current_scene.get_node("SettingsPage")
	await _shot("settings")
	var row: VolumeRow = page.get_node("Sound/Cards")
	await _click(_center(row.get_node("Bar"))) # the end of the fifth block
	if Sounds.volume("cards") != 50 or Sounds.volume("all") != 100:
		_fail("clicking the middle gives %d%%" % Sounds.volume("cards"))
	await _key(KEY_LEFT)
	if Sounds.volume("cards") != 40 or not is_equal_approx(Sounds.gain_of("draw"), 0.16):
		_fail("the left arrow gives %d%%" % Sounds.volume("cards"))
	var bar: Rect2 = row.get_node("Bar").get_global_rect()
	_mouse_move(bar.get_center())
	_mouse_button(bar.get_center(), true)
	_mouse_move(bar.position - Vector2(30, 0))
	await process_frame
	_mouse_button(bar.position - Vector2(30, 0), false)
	if Sounds.volume("cards") != 0 or Sounds.gain_of("card") != 0.0 or Sounds.gain_of("click") != 1.0:
		_fail("dragging to the left does not silence only the cards")
	_mouse_move(bar.get_center())
	if Sounds.volume("cards") != 0:
		_fail("the volume still follows the mouse after letting go")
	await _key(KEY_DOWN)
	if root.gui_get_focus_owner() != page.get_node("Sound/Specials"):
		_fail("the down arrow does not go to the next volume")
	Sounds._volumes.clear()
	Sounds.load_settings()
	if Sounds.volume("cards") != 0 or Sounds.volume("specials") != 100:
		_fail("the volumes were not saved")
	await _click(_center(page.get_node("Sound/Switch")))
	await _shot("settings_off")
	if Sounds.is_muted() == before or page.get_node("Sound/Switch").button_pressed != before:
		_fail("the Sound switch did nothing")
	await _key(KEY_M)
	if Sounds.is_muted() != before or page.get_node("Sound/Switch").button_pressed == before:
		_fail("the Sound switch does not follow the M key")
	await _click(_center(page.get_node("Reset")))
	if Sounds.volume("cards") != 100 or row.value != 100 or Sounds.is_muted():
		_fail("Reset did not reset the volumes")
	if DisplaySettings.on_phone:
		await _click(_center(page.get_node("Tabs/Display")))
		await process_frame
		if page.get_node("Display/Fullscreen").visible or page.get_node("Display/VSync").visible:
			_fail("a phone shows the settings for a window")
		await _check_zoom(page)
		DisplaySettings.node.notification(Node.NOTIFICATION_WM_GO_BACK_REQUEST)
		await create_timer(0.5).timeout
		if page.visible or not current_scene.get_node("Modes").visible:
			_fail("the back button did not close the settings")
		return
	await _check_display(page)
	await _key(KEY_ESCAPE)
	if page.visible or not current_scene.get_node("Modes").visible:
		_fail("Esc did not close the settings")


## Goes through every zoom and back, clicking where the row is at that moment.
func _check_zoom(page: SettingsPage) -> void:
	var row: ChoiceCard = page.get_node("Display/Zoom")
	var usual := DisplaySettings.zoom
	var before := _look_of(current_scene)
	for i in DisplaySettings.ZOOMS.size():
		await _click(_center(row))
		await process_frame
		await _shot("zoom_%d" % DisplaySettings.zoom)
		var zoom := DisplaySettings.zoom
		var corners: Control = current_scene.get_node("Corners")
		if not corners.get_global_rect().is_equal_approx(ScreenLayout.area):
			_fail("at %d%% the corners are not in the corners" % zoom)
		if zoom < 100 and ScreenLayout.area.size.x < 1920 * 100.0 / zoom - 1:
			_fail("%d%% does not make the picture smaller" % zoom)
		DisplaySettings.zoom = 0
		DisplaySettings.load_settings()
		if DisplaySettings.zoom != zoom:
			_fail("%d%% was not saved" % zoom)
	if DisplaySettings.zoom != usual:
		_fail("going through every zoom does not end where it started")
	var after := _look_of(current_scene)
	for i in before.size():
		if str(after[i]) != str(before[i]): # not exact: moving there and back rounds
			_fail("after going through every zoom %s was %s" % [after[i], before[i]])
	await _key(KEY_LEFT)
	if DisplaySettings.zoom == usual:
		_fail("the left arrow does not change the zoom")
	await _click(_center(page.get_node("Reset")))
	if DisplaySettings.zoom != usual:
		_fail("Reset did not reset the zoom")


## The place, font size and text of everything on screen. What is hidden only
## gets its place when it is shown.
func _look_of(node: Node) -> Array:
	var look := []
	if node is CanvasItem and not node.visible:
		return look
	if node is Control:
		look.append([node.get_path(), node.position, node.size, node.scale])
	if node is Label:
		look.append([node.text, node.get_theme_font_size("font_size")])
	for child in node.get_children():
		look.append_array(_look_of(child))
	return look


## Without a window only the choices are checked, not what the window does.
func _check_display(page: SettingsPage) -> void:
	var windowed := DisplayServer.get_name() != "headless"
	await _click(_center(page.get_node("Tabs/Display")))
	await process_frame
	if page.get_node("Sound").visible or not page.get_node("Display").visible:
		_fail("the Display tab did not open")
	await _shot("display")
	await _check_zoom(page)
	if DisplaySettings.in_browser:
		if page.get_node("Display/WindowSize").visible or page.get_node("Display/VSync").visible:
			_fail("a browser shows the settings for a window")
		return
	var card: ChoiceCard = page.get_node("Display/WindowSize")
	var usual := DisplaySettings.window_size
	await _click(_center(card))
	var next := DisplaySettings.window_size
	await _wait_for_window()
	await _shot("window_size")
	if DisplaySettings.sizes(root).size() > 1 and next == usual:
		_fail("the window size did not change")
	if windowed and root.size != next:
		_fail("the window is %s, not %s" % [root.size, next])
	await _key(KEY_LEFT)
	if DisplaySettings.sizes(root).size() > 1 and DisplaySettings.window_size != usual:
		_fail("the left arrow does not go back a size")
	await _click(_center(card))
	await _click(_center(page.get_node("Display/VSync")))
	await _click(_center(page.get_node("Display/Fullscreen")))
	await _wait_for_window()
	await _shot("fullscreen")
	if not DisplaySettings.fullscreen or DisplaySettings.vsync or not card.disabled:
		_fail("the display switches did nothing")
	if windowed and root.mode != Window.MODE_FULLSCREEN:
		_fail("the window is not fullscreen")
	DisplaySettings.fullscreen = false
	DisplaySettings.vsync = true
	DisplaySettings.window_size = usual
	DisplaySettings.load_settings()
	if (not DisplaySettings.fullscreen or DisplaySettings.vsync
			or DisplaySettings.window_size != next):
		_fail("the display settings were not saved")
	await _key(KEY_F11)
	await _wait_for_window()
	if DisplaySettings.fullscreen or page.get_node("Display/Fullscreen").button_pressed:
		_fail("F11 did not leave fullscreen")
	if windowed and (root.mode != Window.MODE_WINDOWED or root.size != next):
		_fail("after fullscreen the window is %s, not %s" % [root.size, next])
	await _click(_center(page.get_node("Reset")))
	await _wait_for_window()
	if not DisplaySettings.vsync or DisplaySettings.window_size != DisplaySettings.USUAL_SIZE:
		_fail("Reset did not reset the display")


func _wait_for_window() -> void:
	if DisplayServer.get_name() != "headless":
		await create_timer(0.5 * SPEED).timeout


func _make_move(game: Node, move: int) -> void:
	var id: String = Bot.choose_action(game.state).card_id
	var index: int = game._hands[game._viewer].find_custom(
		func(view: CardView) -> bool: return view.card.id == id)
	await create_timer(0.5).timeout # let the hand settle
	var from: Vector2 = game._hands[game._viewer][index].position
	var before: int = game.state.discard.size()
	var round_before: int = game.state.round
	match move % 4:
		3: # do nothing, and wait for the clock
			var held: Array = game._hands[game._viewer].map(
				func(view: CardView) -> String: return view.card.id)
			await create_timer(4.0).timeout
			if game.state.discard.size() != before or not game._my_turn:
				_fail("a card was played long before the time was up")
			await _shot("clock")
			while game._my_turn and game._time_left > 0.3:
				await process_frame
			await _shot("clock")
			await create_timer(0.6).timeout
			var left: Array = game.state.players[0].hand.map(
				func(card: Dictionary) -> String: return card.id)
			if left == held:
				_fail("no card was played when the time was up")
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
			_mouse_button(from, true)
			_mouse_button(from, false)
	await process_frame
	if game._my_turn and game.state.round == round_before and game.state.discard.size() == before:
		_fail("move %d was not played" % move)
	for i in 5:
		await create_timer(0.35).timeout
		await _shot("play")


func _check(game: Node) -> void:
	for player in game.state.players:
		for view: CardView in game._hands[player.id]:
			if view.face_up != game._shows_cards(player.id):
				_fail("%s's cards face the wrong way" % player.id)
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


func _center(control: Control) -> Vector2:
	return control.get_global_rect().get_center()


func _key(code: Key) -> void:
	for pressed: bool in [true, false]:
		var event := InputEventKey.new()
		event.keycode = code
		event.pressed = pressed
		root.push_input(event)
	await process_frame


func _mouse_move(at: Vector2) -> void:
	var event := InputEventMouseMotion.new()
	event.position = at + root.canvas_transform.origin # not zero on a phone
	event.global_position = event.position
	root.push_input(event, true)


func _mouse_button(at: Vector2, pressed: bool) -> void:
	var event := InputEventMouseButton.new()
	event.button_index = MOUSE_BUTTON_LEFT
	event.position = at + root.canvas_transform.origin # not zero on a phone
	event.global_position = event.position
	event.pressed = pressed
	root.push_input(event, true)


func _shot(label: String) -> void:
	if _shots.is_empty() or _shot_count >= 300:
		return
	await RenderingServer.frame_post_draw
	_shot_count += 1
	root.get_texture().get_image().save_jpg(
		"%s/%03d_%s.jpg" % [_shots, _shot_count, label], 0.85)
