class_name HowToPlay
extends Control
## The rules as one long page with pictures, laid out like a website: a bar with
## links that stays at the top, and sections as wide as the screen. The start
## screen and the pause menu both open it. When a rule changes in rules/, change
## its text here too.

signal closed

const SCROLL_STEP := 180.0
const BAR := 100.0 ## the height of the bar in the scene
const TEXT_WIDTH := 1240.0 ## longer lines are hard to read
const TITLE_FONT := preload("res://assets/fonts/harry_p.ttf")
## What the numbers on the picture of the table point at, in the match's own
## coordinates.
const TABLE := [
	[Vector2(960, 330), "The limit ring. It fills up as cards are played, in their house colours. Watch it closely."],
	[Vector2(1560, 390), "The sum, the limit, and how much room is left before things go wrong."],
	[Vector2(1100, 780), "Your hand. Two cards, one choice."],
	[Vector2(1308, 845), "Your deck, face down. You draw from it after each turn, so no peeking."],
	[Vector2(1370, 55), "The competition. They light up when it's their turn."],
	[Vector2(350, 480), "The leftover pile. When you have to pick up cards, they come from here."],
]

## Not the house that the card below has, so that two of the same look different.
const CLASH_HOUSES: Array[String] = [
	"gryffindor", "slytherin", "ravenclaw", "gryffindor", "hufflepuff"]

## The links in the bar, and the sections they go to.
const LINKS := {
	"Goal": "The goal", "Cards": "The cards", "Turns": "Your turn", "Limit": "Hit the limit",
	"Specials": "Hallows", "Clashes": "Special on special", "Bots": "Meet the bots",
	"Tips": "Tricks of the trade",
}

var _built := false
var _house := "" # of the section being built
var _texts: Array[String] = [] # waiting for the picture they belong to
var _picture_left := false
var _bands := {} # title -> RuleBand
var _blocks: Array[Control] = [] # they fade in while scrolling
var _links := {} # title of the section -> its Button
var _start_tutorial := Callable() # empty in the pause menu
var _gliding := false
var _at := 0.0 # where the page is while it glides
var _target := 0.0

@onready var _scroll: ScrollContainer = $Screen/Scroll
@onready var _page: VBoxContainer = $Screen/Scroll/Page
@onready var _back: Button = $Screen/Bar/Row/Back
@onready var _tutorial: Button = $Screen/Bar/Row/Tutorial


func _ready() -> void:
	hide()
	_back.pressed.connect(close)
	for text: String in LINKS:
		_add_link(text, LINKS[text])
	_keep_focus_in_bar()
	_scroll.resized.connect(_fit)


func _add_link(text: String, section: String) -> void:
	var link := Button.new()
	link.text = text
	for style in ["normal", "hover", "pressed"]:
		var box := StyleBoxEmpty.new()
		box.set_content_margin_all(12)
		link.add_theme_stylebox_override(style, box)
	for state in ["font_color", "font_focus_color", "font_pressed_color"]:
		link.add_theme_color_override(state, Color(Palette.LIGHT, 0.75))
	link.add_theme_color_override("font_hover_color", Color.WHITE)
	link.draw.connect(func() -> void:
		if link.has_meta("current"):
			var color: Color = _bands[section].accent
			link.draw_rect(Rect2(12, link.size.y - 6, link.size.x - 24, 5), color))
	link.pressed.connect(func() -> void:
		Sounds.play("click")
		_glide_to(_bands[section].position.y - 20))
	$Screen/Bar/Row/Links.add_child(link)
	_links[section] = link


## What is behind this page should not get the focus.
func _keep_focus_in_bar() -> void:
	var buttons: Array = [_back] + _links.values()
	if _tutorial.visible:
		buttons.append(_tutorial)
	for i in buttons.size():
		var button: Button = buttons[i]
		var before: NodePath = buttons[i - 1].get_path()
		var after: NodePath = buttons[(i + 1) % buttons.size()].get_path()
		button.focus_neighbor_left = before
		button.focus_previous = before
		button.focus_neighbor_right = after
		button.focus_next = after
		button.focus_neighbor_top = button.get_path()
		button.focus_neighbor_bottom = button.get_path()


