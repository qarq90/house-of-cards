class_name SimulationSetup
extends Control
## Picks two to four bots and the limit for a simulation.

signal chosen(bots: Array, limit: int)

const BOTS: Array[String] = ["hedwig", "crookshanks", "dobby", "trevor"]
# Remembered until the game closes.
static var _picked: Array[String] = ["hedwig", "crookshanks"]


func _ready() -> void:
	for id in BOTS:
		var tile: Button = $Bots.get_node(id.capitalize())
		tile.get_node("Icon").texture = Seat.icon_for(id)
		tile.get_node("Style").text = Bot.STYLES[id]
		tile.button_pressed = id in _picked
		tile.toggled.connect(_pick_bot.bind(id))
	$LimitPicker.mode = "simulation"
	$LimitPicker.changed.connect(_update)
	$Start.pressed.connect(func() -> void:
		chosen.emit(_picked.duplicate(), $LimitPicker.limit_for(_picked.size())))
	_update()


func open() -> void:
	show()
	$Bots/Hedwig.grab_focus()


func _pick_bot(on: bool, id: String) -> void:
	Sounds.play("click")
	# Always in the same order, so they sit in the same order.
	_picked = BOTS.filter(func(bot: String) -> bool:
		return on if bot == id else bot in _picked)
	_update()


func _update() -> void:
	for id in BOTS:
		var tile: Button = $Bots.get_node(id.capitalize())
		for part: Control in tile.get_children():
			part.modulate.a = 1.0 if id in _picked else 0.35
	var enough := _picked.size() >= 2
	$Start.disabled = not enough
	$Prompt.text = "Who do you want to watch?" if enough else "Pick at least two bots"
	$LimitPicker.player_count = maxi(_picked.size(), 2)
	$Summary.text = "Limit %d" % $LimitPicker.limit_for(_picked.size()) if enough else ""
