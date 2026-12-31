class_name Tutorial
extends Control
## The guided first match against Hedwig. The cards are stacked and Hedwig's
## moves are fixed, but the real rules decide what they do. From FREE_FROM the
## rest is a normal match. Turns count every move of both players, from 0.
##
## The texts name sums, so change them together with the cards. The test plays
## it all and compares SUMS.

signal _next

const PLAYERS := ["you", "hedwig"]
const LIMIT := 21
const FREE_FROM := 15

## From the top: the first two are the hand.
const YOUR_CARDS := [
	"gryffindor_5_1", "slytherin_3_1", "hufflepuff_echo", "ravenclaw_mirror",
	"gryffindor_swap", "slytherin_shield", "hufflepuff_2_1", "ravenclaw_hallows",
	"hufflepuff_4_1", "ravenclaw_1_1"]
const HEDWIGS_CARDS := [
	"slytherin_2_1", "hufflepuff_5_1", "ravenclaw_5_1", "slytherin_1_1",
	"gryffindor_echo", "slytherin_0_1", "gryffindor_6_1", "ravenclaw_8_1",
	"hufflepuff_3_1", "hufflepuff_7_1"]
const FIRST_CARD := "ravenclaw_6_1"
## The card that starts the round after these turns.
const NEXT_ROUNDS := {4: "hufflepuff_9_1", 13: "gryffindor_5_2"}

## The card each turn plays. Turns 4 and 13 keep the hand instead of shuffling it.
const MOVES := {
	0: "gryffindor_5_1", 1: "slytherin_2_1", 2: "hufflepuff_echo", 3: "hufflepuff_5_1",
	5: "ravenclaw_5_1", 6: "ravenclaw_mirror", 7: "slytherin_1_1", 8: "gryffindor_swap",
	9: "gryffindor_echo", 10: "slytherin_shield", 11: "slytherin_0_1", 12: "hufflepuff_2_1",
	14: "ravenclaw_hallows"}
const YOUR_TURNS := [0, 2, 6, 8, 10, 12, 13, 14] ## the guided ones
## The sum before each turn, as the texts say it.
const SUMS := {0: 6, 2: 13, 4: 23, 6: 14, 8: 19, 10: 19, 12: 19, 13: 21, 14: 5, 15: 21}

## What to say before each turn: a title, its house, the text, and maybe what to
## point at. {Click} becomes Tap on a phone. The last page of your own turn stays
## until you have played, the others have a Next button.
const PAGES := {
	0: [
		["Welcome!", "ravenclaw", "You and Hedwig have 10 cards each. Get rid of all of yours first, and you win."],
		["The sum", "ravenclaw", "Your cards add up here. Don't let the sum go over 21, so keep an eye on it.", "sum"],
		["Numbers", "gryffindor", "A number adds its value. {Click} the 5 to play it, or drag it onto the ring. The sum goes from 6 to 11."],
	],
	2: [["Echo", "hufflepuff", "Hedwig played a 2, so the sum is 13. An Echo doubles the next number, and Hedwig is next. Play it!"]],
	4: [["Bust!", "hufflepuff", "The 5 counted double, and 23 is over 21. Hedwig picks up 5 cards, the number on the card, and a new round starts."]],
	6: [["Mirror", "ravenclaw", "Hedwig played a 5. Play your Mirror, and Hedwig's next card counts as 5 too, whatever is printed on it."]],
	8: [["Swap", "gryffindor", "Hedwig's 1 counted as 5, so the sum is 19 and your 3 would bust. A Swap puts it under your deck and gives you the top card instead."]],
	10: [["Shield", "slytherin", "Hedwig played an Echo, so your 2 would count as 4. That's a bust! A Shield cancels the Echo and adds nothing."]],
	12: [["Hit the limit", "hufflepuff", "Your 2 makes exactly 21. That ends the round, and Hedwig picks up 2 cards."]],
	13: [["Keep your hand", "ravenclaw", "Whoever ends a round may shuffle their hand into their deck. You hold something good, so keep it this time."]],
	14: [["Hallows", "ravenclaw", "The strongest card. The sum jumps straight to 21, wherever it was, and Hedwig picks up 2 more."]],
	15: [["You're ready!", "slytherin", "That was every special card. Your last 3 are up to you, with 10 seconds per turn from now on."]],
}
const SUM_AREA := Rect2(1270, 366, 500, 236)

var _house := "ravenclaw"
var _pointing_at: Variant = null # a CardView, a Rect2 or nothing

@onready var _panel: PanelContainer = $Panel


static func was_offered() -> bool:
	var settings := ConfigFile.new()
	settings.load(Sounds.settings_path)
	return settings.get_value("tutorial", "offered", false)


