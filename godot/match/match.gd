class_name Match
extends Node2D
## A match between two to four players, or up to eight people in PvP. The rules
## decide what happens; this scene shows the events they return and collects the
## moves.

signal action_chosen(action: Dictionary)
signal turn_started ## everything on the table has settled

const CARD_VIEW := preload("res://match/card_view.tscn")
const ROW_SEAT := preload("res://match/row_seat.tscn")
const PILE_SCALE := 0.36
const DROP_RADIUS := 330.0
const DRAG_THRESHOLD := 12.0
const TURN_TIME := 10.0 ## seconds before a random card is played for you
const GRACE := 4.0 ## extra seconds in PvP before the host plays for someone else
const NAMES := {
	"you": "You",
	"player1": "Player 1",
	"player2": "Player 2",
	"player3": "Player 3",
	"player4": "Player 4",
	"player5": "Player 5",
	"player6": "Player 6",
	"player7": "Player 7",
	"player8": "Player 8",
	"hedwig": "Hedwig",
	"dobby": "Dobby",
	"crookshanks": "Crookshanks",
	"trevor": "Trevor",
}
## Seats for each number of players, clockwise from the bottom of the screen: a
## corner each. With more, all others are in a row at the top: see RowSeat.
const SEATS := {
	2: ["You", "Duel"],
	3: ["You", "TopLeft", "TopRight"],
	4: ["You", "BottomLeft", "TopLeft", "TopRight"],
}
const SPEEDS := [["Slow", 0.6], ["Normal", 1.0], ["Fast", 2.5]]

## Set by the menu before this scene opens. Players go clockwise.
## "pve" is you against bots, "pvp" is people on this network (see Room),
## "simulation" is bots only, and "tutorial" is the guided match (see Tutorial).
static var mode := "pve"
static var players: Array = ["you", "hedwig"]
static var custom_names := {} ## the names of the people in PvP, by player id
static var limit := 0 ## 0 for the usual limit for this many players
static var _speed := 1

var state: Dictionary
var _viewer := "" # you, at the bottom. Empty in a simulation
var _seats := {} # player id -> Seat
var _hands := {} # player id -> CardViews, in the same order as the state
var _pile: Array[CardView] = []
var _card_counts := {}
var _sum := 0
var _multiplier := 1
var _mirrored := -1 # what a waiting Mirror makes the next card count as
var _last_house := "gryffindor"
var _my_turn := false
var _turn := 0 # moves played so far
var _timed := "" # whose clock is running
var _time_left := 0.0
var _skipping := false
var _tutorial: Tutorial # only in that mode
var _time_scale := 1.0 # what it was before a simulation changed it
var _buttons_moved := Vector2.ZERO
var _hovered: CardView
var _held: CardView
var _grab_offset: Vector2
var _press_position: Vector2

@onready var _table: Node2D = $Table
@onready var _cards: Node2D = $Table/Cards
@onready var _ring: LimitRing = $Table/Ring
@onready var _leftover: DeckPile = $Table/Leftover
@onready var _banner: Banner = $HUD/Banner


static func name_of(id: String) -> String:
	return custom_names.get(id, NAMES[id])


static func ordinal(place: int) -> String:
	return ["1st", "2nd", "3rd", "4th", "5th", "6th", "7th", "8th"][place - 1]


func _ready() -> void:
	$HUD/Reshuffle/Box/Buttons/Yes.pressed.connect(_choose_reshuffle.bind(true))
	$HUD/Reshuffle/Box/Buttons/No.pressed.connect(_choose_reshuffle.bind(false))
	$HUD/Skip.pressed.connect(_skip)
	$HUD/PauseButton.pressed.connect($HUD/PauseMenu.open)
	$HUD/PauseButton.pressed.connect(Sounds.play.bind("click"))
	$HUD/PauseMenu.opened.connect(_put_back)
	for button: Button in [
			$HUD/Reshuffle/Box/Buttons/Yes, $HUD/Reshuffle/Box/Buttons/No, $HUD/Skip,
			$HUD/End/Box/Buttons/Again, $HUD/End/Box/Buttons/Menu]:
		button.pressed.connect(Sounds.play.bind("click"))
	if mode == "pvp":
		_set_up_network()
	elif mode == "tutorial":
		_set_up_tutorial()
	else:
		$HUD/End/Box/Buttons/Again.pressed.connect(get_tree().reload_current_scene)
		$HUD/End/Box/Buttons/Menu.pressed.connect(_open_menu.bind(mode))
	for id: String in players:
		_hands[id] = []
	if mode in ["pve", "tutorial"]:
		_viewer = "you"
	elif mode == "simulation":
		$HUD/Skip.position += Vector2(570, -328) # above the speed
		$HUD/Skip.show()
		$HUD/Speed.show()
		$HUD/Speed.pressed.connect(_change_speed)
		_time_scale = Engine.time_scale
		_set_speed(_speed)
	_seat_players(players[0] if _viewer == "" else _viewer)
	_place_buttons()
	get_tree().root.size_changed.connect(_follow_seats, CONNECT_DEFERRED)
	_play_match()


