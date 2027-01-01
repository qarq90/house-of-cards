class_name VolumeRow
extends Range
## One volume on the settings page: ten blocks to click or drag over. The left
## and right arrow keys change it too. It looks like a MenuCard.

const BLOCKS := 10
const GAP := 6.0

## Heard after changing the volume of each group.
const SAMPLES := {
	"all": "card", "cards": "card", "specials": "echo", "match": "points", "buttons": "click"}

@export var group := "all" ## see Sounds.GROUPS
@export var house := "" ## empty for no house: light gray
@export var title := ""
@export var help := ""

var _growth := 0.0:
	set(value):
		_growth = value
		queue_redraw()
var _tween: Tween
var _hovered := false
var _dragging := false


func _ready() -> void:
	$Title.text = title
	refresh()
	value_changed.connect(_on_value_changed)
	focus_entered.connect(_grow)
	focus_exited.connect(_grow)
	mouse_entered.connect(_hover.bind(true))
	mouse_exited.connect(_hover.bind(false))
	visibility_changed.connect(func() -> void: _dragging = false)


## Shows the volume as it is now, without playing it. Large text needs a
## shorter explanation.
func refresh() -> void:
	set_value_no_signal(Sounds.volume(group))
	$Percent.text = "%d%%" % value
	$Help.text = get_meta("large_help", help) if DisplaySettings.zoom > 100 or DisplaySettings.on_phone else help
	queue_redraw()


func _on_value_changed(_value: float) -> void:
	Sounds.set_volume(group, int(value))
	Sounds.play(SAMPLES[group])
	refresh()


func _hover(on: bool) -> void:
	_hovered = on
	_grow()


func _grow() -> void:
	if _tween:
		_tween.kill()
	_tween = create_tween().set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)
	_tween.tween_property(self, "_growth", 1.0 if _hovered or has_focus() else 0.0, 0.18)


func _gui_input(event: InputEvent) -> void:
	if event is InputEventMouseButton and event.button_index == MOUSE_BUTTON_LEFT:
		# A bit wider than the blocks, so that 0 is easy to hit.
		_dragging = event.pressed and $Bar.get_rect().grow(24).has_point(event.position)
		if _dragging:
			_set_from(event.position.x)
	elif event is InputEventMouseMotion and _dragging:
		_set_from(event.position.x)
	elif event.is_action_pressed("ui_left", true):
		value -= step
		accept_event()
	elif event.is_action_pressed("ui_right", true):
		value += step
		accept_event()


## The block under the mouse is the last one that lights up.
func _set_from(x: float) -> void:
	value = ceilf((x - $Bar.position.x) / $Bar.size.x * BLOCKS) * step


func _draw() -> void:
	draw_rect(Rect2(Vector2.ZERO, size), Palette.CARD.lerp(Palette.DIM, _growth * 0.6))
	var color: Color = Palette.HOUSES.get(house, Palette.LIGHT)
	MenuCard.draw_corners(
		self, size.y * lerpf(MenuCard.NORMAL, MenuCard.ACTIVE, _growth), color)
	var bar: Rect2 = $Bar.get_rect()
	var width := bar.size.x / BLOCKS
	var off := Palette.DIM.lerp(Palette.LIGHT, _growth * 0.2)
	for i in BLOCKS:
		draw_rect(
			Rect2(bar.position + Vector2(i * width + GAP / 2, 0), Vector2(width - GAP, bar.size.y)),
			color if value >= (i + 1) * step else off)
