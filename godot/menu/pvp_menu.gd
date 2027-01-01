class_name PvpMenu
extends Control
## The PvP pages: your name, the games on this network, setting one up, and the
## lobby where everyone waits for the host to start.

signal title_changed(title: String)
signal cancelled ## Esc while typing

const TITLES := {
	"name": "PvP", "find": "Find a Game", "setup": "Set Up a Game", "lobby": "Lobby"}
const PROMPTS := {
	"name": "What should the others call you?",
	"find": "Games on your network",
	"setup": "Others on your network can join it",
}
const SLOT_HOUSES: Array[String] = ["gryffindor", "ravenclaw", "slytherin", "hufflepuff"]

## Shown on the next page that opens, such as why you are not in a game anymore.
static var message := ""
# Remembered until the game closes.
static var _size := Room.MAX_PLAYERS
static var _limit := 0

var _page := ""
var _name := ""
var _rows := {} # game id -> its button
var _joining := false

@onready var _name_field: LineEdit = $Name/Card/Field
@onready var _title_field: LineEdit = $Setup/Title/Field


func _ready() -> void:
	Room.start(get_tree())
	for i in Room.MAX_PLAYERS - 1:
		$Lobby/Slots.add_child($Lobby/Slots/Slot1.duplicate())
	var settings := ConfigFile.new()
	settings.load(Sounds.settings_path)
	_name = Room.clean(settings.get_value("pvp", "name", ""), Room.MAX_NAME)
	_name_field.max_length = Room.MAX_NAME
	_title_field.max_length = Room.MAX_TITLE
	_name_field.text_changed.connect(func(_text: String) -> void: _update())
	_name_field.text_submitted.connect(func(_text: String) -> void: _go())
	_title_field.text_submitted.connect(func(_text: String) -> void: _go())
	$Setup/Size.stepped.connect(_step_size)
	$Setup/Limit.stepped.connect(_step_limit)
	$Go.pressed.connect(_go)
	$Finder.changed.connect(_show_games)
	Room.node.changed.connect(_on_room_changed)
	Room.node.closed.connect(_on_room_closed)
	visibility_changed.connect(func() -> void:
		if not visible:
			$Finder.stop())


## Before the text field gets it: that would only stop the typing.
func _input(event: InputEvent) -> void:
	if (is_visible_in_tree() and event.is_action_pressed("ui_cancel")
			and get_viewport().gui_get_focus_owner() is LineEdit):
		get_viewport().set_input_as_handled()
		cancelled.emit()


func open(page: String) -> void:
	_page = page
	_joining = false
	show()
	for other: Control in [$Name, $Find, $Setup, $Lobby]:
		other.visible = other.name.to_lower() == page
	title_changed.emit(TITLES[page])
	$Prompt.text = PROMPTS.get(page, "") if message == "" else message
	message = ""
	if page == "find":
		for row: Control in _rows.values():
			row.free()
		_rows.clear()
		$Finder.start()
		_show_games()
	else:
		$Finder.stop()
	_update()
	match page:
		"name":
			_name_field.text = _name
			_update()
			_edit(_name_field)
		"find":
			$Go.grab_focus()
		"setup":
			_title_field.text = (_name + "'s game")
			_edit(_title_field)
		"lobby":
			Room.node.reopen()
			_update()
			if Room.node.is_host():
				$Go.grab_focus()


## Returns false on the first page.
func go_back() -> bool:
	match _page:
		"find":
			Room.node.leave() # in case it was still connecting
			open("name")
		"setup":
			open("find")
		"lobby":
			Room.node.leave()
			open("find")
		_:
			return false
	return true


## On a phone this would open the keyboard over half of the page, so there it
## only does when there is nothing filled in yet.
func _edit(field: LineEdit) -> void:
	if DisplaySettings.on_phone and field.text != "":
		$Go.grab_focus()
		return
	field.grab_focus()
	field.edit()
	field.caret_column = field.text.length()


## The button at the bottom right.
func _go() -> void:
	if $Go.disabled:
		return
	Sounds.play("click")
	match _page:
		"name":
			_name = Room.clean(_name_field.text, Room.MAX_NAME)
			var settings := ConfigFile.new()
			settings.load(Sounds.settings_path)
			settings.set_value("pvp", "name", _name)
			settings.save(Sounds.settings_path)
			open("find")
		"find":
			open("setup")
		"setup":
			var title := Room.clean(_title_field.text, Room.MAX_TITLE)
			if title == "":
				title = _name + "'s game"
			if Room.node.host(_name, title, _size, _limit):
				open("lobby")
			else:
				$Prompt.text = "Could not set up a game on this computer"
		"lobby":
			Room.node.start_match()


func _update() -> void:
	$Go.show()
	$Go.disabled = false
	match _page:
		"name":
			$Go.text = "Find a game"
			$Go.disabled = Room.clean(_name_field.text, Room.MAX_NAME) == ""
		"find":
			$Go.text = "Set up a game"
			$Go.disabled = _joining
		"setup":
			$Go.text = "Create game"
			$Setup/Size/State.text = "%d" % _size
			$Setup/Limit/Help.text = "Usually %d for %d players, with %d cards each" % [
				Rules.DEFAULT_LIMITS[_size], _size, Rules.DEFAULT_CARDS[_size]]
			$Setup/Limit/State.text = "Usual" if _limit == 0 else str(_limit)
		"lobby":
			_update_lobby()


