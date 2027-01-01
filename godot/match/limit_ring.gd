class_name LimitRing
extends Node2D
## A ring with one tick per point of the limit. Each tick takes the colour of
## the house that added it, so the ring shows how the sum was built.

const RADIUS := 200.0
const WIDTH := 30.0
const GAP := 0.018 ## on both sides of a tick, or less if there are many

var limit := 21
var preview_sum := -1: # sum to preview while a card is held or hovered, -1 for none
	set(value):
		preview_sum = value
		queue_redraw()
var bust := false:
	set(value):
		bust = value
		queue_redraw()

var _ticks: Array[Color] = []
var _shown := 0.0
var _fill: Tween
var _ripples: Array[float] = []


func clear() -> void:
	bust = false
	_ticks.clear()
	_set_shown(0.0)


func set_sum(sum: int, color: Color, time := 0.45) -> void:
	while _ticks.size() < sum:
		_ticks.append(color)
	if _fill:
		_fill.kill()
	_fill = create_tween().set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)
	_fill.tween_method(_set_shown, _shown, float(sum), time)
	_fill.tween_callback(func() -> void: _ticks.resize(sum))


## Circles spreading out from the ring, for Echo.
func ripple(count: int) -> void:
	for i in count:
		_ripples.append(0.0)
		var index := _ripples.size() - 1
		var tween := create_tween()
		tween.tween_interval(i * 0.14)
		tween.tween_method(_set_ripple.bind(index), 0.0, 1.0, 0.8)
		if i == count - 1:
			tween.tween_callback(_ripples.clear)


func _set_shown(value: float) -> void:
	_shown = value
	queue_redraw()


func _set_ripple(value: float, index: int) -> void:
	if index < _ripples.size():
		_ripples[index] = value
		queue_redraw()


func _process(_delta: float) -> void:
	if preview_sum >= 0:
		queue_redraw() # the preview pulses


func _draw() -> void:
	var step := TAU / limit
	var gap := minf(GAP, step * 0.17)
	var pulse := 0.7 + 0.25 * sin(Time.get_ticks_msec() / 160.0)
	var preview_busts := preview_sum > limit
	for i in limit:
		var color := Palette.DIM
		if i < _shown and i < _ticks.size():
			color = Palette.DIM.lerp(_ticks[i], clampf(_shown - i, 0.0, 1.0))
			if preview_sum >= 0 and i >= preview_sum:
				color = color.lerp(Palette.DIM, pulse) # points a Shield takes back
		elif i < preview_sum:
			color = color.lerp(Palette.BUST if preview_busts else Palette.LIGHT, pulse)
		if bust:
			color = Palette.BUST
		var from := -PI / 2 + i * step + gap
		draw_arc(Vector2.ZERO, RADIUS, from, from + step - gap * 2, 12, color, WIDTH, true)
	for ripple_time in _ripples:
		if ripple_time > 0.0 and ripple_time < 1.0:
			var color := Color(Palette.LIGHT, (1.0 - ripple_time) * 0.8)
			draw_arc(Vector2.ZERO, RADIUS + 20 + ripple_time * 190, 0, TAU, 96, color, 5.0, true)
