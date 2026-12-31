class_name RuleBand
extends MarginContainer
## One section of the How to Play page, from one edge of the screen to the
## other. Its top is slanted and has a corner in a house colour, like the cards.
## A large faint picture fills the empty side.

const SLANT := 80.0 ## drawn over the band above, which leaves room for it
const CORNER := 190.0
const MARK := 520.0

var color := Palette.CARD
var accent := Palette.LIGHT
var mark: Texture2D
var rises_right := true ## the higher side, which has the corner
var rows := VBoxContainer.new()


func _init() -> void:
	rows.add_theme_constant_override("separation", 72)
	add_theme_constant_override("margin_top", 110)
	add_theme_constant_override("margin_bottom", 130 + int(SLANT))
	add_child(rows)


func set_side_margin(width: int) -> void:
	add_theme_constant_override("margin_left", width)
	add_theme_constant_override("margin_right", width)


func _draw() -> void:
	var left := 0.0 if rises_right else -SLANT
	var right := -SLANT if rises_right else 0.0
	draw_colored_polygon(PackedVector2Array([
		Vector2(0, left), Vector2(size.x, right), size, Vector2(0, size.y)]), color)
	var tip := Vector2(size.x if rises_right else 0.0, -SLANT)
	var inward := -CORNER if rises_right else CORNER
	draw_colored_polygon(PackedVector2Array([
		tip, tip + Vector2(inward, SLANT * CORNER / size.x), tip + Vector2(0, CORNER)]), accent)
	if mark:
		var x := size.x - MARK * 0.8 if rises_right else -MARK * 0.2
		draw_texture_rect(
			mark, Rect2(x, size.y - SLANT - MARK * 0.95, MARK, MARK), false, Color(accent, 0.09))