func _set_up_network() -> void:
	var room := Room.node
	_viewer = room.my_player()
	limit = room.limit
	action_chosen.connect(func(action: Dictionary) -> void:
		_end_choice()
		room.submit(_turn, action))
	room.changed.connect(_show_who_left)
	room.closed.connect(_on_room_closed)
	$HUD/PauseMenu.set_up_network()
	$HUD/End/Box/Buttons/Again.text = "Back to lobby"
	$HUD/End/Box/Buttons/Again.pressed.connect(_open_menu.bind("lobby"))
	$HUD/End/Box/Buttons/Menu.text = "Leave game"
	$HUD/End/Box/Buttons/Menu.pressed.connect(func() -> void:
		room.leave()
		_open_menu("find"))


func _set_up_tutorial() -> void:
	Tutorial.remember_offer()
	players = Tutorial.PLAYERS
	_tutorial = preload("res://match/tutorial.tscn").instantiate()
	$HUD.add_child(_tutorial)
	$HUD.move_child(_tutorial, $HUD/PauseButton.get_index())
	$HUD/End/Box/Buttons/Again.text = "Play a real match"
	$HUD/End/Box/Buttons/Again.pressed.connect(_open_menu.bind("pve"))
	$HUD/End/Box/Buttons/Menu.text = "Main menu"
	$HUD/End/Box/Buttons/Menu.pressed.connect(_open_menu.bind(""))


## Whether the tutorial decides what is played now.
func _is_guided() -> bool:
	return _tutorial != null and _turn < Tutorial.FREE_FROM


func _open_menu(page: String) -> void:
	Menu.open_page = page
	get_tree().change_scene_to_file("res://menu/menu.tscn")


func _show_who_left() -> void:
	for id: String in players:
		if Room.node.has_left(id) and not name_of(id).ends_with("(bot)"):
			custom_names[id] = name_of(id).left(8).strip_edges() + " (bot)"
			_seats[id].show_name(name_of(id))


## The match can't go on without the host, but its result can stay on screen.
func _on_room_closed(reason: String) -> void:
	if state.phase == "over":
		$HUD/End/Box/Buttons/Again.disabled = true
		$HUD/End/Box/Buttons/Again.text = reason
		return
	PvpMenu.message = reason
	_open_menu("find")


func _exit_tree() -> void:
	if mode == "simulation":
		Engine.time_scale = _time_scale


## Puts one player at the bottom and the others clockwise around the table.
func _seat_players(first: String) -> void:
	for i in players.size():
		var id: String = players[(players.find(first) + i) % players.size()]
		var seat := _find_seat(i)
		seat.setup(id, name_of(id))
		seat.show()
		_seats[id] = seat
		if _viewer != "" and id != _viewer and not SEATS.has(players.size()):
			seat.hide_cards()


func _find_seat(index: int) -> Seat:
	if index == 0:
		return $Table/Seats/You
	if SEATS.has(players.size()):
		return get_node("Table/Seats/" + SEATS[players.size()][index])
	var seat: RowSeat = ROW_SEAT.instantiate()
	$Table/Seats.add_child(seat)
	seat.place(index - 1, players.size() - 1)
	return seat


func _change_speed() -> void:
	Sounds.play("click")
	_set_speed((_speed + 1) % SPEEDS.size())


func _set_speed(index: int) -> void:
	_speed = index
	Engine.time_scale = _time_scale * SPEEDS[index][1]
	$HUD/Speed.text = "Speed: " + SPEEDS[index][0]


