class_name ScreenLayout
extends Node
## Fits the game to the screen and applies the zoom of DisplaySettings. Every
## scene is drawn for 1920 x 1080. On a screen with another shape, and below 100%,
## that area is in the middle with more room around it. Above 100% it stays the same
## size, and small text and the buttons grow instead, up to what fits. A phone is
## small, so there they always have their largest size.
##
## Scenes say what should happen to a control:
## - group "edge_fill": covers the whole screen, not just the middle
## - group "edge_right": moves along with the right edge
## - metadata "large_grow": how far each side moves (left, top, right, bottom)
## - metadata "large_scale" and "large_font": another size, another font size
## - metadata "large_text": a shorter text, for when text is enlarged
## - metadata "phone_text": another text on a phone
## - metadata "same_size": keeps its font size
## The "large" ones are for the largest zoom. In between, it goes part of the way.

const MIDDLE := Vector2(1920, 1080)
const EDGE := 40.0 ## at least this far from the edge, more next to a camera hole

## The whole screen, in the coordinates of the scenes.
static var area := Rect2(Vector2.ZERO, MIDDLE)

var _right_shift := 0.0
var _large := 0.0 # 0 for the usual size, 1 for the largest


static func start(tree: SceneTree) -> ScreenLayout:
	var layout := ScreenLayout.new()
	tree.root.size_changed.connect(layout._fit_screen.bind(tree.root))
	tree.node_added.connect(layout._set_up)
	tree.root.add_child.call_deferred(layout)
	layout.apply_zoom(tree.root)
	return layout


func apply_zoom(window: Window) -> void:
	var largest := float(DisplaySettings.ZOOMS[-1])
	_large = clampf((DisplaySettings.zoom - 100) / (largest - 100), 0.0, 1.0)
	if DisplaySettings.on_phone:
		_large = 1.0
	window.content_scale_factor = minf(DisplaySettings.zoom / 100.0, 1.0)
	_measure(window)
	_for_all(window, _set_up)


func _measure(window: Window) -> void:
	var margin := ((window.get_visible_rect().size - MIDDLE) / 2).max(Vector2.ZERO)
	area = Rect2(-margin, MIDDLE + margin * 2)
	window.canvas_transform.origin = margin
	var hole := 0.0
	var safe := DisplayServer.get_display_safe_area()
	if OS.has_feature("mobile") and safe.size.x > 0:
		# Turning the phone around puts the camera on the other side.
		hole = maxf(safe.position.x, window.size.x - safe.end.x) * area.size.x / window.size.x
	elif OS.has_feature("web"):
		hole = area.size.x * float(JavaScriptBridge.eval("cameraShare()", true)) # in web/shell.html
	_right_shift = margin.x - maxf(EDGE * _large, hole)


func _fit_screen(window: Window) -> void:
	_measure(window)
	_for_all(window, _place)


func _for_all(node: Node, change: Callable) -> void:
	change.call(node)
	for child in node.get_children():
		_for_all(child, change)


## When a node enters the tree, and again when the zoom changes. Nodes remember
## what they were like at first, or how far they were moved, and so do copies.
func _set_up(node: Node) -> void:
	if node is Control:
		if node is Label or node is Button or node is LineEdit:
			_enlarge(node)
		if node.has_meta("phone_text") and DisplaySettings.on_phone:
			node.text = node.get_meta("phone_text")
		if node.has_meta("large_text"):
			var usual: String = _at_first(node, "text", node.text)
			node.text = node.get_meta("large_text") if _large > 0.0 else usual
		if node.has_meta("large_grow"):
			_grow(node, node.get_meta("large_grow") * _large)
		if node.has_meta("large_scale"):
			node.pivot_offset = node.size / 2
			node.scale = Vector2.ONE * lerpf(1.0, node.get_meta("large_scale"), _large)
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
		node.position.x += _right_shift - node.get_meta("shifted", 0.0)
		node.set_meta("shifted", _right_shift)


func _enlarge(control: Control) -> void:
	var size: int = _at_first(control, "font", control.get_theme_font_size("font_size"))
	if size >= 40 or control.has_meta("same_size"):
		return
	var larger: float = control.get_meta("large_font", maxf(size * 1.15, minf(size * 1.35, 34)))
	control.add_theme_font_size_override("font_size", roundi(lerpf(size, larger, _large)))
	# A title with a smaller line under it needs the whole height when enlarged.
	if control.name == "Help" and control.anchor_bottom == 1.0 and _sides(control).y > 0:
		var title: Label = control.get_parent().get_node("Title")
		_squeeze(title, 0.0, 0.55, 2.0, 0.0)
		_squeeze(control, 0.53, 1.0, 0.0, -4.0)


func _squeeze(line: Label, from: float, to: float, top: float, bottom: float) -> void:
	var sides := _sides(line)
	line.anchor_top = from * _large
	line.anchor_bottom = lerpf(1.0, to, _large)
	line.offset_top = lerpf(sides.y, top, _large)
	line.offset_bottom = lerpf(sides.w, bottom, _large)


func _sides(control: Control) -> Vector4:
	return _at_first(control, "sides", Vector4(
		control.offset_left, control.offset_top, control.offset_right, control.offset_bottom))


## Only adds the difference, because the menu moves some of these too.
func _grow(control: Control, grow: Vector4) -> void:
	var more: Vector4 = grow - control.get_meta("grown", Vector4.ZERO)
	control.set_meta("grown", grow)
	control.offset_left += more.x
	control.offset_top += more.y
	control.offset_right += more.z
	control.offset_bottom += more.w


func _at_first(node: Node, what: String, now: Variant) -> Variant:
	if not node.has_meta("first_" + what):
		node.set_meta("first_" + what, now)
	return node.get_meta("first_" + what)
