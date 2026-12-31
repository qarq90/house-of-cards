class_name RulePictures
## Builds the pictures for the How to Play page out of the real cards, piles and
## ring. The sums in them come from Rules, so an example can't be wrong.

const CARD_SCALE := 0.35
const RING_SCALE := 0.5


## Parts next to each other.
static func row(parts: Array) -> HBoxContainer:
	var row := HBoxContainer.new()
	row.alignment = BoxContainer.ALIGNMENT_CENTER
	row.add_theme_constant_override("separation", 30)
	# Give the drawings one height, so that they line up whatever is under them.
	var height := 0.0
	for part: Control in parts:
		height = maxf(height, part.get_meta("height", 0.0))
	for part: Control in parts:
		if part.has_meta("view"):
			part.get_child(0).custom_minimum_size.y = height
			part.get_meta("view").position.y = height / 2
		elif part.has_meta("symbol"):
			part.custom_minimum_size.y = height
		row.add_child(part)
	return row


## Plays cards by the real rules and shows every step. The first card of
## "before" starts the round, and the rest of "before" is not shown.
static func example(before: Array, plays: Array, limit := 21) -> Array:
	var state := Rules.create_game({"players": ["a", "b"], "limit": limit, "seed": 1})
	var first := card_by_id(before[0])
	state.discard = [first]
	state.sum = first.value
	state.last_number = first.value if first.type == "number" else -1
	var ticks := []
	_color_ticks(ticks, state.sum, first.house)
	var parts := []
	for i in range(1, before.size() + plays.size()):
		if i == before.size():
			parts.append(ring(limit, ticks, state.sum, "Sum %d" % state.sum))
		var id: String = before[i] if i < before.size() else plays[i - before.size()]
		var card := card_by_id(id)
		var was: int = state.sum
		var was_mirrored: int = state.mirrored
		var events := _play(state, card)
		if i < before.size():
			_color_ticks(ticks, state.sum, card.house)
			continue
		var sum := was
		var multiplier := 1
		var mirrored := -1
		var cancelled := ""
		var result := ""
		for event: Dictionary in events:
			match event.type:
				"sum":
					sum = event.sum
					multiplier = event.multiplier
					mirrored = event.mirrored
				"shielded":
					cancelled = event.cancelled
				"bust", "limit_hit":
					result = event.type
		_color_ticks(ticks, mini(sum, limit), card.house)
		var effect := "%+d" % (sum - was) if sum != was else "+0"
		if mirrored >= 0:
			effect = "Next card = %d" % mirrored
		elif multiplier > 1:
			effect = "Next number ×%d" % multiplier
		elif cancelled == "echo":
			effect = "Cancels the Echo"
		elif cancelled == "mirror":
			effect = "Cancels the Mirror"
		elif card.name == "mirror" and was_mirrored >= 0:
			effect = "Cancels the Mirror"
		parts.append(card_part(id, effect.replace("-", "−")))
		if i == before.size() + plays.size() - 1 or result != "":
			parts.append(symbol("="))
			var caption := "Sum %d" % sum
			if result == "bust":
				caption = "%d: bust!" % sum
			elif result == "limit_hit":
				caption = "%d: the limit!" % sum
			parts.append(ring(limit, ticks, sum, caption, result == "bust"))
			if result != "":
				break
	return parts


static func card(id: String, scale := CARD_SCALE) -> CardView:
	var view: CardView = preload("res://match/card_view.tscn").instantiate()
	view.scale = Vector2.ONE * scale
	if id == "back":
		view.ready.connect(func() -> void: view.setup({}, false))
	else:
		view.ready.connect(func() -> void: view.setup(card_by_id(id), true))
	return view


static func card_part(id: String, caption := "") -> Control:
	return _part(card(id), CardView.SIZE * CARD_SCALE, caption)


## What happens when one special card is played right after another, with the
## sum at 5. Shows both cards, then the result by the real rules.
static func clash(first: String, second: String, text: String) -> Control:
	var state := Rules.create_game({"players": ["a", "b"], "limit": 21, "seed": 1})
	state.sum = 5
	state.last_number = 5
	_play(state, card_by_id(first))
	var before: int = state.sum
	var multiplier: int = state.multiplier
	var mirrored: int = state.mirrored
	_play(state, card_by_id(second))
	# A round that ends keeps its last sum until the next one starts.
	var result := "Sum %d → %d" % [before, state.sum] if state.sum != before else "Sum stays %d" % before
	if state.phase != "play":
		result = "%d: the limit!" % state.sum
	elif state.mirrored >= 0:
		result = "Next card = %d" % state.mirrored
	elif state.multiplier > 1:
		result = "Next number ×%d" % state.multiplier
	elif multiplier > 1 and state.sum == before:
		result = "Next number back to ×1"
	elif mirrored >= 0 and state.sum == before:
		result = "Mirror cancelled"
	var cards := Node2D.new()
	for i in 2:
		var view: CardView = preload("res://match/card_view.tscn").instantiate()
		view.scale = Vector2.ONE * CARD_SCALE * 0.8
		view.position = Vector2(-44 + 88 * i, -16 + 32 * i)
		view.rotation = -0.08 + 0.16 * i
		view.ready.connect(view.setup.bind(card_by_id([first, second][i]), true))
		cards.add_child(view)
	var names: Array = [first, second].map(func(id: String) -> String:
		return card_by_id(id).name.capitalize())
	var part := _part(cards, CardView.SIZE * CARD_SCALE * 0.8 + Vector2(104, 58), "%s on %s" % [names[1], names[0]])
	part.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	part.custom_minimum_size.x = 270
	part.set_meta("wide", true)
	var help := _label(text, 24)
	help.remove_meta("same_size") # the only one that can wrap
	help.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	help.modulate.a = 0.75
	part.add_child(help)
	var outcome := _label(result, 28)
	outcome.add_theme_color_override("font_color", Palette.HOUSES[card_by_id(second).house].lightened(0.3))
	part.add_child(outcome)
	part.move_child(outcome, 2)
	return part


