class_name HowToPlay
extends Control
## The rules on one page. The start screen and the pause menu both open it.
## When a rule changes in rules/, change its text here too.

signal closed

const BASICS := [
	["Goal", "Get rid of all your cards. You start with 10: two in your hand and the rest in your deck. When someone is out, the others play on for the next place."],
	["Your turn", "Play one of your two cards. A number is added to the sum in the middle. Then you draw until you hold two again."],
	["Hit the limit", "Make the sum exactly the limit, and everyone else draws 2 cards. It is usually 21 for two players, 23 for three and 31 for four."],
	["Bust", "Go over the limit, and you draw as many cards as the number you played. After a Mirror, it is the number it copied."],
	["New round", "Whoever hit the limit or went bust may reshuffle, then starts the next round. A new card from the leftover pile sets the sum."],
]
const SPECIALS := [
	["gryffindor_hallows", "Hallows", "Hits the limit at once. Nothing can stop it."],
	["ravenclaw_shield", "Shield", "Cancels every active Echo. If there is none, it takes back a Mirror played just before it."],
	["slytherin_mirror", "Mirror", "Adds the last number again. It uses up an Echo, but is not doubled by it."],
	["hufflepuff_echo", "Echo", "Doubles the next number. Echoes stack: two make it ×4, three make it ×8."],
	["gryffindor_swap", "Swap", "Puts your other card under your deck, and you draw two new ones."],
]
const HOUSE_ORDER: Array[String] = [
	"gryffindor", "ravenclaw", "slytherin", "hufflepuff", "gryffindor"]


func _ready() -> void:
	hide()
	for i in BASICS.size():
		$Basics.add_child(_column(BASICS[i][0], BASICS[i][1], HOUSE_ORDER[i]))
	for i in SPECIALS.size():
		var column := _column(SPECIALS[i][1], SPECIALS[i][2], HOUSE_ORDER[i])
		var picture := TextureRect.new()
		picture.texture = load("res://assets/cards/%s.png" % SPECIALS[i][0])
		picture.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		picture.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT
		picture.custom_minimum_size = Vector2(0, 210)
		column.add_child(picture)
		column.move_child(picture, 0)
		$Specials.add_child(column)
	$Back.pressed.connect(close)
	for side in [SIDE_LEFT, SIDE_TOP, SIDE_RIGHT, SIDE_BOTTOM]:
		$Back.set_focus_neighbor(side, $Back.get_path())
	$Back.focus_next = $Back.get_path()
	$Back.focus_previous = $Back.get_path()


func open() -> void:
	show()
	$Back.grab_focus()


func close() -> void:
	Sounds.play("click")
	hide()
	closed.emit()


func _unhandled_key_input(event: InputEvent) -> void:
	if visible and event.is_action_pressed("ui_cancel"):
		get_viewport().set_input_as_handled()
		close()


func _column(title: String, text: String, house: String) -> VBoxContainer:
	var column := VBoxContainer.new()
	column.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	column.add_theme_constant_override("separation", 8)
	var heading := Label.new()
	heading.text = title
	heading.add_theme_font_size_override("font_size", 32)
	heading.add_theme_color_override("font_color", Palette.HOUSES[house].lightened(0.2))
	column.add_child(heading)
	var body := Label.new()
	body.text = text
	body.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	body.add_theme_font_size_override("font_size", 23)
	column.add_child(body)
	return column
