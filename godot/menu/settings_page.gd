class_name SettingsPage
extends Control
## The settings, on two tabs. Sounds and DisplaySettings apply and save them.

## The Sound switch does the same as this button, so the two always agree.
@export var sound_button: SoundButton

@onready var _volumes: Array[Node] = $Sound.get_children().slice(1)


func _ready() -> void:
	if DisplaySettings.on_phone:
		for row: String in ["Fullscreen", "WindowSize", "VSync"]:
			$Display.get_node(row).hide() # these are for a window
		$Display/Zoom.size_flags_vertical = SIZE_SHRINK_BEGIN
		$Display/Zoom.custom_minimum_size.y = 84
	elif DisplaySettings.in_browser:
		$Display/WindowSize.hide()
		$Display/VSync.hide()
	$Tabs/Sound.pressed.connect(_show_tab)
	$Tabs/Display.pressed.connect(_show_tab)
	$Reset.pressed.connect(_reset)
	$Sound/Switch.pressed.connect(func() -> void: sound_button.toggle())
	sound_button.changed.connect(_update)
	DisplaySettings.start(get_tree())
	var display := DisplaySettings.node
	$Display/Fullscreen.toggled.connect(display.set_fullscreen)
	$Display/VSync.toggled.connect(display.set_vsync)
	$Display/WindowSize.stepped.connect(_step_window_size)
	$Display/Zoom.stepped.connect(_step_zoom)
	for button: Button in $Display.get_children():
		button.pressed.connect(Sounds.play.bind("click"))
	display.changed.connect(_update)


func open() -> void:
	_update()
	show()
	var rows := ($Sound if $Sound.visible else $Display).get_children()
	(rows.filter(func(row: Control) -> bool: return row.visible)[0] as Control).grab_focus()


func _show_tab() -> void:
	Sounds.play("click")
	$Sound.visible = $Tabs/Sound.button_pressed
	$Display.visible = $Tabs/Display.button_pressed
	_update()


func _update() -> void:
	$Reset.text = "Reset sound" if $Sound.visible else "Reset display"
	var on := not Sounds.is_muted()
	_show_switch($Sound/Switch, on)
	for row: VolumeRow in _volumes:
		row.refresh()
		row.modulate.a = 1.0 if on else 0.4
	_show_switch($Display/Fullscreen, DisplaySettings.fullscreen)
	_show_switch($Display/VSync, DisplaySettings.vsync)
	var size_card: ChoiceCard = $Display/WindowSize
	size_card.disabled = DisplaySettings.fullscreen
	size_card.modulate.a = 0.4 if DisplaySettings.fullscreen else 1.0
	var pixels := DisplaySettings.window_size
	size_card.get_node("State").text = "%d x %d" % [pixels.x, pixels.y]
	$Display/Zoom/State.text = "%d%%" % DisplaySettings.zoom


func _show_switch(card: MenuCard, on: bool) -> void:
	card.set_pressed_no_signal(on)
	card.queue_redraw()
	card.get_node("State").text = "On" if on else "Off"


func _step_window_size(by: int) -> void:
	var sizes := DisplaySettings.sizes(get_window())
	var index := sizes.find(DisplaySettings.window_size)
	# -1 when it doesn't fit on this screen: then start from the largest.
	index = posmod(index + by, sizes.size()) if index >= 0 else sizes.size() - 1
	DisplaySettings.node.set_window_size(sizes[index])


func _step_zoom(by: int) -> void:
	var zooms := DisplaySettings.zooms()
	var index := zooms.find(DisplaySettings.zoom)
	DisplaySettings.node.set_zoom(zooms[posmod(index + by, zooms.size())])


func _reset() -> void:
	if $Display.visible:
		Sounds.play("click")
		DisplaySettings.node.set_zoom(DisplaySettings.USUAL_ZOOM)
		if DisplaySettings.on_phone:
			return
		DisplaySettings.node.set_fullscreen(false)
		if DisplaySettings.in_browser:
			return
		DisplaySettings.node.set_window_size(DisplaySettings.USUAL_SIZE)
		DisplaySettings.node.set_vsync(true)
		return
	for row: VolumeRow in _volumes:
		Sounds.set_volume(row.group, 100)
	if Sounds.is_muted():
		sound_button.toggle() # clicks and updates too
	else:
		Sounds.play("click")
		_update()