func _shows_cards(player: String) -> bool:
	return mode == "simulation" or player == _viewer


func _play_match() -> void:
	var options := {"players": players}
	if limit > 0:
		options.limit = limit
	if mode == "pvp":
		options = Room.node.match_options
	state = Tutorial.create_state() if _tutorial else Rules.create_game(options)
	await _deal()
	while state.phase != "over" and not _skipping:
		var player: String = Rules.current_player(state).id
		for id: String in _seats:
			_seats[id].set_active(id == player)
		turn_started.emit()
		if _tutorial:
			await _tutorial.explain(_turn, _hands[_viewer])
		var action: Dictionary
		if mode == "pvp":
			action = await _network_turn(player)
		elif player == _viewer:
			action = await _ask_player()
		else:
			await _wait(0.7 if players.size() == 2 else 0.45)
			action = Tutorial.action_for(state, _turn) if _is_guided() else Bot.choose_action(state, player)
		if _tutorial:
			_tutorial.hide()
			Tutorial.choose_next_round(state, _turn)
		_turn += 1
		await _show_events(Rules.apply_action(state, action))
	while state.phase != "over":
		Rules.apply_action(state, Bot.choose_action(state, Rules.current_player(state).id))
	_show_end()


func _show_events(events: Array) -> void:
	for i in events.size():
		if _skipping:
			return
		await _show_event(events[i])
		# Penalty cards for several players fly at the same time.
		if events[i].type == "penalty" and (i + 1 == events.size() or events[i + 1].type != "penalty"):
			await _wait(0.45)


## Once you are out, the bots can play the rest without the animations.
func _skip() -> void:
	_skipping = true
	$HUD/Skip.hide()


func _deal() -> void:
	_ring.limit = state.limit
	$HUD/Limit.text = "/ %d" % state.limit
	_leftover.count = state.leftover.size() + state.discard.size()
	for player in state.players:
		_card_counts[player.id] = player.hand.size() + player.deck.size()
		_update_count(player.id)
	await _wait(0.4)
	for player in state.players:
		await _show_drew({"player": player.id, "cards": player.hand})
	await _show_round_started({
		"round": state.round,
		"card": state.discard[0] if not state.discard.is_empty() else {},
		"sum": state.sum,
	})


# --- A person's turn ---------------------------------------------------------------

## In PvP the move comes back through the room, also your own.
func _network_turn(player: String) -> Dictionary:
	var room := Room.node
	if room.actions.size() <= _turn:
		if player == _viewer:
			_start_choice()
		_start_clock(player)
	while room.actions.size() <= _turn:
		await room.action_arrived
	_end_choice()
	return room.actions[_turn]


func _ask_player() -> Dictionary:
	_start_choice()
	if not _is_guided():
		_start_clock(_viewer)
	var action: Dictionary = await action_chosen
	_end_choice()
	return action


func _start_choice() -> void:
	$HUD/CardName.text = ""
	if state.phase == "reshuffle":
		var held: int = _hands[_viewer].size()
		$HUD/Reshuffle/Box/Help.text = (
			"Shuffle your hand into your deck and draw two new cards."
			if held > 0 else "Shuffle your deck before you draw two new cards.")
		$HUD/Reshuffle/Box/Buttons/No.text = "Keep my hand" if held > 0 else "Just draw"
		$HUD/Reshuffle.show()
		$HUD/Reshuffle/Box/Buttons/Yes.disabled = _is_guided()
		($HUD/Reshuffle/Box/Buttons/No if _is_guided() else $HUD/Reshuffle/Box/Buttons/Yes).grab_focus()
	else:
		_my_turn = true
		for view: CardView in _hands[_viewer]:
			view.modulate = Color.WHITE if _may_play(view) else Color(1, 1, 1, 0.35)
		if players.size() > 2 or mode == "pvp":
			Sounds.play("turn")
		if not DisplaySettings.on_phone: # a finger isn't anywhere yet
			_update_hover(get_global_mouse_position())


