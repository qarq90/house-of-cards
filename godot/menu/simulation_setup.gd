class_name SimulationSetup
extends Control
## Picks two to four bots and the limit for a simulation.

signal chosen(bots: Array, limit: int)

const BOTS: Array[String] = ["hedwig", "crookshanks", "dobby", "trevor"]
## The web version's limits, plus 31, the usual one for four players.
const LIMITS: Array[int] = [19, 21, 23, 27, 29, 31, 33, 37, 39]

# Remembered until the game closes.
static var _picked: Array[String] = ["hedwig", "crookshanks"]
static var _limit := 0 ## 0 until you pick one: it then follows the number of bots

var _limit_group := ButtonGroup.new()


func _ready() -> void:
	for id in BOTS:
		var tile: Button = $Bots.get_node(id.capitalize())
		tile.get_node("Icon").texture = Seat.icon_for(id)
		tile.button_pressed = id in _picked
		tile.toggled.connect(_pick_bot.bind(id))
	for limit in LIMITS:
		var button: Button = $Limits/Example.duplicate()
		button.text = str(limit)
		button.button_group = _limit_group
		button.show()
		button.pressed.connect(_pick_limit.bind(limit))
		$Limits.add_child(button)
	$Start.pressed.connect(func() -> void: chosen.emit(_picked.duplicate(), current_limit()))
	_update()


func open() -> void:
	show()
	$Bots/Hedwig.grab_focus()


func current_limit() -> int:
	return _limit if _limit > 0 else Rules.DEFAULT_LIMITS[maxi(_picked.size(), 2)]


func _pick_bot(on: bool, id: String) -> void:
	Sounds.play("click")
	# Always in the same order, so they sit in the same order.
	_picked = BOTS.filter(func(bot: String) -> bool:
		return on if bot == id else bot in _picked)
	_update()


func _pick_limit(limit: int) -> void:
	Sounds.play("click")
	_limit = limit
	_update()


func _update() -> void:
	for id in BOTS:
		var tile: Button = $Bots.get_node(id.capitalize())
		for part: Control in [tile.get_node("Icon"), tile.get_node("Name")]:
			part.modulate.a = 1.0 if id in _picked else 0.35
	for button in _limit_group.get_buttons():
		button.set_pressed_no_signal(button.text == str(current_limit()))
	$Start.disabled = _picked.size() < 2
	$Prompt.text = "Pick at least two bots" if _picked.size() < 2 else "Who do you want to watch?"
