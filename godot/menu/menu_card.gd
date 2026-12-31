class_name MenuCard
extends Button
## A menu button that looks like one of the cards lying on its side: dark, with
## a diagonal corner in a house colour at both ends. The corners grow when you
## point at it. A toggle button only has its colour while it is on.

const NORMAL := 0.6 ## corner size, compared to the height
const ACTIVE := 0.85

@export var house := "gryffindor": ## empty for no house: light gray
	set(value):
		house = value
		queue_redraw()

var _growth := 0.0:
	set(value):
		_growth = value
		queue_redraw()
var _tween: Tween


func _ready() -> void:
	for style in ["normal", "hover", "pressed", "hover_pressed", "disabled", "focus"]:
		add_theme_stylebox_override(style, StyleBoxEmpty.new())
	for change: Signal in [mouse_entered, mouse_exited, focus_entered, focus_exited]:
		change.connect(_grow)
	toggled.connect(func(_on: bool) -> void: queue_redraw())


func _grow() -> void:
	if _tween:
		_tween.kill()
	_tween = create_tween().set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)
	_tween.tween_property(self, "_growth", 1.0 if is_hovered() or has_focus() else 0.0, 0.18)


func _draw() -> void:
	draw_rect(Rect2(Vector2.ZERO, size), Palette.CARD.lerp(Palette.DIM, _growth * 0.6))
	var color: Color = Palette.HOUSES.get(house, Palette.LIGHT)
	if toggle_mode and not button_pressed:
		color = Palette.DIM.lerp(Palette.LIGHT, _growth * 0.25)
	draw_corners(self, size.y * lerpf(NORMAL, ACTIVE, _growth), color)


## Diagonal corners at the top left and bottom right, like on the cards.
static func draw_corners(on: Control, length: float, color: Color) -> void:
	on.draw_colored_polygon(PackedVector2Array([
		Vector2.ZERO, Vector2(length, 0), Vector2(0, length)]), color)
	on.draw_colored_polygon(PackedVector2Array([
		on.size, on.size - Vector2(length, 0), on.size - Vector2(0, length)]), color)