func _end_choice() -> void:
	_my_turn = false
	_timed = ""
	for view: CardView in _hands[_viewer]:
		view.modulate = Color.WHITE
	for id: String in _seats:
		_seats[id].time_left = -1.0
	$HUD/Reshuffle.hide()
	if _held: # the clock ran out in the middle of a drag
		_held = null
		_arrange_hand(_viewer)
	_set_hovered(null)


func _start_clock(player: String) -> void:
	_timed = player
	_time_left = TURN_TIME


## Every turn of a person has a clock. The host also watches the others', in
## case someone's computer doesn't answer or they have left.
func _process(delta: float) -> void:
	if _timed == "":
		return
	var before := ceili(_time_left)
	_time_left -= delta
	_seats[_timed].time_left = maxf(_time_left, 0.0)
	if _timed == _viewer:
		if _time_left <= 0:
			_run_out_of_time()
		elif ceili(_time_left) < before and before <= Seat.HURRY + 1:
			Sounds.play("click")
	elif mode == "pvp" and Room.node.is_host():
		if Room.node.has_left(_timed) and _time_left < TURN_TIME - 0.7:
			Room.node.accept(_timed, _turn, Bot.choose_action(state))
		elif _time_left < -GRACE:
			Room.node.accept(_timed, _turn, _random_action())


func _run_out_of_time() -> void:
	action_chosen.emit(_random_action())
	$HUD/CardName.text = "TIME'S UP"
	await _wait(1.5)
	if $HUD/CardName.text == "TIME'S UP":
		$HUD/CardName.text = ""


## A random card from the hand. Without an answer about shuffling, keep it.
func _random_action() -> Dictionary:
	if state.phase == "reshuffle":
		return {"type": "reshuffle", "player": _timed, "reshuffle": false}
	return Rules.legal_actions(state).pick_random()


func _choose_reshuffle(reshuffle: bool) -> void:
	action_chosen.emit({"type": "reshuffle", "player": _viewer, "reshuffle": reshuffle})


func _may_play(view: CardView) -> bool:
	return not _is_guided() or view.card.id == Tutorial.MOVES[_turn]


func _play(view: CardView) -> void:
	_held = null
	if not _may_play(view):
		_arrange_hand(_viewer)
		_tutorial.nudge()
		return
	action_chosen.emit({"type": "play", "player": _viewer, "card_id": view.card.id})


func _unhandled_input(event: InputEvent) -> void:
	if not _my_turn or $HUD/PauseMenu.visible:
		return
	event = make_input_local(event) # on a phone the table isn't at the top left
	if event is InputEventMouseMotion:
		if _held:
			_held.position = event.position + _grab_offset
			_held.rotation = clampf(event.relative.x * 0.01, -0.15, 0.15)
		else:
			_update_hover(event.position)
	elif event is InputEventMouseButton and event.button_index == MOUSE_BUTTON_LEFT:
		if event.pressed:
			_update_hover(event.position)
			if _hovered:
				_pick_up(_hovered, event.position)
		elif _held:
			_release(event.position)
	elif event is InputEventKey and event.pressed and not event.echo:
		var index: int = event.keycode - KEY_1
		if index >= 0 and index < _hands[_viewer].size():
			_play(_hands[_viewer][index])


func _pick_up(view: CardView, at: Vector2) -> void:
	_held = view
	Sounds.play_card("draw", -8.0)
	_press_position = at
	view.stop()
	view.move_to_front()
	_grab_offset = view.position - at


func _release(at: Vector2) -> void:
	var view := _held
	_held = null
	var dragged := at.distance_to(_press_position) > DRAG_THRESHOLD
	if not dragged or at.distance_to(_ring.position) < DROP_RADIUS:
		_play(view)
	else:
		_arrange_hand(_viewer)
		if DisplaySettings.on_phone:
			_set_hovered(null)
		else:
			_update_hover(at)


## Pausing in the middle of a drag returns the card to your hand.
func _put_back() -> void:
	if _held:
		_held = null
		_arrange_hand(_viewer)


func _update_hover(at: Vector2) -> void:
	for view: CardView in _hands[_viewer]:
		if view.contains(at):
			_set_hovered(view)
			return
	_set_hovered(null)


func _set_hovered(view: CardView) -> void:
	if view == _hovered:
		return
	_hovered = view
	if _my_turn:
		_arrange_hand(_viewer, 0.15)
	$HUD/CardName.text = _card_title(view.card) if view else ""
	_ring.preview_sum = Rules.sum_after(view.card, state) if view else -1