static func remember_offer() -> void:
	var settings := ConfigFile.new()
	settings.load(Sounds.settings_path)
	settings.set_value("tutorial", "offered", true)
	settings.save(Sounds.settings_path)


static func create_state() -> Dictionary:
	var state := Rules.create_game({"players": PLAYERS, "limit": LIMIT, "first_player": "you"})
	var cards := {}
	for card in Cards.create_deck():
		cards[card.id] = card
	var take := func(id: String) -> Dictionary:
		var card: Dictionary = cards[id]
		cards.erase(id)
		return card
	for i in PLAYERS.size():
		var own: Array = [YOUR_CARDS, HEDWIGS_CARDS][i].map(take)
		state.players[i].hand = own.slice(0, Rules.HAND_SIZE)
		state.players[i].deck = own.slice(Rules.HAND_SIZE)
	state.discard = [take.call(FIRST_CARD)]
	state.sum = state.discard[0].value
	state.last_number = state.sum
	# At the bottom, so that nobody picks them up before their round.
	var later: Array = NEXT_ROUNDS.values().map(take)
	state.leftover = cards.values()
	Rules._shuffle(state, state.leftover)
	state.leftover.append_array(later)
	return state


## The fixed move for this turn.
static func action_for(state: Dictionary, turn: int) -> Dictionary:
	var player: String = Rules.current_player(state).id
	if MOVES.has(turn):
		return {"type": "play", "player": player, "card_id": MOVES[turn]}
	return {"type": "reshuffle", "player": player, "reshuffle": false}


## A round starts with a random card from the leftover pile. Finds random
## numbers that give the one we want.
static func choose_next_round(state: Dictionary, turn: int) -> void:
	if not NEXT_ROUNDS.has(turn):
		return
	var wanted: int = state.leftover.find_custom(
		func(card: Dictionary) -> bool: return card.id == NEXT_ROUNDS[turn])
	while Rules._random_int({"rng": state.rng}, state.leftover.size()) != wanted:
		state.rng += 1


func _ready() -> void:
	hide()
	mouse_filter = MOUSE_FILTER_IGNORE
	$Panel/Box/Next.pressed.connect(func() -> void:
		Sounds.play("click")
		_next.emit())
	_panel.draw.connect(func() -> void:
		MenuCard.draw_corners(_panel, 44.0, Palette.HOUSES[_house]))


## Shows what there is to say before this turn. On your own turn it returns with
## the last page still open.
func explain(turn: int, hand: Array) -> void:
	hide()
	var pages: Array = PAGES.get(turn, [])
	for i in pages.size():
		var page: Array = pages[i]
		var stays: bool = i == pages.size() - 1 and turn in YOUR_TURNS
		_pointing_at = SUM_AREA if page.size() > 3 else null
		if stays and MOVES.has(turn):
			_pointing_at = hand[hand.find_custom(
				func(view: CardView) -> bool: return view.card.id == MOVES[turn])]
		_show_page(page, not stays)
		if stays:
			return
		await _next
	hide()


func _show_page(page: Array, has_next: bool) -> void:
	_house = page[1]
	$Panel/Box/Title.text = page[0]
	$Panel/Box/Title.add_theme_color_override("font_color", Palette.HOUSES[_house].lightened(0.2))
	$Panel/Box/Text.text = page[2].format({"Click": "Tap" if DisplaySettings.on_phone else "Click"})
	$Panel/Box/Next.visible = has_next
	show()
	_panel.queue_redraw()
	_panel.modulate.a = 0.0
	create_tween().tween_property(_panel, "modulate:a", 1.0, 0.25)
	if has_next:
		$Panel/Box/Next.grab_focus()


## For playing another card than the one this turn is about.
func nudge() -> void:
	Sounds.play("click")
	var tween := create_tween()
	for x: float in [14, -14, 8, -8, 0]:
		tween.tween_property($Panel/Box, "position:x", 40.0 + x, 0.05)


func _process(_delta: float) -> void:
	if visible:
		queue_redraw()


## A frame around what the text is about.
func _draw() -> void:
	if _pointing_at == null or (_pointing_at is CardView and not is_instance_valid(_pointing_at)):
		return
	var pulse := 0.5 + 0.5 * sin(Time.get_ticks_msec() / 200.0)
	var area: Rect2
	if _pointing_at is CardView:
		draw_set_transform(_pointing_at.position, _pointing_at.rotation)
		var size: Vector2 = CardView.SIZE * _pointing_at.scale.abs()
		area = Rect2(-size / 2, size)
	else:
		area = _pointing_at
	draw_rect(area.grow(8 + 6 * pulse), Color(Palette.LIGHT, 0.55 + 0.45 * pulse), false, 5.0)