## Shows buttons for it. The pause menu doesn't have them.
func offer_tutorial(start: Callable) -> void:
	_start_tutorial = start
	_tutorial.show()
	_tutorial.pressed.connect(start)
	_keep_focus_in_bar()


func open() -> void:
	show()
	if not _built: # not before, so that matches don't start slower
		_built = true
		_build()
		_fit()
	_gliding = false
	_scroll.scroll_vertical = 0
	_back.grab_focus()


func close() -> void:
	Sounds.play("click")
	hide()
	closed.emit()


func _unhandled_key_input(event: InputEvent) -> void:
	if visible and event.is_action_pressed("ui_cancel"):
		get_viewport().set_input_as_handled()
		close()


# --- Scrolling ---------------------------------------------------------------------

## Before the buttons and the ScrollContainer get them, to scroll smoothly.
func _input(event: InputEvent) -> void:
	if not visible or not event.is_pressed():
		return
	if event is InputEventMouseButton:
		var turns: float = event.factor if event.factor > 0 else 1.0
		match event.button_index:
			MOUSE_BUTTON_WHEEL_DOWN:
				_glide_by(SCROLL_STEP * turns)
			MOUSE_BUTTON_WHEEL_UP:
				_glide_by(-SCROLL_STEP * turns)
			_:
				_gliding = false # dragging the page or the scroll bar
				return
	elif event is InputEventKey:
		var page := (_scroll.size.y - BAR) * 0.85
		match event.keycode:
			KEY_DOWN:
				_glide_by(SCROLL_STEP)
			KEY_UP:
				_glide_by(-SCROLL_STEP)
			KEY_PAGEDOWN:
				_glide_by(page)
			KEY_PAGEUP:
				_glide_by(-page)
			KEY_HOME:
				_glide_to(0)
			KEY_END:
				_glide_to(INF)
			_:
				return
	else:
		return
	get_viewport().set_input_as_handled()


func _glide_by(distance: float) -> void:
	_glide_to((_target if _gliding else float(_scroll.scroll_vertical)) + distance)


func _glide_to(to: float) -> void:
	if not _gliding:
		_at = _scroll.scroll_vertical
	_gliding = true
	_target = clampf(to, 0, _scroll.get_v_scroll_bar().max_value - _scroll.size.y)


func _process(delta: float) -> void:
	if not visible or not _built:
		return
	if _gliding:
		_at = lerpf(_at, _target, 1 - exp(-12 * delta))
		if absf(_at - _target) < 1:
			_at = _target
			_gliding = false
		_scroll.scroll_vertical = roundi(_at)
	var bottom := _scroll.global_position.y + _scroll.size.y
	for block in _blocks:
		block.modulate.a = clampf((bottom - block.global_position.y - 30) / 220, 0, 1)
	_show_current()


## Underlines the link of the section that is on screen.
func _show_current() -> void:
	var current := ""
	for section: String in _links:
		if _bands[section].position.y < _scroll.scroll_vertical + _scroll.size.y * 0.4:
			current = section
	for section: String in _links:
		if _links[section].has_meta("current") != (section == current):
			if section == current:
				_links[section].set_meta("current", true)
			else:
				_links[section].remove_meta("current")
			_links[section].queue_redraw()


## On a wider screen the sections get wider too, up to a point.
func _fit() -> void:
	if not _built:
		return
	var side := maxi(150, int((_scroll.size.x - 1800) / 2))
	for band: RuleBand in _bands.values():
		band.set_side_margin(side)
	_page.get_child(0).custom_minimum_size.y = _scroll.size.y - 40


# --- The page ----------------------------------------------------------------------

