extends SceneTree
## Replays games recorded from the JavaScript rules and compares every step.
## Run from the godot folder: godot --headless --script res://tests/test_rules.gd


func _init() -> void:
	var games: Array = JSON.parse_string(
		FileAccess.get_file_as_string("res://tests/recorded_games.json"))
	var steps := 0
	var failures := 0
	for i in games.size():
		var error := _replay(games[i])
		steps += games[i].steps.size()
		if error:
			failures += 1
			printerr("Game %d: %s" % [i, error])
	print("%d games, %d steps, %d failures" % [games.size(), steps, failures])
	quit(1 if failures > 0 or steps == 0 else 0)


func _replay(game: Dictionary) -> String:
	var state := Rules.create_game({
		"players": ["a", "b", "c", "d", "e", "f", "g", "h"].slice(0, int(game.count)),
		"limit": int(game.limit),
		"cards_per_player": int(game.cards),
		"seed": int(game.seed),
	})
	if _fingerprint(state, []) != game.start:
		return "different start"
	for i in game.steps.size():
		var step: Array = game.steps[i]
		for j in Bot.STYLES.size():
			var id: String = Bot.STYLES.keys()[j]
			var bot := Bot.choose_action(state, id)
			if bot.get("card_id", bot.get("reshuffle")) != step[1][j]:
				return "step %d: %s chose %s, expected %s" % [i, id, bot, step[1][j]]
		var action := {"type": state.phase, "player": Rules.current_player(state).id}
		action["card_id" if state.phase == "play" else "reshuffle"] = step[0]
		var events := Rules.apply_action(state, action)
		if _fingerprint(state, events) != step[2]:
			return "step %d: different result after %s" % [i, action]
	return ""


func _fingerprint(state: Dictionary, events: Array) -> String:
	var parts := [
		state.rng, state.phase, state.round, state.sum, state.multiplier,
		state.last_number, state.mirrored, state.current,
		_ids(state.leftover), _ids(state.discard), ",".join(state.rankings),
	]
	for player in state.players:
		parts.append("%s:%s:%s" % [player.id, _ids(player.hand), _ids(player.deck)])
	parts.append_array(events.map(_describe))
	return "|".join(parts.map(func(part: Variant) -> String: return str(part))) \
		.sha256_text().left(12)


func _describe(event: Dictionary) -> String:
	var detail := ""
	match event.type:
		"played":
			detail = event.card.id
		"shielded":
			detail = event.cancelled
		"swapped":
			detail = _ids([event.from_hand, event.from_deck])
		"sum":
			detail = "%dx%d=%d" % [event.sum, event.multiplier, event.mirrored]
		"penalty":
			detail = "%d%s" % [event.count, " full" if event.full else ""]
		"drew":
			detail = _ids(event.cards)
		"finished":
			detail = str(event.place)
		"game_over":
			detail = ",".join(event.rankings)
		"round_started":
			detail = "%d,%s,%d" % [event.round, event.card.get("id", ""), event.sum]
	return "%s:%s:%s" % [event.type, event.get("player", ""), detail]


func _ids(cards: Array) -> String:
	return ",".join(cards.map(func(card: Dictionary) -> String: return card.id))