static func pile(count: int, caption := "") -> Control:
	var deck := DeckPile.new()
	deck.card_scale = CARD_SCALE
	deck.caption = "cards"
	deck.ready.connect(func() -> void: deck.count = count)
	var part := _part(deck, CardView.SIZE * CARD_SCALE + Vector2(24, 0), caption)
	part.add_theme_constant_override("separation", 56) # room for the pile's own count
	return part


## A few face-down cards on top of each other, for the ones you have to draw.
static func fan(count: int, caption := "") -> Control:
	var cards := Node2D.new()
	for i in count:
		var view: CardView = preload("res://match/card_view.tscn").instantiate()
		view.scale = Vector2.ONE * CARD_SCALE * 0.8
		view.position.x = (i - (count - 1) / 2.0) * 48
		cards.add_child(view)
	var size := CardView.SIZE * CARD_SCALE * 0.8 + Vector2((count - 1) * 48, 0)
	return _part(cards, size, caption)


static func ring(
		limit: int, ticks: Array, sum: int, caption := "", bust := false,
		preview := -1) -> Control:
	var view := LimitRing.new()
	view.limit = limit
	view.scale = Vector2.ONE * RING_SCALE
	view._ticks.assign(ticks)
	view._shown = ticks.size()
	view.bust = bust
	view.preview_sum = preview
	var part := _part(view, Vector2.ONE * 264, caption)
	var number := _label(str(sum), 80)
	number.set_anchors_preset(Control.PRESET_FULL_RECT)
	number.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	if bust:
		number.modulate = Palette.BUST
	part.get_child(0).add_child(number)
	return part


## A ring filled by these cards, without showing them.
static func ring_of(cards: Array, limit: int, caption := "", preview := -1) -> Control:
	var ticks := []
	for id: String in cards:
		var card := card_by_id(id)
		_color_ticks(ticks, ticks.size() + card.value, card.house)
	return ring(limit, ticks, ticks.size(), caption, false, preview)


static func icon(path: String, caption := "", size := 150.0) -> Control:
	var view := Sprite2D.new()
	view.texture = load("res://assets/icons/%s.png" % path)
	view.scale = Vector2.ONE * size / maxf(view.texture.get_width(), view.texture.get_height())
	return _part(view, Vector2.ONE * size, caption)


static func symbol(text: String) -> Control:
	var label := _label(text, 70)
	label.size_flags_vertical = Control.SIZE_SHRINK_BEGIN
	label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	label.set_meta("symbol", true)
	label.modulate.a = 0.7
	return label


static func card_by_id(id: String) -> Dictionary:
	return Cards.create_deck().filter(
		func(card: Dictionary) -> bool: return card.id == id)[0]


static func _play(state: Dictionary, card: Dictionary) -> Array:
	state.current = 0
	state.players[0].hand[0] = card
	return Rules.apply_action(state, {"type": "play", "player": "a", "card_id": card.id})


static func _color_ticks(ticks: Array, count: int, house: String) -> void:
	while ticks.size() < count:
		ticks.append(Palette.HOUSES[house])
	ticks.resize(count)


## Something drawn around its middle, with a caption under it.
static func _part(view: Node2D, size: Vector2, caption: String) -> VBoxContainer:
	var column := VBoxContainer.new()
	column.size_flags_vertical = Control.SIZE_SHRINK_BEGIN
	column.set_meta("view", view)
	column.set_meta("height", size.y)
	column.add_theme_constant_override("separation", 14)
	var space := Control.new()
	space.custom_minimum_size = size
	space.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	space.mouse_filter = Control.MOUSE_FILTER_IGNORE
	view.position = size / 2
	space.add_child(view)
	column.add_child(space)
	if caption != "":
		column.add_child(_label(caption, 28))
	return column


static func _label(text: String, size: int) -> Label:
	var label := Label.new()
	label.text = text
	label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	label.add_theme_font_size_override("font_size", size)
	label.set_meta("same_size", true) # larger ones don't fit next to each other
	return label