func _build() -> void:
	var limits: Dictionary = Rules.DEFAULT_LIMITS

	_page.add_child(_hero())

	_heading("The goal", "gryffindor")
	_text("Get rid of your cards before everyone else does. That's it. Everything below is just ways to make that harder for your friends.")
	_text("You start with %d cards: two in your hand, and %d waiting face down in your deck. With five players or more it's a bit less. First one out wins. The rest keep fighting for 2nd and 3rd, because nobody wants to be the last one holding cards." % [
		Rules.DEFAULT_CARDS[4], Rules.DEFAULT_CARDS[4] - Rules.HAND_SIZE])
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
	_text("More players, higher limit. These are the usual ones, but you can pick any of ours before a match, from %d up to %d. In PvP, the host picks." % [
		LimitPicker.LIMITS[0], LimitPicker.LIMITS[-1]])
	_picture([2, 3, 4].map(func(count: int) -> Control:
		return RulePictures.ring_of([], limits[count], "%d players: %d" % [count, limits[count]])))

	_heading("Bust", "gryffindor")
	_text("Go over the limit and it blows up in your face. You pick up as many cards as the number you just played, so busting with a 7 means 7 new cards. Ouch.")
	_picture(RulePictures.example(["hufflepuff_9_1", "ravenclaw_9_1"], ["gryffindor_7_1"]) + [
		RulePictures.symbol("→"), RulePictures.fan(7, "All yours")])
	_text("Stuck with two cards that both bust? Play the smaller one and take the smaller hit. An Echo doesn't make it worse: you only pick up the number printed on the card. Bust on a Mirror, and you pick up the number your card turned into.")
	_text("There is a bottom to this pit. Nobody can hold more than twice the cards they started with, hand and deck together. With four players that's %d. Once you're full, you pick up nothing more." % (
		Rules.DEFAULT_CARDS[4] * Rules.MAX_CARDS_FACTOR))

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
	_text("It stops a Mirror too: your card stays a Shield, and the one after it is safe. If there is nothing to block, a Shield is still a lovely way to do nothing and stay safe.")
	_picture(RulePictures.example(["slytherin_6_1"], ["slytherin_mirror", "ravenclaw_shield", "gryffindor_2_1"]))

	_heading("Mirror", "slytherin")
	_text("Copycat! The next card turns into the last number, whatever is printed on it. Say you play a Mirror on a 5. The next player proudly drops a 9, and it counts as a 5.")
	_picture(RulePictures.example(["ravenclaw_4_1"], ["gryffindor_5_1", "slytherin_mirror", "hufflepuff_9_1"]))
	_text("Echo and Swap can't wriggle out of it: they turn into that number too, and don't do their own thing. Only Hallows, a Shield or another Mirror gets past it. The card that started the round can be copied as well, but if there is no number yet, a Mirror does nothing.")
	_picture(RulePictures.example(["slytherin_6_1"], ["ravenclaw_mirror", "hufflepuff_echo"]))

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
		"Uses up the Echo. The next card is a 5, not doubled.",
		"They stack. Somebody is about to have a bad day.",
		"New cards for you. The Echo is still waiting.",
	])
	_text("On a Mirror. The next card is supposed to be a 5:")
	_clashes("slytherin_mirror", [
		"Straight to the limit, as always.",
		"Blocked. The Mirror gets nothing to copy onto.",
		"They cancel each other. The next card is just itself.",
		"The Echo turns into a 5. No doubling.",
		"The Swap turns into a 5. No new cards.",
	])
	_text("On a Shield. A Shield deals with what came before it, not with what comes next:")
	_clashes("ravenclaw_shield", [
		"No Shield is strong enough.",
		"Two Shields, nothing to block. Awkward.",
		"The Shield is too early. The Mirror works.",
		"The Shield is too early. The Echo works.",
		"New cards for you, and that's all.",
	])
	_text("On a Swap. It leaves nothing behind, so everything works as usual:")
	_clashes("gryffindor_swap", [
		"The limit, just like that.",
		"Nothing to block. A free pass.",
		"Looks past the Swap to the 5.",
		"The trap is set.",
		"Two Swaps in a row. Everybody hates their cards.",
	])
	_text("On a Hallows? Can't be done. It ends the round on the spot, so the next card starts fresh.")
	_text("So here is a handy one. Stuck behind an Echo? A Mirror wipes it out, even a stack of them. The next card is the last number, just once:")
	_picture(RulePictures.example(["ravenclaw_4_1", "gryffindor_7_1"], ["hufflepuff_echo", "slytherin_mirror", "ravenclaw_9_1"]))

	_heading("Running out of cards", "hufflepuff")
	_text("Empty hand, empty deck: you're out, and that's a good thing! Just watch that last card. If it busts, you pick up new ones and you're right back in it.")
	_picture([
		RulePictures.card_part("slytherin_2_1", "Your last card"), RulePictures.symbol("→"),
		RulePictures.icon("you", "1st"), RulePictures.icon("hedwig", "2nd"),
		RulePictures.icon("crookshanks", "3rd"), RulePictures.icon("dobby", "4th"),
	])

	_heading("Meet the bots", "ravenclaw")
	_text("Four opponents, four personalities. They're about equally good, and they never peek at your cards. Promise.")
	_columns([
		["hedwig", "Has read the manual. Twice. Plays high numbers, uses Swap, Echo and Shield when it makes sense, and keeps Hallows and Mirror for when a number would bust."],
		["crookshanks", "No patience at all. Throws out Hallows and other specials right away, and loves to leave the sum just below the limit for you to deal with."],
		["dobby", "Hoards special cards like socks. Plays numbers first, saves the good stuff for trouble, and reshuffles every chance he gets."],
		["trevor", "In no hurry. Plays whatever he has held the longest, unless his new number is a lot higher. Never bothers to reshuffle."]].map(func(bot: Array) -> Control: return _bot(bot[0], bot[1])), 4)

	_heading("Ways to play", "gryffindor")
	var where := " You need the Windows or Android version for this." if DisplaySettings.in_browser else ""
	_columns([
		_titled("PvP", "gryffindor", "Two to eight people on the same network, each on their own device. One sets up a game, and the others find it in the list and join. If someone leaves halfway, a bot takes over their cards." + where),
		_titled("PvE", "ravenclaw", "Just you against one, two or three bots. Once you're out, you can skip ahead to the results."),
		_titled("Simulation", "hufflepuff", "Put your feet up and let the bots fight it out, all cards face up. You can speed them up, too."),
	], 3)

	_heading("Tricks of the trade", "slytherin")
	_columns([
		_titled("Go big early", "gryffindor", "Dump your high numbers while there's still room. A 9 is a gift at the start of a round and a disaster at the end."),
		_titled("Keep a way out", "ravenclaw", "Hold on to a special card for when things get tight. A Shield or a Mirror never busts."),
		_titled("Mind the Echo", "hufflepuff", "With lots of room left it helps the next player. Close to the limit it hurts them. Choose wisely."),
		_titled("Make them sweat", "slytherin", "Leave the sum just below the limit and watch the next player squirm."),
	], 2)

	if not DisplaySettings.on_phone:
		_heading("Keys", "hufflepuff")
		_text("1 and 2 play a card. Esc pauses the match. M turns the sound on or off, and F11 switches to fullscreen and back. There is more under Settings on the start screen. On this page, scroll with the arrow keys, Page Up and Page Down.")

	_heading("Go get them!", "gryffindor")
	_text("That's all there is to it. The rest is luck, nerve and a little bit of spite.")
	_add_last_buttons()