func _card_title(card: Dictionary) -> String:
	return card.house.to_upper() + " " + card.name.to_upper()


# --- Showing events ----------------------------------------------------------

func _show_event(event: Dictionary) -> void:
	match event.type:
		"played":
			await _show_played(event)
		"shielded":
			await _show_shielded(event)
		"swapped":
			await _show_swapped(event)
		"sum":
			await _show_sum(event)
		"bust":
			await _show_bust(event)
		"limit_hit":
			await _show_limit_hit(event)
		"penalty":
			await _show_penalty(event)
		"reshuffled":
			await _show_reshuffled(event)
		"drew":
			await _show_drew(event)
		"round_started":
			await _show_round_started(event)
		"finished":
			await _show_finished(event)


func _show_played(event: Dictionary) -> void:
	var hand: Array = _hands[event.player]
	var index := hand.find_custom(
		func(held: CardView) -> bool: return held.card.id == event.card.id)
	var view: CardView = hand.pop_at(index)
	_change_count(event.player, -1)
	view.show()
	view.flip(true)
	Sounds.play_card("draw", -4.0)
	var to_pile := _put_on_pile(view)
	_arrange_hand(event.player)
	_last_house = event.card.house
	_set_house(_last_house)
	await to_pile.finished
	Sounds.play_card("card")
	if _mirrored >= 0 and event.card.name not in ["hallows", "shield", "mirror"]:
		await _show_mirror_copy(_mirrored) # that is what the card turns into
	elif event.card.type == "special":
		await _show_special(event.card)


func _put_on_pile(view: CardView) -> Tween:
	_pile.append(view)
	view.move_to_front()
	var offset := Vector2(randf_range(-14, 14), randf_range(-10, 10))
	return view.move_to(_ring.position + offset * _ring.scale, _pile_scale(), randf_range(-0.16, 0.16), 0.38)


func _show_special(card: Dictionary) -> void:
	Sounds.play(card.name)
	match card.name:
		"echo":
			_ring.ripple(3)
			await _flash_icon("echo", 1.0)
		"mirror":
			if _mirrored >= 0:
				$HUD/ToGo.text = "Mirrors cancelled"
				await _flash_icon("mirror", 1.0)
			else:
				await _show_mirror_copy(state.last_number)
		"hallows":
			var shade := create_tween()
			shade.tween_property($HUD/Shade, "modulate:a", 0.75, 0.3)
			await _flash_icon("hallows", 1.5, 0.8)
			create_tween().tween_property($HUD/Shade, "modulate:a", 0.0, 0.3)
		_:
			await _flash_icon(card.name, 1.0)


func _flash_icon(icon: String, size: float, hold := 0.25) -> void:
	var sprite: Sprite2D = $HUD/Icon
	sprite.texture = load("res://assets/icons/%s.png" % icon)
	sprite.scale = Vector2.ONE * size * 0.3
	var tween := create_tween().set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	tween.tween_property(sprite, "scale", Vector2.ONE * size * 0.7, 0.3)
	tween.parallel().tween_property(sprite, "modulate:a", 1.0, 0.15)
	tween.tween_interval(hold)
	tween.tween_property(sprite, "modulate:a", 0.0, 0.2)
	await tween.finished


## A reversed copy of the number swings out from the pile and back in.
func _show_mirror_copy(number: int) -> void:
	var source: CardView = null
	for view in _pile:
		if view.card.type == "number" and view.card.value == number:
			source = view
	if source == null:
		await _flash_icon("mirror", 1.0)
		return
	var copy: CardView = CARD_VIEW.instantiate()
	$Table/Effects.add_child(copy)
	copy.setup(source.card, true)
	copy.position = _ring.position
	copy.scale = Vector2.ONE * _pile_scale()
	copy.modulate = Color(1.4, 1.4, 1.4, 0.9)
	var tween := create_tween().set_trans(Tween.TRANS_SINE)
	tween.tween_property(copy, "position:x", _ring.position.x + 200 * _ring.scale.x, 0.3)
	tween.parallel().tween_property(copy, "scale:x", -_pile_scale(), 0.3)
	tween.tween_interval(0.25)
	tween.tween_property(copy, "position:x", _ring.position.x, 0.25)
	tween.parallel().tween_property(copy, "modulate:a", 0.0, 0.25)
	await tween.finished
	copy.queue_free()


