class_name Seat
extends Node2D
## One player's corner of the table. The table is drawn like one of the cards,
## with a diagonal corner per player. The corner of whoever is playing lights up
## in the current house colour.
##
## Move the Hand, Deck and labels in match.tscn to change where things go.

const LENGTH := 440.0

@export var corner := Vector2.ZERO ## (0, 0) is top left, (1, 1) is bottom right
@export var hand_scale := 0.2
@export var hand_spacing := 110.0

var player := ""
var light := 0.0:
	set(value):
		light = value
		queue_redraw()
var house_color := Palette.LIGHT:
	set(value):
		house_color = value
		queue_redraw()

@onready var hand: Marker2D = $Hand
@onready var deck: DeckPile = $Deck


## People share one icon.
static func icon_for(id: String) -> Texture2D:
	return load("res://assets/icons/%s.png" % ("you" if id.begins_with("player") else id))


func setup(id: String, display_name: String) -> void:
	player = id
	$Name.text = display_name.to_upper()
	$Icon.texture = icon_for(id)
	$Place.text = ""


func set_active(active: bool) -> void:
	create_tween().tween_property(self, "light", 1.0 if active else 0.0, 0.3)


func set_house(house: String) -> void:
	create_tween().tween_property(self, "house_color", Palette.HOUSES[house], 0.4)


func show_count(total: int, in_deck: int) -> void:
	$Count.text = "%d card%s left" % [total, "" if total == 1 else "s"]
	deck.count = in_deck


## Replaces the hand once this player is out of cards.
func show_place(place: int) -> void:
	$Count.text = "Out of cards"
	var label: Label = $Place
	label.text = Match.ordinal(place)
	label.scale = Vector2.ONE * 1.6
	create_tween().set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT) \
		.tween_property(label, "scale", Vector2.ONE, 0.4)


func _draw() -> void:
	var tip := get_viewport_rect().size * corner
	var inward := (Vector2.ONE - corner * 2.0) * LENGTH
	draw_colored_polygon(
		PackedVector2Array([tip, tip + Vector2(inward.x, 0), tip + Vector2(0, inward.y)]),
		Palette.DIM.lerp(house_color, light))