## The first screen: the title on the left, and cards on a slanted half in green.
func _hero() -> Control:
	var hero := Control.new()
	hero.mouse_filter = MOUSE_FILTER_PASS
	hero.draw.connect(func() -> void:
		var to := hero.size + Vector2(0, RuleBand.SLANT)
		hero.draw_colored_polygon(PackedVector2Array([
			Vector2(to.x * 0.66, 0), Vector2(to.x, 0), to, Vector2(to.x * 0.46, to.y)]),
			Palette.HOUSES.slytherin.darkened(0.25)))
	var title := Label.new()
	title.text = "How to\nPlay"
	title.add_theme_font_override("font", TITLE_FONT)
	title.add_theme_font_size_override("font_size", 290)
	title.add_theme_constant_override("line_spacing", -70)
	title.set_anchors_preset(PRESET_CENTER_LEFT)
	title.position = Vector2(150, -330)
	hero.add_child(title)
	var line := Label.new()
	line.text = "Lose your cards. Keep your cool.\n%s to learn the rest." % (
		"Swipe up" if DisplaySettings.on_phone else "Scroll down")
	line.add_theme_font_size_override("font_size", 38)
	line.add_theme_constant_override("line_spacing", 10)
	line.modulate.a = 0.8
	line.set_anchors_preset(PRESET_CENTER_LEFT)
	line.position = Vector2(156, 200)
	hero.add_child(line)
	var middle := Control.new()
	middle.mouse_filter = MOUSE_FILTER_IGNORE
	middle.anchor_left = 0.76
	middle.anchor_right = 0.76
	middle.anchor_top = 0.55
	middle.anchor_bottom = 0.55
	hero.add_child(middle)
	var cards := ["hufflepuff_echo", "ravenclaw_7_1", "gryffindor_hallows", "slytherin_mirror"]
	for i in cards.size():
		var turn := (i - 1.5) * 0.2
		var view := RulePictures.card(cards[i], 0.6)
		view.rotation = turn
		view.position = Vector2(0, 620) + Vector2(0, -640).rotated(turn)
		middle.add_child(view)
	return hero