func _show_shielded(event: Dictionary) -> void:
	if event.cancelled == "mirror":
		$HUD/ToGo.text = "Mirror cancelled"
	elif event.cancelled == "echo":
		$HUD/ToGo.text = "Echo cancelled"
	else:
		return
	await _wait(0.3)


func _show_swapped(event: Dictionary) -> void:
	var player: String = event.player
	var seat: Seat = _seats[player]
	var old: CardView = _hands[player].pop_back()
	var new := _new_card(event.from_deck, seat.spot(), seat.spot_scale())
	_hands[player].append(new)
	old.flip(false)
	new.flip(_shows_cards(player))
	_arrange_hand(player, 0.5)
	await old.move_to(seat.spot(), seat.spot_scale(), 0.0, 0.5).finished
	old.queue_free()


func _show_sum(event: Dictionary) -> void:
	var changed: bool = event.sum != _sum
	_ring.set_sum(mini(event.sum, state.limit), Palette.HOUSES[_last_house])
	_set_next(event.multiplier, event.mirrored)
	if changed:
		create_tween().tween_method(_set_sum_text, _sum, event.sum, 0.4)
		_pop($HUD/Sum)
		if event.sum < state.limit:
			Sounds.play_points(event.sum, state.limit)
	_sum = event.sum
	_update_to_go()
	await _wait(0.5 if changed else 0.15)


func _show_bust(event: Dictionary) -> void:
	_ring.bust = true
	Sounds.play("bust")
	_shake()
	await _banner.announce("Bust!", "%s went over %d" % [name_of(event.player), state.limit], Palette.BUST)


func _show_limit_hit(event: Dictionary) -> void:
	_burst(Palette.HOUSES[_last_house])
	Sounds.play("limit")
	var others: Array = state.players.filter(func(player: Dictionary) -> bool:
		return player.id != event.player and not Rules.is_finished(player))
	var detail := "Everyone else draws 2 cards"
	if others.size() == 1:
		detail = "You draw 2 cards" if others[0].id == _viewer else "%s draws 2 cards" % name_of(others[0].id)
	await _banner.announce("%d!" % state.limit, detail, Palette.HOUSES[_last_house])


func _show_finished(event: Dictionary) -> void:
	var seat: Seat = _seats[event.player]
	seat.show_place(event.place)
	if state.phase == "over":
		return
	Sounds.play("place")
	var is_you: bool = event.player == _viewer
	await _banner.announce(
		ordinal(event.place) + " place!",
		"%s out of cards" % ("You are" if is_you else name_of(event.player) + " is"),
		Palette.LIGHT)
	if is_you and mode == "pve":
		$HUD/Skip.show()


func _show_penalty(event: Dictionary) -> void:
	var seat: Seat = _seats[event.player]
	for i in event.count:
		var view := _new_card({}, _leftover.position, _leftover.card_scale)
		_leftover.count = maxi(_leftover.count - 1, 0)
		Sounds.play_card("draw")
		var tween := view.move_to(seat.spot(), seat.spot_scale(), 0.0, 0.4)
		tween.finished.connect(func() -> void:
			view.queue_free()
			_change_count(event.player, 1))
		await _wait(0.1)
	if event.full:
		await _banner.announce("Full!", "%s can't hold more than %d cards" % [
			name_of(event.player), state.max_cards], Palette.LIGHT)


func _show_reshuffled(event: Dictionary) -> void:
	var player: String = event.player
	var deck: DeckPile = _seats[player].deck
	for view: CardView in _hands[player]:
		view.flip(false)
		view.move_to(deck.position, deck.card_scale).finished.connect(view.queue_free)
	_hands[player].clear()
	await _wait(0.4)
	Sounds.play_card("shuffle")
	_update_count(player)
	var tween := create_tween()
	for angle: float in [0.12, -0.12, 0.08, 0.0]:
		tween.tween_property(deck, "rotation", angle, 0.08)
	await tween.finished


