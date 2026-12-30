class_name LimitPicker
extends HBoxContainer
## A row of limits to play to. Starts on the usual one for the number of players.

signal changed

## The web version's limits, plus 31, the usual one for four players.
const LIMITS: Array[int] = [19, 21, 23, 27, 29, 31, 33, 37, 39]
## The lowest limit for each number of players. Below it, a typical match takes
## more than twice as long as usual, measured with rules/scripts/measure.js.
const LOWEST := {2: 19, 3: 21, 4: 27}

# What was picked for each mode, until the game closes. 0 is the usual limit.
static var _picked := {}

var mode := "":
	set(value):
		mode = value
		_update()

## Hides the limits that are too slow for this many players. Leave it at 2 when
## the number isn't known yet: limit_for() then replaces them.
var player_count := 2:
	set(value):
		player_count = value
		_update()

var _group := ButtonGroup.new()


## Describes the limit that a match with this many players would get.
func describe(count: int) -> String:
	var text := "Limit %d" % limit_for(count)
	var picked: int = _picked.get(mode, 0)
	return text if _allows(picked, count) else text + " (%d is too slow)" % picked


## The picked limit, or the usual one if that is picked or would be too slow.
func limit_for(count: int) -> int:
	var limit: int = _picked.get(mode, 0)
	return limit if limit > 0 and _allows(limit, count) else Rules.DEFAULT_LIMITS[count]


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


func _allows(limit: int, count: int) -> bool:
	return limit == 0 or limit >= LOWEST[count]


func _update() -> void:
	var picked: int = _picked.get(mode, 0)
	var shown := picked if _allows(picked, player_count) else 0
	for button in _group.get_buttons():
		button.visible = _allows(button.get_meta("limit"), player_count)
		button.set_pressed_no_signal(button.get_meta("limit") == shown)
