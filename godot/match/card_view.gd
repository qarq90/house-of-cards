class_name CardView
extends Node2D
## One card on the table. It only looks like a card; the rules live elsewhere.

const BACK := preload("res://assets/cards/back.png")
const SIZE := Vector2(512, 716)

var card: Dictionary
var face_up := false
var _move: Tween


static func texture_for(for_card: Dictionary) -> Texture2D:
	return load("res://assets/cards/%s.png" % for_card.id)


func setup(new_card: Dictionary, show_face: bool) -> void:
	card = new_card
	face_up = show_face
	$Face.texture = texture_for(card) if face_up else BACK


func contains(point: Vector2) -> bool:
	return Rect2(-SIZE / 2, SIZE).has_point(to_local(point))


func move_to(target: Vector2, target_scale: float, angle := 0.0, time := 0.35) -> Tween:
	stop()
	_move = create_tween().set_parallel().set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)
	_move.tween_property(self, "position", target, time)
	_move.tween_property(self, "scale", Vector2.ONE * target_scale, time)
	_move.tween_property(self, "rotation", angle, time)
	return _move


func stop() -> void:
	if _move:
		_move.kill()


func flip(show_face: bool, time := 0.3) -> void:
	if show_face == face_up:
		return
	face_up = show_face
	var tween := create_tween()
	tween.tween_property($Face, "scale:x", 0.0, time / 2)
	tween.parallel().tween_property($Shadow, "scale:x", 0.0, time / 2)
	tween.tween_callback(func() -> void:
		$Face.texture = texture_for(card) if show_face else BACK)
	tween.tween_property($Face, "scale:x", 1.0, time / 2)
	tween.parallel().tween_property($Shadow, "scale:x", 1.0, time / 2)
