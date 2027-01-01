class_name Rules
## House of Cards rules, ported from rules/src/game.js. No graphics or input.
##
##     var state := Rules.create_game({"players": ["me", "hedwig"]})
##     var events := Rules.apply_action(state, Rules.legal_actions(state)[0])
##
## State is a plain Dictionary that apply_action changes in place. Events
## describe what happened, in order, for the scene to animate. In every pile,
## index 0 is the top. The tests check this against games recorded from the
## JavaScript version, so change both together.

const HAND_SIZE := 2
const LIMIT_DRAW := 2
const MAX_DEALT := 59
## Nobody can hold more than this many times the cards they were dealt, hand
## and deck together: 20 cards in a game with four.
const MAX_CARDS_FACTOR := 2
## For each number of players. One deck has to do for everyone, so bigger games
## deal fewer cards.
const DEFAULT_LIMITS := {2: 21, 3: 23, 4: 31, 5: 47, 6: 53, 7: 53, 8: 53}
const DEFAULT_CARDS := {2: 10, 3: 10, 4: 10, 5: 9, 6: 8, 7: 7, 8: 6}


## Options: players (required), limit, cards_per_player, first_player, seed.
## Returns an empty Dictionary if the options are invalid.
static func create_game(options: Dictionary) -> Dictionary:
	var ids: Array = options.players
	var count := ids.size()
	if not DEFAULT_LIMITS.has(count):
		return _invalid("House of Cards needs 2 to 8 players")
	for id in ids:
		if ids.count(id) > 1:
			return _invalid("Player ids must be unique")

	var limit: int = options.get("limit", DEFAULT_LIMITS[count])
	var cards_per_player: int = options.get("cards_per_player", DEFAULT_CARDS[count])
	# A starting card can be a 9, so the limit has to be above that.
	if limit < 10:
		return _invalid("Limit must be at least 10")
	if cards_per_player < HAND_SIZE or cards_per_player * count > MAX_DEALT:
		return _invalid("Each player needs 2 cards or more, and at most 59 can be dealt")
	if options.has("first_player") and options.first_player not in ids:
		return _invalid("Unknown first player")

	var state := {
		"limit": limit,
		"max_cards": cards_per_player * MAX_CARDS_FACTOR,
		"rng": int(options.get("seed", randi())) & 0xffffffff,
		"phase": "play", # "play", "reshuffle" or "over"
		"round": 0,
		"sum": 0,
		"multiplier": 1, # doubled by each Echo
		"last_number": -1, # what the last number counted as, for Mirror; -1 for none
		"mirrored": -1, # what a waiting Mirror makes the next card count as, -1 for none
		"current": 0,
		"players": [],
		"leftover": Cards.create_deck(),
		"discard": [],
		"rankings": [],
	}
	_shuffle(state, state.leftover)
	for id in ids:
		var hand := _take(state.leftover, HAND_SIZE)
		var deck := _take(state.leftover, cards_per_player - HAND_SIZE)
		state.players.append({"id": id, "hand": hand, "deck": deck})
	if options.has("first_player"):
		state.current = ids.find(options.first_player)
	else:
		state.current = _random_int(state, count)
	_start_round(state, [])
	return state


static func current_player(state: Dictionary) -> Dictionary:
	return state.players[state.current]


static func legal_actions(state: Dictionary) -> Array:
	var player := current_player(state)
	if state.phase == "play":
		return player.hand.map(func(card: Dictionary) -> Dictionary:
			return {"type": "play", "player": player.id, "card_id": card.id})
	if state.phase == "reshuffle":
		return [true, false].map(func(reshuffle: bool) -> Dictionary:
			return {"type": "reshuffle", "player": player.id, "reshuffle": reshuffle})
	return []


## Returns the events, or an empty Array if the action isn't legal.
static func apply_action(state: Dictionary, action: Dictionary) -> Array:
	if action not in legal_actions(state):
		push_error("Illegal action: %s" % action)
		return []
	var events := []
	if action.type == "play":
		_play_card(state, action.card_id, events)
	else:
		_resolve_reshuffle(state, action.reshuffle, events)
	return events


static func is_finished(player: Dictionary) -> bool:
	return player.hand.is_empty() and player.deck.is_empty()


## What the sum would become if this card were played now.
static func sum_after(card: Dictionary, table: Dictionary) -> int:
	if card.name == "hallows":
		return table.limit
	if card.name == "shield" or card.name == "mirror":
		return table.sum
	return table.sum + counts_as(card, table) * table.multiplier


## A waiting Mirror decides what the next card counts as.
static func counts_as(card: Dictionary, table: Dictionary) -> int:
	return table.mirrored if table.mirrored >= 0 else card.value


static func _play_card(state: Dictionary, card_id: String, events: Array) -> void:
	var player := current_player(state)
	var index: int = player.hand.find_custom(
		func(held: Dictionary) -> bool: return held.id == card_id)
	var card: Dictionary = player.hand.pop_at(index)
	state.discard.append(card)
	events.append({"type": "played", "player": player.id, "card": card})

	var number := counts_as(card, state)
	match card.name:
		"hallows":
			state.sum = state.limit
			state.multiplier = 1
			state.mirrored = -1
		"shield":
			var cancelled := ""
			if state.multiplier > 1:
				cancelled = "echo"
			elif state.mirrored >= 0:
				cancelled = "mirror"
			state.multiplier = 1
			state.mirrored = -1
			events.append({"type": "shielded", "player": player.id, "cancelled": cancelled})
		"mirror":
			# It uses up any Echo. Two Mirrors cancel each other. With no number
			# yet, there is nothing to copy.
			state.multiplier = 1
			state.mirrored = state.last_number if state.mirrored < 0 else -1
		_:
			# On a Mirror, even an Echo or a Swap turns into the number, and
			# loses its effect.
			if card.type == "number" or state.mirrored >= 0:
				state.sum += number * state.multiplier
				state.multiplier = 1
				state.mirrored = -1
				state.last_number = number
			elif card.name == "echo":
				state.multiplier *= 2
			else:
				_swap_with_deck(player, events)
	events.append({
		"type": "sum",
		"sum": state.sum,
		"multiplier": state.multiplier,
		"mirrored": state.mirrored,
	})

	if state.sum >= state.limit:
		_end_round(state, player, number, events)
		return
	_refill_hand(player, events)
	_finish_if_empty(state, player, events)
	if state.phase != "over":
		_advance_turn(state)


