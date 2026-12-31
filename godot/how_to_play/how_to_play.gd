class_name HowToPlay
extends Control
## The rules as one long page with pictures. The start screen and the pause menu
## both open it. When a rule changes in rules/, change its text here too.

signal closed

const SCROLL_STEP := 140
const TITLE_FONT := preload("res://assets/fonts/harry_p.ttf")
## What the numbers on the picture of the table point at, in the match's own
## coordinates.
const TABLE := [
	[Vector2(960, 330), "The limit ring. It fills up as cards are played, in their house colours. Watch it closely."],
	[Vector2(1560, 390), "The sum, the limit, and how much room is left before things go wrong."],
	[Vector2(1130, 780), "Your hand. Two cards, one choice."],
	[Vector2(1320, 845), "Your deck, face down. You draw from it after each turn, so no peeking."],
	[Vector2(1165, 50), "The competition. Their corner lights up when it's their turn."],
	[Vector2(350, 480), "The leftover pile. When you have to pick up cards, they come from here."],
]

## Not the house that the card below has, so that two of the same look different.
const CLASH_HOUSES: Array[String] = [
	"gryffindor", "slytherin", "ravenclaw", "gryffindor", "hufflepuff"]

var _built := false
var _house := "" # of the part being built

@onready var _scroll: ScrollContainer = $Scroll
@onready var _page: VBoxContainer = $Scroll/Center/Page


func _ready() -> void:
	hide()
	$Back.pressed.connect(close)
	for side in [SIDE_LEFT, SIDE_TOP, SIDE_RIGHT, SIDE_BOTTOM]:
		$Back.set_focus_neighbor(side, $Back.get_path())
	$Back.focus_next = $Back.get_path()
	$Back.focus_previous = $Back.get_path()


## Shows a button for it. The pause menu doesn't have one.
func offer_tutorial(start: Callable) -> void:
	$Tutorial.show()
	$Tutorial.pressed.connect(start)
	for side in [SIDE_LEFT, SIDE_RIGHT]:
		$Back.set_focus_neighbor(side, $Tutorial.get_path())
		$Tutorial.set_focus_neighbor(side, $Back.get_path())
	$Back.focus_next = $Tutorial.get_path()
	$Back.focus_previous = $Tutorial.get_path()
	$Tutorial.focus_next = $Back.get_path()
	$Tutorial.focus_previous = $Back.get_path()


func open() -> void:
	if not _built: # not before, so that matches don't start slower
		_built = true
		_build()
	_scroll.scroll_vertical = 0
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


## Before the Back button gets them, because it uses the arrow keys too.
func _input(event: InputEvent) -> void:
	if not visible or not event is InputEventKey or not event.pressed:
		return
	var page := int(_scroll.size.y * 0.85)
	match event.keycode:
		KEY_DOWN:
			_scroll.scroll_vertical += SCROLL_STEP
		KEY_UP:
			_scroll.scroll_vertical -= SCROLL_STEP
		KEY_PAGEDOWN:
			_scroll.scroll_vertical += page
		KEY_PAGEUP:
			_scroll.scroll_vertical -= page
		KEY_HOME:
			_scroll.scroll_vertical = 0
		KEY_END:
			_scroll.scroll_vertical = int(_scroll.get_v_scroll_bar().max_value)
		_:
			return
	get_viewport().set_input_as_handled()