## Starts a section. A special card's section has its symbol in the background.
func _heading(text: String, house: String) -> void:
	_place_texts()
	_house = house
	var special := text.to_lower() in Cards.SPECIAL_PRIORITY
	var band := RuleBand.new()
	band.accent = Palette.HOUSES[house]
	band.rises_right = _bands.size() % 2 == 1
	band.color = Palette.CARD if _bands.size() % 2 == 0 else Palette.BACKGROUND
	if special:
		band.color = Palette.CARD.lerp(band.accent, 0.2)
	band.mark = load("res://assets/icons/%s.png" % (text.to_lower() if special else house))
	_page.add_child(band)
	_bands[text] = band
	_picture_left = false
	var label := Label.new()
	label.text = text
	label.add_theme_font_override("font", TITLE_FONT)
	label.add_theme_font_size_override("font_size", 150)
	label.add_theme_color_override("font_color", band.accent.lightened(0.25))
	_add_block(label)


func _add_block(block: Control) -> void:
	_bands.values()[-1].rows.add_child(block)
	_blocks.append(block)


## It goes next to the picture that follows, or above it.
func _text(text: String) -> void:
	_texts.append(text)


func _words(text: String, size := 32) -> Label:
	var label := Label.new()
	label.text = text
	label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	label.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	label.add_theme_font_size_override("font_size", size)
	label.add_theme_constant_override("line_spacing", 12)
	return label


## The texts that are waiting, below each other.
func _take_texts() -> VBoxContainer:
	var column := VBoxContainer.new()
	column.add_theme_constant_override("separation", 26)
	for text in _texts:
		column.add_child(_words(text))
	_texts.clear()
	return column


## Texts without a picture.
func _place_texts() -> void:
	if _texts.is_empty():
		return
	var column := _take_texts()
	column.custom_minimum_size.x = TEXT_WIDTH
	column.size_flags_horizontal = Control.SIZE_SHRINK_BEGIN
	_add_block(column)


