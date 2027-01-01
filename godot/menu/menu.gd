class_name Menu
extends Control
## The start screen: pick a mode, then who plays.

## Players clockwise from the bottom of the table. See Match.mode. PvP, a
## simulation and the settings have their own pages.
const PAGES := {
	"pve": {
		"prompt": "Who do you want to play against?",
		"choices": [
			["Hedwig", ["you", "hedwig"]],
			["Hedwig and Crookshanks", ["you", "hedwig", "crookshanks"]],
			["All three", ["you", "dobby", "hedwig", "crookshanks"]],
		],
	},
}

const TITLES := {"pvp": "PvP", "pve": "PvE", "simulation": "Simulation", "settings": "Settings"}
const HOUSES := {"pvp": "gryffindor", "pve": "ravenclaw", "simulation": "hufflepuff"}

## Set before opening this scene to go straight to a mode's page. "find" and
## "lobby" are pages of PvP.
static var open_page := ""

var _page := ""
var _back_aside := 0.0


func _ready() -> void:
	$Modes/PvP.visible = not DisplaySettings.in_browser
	$Modes/PvP.pressed.connect(_open.bind("pvp"))
	$Modes/PvE.pressed.connect(_open.bind("pve"))
	$Modes/Simulation.pressed.connect(_open.bind("simulation"))
	$Modes/Settings.pressed.connect(_open.bind("settings"))
	$Modes/HowTo.pressed.connect($HowToPlay.open)
	$HowToPlay.closed.connect($Modes/HowTo.grab_focus)
	$HowToPlay.offer_tutorial(_start_tutorial)
	$FirstTime/Yes.pressed.connect(_start_tutorial)
	$FirstTime/No.pressed.connect(_skip_tutorial)
	$Back.pressed.connect(_go_back)
	for button: Button in $Modes.get_children() + [$Back]:
		button.pressed.connect(Sounds.play.bind("click"))
	for i in 3:
		$Choices.get_child(i).pressed.connect(func() -> void:
			Sounds.play("click")
			var players: Array = PAGES[_page].choices[i][1]
			_start(players, $LimitPicker.limit_for(players.size())))
	$PvpMenu.title_changed.connect(func(title: String) -> void: $Title.text = title)
	$PvpMenu.cancelled.connect(_go_back)
	$LimitPicker.changed.connect(_show_limits)
	$SimulationSetup.chosen.connect(func(bots: Array, limit: int) -> void:
		Sounds.play("click")
		_start(bots, limit))
	if open_page in ["find", "lobby"]:
		_open("pvp")
	elif open_page != "":
		_open(open_page)
	else:
		($Modes/PvE if DisplaySettings.in_browser else $Modes/PvP).grab_focus()
	open_page = ""


func _unhandled_key_input(event: InputEvent) -> void:
	if not event.is_action_pressed("ui_cancel"):
		return
	if _page != "":
		_go_back()
	elif DisplaySettings.on_phone and not DisplaySettings.in_browser: # the back button
		get_tree().quit()


func _open(page: String) -> void:
	_page = page
	$Modes.hide()
	_show_title(page)
	$Back.show()
	# In the middle, or next to another button. ScreenLayout moves it a bit too.
	var aside := 0.0 if page == "pve" else -210.0
	$Back.position.x += aside - _back_aside
	_back_aside = aside
	if page == "pvp":
		$PvpMenu.open("name" if open_page == "" else open_page)
		return
	if page == "simulation":
		$SimulationSetup.open()
		return
	if page == "settings":
		$SettingsPage.open()
		return
	$Prompt.show()
	if page == "pve" and not Tutorial.was_offered():
		$Prompt.text = "First time playing?"
		$FirstTime.show()
		$FirstTime/Yes.grab_focus()
		return
	$Choices.show()
	$LimitPicker.show()
	$LimitPicker.mode = page
	_show_limits()
	$Prompt.text = PAGES[page].prompt
	for i in 3:
		var choice: Array = PAGES[page].choices[i]
		$Choices.get_child(i).house = HOUSES[page]
		$Choices.get_child(i).get_node("Names").text = choice[0]
		_show_icons($Choices.get_child(i).get_node("Icons"), choice[1])
	$Choices.get_child(0).grab_focus()


func _start_tutorial() -> void:
	Sounds.play("click")
	_page = "tutorial"
	_start(Tutorial.PLAYERS, Tutorial.LIMIT)


func _skip_tutorial() -> void:
	Sounds.play("click")
	Tutorial.remember_offer()
	$FirstTime.hide()
	_open("pve")


func _go_back() -> void:
	if $PvpMenu.visible and $PvpMenu.go_back():
		return
	for node: Control in [
			$Prompt, $FirstTime, $Choices, $LimitPicker, $SimulationSetup, $SettingsPage, $PvpMenu, $Back]:
		node.hide()
	$Modes.show()
	_show_title("")
	$Modes.get_node(TITLES[_page]).grab_focus()
	_page = ""


## Each mode has a house. Its corner stays lit on its page. Settings belongs to
## none, so there all four stay lit.
func _show_title(page: String) -> void:
	var house: String = HOUSES.get(page, "")
	$Corners.lit = house
	$Title.text = TITLES.get(page, "House of Cards")
	$Title.add_theme_font_size_override("font_size", 200 if page == "" else 150)
	$Title.add_theme_color_override(
		"font_color", Palette.HOUSES.get(house, Palette.LIGHT))
	$Title.position.y = 180.0 if page == "" else 40.0
	$Title.size.y = 220.0 if page == "" else 190.0


func _show_limits() -> void:
	for i in 3:
		$Choices.get_child(i).get_node("Limit").text = "Limit %d" % $LimitPicker.limit_for(i + 2)


func _show_icons(row: HBoxContainer, players: Array) -> void:
	for icon in row.get_children():
		row.remove_child(icon)
		icon.queue_free()
	var shown := players.filter(func(id: String) -> bool: return id != "you")
	for i in shown.size():
		var icon := TextureRect.new()
		icon.texture = Seat.icon_for(shown[i])
		icon.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		icon.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
		icon.custom_minimum_size = Vector2(68, 68)
		icon.mouse_filter = Control.MOUSE_FILTER_IGNORE
		row.add_child(icon)


func _start(players: Array, limit: int) -> void:
	Match.mode = _page
	Match.players = players
	Match.limit = limit
	get_tree().change_scene_to_file("res://match/match.tscn")
