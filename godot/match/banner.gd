class_name Banner
extends Node2D
## A diagonal band that sweeps across the table with a short message.

@onready var _title: Label = $Title
@onready var _detail: Label = $Detail


func _ready() -> void:
	hide()


func announce(title: String, detail: String, color: Color) -> void:
	_title.text = title
	_detail.text = detail
	$Band.color = color
	var dark := color.get_luminance() > 0.4
	for label: Label in [_title, _detail]:
		label.add_theme_color_override("font_color", Palette.CARD if dark else Color.WHITE)
	show()
	modulate.a = 1.0
	$Band.scale.y = 0.0
	_title.position.x = -1500.0
	_detail.position.x = -300.0
	var tween := create_tween().set_trans(Tween.TRANS_QUART).set_ease(Tween.EASE_OUT)
	tween.tween_property($Band, "scale:y", 1.0, 0.22)
	tween.parallel().tween_property(_title, "position:x", -900.0, 0.45)
	tween.parallel().tween_property(_detail, "position:x", -900.0, 0.45)
	tween.tween_interval(0.95)
	tween.tween_property(self, "modulate:a", 0.0, 0.25)
	await tween.finished
	hide()
