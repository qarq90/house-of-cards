class_name PauseMenu
extends Control
## Stops the whole match, and lets you restart or leave it. Esc opens and
## closes it. This scene keeps running while everything else is paused.

signal opened

## Off once the match is over, when the end panel takes over.
var enabled := true
var _focus_before: Control

@onready var _buttons: Array[Node] = $Panel/Box/Buttons.get_children()


func _ready() -> void:
	hide()
	$Panel/Box/Buttons/Resume.pressed.connect(close)
	$Panel/Box/Buttons/Restart.pressed.connect(_leave.bind(get_tree().reload_current_scene))
	$Panel/Box/Buttons/Rules.pressed.connect($HowToPlay.open)
	$Panel/Box/Buttons/Leave.pressed.connect(
		_leave.bind(get_tree().change_scene_to_file.bind("res://menu/menu.tscn")))
	$HowToPlay.closed.connect($Panel/Box/Buttons/Rules.grab_focus)
	for i in _buttons.size():
		var button: Button = _buttons[i]
		button.pressed.connect(Sounds.play.bind("click"))
		# Keep the arrow and Tab keys inside this menu.
		var above: NodePath = _buttons[i - 1].get_path()
		var below: NodePath = _buttons[(i + 1) % _buttons.size()].get_path()
		button.focus_neighbor_top = above
		button.focus_previous = above
		button.focus_neighbor_bottom = below
		button.focus_next = below
		button.focus_neighbor_left = button.get_path()
		button.focus_neighbor_right = button.get_path()


func open() -> void:
	if visible or not enabled:
		return
	_focus_before = get_viewport().gui_get_focus_owner()
	get_tree().paused = true
	show()
	$Panel/Box/Buttons/Resume.grab_focus()
	opened.emit()


func close() -> void:
	hide()
	get_tree().paused = false
	if is_instance_valid(_focus_before) and _focus_before.is_visible_in_tree():
		_focus_before.grab_focus()


func _unhandled_key_input(event: InputEvent) -> void:
	if event.is_action_pressed("ui_cancel"):
		get_viewport().set_input_as_handled()
		if visible:
			close()
		else:
			open()


func _leave(change_scene: Callable) -> void:
	get_tree().paused = false
	change_scene.call()
