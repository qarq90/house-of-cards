class_name HouseCorners
extends Control
## The four corners of the screen, one per house, like the seats around the
## table. Set lit to a house to dim the others.

const HOUSES: Array[String] = ["hufflepuff", "slytherin", "gryffindor", "ravenclaw"]

@export var length := 440.0
@export var lit := "": ## empty for all of them
	set(value):
		lit = value
		if is_node_ready():
			_fade()

# Kept here: a texture that is only loaded while drawing is gone too soon.
var _crests: Array = HOUSES.map(func(house: String) -> Texture2D:
	return load("res://assets/icons/%s.png" % house))
var _light: Array[float] = [1.0, 1.0, 1.0, 1.0]


func _ready() -> void:
	mouse_filter = MOUSE_FILTER_IGNORE
	for i in 4:
		_light[i] = _wanted(i)


func _wanted(index: int) -> float:
	return 1.0 if lit == "" or lit == HOUSES[index] else 0.0


func _fade() -> void:
	var tween := create_tween().set_parallel()
	for i in 4:
		tween.tween_method(_set_light.bind(i), _light[i], _wanted(i), 0.3)


func _set_light(value: float, index: int) -> void:
	_light[index] = value
	queue_redraw()


func _draw() -> void:
	for i in 4:
		var corner := Vector2(i % 2, i / 2)
		var tip := size * corner
		var inward := (Vector2.ONE - corner * 2.0) * length
		draw_colored_polygon(
			PackedVector2Array([tip, tip + Vector2(inward.x, 0), tip + Vector2(0, inward.y)]),
			Palette.DIM.lerp(Palette.HOUSES[HOUSES[i]], _light[i]))
		var crest := Vector2.ONE * length * 0.38
		draw_texture_rect(
			_crests[i],
			Rect2(tip + inward * 0.29 - crest / 2, crest), false, Palette.CARD)