# --- Finding a game ----------------------------------------------------------

## Updates the rows in place, so that the one you point at stays put.
func _show_games() -> void:
	var games: Dictionary = $Finder.games
	for id: String in _rows.keys():
		if id not in games:
			_rows[id].queue_free()
			_rows.erase(id)
	for id: String in games:
		if id not in _rows:
			var new: MenuCard = $Find/Example.duplicate()
			new.show()
			new.pressed.connect(_join.bind(id))
			$Find/Scroll/Games.add_child(new)
			_rows[id] = new
		var game: Dictionary = games[id]
		var row: MenuCard = _rows[id]
		var open_to_join: bool = not game.playing and game.players < game.size
		row.get_node("Title").text = game.title
		row.get_node("Help").text = "Set up by %s, %s" % [
			game.host, "usual limit" if game.limit == 0 else "limit %d" % game.limit]
		row.get_node("State").text = "%s\n%d of %d players" % [
			"Playing" if game.playing else "Waiting" if open_to_join else "Full",
			game.players, game.size]
		row.disabled = not open_to_join or _joining
		row.focus_mode = FOCUS_ALL if open_to_join else FOCUS_NONE
		row.set_pressed_no_signal(open_to_join)
		row.modulate.a = 1.0 if open_to_join else 0.55
		row.queue_redraw()
	$Find/Empty.visible = games.is_empty()


func _join(id: String) -> void:
	var game: Dictionary = $Finder.games.get(id, {})
	if game.is_empty() or _joining:
		return
	Sounds.play("click")
	_joining = true
	$Prompt.text = "Joining %s..." % game.title
	_show_games()
	_update()
	Room.node.join(_name, game.address, game.port)


func _on_room_changed() -> void:
	if _joining:
		open("lobby")
	elif _page == "lobby":
		_update()


func _on_room_closed(reason: String) -> void:
	if visible and _page in ["find", "lobby"]:
		message = reason
		open("find")


# --- Setting one up ----------------------------------------------------------

func _step_size(by: int) -> void:
	Sounds.play("click")
	_size = 2 + posmod(_size - 2 + by, Room.MAX_PLAYERS - 1)
	_update()


func _step_limit(by: int) -> void:
	Sounds.play("click")
	var limits: Array = [0] + LimitPicker.LIMITS
	_limit = limits[posmod(limits.find(_limit) + by, limits.size())]
	_update()


# --- The lobby ---------------------------------------------------------------

func _update_lobby() -> void:
	var room := Room.node
	if not room.is_open():
		return
	var count := room.members.size()
	var playing := maxi(count, 2)
	var limit := room.limit if room.limit > 0 else Rules.DEFAULT_LIMITS[playing] as int
	$Prompt.text = "%s, limit %d, %d cards each" % [room.title, limit, Rules.DEFAULT_CARDS[playing]]
	var narrow := room.size > 4 # two columns
	$Lobby/Slots.columns = 2 if narrow else 1
	for i in Room.MAX_PLAYERS:
		var slot: MenuCard = $Lobby/Slots.get_child(i)
		var taken := i < count
		slot.visible = i < room.size
		slot.house = SLOT_HOUSES[i % SLOT_HOUSES.size()]
		slot.set_pressed_no_signal(taken)
		slot.modulate.a = 1.0 if taken else 0.55
		slot.get_node("Icon").visible = taken
		slot.get_node("Title").text = room.members[i].name if taken else "Free seat"
		var notes: Array[String] = []
		if taken and room.members[i].peer == multiplayer.get_unique_id():
			notes.append("You")
		if i == 0:
			notes.append("Host")
		slot.get_node("State").text = ", ".join(notes)
		_lay_out_slot(slot, narrow)
	$Go.visible = room.is_host()
	$Go.text = "Start match"
	$Go.disabled = count < 2
	$Lobby/Status.text = (
		"The last match is still going" if room.playing
		else "Waiting for %s to start" % room.members[0].name if not room.is_host()
		else "Waiting for someone to join" if count < 2
		else "Ready when you are")


## In two columns there is no room for the notes next to the name, so they go
## under it.
func _lay_out_slot(slot: MenuCard, narrow: bool) -> void:
	slot.custom_minimum_size.x = 494 if narrow else 1000
	var icon: TextureRect = slot.get_node("Icon")
	var title: Label = slot.get_node("Title")
	var state: Label = slot.get_node("State")
	var under := narrow and state.text != ""
	icon.position.x = 70 if narrow else 110
	title.offset_left = 154 if narrow else 200
	title.offset_right = -60 if narrow else 0
	title.offset_bottom = -32 if under else 0
	title.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	state.offset_left = 154 if narrow else 0
	state.offset_top = 48 if narrow else 0
	state.offset_right = -60 if narrow else -100
	state.offset_bottom = -8 if narrow else 0
	state.horizontal_alignment = HORIZONTAL_ALIGNMENT_LEFT if narrow else HORIZONTAL_ALIGNMENT_RIGHT