## A small picture goes next to its text, on the other side each time. A wide
## one goes below it.
func _picture(parts: Array) -> void:
	var picture := RulePictures.row(parts)
	var is_wide: bool = parts.size() > 5 or parts.any(
		func(part: Control) -> bool: return part.has_meta("wide"))
	if is_wide or _texts.is_empty():
		_place_texts()
		_add_block(picture)
		return
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 90)
	var words := _take_texts()
	words.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	picture.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	for half: Control in [picture, words] if _picture_left else [words, picture]:
		half.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		row.add_child(half)
	_picture_left = not _picture_left
	_add_block(row)


## Every special card played on this one, strongest first.
func _clashes(first: String, texts: Array) -> void:
	var parts := []
	for i in texts.size():
		var house: String = CLASH_HOUSES[i]
		parts.append(RulePictures.clash(first, "%s_%s" % [house, Cards.SPECIAL_PRIORITY[i]], texts[i]))
	_picture(parts)


func _columns(items: Array, count: int) -> void:
	_place_texts()
	var grid := GridContainer.new()
	grid.columns = count
	grid.add_theme_constant_override("h_separation", 70)
	grid.add_theme_constant_override("v_separation", 60)
	for item: Control in items:
		item.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		grid.add_child(item)
	_add_block(grid)


func _titled(title: String, house: String, text: String) -> VBoxContainer:
	var column := VBoxContainer.new()
	column.add_theme_constant_override("separation", 10)
	var label := Label.new()
	label.text = title
	label.add_theme_font_override("font", TITLE_FONT)
	label.add_theme_font_size_override("font_size", 84)
	label.add_theme_color_override("font_color", Palette.HOUSES[house].lightened(0.2))
	column.add_child(label)
	column.add_child(_words(text, 30))
	return column


func _bot(id: String, text: String) -> VBoxContainer:
	var column := VBoxContainer.new()
	column.add_theme_constant_override("separation", 14)
	var icon := RulePictures.icon(id, "", 210.0)
	column.add_child(icon)
	var title := _words(Match.NAMES[id], 40)
	title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	column.add_child(title)
	var style := _words(Bot.STYLES[id], 28)
	style.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	style.add_theme_color_override("font_color", Palette.HOUSES[_house].lightened(0.3))
	column.add_child(style)
	column.add_child(_words(text, 28))
	return column


## The picture is as wide as the section. The numbers on it stay in place.
func _table() -> void:
	_place_texts()
	var picture := TextureRect.new()
	picture.texture = load("res://assets/how_to_play/table.jpg")
	picture.expand_mode = TextureRect.EXPAND_FIT_HEIGHT_PROPORTIONAL
	_add_block(picture)
	var notes := []
	for i in TABLE.size():
		var badge := _badge(i + 1)
		var at: Vector2 = TABLE[i][0] / Vector2(1920, 1080)
		badge.anchor_left = at.x
		badge.anchor_right = at.x
		badge.anchor_top = at.y
		badge.anchor_bottom = at.y
		badge.position = -Vector2.ONE * 26
		picture.add_child(badge)
		var row := HBoxContainer.new()
		row.add_theme_constant_override("separation", 24)
		var number := _badge(i + 1)
		number.size_flags_vertical = Control.SIZE_SHRINK_BEGIN
		row.add_child(number)
		row.add_child(_words(TABLE[i][1], 30))
		notes.append(row)
	_columns(notes, 2)


func _add_last_buttons() -> void:
	_place_texts()
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 30)
	var buttons := {"Back to the top": _glide_to.bind(0.0)}
	if _start_tutorial.is_valid():
		buttons = {"Learn by playing": _start_tutorial, "Back to the top": _glide_to.bind(0.0)}
	for text: String in buttons:
		var button := Button.new()
		button.text = text
		button.focus_mode = FOCUS_NONE
		button.pressed.connect(Sounds.play.bind("click"))
		button.pressed.connect(buttons[text])
		row.add_child(button)
	_add_block(row)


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
