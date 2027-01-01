class_name LimitPicker
extends HBoxContainer
## A row of limits to play to. Starts on the usual one for the number of players.

signal changed

## The same for every mode and number of players.
const LIMITS: Array[int] = [21, 23, 27, 29, 31, 37, 41, 43, 47, 53]

# What was picked for each mode, until the game closes. 0 is the usual limit.
static var _picked := {}

var mode := "":
	set(value):
		mode = value
		_update()

var _group := ButtonGroup.new()


## The picked limit, or the usual one for this many players.
func limit_for(count: int) -> int:
	var limit: int = _picked.get(mode, 0)
	return limit if limit > 0 else Rules.DEFAULT_LIMITS[count]


func _ready() -> void:
	for limit: int in [0] + LIMITS:
		var button: Button = $Example.duplicate()
		button.text = str(limit) if limit > 0 else "Usual"
		button.size_flags_stretch_ratio = 1.0 if limit > 0 else 1.6
		button.button_group = _group
		button.set_meta("limit", limit)
		button.show()
		button.pressed.connect(_pick.bind(limit))
		add_child(button)
	_update()


func _pick(limit: int) -> void:
	Sounds.play("click")
	_picked[mode] = limit
	changed.emit()


func _update() -> void:
	for button in _group.get_buttons():
		button.set_pressed_no_signal(button.get_meta("limit") == _picked.get(mode, 0))
