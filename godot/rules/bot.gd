class_name Bot
## A bot that follows the decision tables in misc/bot_choices_*.md, ported from
## rules/src/bot.js. It only uses what a real player can see: its own hand, the
## sum and the cards on the table.


static func choose_action(state: Dictionary) -> Dictionary:
	var hand: Array = Rules.current_player(state).hand
	var player: String = Rules.current_player(state).id
	if state.phase == "reshuffle":
		# The tables don't cover this: swap a hand of plain numbers for a new one.
		var only_numbers := hand.all(func(card: Dictionary) -> bool: return card.type == "number")
		return {"type": "reshuffle", "player": player, "reshuffle": only_numbers}
	var card := choose_card(hand, _visible_table(state))
	return {"type": "play", "player": player, "card_id": card.id}


static func choose_card(hand: Array, table: Dictionary) -> Dictionary:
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


# Both cards are safe to play here.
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
