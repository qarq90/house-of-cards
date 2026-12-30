class_name Bot
## Four bots, each with its own style, ported from rules/src/bot.js. They only
## use what a real player can see: their own hand, the sum and the cards on the
## table.
##
## hedwig       follows the decision tables in misc/bot_choices_*.md
## crookshanks  plays Hallows and other specials at once, and jumps to just
##              below the limit so that the next player is likely to bust
## dobby        plays numbers and saves special cards, and always reshuffles
## trevor       plays the card held longest, and never reshuffles
##
## All of them hit the limit when they can, and avoid busting when they can.

## In the same order as the recorded games.
const STYLES := {
	"hedwig": "Goes by the book",
	"crookshanks": "Pounces early",
	"dobby": "Saves the specials",
	"trevor": "Takes it slow",
}


static func choose_action(state: Dictionary, bot := "hedwig") -> Dictionary:
	var hand: Array = Rules.current_player(state).hand
	var player: String = Rules.current_player(state).id
	if state.phase == "reshuffle":
		return {"type": "reshuffle", "player": player, "reshuffle": _wants_reshuffle(hand, bot)}
	var card := choose_card(hand, _visible_table(state), bot)
	return {"type": "play", "player": player, "card_id": card.id}


## The first card in the hand is the one held longest.
static func choose_card(hand: Array, table: Dictionary, bot := "hedwig") -> Dictionary:
	var a: Dictionary = hand[0]
	if hand.size() < 2:
		return a
	var b: Dictionary = hand[1]
	var sum_a := Rules.sum_after(a, table)
	var sum_b := Rules.sum_after(b, table)

	# Hallows beats any other special, but is kept while a number is safe.
	if a.name == "hallows" or b.name == "hallows":
		var other := b if a.name == "hallows" else a
		var hallows := a if a.name == "hallows" else b
		if bot == "crookshanks":
			return hallows
		var safe: bool = Rules.sum_after(other, table) <= table.limit
		return other if other.type == "number" and safe else hallows

	if sum_a == table.limit:
		return a
	if sum_b == table.limit:
		return b

	# Never bust when the other card is safe; if both bust, take the smaller
	# penalty.
	var bust_a: bool = sum_a > table.limit
	var bust_b: bool = sum_b > table.limit
	if bust_a and bust_b:
		return a if _penalty(a, table) <= _penalty(b, table) else b
	if bust_a:
		return b
	if bust_b:
		return a

	match bot:
		"crookshanks":
			return _pounce(a, b, table)
		"dobby":
			return _save_specials(a, b, table)
		"trevor":
			return _take_it_slow(a, b, table)
	return _follow_tables(a, b, table)


static func _wants_reshuffle(hand: Array, bot: String) -> bool:
	if bot == "dobby":
		return true
	if bot == "trevor":
		return false
	# The tables don't cover this: swap a hand of plain numbers for a new one.
	return hand.all(func(card: Dictionary) -> bool: return card.type == "number")


# In all of these, both cards are safe to play.

static func _pounce(a: Dictionary, b: Dictionary, table: Dictionary) -> Dictionary:
	# Within 8 of the limit, the next player is likely to bust.
	var sum_a := Rules.sum_after(a, table)
	var sum_b := Rules.sum_after(b, table)
	if maxi(sum_a, sum_b) > table.limit - 9:
		return a if sum_a >= sum_b else b
	if a.type == b.type:
		return _follow_tables(a, b, table)
	return a if a.type == "special" else b


static func _save_specials(a: Dictionary, b: Dictionary, table: Dictionary) -> Dictionary:
	if a.type == b.type:
		return _follow_tables(a, b, table)
	return a if a.type == "number" else b


static func _take_it_slow(a: Dictionary, b: Dictionary, table: Dictionary) -> Dictionary:
	# Except that a much higher number is worth the hurry.
	if a.type == "number" and b.type == "number" and absi(a.value - b.value) > 3:
		return _follow_tables(a, b, table)
	return a


static func _follow_tables(a: Dictionary, b: Dictionary, table: Dictionary) -> Dictionary:
	if a.type == "number" and b.type == "number":
		return a if a.value >= b.value else b
	if a.type == "special" and b.type == "special":
		return _choose_special(a, b, table)
	if a.type == "number":
		return _choose_number_or_special(a, b, table)
	return _choose_number_or_special(b, a, table)


static func _visible_table(state: Dictionary) -> Dictionary:
	return {
		"sum": state.sum,
		"limit": state.limit,
		"multiplier": state.multiplier,
		"last_number": state.last_number,
		# The first discard is the starting card, which nobody played.
		"previous": state.discard.back().name if state.discard.size() > 1 else "",
	}


static func _choose_number_or_special(
		number: Dictionary, special: Dictionary, table: Dictionary) -> Dictionary:
	if table.multiplier > 1:
		return number # make use of the Echo
	match special.name:
		"swap", "echo":
			return special
		"shield":
			return number if table.previous == "shield" else special
	return number # Mirror is kept for when the number would bust


static func _choose_special(a: Dictionary, b: Dictionary, table: Dictionary) -> Dictionary:
	var names := [a.name, b.name]
	if "shield" in names and "swap" in names:
		return a if a.name == "swap" else b
	if "echo" in names and "shield" not in names and a.name != b.name:
		# Echo with Mirror or Swap: don't stack Echoes.
		if table.multiplier > 1:
			return b if a.name == "echo" else a
		if "mirror" in names and table.last_number < 0:
			return a if a.name == "echo" else b
	# Don't repeat a Mirror that was just played.
	if "mirror" in names and "shield" not in names and table.previous == "mirror":
		return b if a.name == "mirror" else a
	var rank_a := Cards.SPECIAL_PRIORITY.find(a.name)
	var rank_b := Cards.SPECIAL_PRIORITY.find(b.name)
	return a if rank_a <= rank_b else b


static func _penalty(card: Dictionary, table: Dictionary) -> int:
	return maxi(table.last_number, 0) if card.name == "mirror" else card.value
