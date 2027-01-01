class_name DisplaySettings
extends Node
## Fullscreen, the window size, the zoom and VSync, kept in the same file as the
## sound settings. F11 switches fullscreen in every scene. A phone is always
## fullscreen, so it only has the zoom, and its back button does the same as Esc.
## See also ScreenLayout. In a browser there is no window to change, and no PvP:
## browsers can't open the connections it needs.

signal changed

const SIZES: Array[Vector2i] = [
	Vector2i(1280, 720), Vector2i(1440, 810), Vector2i(1600, 900),
	Vector2i(1920, 1080), Vector2i(2560, 1440), Vector2i(3200, 1800)]
const USUAL_SIZE := Vector2i(1440, 810) ## the same as in the project settings
## In percent. Below 100 the whole picture shrinks, above it text and buttons grow.
## On a phone they always have their largest size, so there it stops at 100.
const ZOOMS: Array[int] = [80, 90, 100, 110, 120]
const USUAL_ZOOM := 80
const TITLE_BAR := 32 ## roughly, so that a window's title bar stays on screen
const MAX_FPS := 240 ## without VSync. More only makes the computer hot.

static var in_browser := OS.has_feature("web") ## the tests set these two as well
static var on_phone := _is_phone()
static var fullscreen := false
static var window_size := USUAL_SIZE
static var vsync := true
static var zoom := USUAL_ZOOM
## Stays in the tree when the scene changes, to listen for F11.
static var node: DisplaySettings

var _layout: ScreenLayout


static func start(tree: SceneTree) -> void:
	if node != null:
		return
	node = DisplaySettings.new()
	node.process_mode = Node.PROCESS_MODE_ALWAYS # also while paused
	tree.root.add_child.call_deferred(node)
	load_settings()
	node._layout = ScreenLayout.start(tree)


## A tablet from Apple says that it is a Mac, but a Mac has no touchscreen.
static func _is_phone() -> bool:
	return (OS.has_feature("mobile") or OS.has_feature("web_android") or OS.has_feature("web_ios")
		or (OS.has_feature("web_macos") and DisplayServer.is_touchscreen_available()))


static func zooms() -> Array[int]:
	return ZOOMS.filter(func(percent: int) -> bool: return percent <= 100 or not on_phone)


## The sizes that fit on the screen the window is on.
static func sizes(window: Window) -> Array[Vector2i]:
	var room := DisplayServer.screen_get_usable_rect(window.current_screen).size
	return SIZES.filter(func(size: Vector2i) -> bool:
		return size == SIZES[0] or (size.x <= room.x and size.y + TITLE_BAR <= room.y))


static func load_settings() -> void:
	var settings := ConfigFile.new()
	settings.load(Sounds.settings_path)
	fullscreen = settings.get_value("display", "fullscreen", false)
	vsync = settings.get_value("display", "vsync", true)
	var width := int(settings.get_value("display", "window_width", USUAL_SIZE.x))
	var found := SIZES.filter(func(size: Vector2i) -> bool: return size.x == width)
	window_size = USUAL_SIZE if found.is_empty() else found[0]
	zoom = int(settings.get_value("display", "zoom", USUAL_ZOOM))
	if zoom not in zooms():
		zoom = USUAL_ZOOM


func _ready() -> void:
	if in_browser:
		fullscreen = false # it needs a click first
		get_window().size_changed.connect(_notice_fullscreen)
		return
	if on_phone:
		return
	if vsync == false:
		_apply_vsync()
	if fullscreen:
		get_window().mode = Window.MODE_FULLSCREEN
	elif window_size != USUAL_SIZE and window_size in sizes(get_window()):
		_apply_size()


func _notification(what: int) -> void:
	if what == NOTIFICATION_WM_GO_BACK_REQUEST:
		for pressed: bool in [true, false]:
			var event := InputEventKey.new()
			event.keycode = KEY_ESCAPE
			event.pressed = pressed
			Input.parse_input_event(event)


## Not _unhandled_input: it should also work while typing a name.
func _input(event: InputEvent) -> void:
	# A browser has its own F11.
	if not on_phone and not in_browser and event is InputEventKey and event.keycode == KEY_F11 and event.pressed and not event.echo:
		get_viewport().set_input_as_handled()
		set_fullscreen(not fullscreen)


func set_fullscreen(on: bool) -> void:
	fullscreen = on
	if on:
		get_window().mode = Window.MODE_FULLSCREEN
	else:
		_apply_size()
	_save()


## The browser can leave fullscreen by itself, with Esc.
func _notice_fullscreen() -> void:
	var now := get_window().mode == Window.MODE_FULLSCREEN
	if now != fullscreen:
		fullscreen = now
		changed.emit()


func set_window_size(size: Vector2i) -> void:
	window_size = size
	if not fullscreen:
		_apply_size()
	_save()


func set_vsync(on: bool) -> void:
	vsync = on
	_apply_vsync()
	_save()


func set_zoom(percent: int) -> void:
	zoom = percent
	_layout.apply_zoom(get_window())
	_save()


func _apply_size() -> void:
	var window := get_window()
	window.mode = Window.MODE_WINDOWED
	if in_browser:
		return
	window.size = window_size
	window.move_to_center()


func _apply_vsync() -> void:
	DisplayServer.window_set_vsync_mode(
		DisplayServer.VSYNC_ENABLED if vsync else DisplayServer.VSYNC_DISABLED)
	Engine.max_fps = 0 if vsync else MAX_FPS


func _save() -> void:
	var settings := ConfigFile.new()
	settings.load(Sounds.settings_path)
	settings.set_value("display", "fullscreen", fullscreen)
	settings.set_value("display", "window_width", window_size.x)
	settings.set_value("display", "vsync", vsync)
	settings.set_value("display", "zoom", zoom)
	settings.save(Sounds.settings_path)
	changed.emit()