func _build() -> void:
	var limits: Dictionary = Rules.DEFAULT_LIMITS

	_heading("The goal", "gryffindor")
	_text("Get rid of your cards before everyone else does. That's it. Everything below is just ways to make that harder for your friends.")
	_text("You start with %d cards: two in your hand, and %d waiting face down in your deck. First one out wins. The rest keep fighting for 2nd and 3rd, because nobody wants to be the last one holding cards." % [
		Rules.DEFAULT_CARDS, Rules.DEFAULT_CARDS - Rules.HAND_SIZE])
	_picture([
		RulePictures.card_part("ravenclaw_7_1"), RulePictures.card_part("hufflepuff_echo", "Your hand"),
		RulePictures.pile(8, "Your deck"),
	])

	_heading("The table", "ravenclaw")
	_text("A quick tour before the cards start flying:")
	_table()

	_heading("The cards", "slytherin")
	_text("There are 100 cards in the game. 80 of them are plain numbers from 0 to 9. They come from four houses, but the colour is only for bragging rights.")
	_picture([
		RulePictures.card_part("gryffindor_9_1", "Gryffindor"),
		RulePictures.card_part("hufflepuff_4_1", "Hufflepuff"),
		RulePictures.card_part("ravenclaw_2_1", "Ravenclaw"),
		RulePictures.card_part("slytherin_6_1", "Slytherin"),
	])
	_text("The other 20 are the troublemakers: the special cards. They count as 0, and they are how you ruin someone's evening. More on them soon.")
	_picture([
		RulePictures.card_part("gryffindor_hallows", "Hallows"),
		RulePictures.card_part("ravenclaw_shield", "Shield"),
		RulePictures.card_part("slytherin_mirror", "Mirror"),
		RulePictures.card_part("hufflepuff_echo", "Echo"),
		RulePictures.card_part("gryffindor_swap", "Swap"),
	])

	_heading("Your turn", "hufflepuff")
	_text("Two cards in hand. Play one. A number gets added to the sum in the middle, and the ring fills up to match.")
	_picture(RulePictures.example(["ravenclaw_8_1"], ["gryffindor_5_1"]))
	_text("You draw back up to two cards, and it's the next player's problem. Turns go clockwise. When your deck runs dry, you're on your last cards: almost there!")
	_text("Click a card to play it, drag it onto the ring, or press 1 or 2. On a phone, tap it. Not sure? Point at a card, or hold your finger on it. The ring pulses to show you where the sum would land, before you do something you regret.")
	_text("Don't think too long, though. You have %d seconds. When the clock in your corner runs out, one of your two cards gets played for you, and it won't be picked with love." % Match.TURN_TIME)
	_picture([
		RulePictures.card_part("slytherin_6_1", "Thinking about a 6..."),
		RulePictures.symbol("→"),
		RulePictures.ring_of(["ravenclaw_8_1"], 21, "...would make it 14", 14),
	])

	_heading("Hit the limit", "slytherin")
	_text("This is the good part. Land on the limit exactly, and everyone else has to pick up %d cards. You don't. Try not to smile too much." % Rules.LIMIT_DRAW)
	_picture(RulePictures.example(["hufflepuff_9_1", "ravenclaw_7_1"], ["slytherin_5_1"]) + [
		RulePictures.symbol("→"), RulePictures.fan(Rules.LIMIT_DRAW, "For everyone else")])
	_text("More players, higher limit. These are the usual ones, but you can pick your own before a match.")
	_picture([2, 3, 4].map(func(count: int) -> Control:
		return RulePictures.ring_of([], limits[count], "%d players: %d" % [count, limits[count]])))

	_heading("Bust", "gryffindor")
	_text("Go over the limit and it blows up in your face. You pick up as many cards as the number you just played, so busting with a 7 means 7 new cards. Ouch.")
	_picture(RulePictures.example(["hufflepuff_9_1", "ravenclaw_9_1"], ["gryffindor_7_1"]) + [
		RulePictures.symbol("→"), RulePictures.fan(7, "All yours")])
	_text("Stuck with two cards that both bust? Play the smaller one and take the smaller hit. An Echo doesn't make it worse: you only pick up the number printed on the card. Bust with a Mirror, and you pick up the number it copied.")

	_heading("A new round", "ravenclaw")
	_text("Hitting the limit or going bust ends the round. If that was you, you get a second chance at your hand: keep it, or shuffle it into your deck and draw two fresh cards.")
	_picture([
		RulePictures.card_part("gryffindor_9_1"), RulePictures.card_part("slytherin_8_1", "Yikes"),
		RulePictures.symbol("→"), RulePictures.pile(8, "Shuffle, shuffle"), RulePictures.symbol("→"),
		RulePictures.card_part("hufflepuff_2_1"), RulePictures.card_part("ravenclaw_swap", "Much better"),
	])
	_text("Then a card from the leftover pile kicks off the next round, and you go first. A number sets the starting sum. A special card just sits there looking pretty, and the sum starts at 0.")
	_picture([
		RulePictures.card_part("ravenclaw_4_1", "Starts at 4"),
		RulePictures.ring_of(["ravenclaw_4_1"], 21), RulePictures.symbol("or"),
		RulePictures.card_part("slytherin_shield", "Starts at 0"),
		RulePictures.ring_of([], 21),
	])

	_heading("Hallows", "gryffindor")
	_text("The big one. The sum jumps straight to the limit, no matter where it was, and everyone else picks up %d cards. Nothing stops it. Save it for a rainy day, or just be mean." % Rules.LIMIT_DRAW)
	_picture(RulePictures.example(["slytherin_3_1"], ["gryffindor_hallows"]))

	_heading("Shield", "ravenclaw")
	_text("\"Not today.\" Someone set up an Echo? Gone. All of them, even if they were stacked. The next number counts like normal.")
	_picture(RulePictures.example(["slytherin_6_1"], ["hufflepuff_echo", "ravenclaw_shield", "gryffindor_5_1"]))
	_text("No Echo around? Then it undoes a Mirror, but you have to be quick: only if the Mirror was the very last card played. If there is nothing to block, a Shield is still a lovely way to do nothing and stay safe.")
	_picture(RulePictures.example(["slytherin_6_1"], ["slytherin_mirror", "ravenclaw_shield"]))

	_heading("Mirror", "slytherin")
	_text("Copycat! It adds the last number all over again. Right after an 8, your Mirror is an 8 too. It can even copy the card that started the round. If there is no number to copy yet, it adds nothing.")
	_picture(RulePictures.example(["ravenclaw_4_1"], ["gryffindor_8_1", "slytherin_mirror"]))

	_heading("Echo", "hufflepuff")
	_text("A little trap. The next number counts double, and it doesn't care who plays it.")
	_picture(RulePictures.example(["ravenclaw_4_1"], ["hufflepuff_echo", "gryffindor_6_1"]))
	_text("Now for the fun bit: Echoes stack. Two of them make it ×4, three make it ×8. Suddenly that harmless little 3 isn't so harmless.")
	_picture(RulePictures.example(["ravenclaw_4_1"], ["hufflepuff_echo", "slytherin_echo", "gryffindor_3_1"]))

	_heading("Swap", "gryffindor")
	_text("Hate your other card? Send it to the bottom of your deck and draw two new ones. The sum doesn't move, so it's a great escape when that 9 is about to blow up on you.")
	_picture([
		RulePictures.card_part("gryffindor_swap", "Play this"),
		RulePictures.card_part("slytherin_9_1", "Bye bye, 9"), RulePictures.symbol("→"),
		RulePictures.card_part("hufflepuff_3_1"), RulePictures.card_part("ravenclaw_mirror", "Hello, you two"),
	])

	_heading("Special on special", "slytherin")
	_text("What if someone drops a special card right on top of another one? When they clash, the stronger one gets its way:")
	var order := []
	for special in Cards.SPECIAL_PRIORITY:
		if not order.is_empty():
			order.append(RulePictures.symbol(">"))
		order.append(RulePictures.icon(special, special.capitalize()))
	_picture(order)
	_text("Here is every match-up. In all of them the sum was 5, and the last number was a 5.")
	_text("On an Echo. This is where the drama is:")
	_clashes("hufflepuff_echo", [
		"Boom. The Echo never gets its moment.",
		"Blocked. The next number is back to normal.",
		"Adds 5 once, not doubled, and uses up the Echo.",
		"They stack. Somebody is about to have a bad day.",
		"New cards for you. The Echo is still waiting.",
	])
	_text("On a Mirror. It had just copied the 5, so the sum was 10:")
	_clashes("slytherin_mirror", [
		"Straight to the limit, as always.",
		"Undone! The Mirror's 5 is taken right back.",
		"Copies the same 5 again. A Shield now only undoes this one.",
		"Sets the trap. A Shield now hits the Echo, so the Mirror is safe.",
		"New cards for you. It's too late to undo the Mirror.",
	])
	_text("On a Shield. A Shield deals with what came before it, not with what comes next:")
	_clashes("ravenclaw_shield", [
		"No Shield is strong enough.",
		"Two Shields, nothing to block. Awkward.",
		"The Shield is too early. The Mirror adds its 5.",
		"The Shield is too early. The Echo works.",
		"New cards for you, and that's all.",
	])
	_text("On a Swap. It leaves nothing behind, so everything works as usual:")
	_clashes("gryffindor_swap", [
		"The limit, just like that.",
		"Nothing to block. A free pass.",
		"Looks past the Swap and copies the 5.",
		"The trap is set.",
		"Two Swaps in a row. Everybody hates their cards.",
	])
	_text("On a Hallows? Can't be done. It ends the round on the spot, so the next card starts fresh.")
	_text("So here is a sneaky one. Worried someone will undo your Mirror? If an Echo lands on it, a Shield has to deal with the Echo, and your Mirror stays:")
	_picture(RulePictures.example(["ravenclaw_4_1"], ["slytherin_mirror", "hufflepuff_echo", "ravenclaw_shield"]))

	_heading("Running out of cards", "hufflepuff")
	_text("Empty hand, empty deck: you're out, and that's a good thing! Just watch that last card. If it busts, you pick up new ones and you're right back in it.")
	_picture([
		RulePictures.card_part("slytherin_2_1", "Your last card"), RulePictures.symbol("→"),
		RulePictures.icon("you", "1st"), RulePictures.icon("hedwig", "2nd"),
		RulePictures.icon("crookshanks", "3rd"), RulePictures.icon("dobby", "4th"),
	])

	_heading("Meet the bots", "ravenclaw")
	_text("Four opponents, four personalities. They're about equally good, and they never peek at your cards. Promise.")
	for bot: Array in [
			["hedwig", "Has read the manual. Twice. Plays high numbers, uses Swap, Echo and Shield when it makes sense, and keeps Hallows and Mirror for when a number would bust."],
			["crookshanks", "No patience at all. Throws out Hallows and other specials right away, and loves to leave the sum just below the limit for you to deal with."],
			["dobby", "Hoards special cards like socks. Plays numbers first, saves the good stuff for trouble, and reshuffles every chance he gets."],
			["trevor", "In no hurry. Plays whatever he has held the longest, unless his new number is a lot higher. Never bothers to reshuffle."]]:
		_bot(bot[0], bot[1])

	_heading("Ways to play", "gryffindor")
	_text("PvP: two to four people on the same network, each on their own computer. One sets up a game, and the others find it in the list and join. If someone leaves halfway, a bot takes over their cards.")
	_text("PvE: just you against one, two or three bots. Once you're out, you can skip ahead to the results.")
	_text("Simulation: put your feet up and let the bots fight it out, all cards face up. You can speed them up, too.")

	_heading("Tricks of the trade", "slytherin")
	_text("•  Dump your high numbers early, while there's still room. A 9 is a gift at the start of a round and a disaster at the end.")
	_text("•  Keep a special card for when things get tight. Shield, Swap and Echo never bust.")
	_text("•  An Echo with lots of room left helps the next player. An Echo close to the limit hurts them. Choose wisely.")
	_text("•  Leave the sum just below the limit and watch the next player sweat.")

	_heading("Keys", "hufflepuff")
	if not DisplaySettings.on_phone:
		_text("1 and 2 play a card. Esc pauses the match. M turns the sound on or off, and F11 switches to fullscreen and back. There is more under Settings on the start screen. On this page, scroll with the arrow keys, Page Up and Page Down.")
	_text("That's all. Go get them!")


