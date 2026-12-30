class_name PauseButton
extends Button


func _ready() -> void:
	tooltip_text = "Pause (Esc)"
	mouse_entered.connect(queue_redraw)
	mouse_exited.connect(queue_redraw)


func _draw() -> void:
	var color := Palette.LIGHT if is_hovered() else Color(Palette.LIGHT, 0.6)
	for x: float in [-11.0, 4.0]:
		draw_rect(Rect2(size / 2 + Vector2(x, -15), Vector2(7, 30)), color)
