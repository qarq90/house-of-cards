class_name ChoiceCard
extends MenuCard
## A MenuCard to step through a few choices: click its left arrow or press the
## left key to go back, click anywhere else or press the right key to go on.
## The text between the arrows is its State label.

signal stepped(by: int)

const ARROW := 9.0

var _clicked := false # by the mouse, not with Enter


func _ready() -> void:
	super()
	pressed.connect(func() -> void:
		var x: float = get_local_mouse_position().x - $State.position.x
		var back: bool = _clicked and x > 0 and x < $State.size.x / 4
		_clicked = false
		stepped.emit(-1 if back else 1))


func _gui_input(event: InputEvent) -> void:
	if disabled:
		return
	if event is InputEventMouseButton:
		_clicked = true
	elif event.is_action_pressed("ui_left"):
		stepped.emit(-1)
		accept_event()
	elif event.is_action_pressed("ui_right"):
		stepped.emit(1)
		accept_event()


func _middle() -> Vector2:
	return $State.position + $State.size / 2


func _draw() -> void:
	super()
	for side: float in [-1.0, 1.0]:
		var tip := _middle() + Vector2(side * ($State.size.x / 2 - ARROW), 0)
		draw_polyline(PackedVector2Array([
			tip + Vector2(-side, -1) * ARROW, tip, tip + Vector2(-side, 1) * ARROW]),
			Palette.LIGHT, 3.0, true)
