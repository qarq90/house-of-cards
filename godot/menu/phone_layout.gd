class_name PhoneLayout
extends Node
## Fits the game to a phone. Every scene is drawn for 1920 x 1080. On a phone the
## view covers the whole screen, with that area in the middle and more room
## around it. This node, which only exists on a phone, also enlarges small text.
##
## Scenes say what should happen to a control:
## - group "edge_fill": covers the whole screen, not just the middle
## - group "edge_right": moves along with the right edge
## - metadata "phone_grow": how far each side moves (left, top, right, bottom)
## - metadata "phone_scale" and "phone_text": another size, another text
## - metadata "phone_font": this font size
## - metadata "same_size": keeps its font size

const MIDDLE := Vector2(1920, 1080)
const EDGE := 40.0 ## at least this far from the edge, more next to a camera hole

## The whole screen, in the coordinates of the scenes.
static var area := Rect2(Vector2.ZERO, MIDDLE)

var _right_shift := 0.0


static func start(tree: SceneTree) -> void:
	var layout := PhoneLayout.new()
	tree.root.content_scale_aspect = Window.CONTENT_SCALE_ASPECT_EXPAND
	tree.root.size_changed.connect(layout._fit_screen)
	tree.node_added.connect(layout._set_up)
	tree.root.add_child.call_deferred(layout)
	layout._measure(tree.root)
	layout._set_up_all(tree.root)


func _measure(window: Window) -> void:
	var margin := ((window.get_visible_rect().size - MIDDLE) / 2).max(Vector2.ZERO)
	area = Rect2(-margin, MIDDLE + margin * 2)
	window.canvas_transform.origin = margin
	var hole := 0.0
	var safe := DisplayServer.get_display_safe_area()
	if OS.has_feature("mobile") and safe.size.x > 0:
		# Turning the phone around puts the camera on the other side.
		hole = maxf(safe.position.x, window.size.x - safe.end.x) * area.size.x / window.size.x
	_right_shift = margin.x - maxf(EDGE, hole)


func _fit_screen() -> void:
	_measure(get_window())
	_place_all(get_window())


func _place_all(node: Node) -> void:
	_place(node)
	for child in node.get_children():
		_place_all(child)


func _set_up_all(node: Node) -> void:
	_set_up(node)
	for child in node.get_children():
		_set_up_all(child)


## Once per node, when it enters the tree.
func _set_up(node: Node) -> void:
	if node is Control and not node.has_meta("on_phone"):
		node.set_meta("on_phone", true) # copies of this node have it too
		if node is Label or node is Button or node is LineEdit:
			_enlarge(node)
		if node.has_meta("phone_text"):
			node.text = node.get_meta("phone_text")
		if node.has_meta("phone_grow"):
			var grow: Vector4 = node.get_meta("phone_grow")
			node.offset_left += grow.x
			node.offset_top += grow.y
			node.offset_right += grow.z
			node.offset_bottom += grow.w
		if node.has_meta("phone_scale"):
			node.pivot_offset = node.size / 2
			node.scale = Vector2.ONE * node.get_meta("phone_scale")
		if node.is_in_group("edge_right"):
			node.set_meta("home", node.position.x)
	_place(node)


func _place(node: Node) -> void:
	if node is CanvasLayer:
		node.offset = -area.position
	elif node is Seat:
		node.fit_screen()
	elif node.is_in_group("edge_fill"):
		node.position = area.position
		node.size = area.size
	elif node.is_in_group("edge_right"):
		node.position.x = node.get_meta("home") + _right_shift


func _enlarge(control: Control) -> void:
	var size := control.get_theme_font_size("font_size")
	if size >= 40 or control.has_meta("same_size"):
		return
	var larger := roundi(maxf(size * 1.15, minf(size * 1.35, 34)))
	control.add_theme_font_size_override("font_size", control.get_meta("phone_font", larger))
	# A title with a smaller line under it now needs the whole height.
	if control.name == "Help" and control.anchor_bottom == 1.0 and control.offset_top > 0:
		var title: Label = control.get_parent().get_node("Title")
		title.anchor_bottom = 0.55
		title.offset_top = 2
		title.offset_bottom = 0
		control.anchor_top = 0.53
		control.offset_top = 0
		control.offset_bottom = -4
