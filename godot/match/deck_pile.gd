class_name DeckPile
extends Node2D
## A face-down pile with a count. It gets thinner as it runs out.

const CARD_VIEW := preload("res://match/card_view.tscn")
const LAYERS := 4
const CARDS_PER_LAYER := 4

@export var card_scale := 0.3:
	set(value):
		card_scale = value
		_fit()
@export var caption := "" ## after the count. Without one, there is no count

var count := 0:
	set(value):
		count = value
		for i in _layers.size():
			_layers[i].visible = count > i * CARDS_PER_LAYER
		_label.text = "%d %s" % [count, caption] if count > 0 and caption != "" else ""

var _layers: Array[CardView] = []
var _label := Label.new()


func _ready() -> void:
	for i in LAYERS:
		var layer: CardView = CARD_VIEW.instantiate()
		layer.position = Vector2(-3, -5) * i
		add_child(layer)
		_layers.append(layer)
	_label.theme = preload("res://match/theme.tres")
	_label.add_theme_font_size_override("font_size", 22)
	_label.modulate.a = 0.7
	_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_label.size = Vector2(240, 36)
	add_child(_label)
	_fit()
	count = 0


func _fit() -> void:
	for layer in _layers:
		layer.scale = Vector2.ONE * card_scale
	_label.position = Vector2(-120, roundf(CardView.SIZE.y * card_scale / 2) + 6)
