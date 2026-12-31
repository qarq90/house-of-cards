class_name Seat
extends Node2D
## One player's corner of the table. The table is drawn like one of the cards,
## with a diagonal corner per player. The corner of whoever is playing lights up
## in the current house colour.
##
## Move the Hand, Deck and labels in match.tscn to change where things go.

const LENGTH := 440.0
const HURRY := 3 ## seconds left when the clock turns red

@export var corner := Vector2.ZERO ## (0, 0) is top left, (1, 1) is bottom right
@export var hand_scale := 0.2
@export var hand_spacing := 110.0

var player := ""
var light := 0.0:
	set(value):
		light = value
		queue_redraw()
## Seconds until a random card is played, or -1 without a clock.
var time_left := -1.0:
	set(value):
		time_left = value
		queue_redraw()
var house_color := Palette.LIGHT:
	set(value):
		house_color = value
		queue_redraw()

# Where the icon is when the screen is 1920 x 1080.
@onready var _icon_home: Vector2 = $Icon.position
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


func _ready() -> void:
	fit_screen()


func show_name(display_name: String) -> void:
	$Name.text = display_name.to_upper()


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


## The icon stays in the corner. The hand and the names stay near the ring.
func fit_screen() -> void:
	if is_node_ready():
		$Icon.position = _icon_home + _tip() - ScreenLayout.MIDDLE * corner
		queue_redraw()


func _tip() -> Vector2:
	return ScreenLayout.area.position + ScreenLayout.area.size * corner


func _draw() -> void:
	var tip := _tip()
	var inward := (Vector2.ONE - corner * 2.0) * LENGTH
	draw_colored_polygon(
		PackedVector2Array([tip, tip + Vector2(inward.x, 0), tip + Vector2(0, inward.y)]),
		Palette.DIM.lerp(house_color, light))
	if time_left < 0:
		return
	# The clock: a band along the diagonal edge that gets shorter.
	var color := Palette.BUST if time_left <= HURRY else Palette.LIGHT
	var part := time_left / Match.TURN_TIME
	var middle := tip + inward / 2
	var along := Vector2(inward.x, -inward.y) / 2 * part
	var out := Vector2(signf(inward.x), signf(inward.y)) * 9
	draw_colored_polygon(PackedVector2Array([
		middle - along, middle + along, middle + along + out, middle - along + out]), color)
	var font := ThemeDB.fallback_font
	var text := str(ceili(time_left))
	var width := font.get_string_size(text, HORIZONTAL_ALIGNMENT_LEFT, -1, 44).x
	draw_string(font, middle + out * 5 + Vector2(-width / 2, 16), text,
		HORIZONTAL_ALIGNMENT_LEFT, -1, 44, color)