func _show_drew(event: Dictionary) -> void:
	var player: String = event.player
	var seat: Seat = _seats[player]
	for card in event.cards:
		var view := _new_card(card, seat.spot(), seat.spot_scale())
		_hands[player].append(view)
		view.flip(_shows_cards(player))
		Sounds.play_card("draw")
		_arrange_hand(player)
		_update_count(player)
		await _wait(0.18 if seat.shows_cards else 0.06)
	await _wait(0.15)


func _show_round_started(event: Dictionary) -> void:
	for view in _pile:
		view.flip(false, 0.2)
		view.move_to(_leftover.position, _leftover.card_scale).finished.connect(view.queue_free)
	if not _pile.is_empty():
		Sounds.play_card("draw")
		await _wait(0.4)
	_pile.clear()
	_leftover.count = state.leftover.size()
	_ring.clear()
	_set_next(1, -1)
	_sum = event.sum
	_set_sum_text(_sum)
	_update_to_go()
	$HUD/Round.text = "Round %d" % event.round
	if event.card.is_empty():
		return
	var view := _new_card(event.card, _leftover.position, _leftover.card_scale)
	view.flip(true)
	_last_house = event.card.house
	_set_house(_last_house)
	await _put_on_pile(view).finished
	Sounds.play_card("card")
	_ring.set_sum(_sum, Palette.HOUSES[_last_house])


func _show_end() -> void:
	$HUD/Skip.hide()
	$HUD/Speed.hide()
	$HUD/PauseButton.hide()
	$HUD/PauseMenu.enabled = false
	var your_place: int = state.rankings.find(_viewer) + 1
	$HUD/End/Box/Title.text = (
		name_of(state.rankings[0]) + " Wins" if mode == "simulation" or (your_place != 1 and players.size() == 2)
		else "You Win!" if your_place == 1
		else "You Came " + ordinal(your_place))
	_fit($HUD/End/Box/Title, 688)
	Sounds.play(
		"win" if your_place == 1 or mode == "simulation"
		else "lose" if your_place == state.rankings.size()
		else "place")
	if players.size() > 4: # to fit everyone on the screen
		$HUD/End.position.y = 90
		$HUD/End/Box/Places.add_theme_constant_override("v_separation", 6)
	for i in state.rankings.size():
		_add_place(i + 1, state.rankings[i])
	create_tween().tween_property($HUD/Shade, "modulate:a", 0.7, 0.4)
	$HUD/End.show()
	$HUD/End/Box/Buttons/Again.grab_focus()


func _add_place(place: int, id: String) -> void:
	var player: Dictionary = state.players[
		state.players.find_custom(func(other: Dictionary) -> bool: return other.id == id)]
	var left: int = player.hand.size() + player.deck.size()
	var place_label := Label.new()
	place_label.text = ordinal(place)
	var icon := TextureRect.new()
	icon.texture = Seat.icon_for(id)
	icon.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	icon.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	icon.custom_minimum_size = Vector2.ONE * (56 if players.size() <= 4 else 40)
	var name_label := Label.new()
	name_label.text = name_of(id)
	var left_label := Label.new()
	left_label.text = "" if left == 0 else "%d card%s left" % [left, "" if left == 1 else "s"]
	left_label.modulate.a = 0.7
	for control: Control in [place_label, icon, name_label, left_label]:
		control.modulate = Color(control.modulate, 1.0 if id == _viewer or mode == "simulation" else 0.75)
		$HUD/End/Box/Places.add_child(control)
	# Measured once it is on screen, with its real font.
	name_label.custom_minimum_size.x = minf(name_label.get_minimum_size().x, 300)
	name_label.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS


# --- Helpers -----------------------------------------------------------------

func _new_card(card: Dictionary, at: Vector2, size: float) -> CardView:
	var view: CardView = CARD_VIEW.instantiate()
	_cards.add_child(view)
	view.setup(card, false)
	view.position = at
	view.scale = Vector2.ONE * size
	return view


func _arrange_hand(player: String, time := 0.35) -> void:
	var hand: Array = _hands[player]
	var seat: Seat = _seats[player]
	if not seat.shows_cards:
		for view: CardView in hand: # they wait here until they are played
			view.stop()
			view.hide()
			view.position = seat.spot()
			view.scale = Vector2.ONE * seat.spot_scale()
			view.rotation = 0.0
		return
	for i in hand.size():
		var side: float = i - (hand.size() - 1) / 2.0
		var target := seat.hand.position + Vector2(side * seat.hand_spacing, 0)
		var size := seat.hand_scale
		if hand[i] == _hovered and _my_turn:
			target.y -= 26
			size *= 1.06
		hand[i].move_to(target, size, side * 0.05, time)