## Every special card played on this one, strongest first.
func _clashes(first: String, texts: Array) -> void:
	var parts := []
	for i in texts.size():
		var house: String = CLASH_HOUSES[i]
		parts.append(RulePictures.clash(first, "%s_%s" % [house, Cards.SPECIAL_PRIORITY[i]], texts[i]))
	_picture(parts)


func _heading(text: String, house: String) -> void:
	_house = house
	var label := Label.new()
	label.text = text
	label.add_theme_font_override("font", TITLE_FONT)
	label.add_theme_font_size_override("font_size", 84)
	label.add_theme_color_override("font_color", Palette.HOUSES[house].lightened(0.2))
	if _page.get_child_count() > 0:
		var space := Control.new()
		space.custom_minimum_size.y = 48
		_page.add_child(space)
	_page.add_child(label)


func _text(text: String, parent: Control = _page) -> Label:
	var label := Label.new()
	label.text = text
	label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	label.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	label.add_theme_font_size_override("font_size", 28)
	label.add_theme_constant_override("line_spacing", 8)
	parent.add_child(label)
	return label


func _picture(parts: Array) -> void:
	_page.add_child(RulePictures.panel(parts, Palette.HOUSES[_house]))


func _table() -> void:
	var picture := TextureRect.new()
	picture.texture = load("res://assets/how_to_play/table.jpg")
	_page.add_child(picture)
	for i in TABLE.size():
		var badge := _badge(i + 1)
		badge.position = TABLE[i][0] * picture.texture.get_width() / 1920.0 - Vector2.ONE * 26
		picture.add_child(badge)
		var row := HBoxContainer.new()
		row.add_theme_constant_override("separation", 24)
		row.add_child(_badge(i + 1))
		_text(TABLE[i][1], row).size_flags_vertical = Control.SIZE_SHRINK_CENTER
		_page.add_child(row)


func _badge(number: int) -> Label:
	var label := Label.new()
	label.text = str(number)
	label.custom_minimum_size = Vector2.ONE * 52
	label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	label.add_theme_color_override("font_color", Palette.CARD)
	var style := StyleBoxFlat.new()
	style.bg_color = Palette.LIGHT
	style.set_corner_radius_all(26)
	style.shadow_color = Color(0, 0, 0, 0.5)
	style.shadow_size = 8
	label.add_theme_stylebox_override("normal", style)
	return label


func _bot(id: String, text: String) -> void:
	var words := VBoxContainer.new()
	words.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	words.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	var title := _text("%s  ·  %s" % [Match.NAMES[id], Bot.STYLES[id]], words)
	title.add_theme_font_size_override("font_size", 34)
	_text(text, words)
	var icon := RulePictures.icon(id)
	icon.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	_picture([icon, words])
