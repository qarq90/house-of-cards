class_name NamesSetup
extends Control
## Asks the people in a PvP match for their names. The names are kept in the
## settings file, so the same group doesn't have to type them again.

signal chosen(players: Array, names: Dictionary)
signal cancelled

const MAX_LENGTH := 12

var _players: Array = []
var _fields: Array[LineEdit] = []


func _ready() -> void:
	$Start.pressed.connect(_finish)


## Before the text field gets it: that would only stop the typing.
func _input(event: InputEvent) -> void:
	if visible and event.is_action_pressed("ui_cancel"):
		get_viewport().set_input_as_handled()
		cancelled.emit()


func open(players: Array, limit_text: String) -> void:
	_players = players
	$Summary.text = limit_text
	_fields.clear()
	for tile in $Players.get_children():
		$Players.remove_child(tile)
		tile.queue_free()
	var settings := ConfigFile.new()
	settings.load(Sounds.settings_path)
	for id: String in players:
		var tile: Control = $Example.duplicate()
		tile.show()
		tile.get_node("Icon").texture = Seat.icon_for(id)
		var field: LineEdit = tile.get_node("Field")
		field.max_length = MAX_LENGTH
		field.placeholder_text = Match.NAMES[id]
		field.text = str(settings.get_value("names", id, "")).left(MAX_LENGTH)
		field.text_changed.connect(func(_text: String) -> void: _check())
		field.text_submitted.connect(func(_text: String) -> void: _go_on_from(field))
		$Players.add_child(tile)
		_fields.append(field)
	show()
	_check()
	_fields[0].grab_focus()
	_fields[0].edit()


## Players without a name stay "Player 1" and so on.
func _names() -> Dictionary:
	var names := {}
	for i in _players.size():
		var text := _fields[i].text.strip_edges()
		names[_players[i]] = text if text != "" else Match.NAMES[_players[i]]
	return names


func _check() -> void:
	var seen: Array = _names().values().map(func(text: String) -> String: return text.to_lower())
	var repeated := seen.any(func(text: String) -> bool: return seen.count(text) > 1)
	$Prompt.text = "Two players have the same name" if repeated else "Who is playing?"
	$Start.disabled = repeated


## Enter moves to the next name, and starts the match after the last one.
func _go_on_from(field: LineEdit) -> void:
	var next := _fields.find(field) + 1
	if next < _fields.size():
		_fields[next].grab_focus()
		_fields[next].edit()
	elif not $Start.disabled:
		_finish()


func _finish() -> void:
	var settings := ConfigFile.new()
	settings.load(Sounds.settings_path)
	for i in _players.size():
		settings.set_value("names", _players[i], _fields[i].text.strip_edges())
	settings.save(Sounds.settings_path)
	chosen.emit(_players, _names())
