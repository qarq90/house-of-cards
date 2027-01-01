class_name Seat
extends Node2D
## One player's corner of the table. The table is drawn like one of the cards,
## with a diagonal corner per player. The corner of whoever is playing lights up
## in the current house colour.
##
## Move the Hand, Deck and labels in match.tscn to change where things go.

const LENGTH := 330.0
const HURRY := 3 ## seconds left when the clock turns red
const SPREAD := 95.0 ## how far a seat moves up or down when there is room
const ROOM := 135.0 ## above and below the table at 80% zoom
const LARGEST_NAME := 34
const SMALLEST_NAME := 18

@export var corner := Vector2.ZERO ## (0, 0) is top left, (1, 1) is bottom right
@export var hand_scale := 0.2
@export var hand_spacing := 110.0
@export var sideways := 230.0 ## how far it moves to its side when there is room
@export var growth := 0.15 ## how much larger the cards are with the most room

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

var shows_cards := true
var _moved := {} # how far each part is from where it is in the scene

# Where the icon is when the screen is 1920 x 1080.
@onready var _icon_home: Vector2 = $Icon.position
@onready var hand: Marker2D = $Hand
@onready var deck: DeckPile = $Deck
@onready var _usual_scale := hand_scale
@onready var _usual_spacing := hand_spacing
@onready var _usual_deck := deck.card_scale


## People share one icon.
static func icon_for(id: String) -> Texture2D:
	return load("res://assets/icons/%s.png" % ("you" if id.begins_with("player") else id))


static func short_name(display_name: String) -> String:
	var text := display_name.to_upper()
	if text.length() <= 10:
		return text
	if text.ends_with(" (BOT)"): # someone who left: that should stay visible
		return text.left(4).strip_edges() + " (BOT)"
	return text.left(6).strip_edges() + "..."


func setup(id: String, display_name: String) -> void:
	player = id
	show_name(display_name)
	$Icon.texture = icon_for(id)
	$Place.text = ""


func _ready() -> void:
	fit_screen()


func show_name(display_name: String) -> void:
	var label: Label = $Name
	label.text = short_name(display_name)
	# A name that is too long gets smaller, instead of reaching into the cards.
	var size := LARGEST_NAME
	if _name_width(label, roundi(size * 1.15)) <= label.size.x:
		return # it fits at every zoom
	while size > SMALLEST_NAME and _name_width(label, size) > label.size.x:
		size -= 1
	label.set_meta("same_size", true)
	label.add_theme_font_size_override("font_size", size)


func _name_width(label: Label, size: int) -> float:
	return label.get_theme_font("font").get_string_size(
		label.text, HORIZONTAL_ALIGNMENT_LEFT, -1, size).x


func set_active(active: bool) -> void:
	create_tween().tween_property(self, "light", 1.0 if active else 0.0, 0.3)


func set_house(house: String) -> void:
	create_tween().tween_property(self, "house_color", Palette.HOUSES[house], 0.4)


func show_count(total: int, in_deck: int, most: int) -> void:
	$Count.text = "%d card%s left" % [total, "" if total == 1 else "s"]
	if total == most and shows_cards:
		$Count.text = "%d (max)" % total
	deck.count = in_deck


## For the others in a match with more than four: only how many cards they have left.
func hide_cards() -> void:
	shows_cards = false
	deck.hide()


## Where cards come from and go to.
func spot() -> Vector2:
	return deck.position if shows_cards else $Count.position + $Count.size / 2


func spot_scale() -> float:
	return deck.card_scale if shows_cards else 0.06


## Replaces the hand once this player is out of cards.
func show_place(place: int) -> void:
	$Count.text = "Out of cards"
	var label: Label = $Place
	label.text = Match.ordinal(place)
	label.scale = Vector2.ONE * 1.6
	create_tween().set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT) \
		.tween_property(label, "scale", Vector2.ONE, 0.4)


## How far this seat is from where it is in the scene. With room around the
## table, as below 100% zoom, everyone moves towards their own corner.
func spread() -> Vector2:
	var space := (-ScreenLayout.area.position).clamp(Vector2.ZERO, Vector2(sideways, SPREAD))
	return (corner * 2.0 - Vector2.ONE) * space


## The icon stays in the corner. The hand and the names stay near the ring.
func fit_screen() -> void:
	if is_node_ready():
		var larger := 1.0 + growth * room()
		hand_scale = _usual_scale * larger
		hand_spacing = _usual_spacing * larger
		deck.card_scale = _usual_deck * larger
		# The other parts keep their place next to the larger cards.
		var out := spread()
		var middle: Vector2 = hand.position - _moved.get(hand, Vector2.ZERO)
		for part: Node in [hand, deck, $Name, $Count, $Place]:
			var before: Vector2 = _moved.get(part, Vector2.ZERO)
			var now := out + (_anchor(part) - before - middle) * (larger - 1.0)
			part.position += now - before
			_moved[part] = now
		$Icon.position = _icon_home + _tip() - ScreenLayout.MIDDLE * corner
		queue_redraw()


## From 0 to 1: how much space there is above and below the table.
static func room() -> float:
	return clampf(-ScreenLayout.area.position.y / ROOM, 0.0, 1.0)


## The side a label is aligned to, so that it stays in line with the cards.
func _anchor(part: Node) -> Vector2:
	if part is not Label:
		return part.position
	var label: Label = part
	match label.horizontal_alignment:
		HORIZONTAL_ALIGNMENT_RIGHT:
			return label.position + Vector2(label.size.x, 0)
		HORIZONTAL_ALIGNMENT_CENTER:
			return label.position + label.size / 2
	return label.position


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
	var width := font.get_string_size(text, HORIZONTAL_ALIGNMENT_LEFT, -1, 36).x
	draw_string(font, middle + out * 5 + Vector2(-width / 2, 13), text,
		HORIZONTAL_ALIGNMENT_LEFT, -1, 36, color)
