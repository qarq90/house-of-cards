class_name SoundButton
extends Button
## Turns the sound on and off. The M key does the same.

signal changed


func _ready() -> void:
	Sounds.start(get_tree())
	pressed.connect(toggle)
	mouse_entered.connect(queue_redraw)
	mouse_exited.connect(queue_redraw)
	_update_tooltip()


func _unhandled_key_input(event: InputEvent) -> void:
	if event.is_pressed() and not event.is_echo() and event.keycode == KEY_M:
		toggle()


func toggle() -> void:
	Sounds.set_muted(not Sounds.is_muted())
	Sounds.play("click")
	_update_tooltip()
	queue_redraw()
	changed.emit()


func _update_tooltip() -> void:
	tooltip_text = "Turn sound on (M)" if Sounds.is_muted() else "Turn sound off (M)"


func _draw() -> void:
	var color := Palette.LIGHT if is_hovered() else Color(Palette.LIGHT, 0.6)
	var middle := size / 2
	draw_colored_polygon(PackedVector2Array([
		middle + Vector2(-20, -7), middle + Vector2(-12, -7), middle + Vector2(-1, -17),
		middle + Vector2(-1, 17), middle + Vector2(-12, 7), middle + Vector2(-20, 7),
	]), color)
	if Sounds.is_muted():
		draw_line(middle + Vector2(7, -7), middle + Vector2(21, 7), color, 3.5, true)
		draw_line(middle + Vector2(21, -7), middle + Vector2(7, 7), color, 3.5, true)
	else:
		for radius: float in [9.0, 17.0]:
			draw_arc(middle + Vector2(1, 0), radius, -0.8, 0.8, 16, color, 3.5, true)