static func _swap_with_deck(player: Dictionary, events: Array) -> void:
	if player.hand.is_empty() or player.deck.is_empty():
		return
	var from_hand: Dictionary = player.hand.pop_back()
	var from_deck: Dictionary = player.deck.pop_front()
	player.hand.append(from_deck)
	player.deck.append(from_hand)
	events.append({
		"type": "swapped",
		"player": player.id,
		"from_hand": from_hand,
		"from_deck": from_deck,
	})


static func _end_round(state: Dictionary, player: Dictionary, penalty: int, events: Array) -> void:
	var bust: bool = state.sum > state.limit
	events.append({"type": "bust" if bust else "limit_hit", "player": player.id})

	# The round's cards go under the leftover deck before anyone draws, so a
	# draw can only reach them once the leftover deck itself has run out.
	state.leftover.append_array(state.discard)
	state.discard = []

	if bust:
		_draw_penalty(state, player, penalty, events)
	else:
		for other in state.players:
			if other.id != player.id and not is_finished(other):
				_draw_penalty(state, other, LIMIT_DRAW, events)

	_finish_if_empty(state, player, events)
	if state.phase == "over":
		return
	if is_finished(player):
		_advance_turn(state)
		_start_round(state, events)
	elif player.deck.is_empty():
		_start_round(state, events) # nothing to reshuffle
	else:
		state.phase = "reshuffle"


static func _resolve_reshuffle(state: Dictionary, reshuffle: bool, events: Array) -> void:
	var player := current_player(state)
	if reshuffle:
		player.deck.append_array(player.hand)
		player.hand = []
		_shuffle(state, player.deck)
		events.append({"type": "reshuffled", "player": player.id})
	_refill_hand(player, events)
	state.phase = "play"
	_start_round(state, events)


static func _start_round(state: Dictionary, events: Array) -> void:
	# Penalties can empty the leftover deck; the round then starts at 0.
	var index := _random_int(state, state.leftover.size())
	var card := {}
	if not state.leftover.is_empty():
		card = state.leftover.pop_at(index)
		state.discard.append(card)
	state.round += 1
	# A special starting card counts as 0 and has no effect.
	state.sum = card.get("value", 0)
	state.last_number = card.value if card.get("type") == "number" else -1
	state.multiplier = 1
	state.mirrored = -1
	events.append({
		"type": "round_started",
		"round": state.round,
		"card": card,
		"sum": state.sum,
		"player": current_player(state).id,
	})


static func _draw_penalty(state: Dictionary, player: Dictionary, count: int, events: Array) -> void:
	var room := maxi(0, state.max_cards - player.hand.size() - player.deck.size())
	var cards := _take(state.leftover, mini(count, room))
	player.deck.append_array(cards)
	events.append({
		"type": "penalty",
		"player": player.id,
		"count": cards.size(),
		"full": count > room, # the maximum spared them some cards
	})


static func _refill_hand(player: Dictionary, events: Array) -> void:
	var cards := _take(player.deck, maxi(0, HAND_SIZE - player.hand.size()))
	if cards.is_empty():
		return
	player.hand.append_array(cards)
	events.append({"type": "drew", "player": player.id, "cards": cards})


static func _finish_if_empty(state: Dictionary, player: Dictionary, events: Array) -> void:
	if not is_finished(player):
		return
	state.rankings.append(player.id)
	events.append({"type": "finished", "player": player.id, "place": state.rankings.size()})
	var remaining: Array = state.players.filter(
		func(other: Dictionary) -> bool: return not is_finished(other))
	if remaining.size() == 1:
		state.rankings.append(remaining[0].id)
		state.phase = "over"
		events.append({"type": "game_over", "rankings": state.rankings.duplicate()})


static func _advance_turn(state: Dictionary) -> void:
	state.current = (state.current + 1) % state.players.size()
	while is_finished(current_player(state)):
		state.current = (state.current + 1) % state.players.size()


## Removes up to count cards from the top of a pile and returns them.
static func _take(pile: Array, count: int) -> Array:
	var cards := pile.slice(0, count)
	for i in cards.size():
		pile.pop_front()
	return cards


static func _invalid(message: String) -> Dictionary:
	push_error(message)
	return {}


# Seeded randomness (mulberry32), giving the same numbers as the JavaScript
# version. The seed lives in the state, so a game can be replayed exactly.
static func _random_int(state: Dictionary, below: int) -> int:
	const MASK := 0xffffffff
	state.rng = (state.rng + 0x6d2b79f5) & MASK
	var t: int = state.rng
	t = ((t ^ (t >> 15)) * (t | 1)) & MASK
	t ^= (t + (((t ^ (t >> 7)) * (t | 61)) & MASK)) & MASK
	return floori(((t ^ (t >> 14)) & MASK) / 4294967296.0 * below)


static func _shuffle(state: Dictionary, cards: Array) -> void:
	for i in range(cards.size() - 1, 0, -1):
		var j := _random_int(state, i + 1)
		var swapped: Dictionary = cards[i]
		cards[i] = cards[j]
		cards[j] = swapped