## On a phone or in a browser, the seats can move when the screen changes.
func _follow_seats() -> void:
	_place_buttons()
	for player: String in _hands:
		_arrange_hand(player)


## The cards in the ring are as much larger as the ring is in match.tscn.
func _pile_scale() -> float:
	return PILE_SCALE * _ring.scale.x


## Keeps the buttons clear of your cards.
func _place_buttons() -> void:
	var moved: Vector2 = $Table/Seats/You.spread()
	if mode == "simulation":
		# Above your deck. Only without room in between do they go along with it.
		moved = Vector2(moved.x * (1.0 - Seat.room()), 0)
	for button: Button in [$HUD/Skip, $HUD/Speed]:
		button.position += moved - _buttons_moved
	_buttons_moved = moved


func _change_count(player: String, change: int) -> void:
	_card_counts[player] += change
	_update_count(player)


func _update_count(player: String) -> void:
	var total: int = _card_counts[player]
	_seats[player].show_count(total, maxi(total - _hands[player].size(), 0), state.max_cards)


func _set_house(house: String) -> void:
	for id: String in _seats:
		_seats[id].set_house(house)


## What will happen to the next card, because of an Echo or a Mirror.
func _set_next(multiplier: int, mirrored: int) -> void:
	var label: Label = $HUD/Multiplier
	label.text = "=%d" % mirrored if mirrored >= 0 else "×%d" % multiplier
	label.visible = mirrored >= 0 or multiplier > 1
	if multiplier > _multiplier or (mirrored >= 0 and mirrored != _mirrored):
		_pop(label)
	_multiplier = multiplier
	_mirrored = mirrored


func _set_sum_text(value: int) -> void:
	$HUD/Sum.text = str(value)
	$HUD/Sum.modulate = Palette.BUST if value > state.limit else Color.WHITE


func _update_to_go() -> void:
	var to_go: int = state.limit - _sum
	$HUD/ToGo.text = (
		"%d to go" % to_go if to_go > 0 else "Limit!" if to_go == 0 else "%d over" % -to_go)
	if _mirrored >= 0:
		$HUD/ToGo.text += "\nNext: %d" % _mirrored


## Makes the text smaller until it is no wider than this.
func _fit(label: Label, width: float) -> void:
	var font := label.get_theme_font("font")
	var size := label.get_theme_font_size("font_size")
	while size > 20 and font.get_string_size(
			label.text, HORIZONTAL_ALIGNMENT_LEFT, -1, size).x > width:
		size -= 4
	label.add_theme_font_size_override("font_size", size)


func _pop(control: Control) -> void:
	control.scale = Vector2.ONE * 1.25
	create_tween().set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT) \
		.tween_property(control, "scale", Vector2.ONE, 0.35)


func _shake() -> void:
	var tween := create_tween()
	for i in 8:
		var strength := 22.0 * (1.0 - i / 8.0)
		var offset := Vector2(randf_range(-1, 1), randf_range(-1, 1)) * strength
		tween.tween_property(_table, "position", offset, 0.045)
	tween.tween_property(_table, "position", Vector2.ZERO, 0.05)


func _burst(color: Color) -> void:
	var particles := CPUParticles2D.new()
	particles.position = _ring.position
	particles.one_shot = true
	particles.explosiveness = 0.95
	particles.amount = 70
	particles.lifetime = 1.1
	particles.spread = 180.0
	particles.gravity = Vector2(0, 500)
	particles.initial_velocity_min = 350.0
	particles.initial_velocity_max = 850.0
	particles.scale_amount_min = 5.0
	particles.scale_amount_max = 13.0
	particles.color = color.lightened(0.15)
	$Table/Effects.add_child(particles)
	particles.finished.connect(particles.queue_free)
	particles.emitting = true


## Unlike a timer, this stops while paused and ends when you leave the match.
func _wait(seconds: float) -> Signal:
	var tween := create_tween()
	tween.tween_interval(seconds)
	return tween.finished
