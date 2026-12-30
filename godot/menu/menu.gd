class_name Menu
extends Control
## The start screen: pick a mode, then who plays.

## Players clockwise from the bottom of the table. See Match.mode. A simulation
## has its own page, SimulationSetup.
const PAGES := {
	"pvp": {
		"prompt": "How many players?",
		"choices": [
			["2 players", ["player1", "player2"]],
			["3 players", ["player1", "player2", "player3"]],
			["4 players", ["player1", "player2", "player3", "player4"]],
		],
	},
	"pve": {
		"prompt": "Who do you want to play against?",
		"choices": [
			["Hedwig", ["you", "hedwig"]],
			["Hedwig and Crookshanks", ["you", "hedwig", "crookshanks"]],
			["All three", ["you", "dobby", "hedwig", "crookshanks"]],
		],
	},
}

## Set before opening this scene to go straight to a mode's choices.
static var open_page := ""

var _page := ""


func _ready() -> void:
	$Modes/PvP.pressed.connect(_open.bind("pvp"))
	$Modes/PvE.pressed.connect(_open.bind("pve"))
	$Modes/Simulation.pressed.connect(_open.bind("simulation"))
	$Modes/HowTo.pressed.connect($HowToPlay.open)
	$HowToPlay.closed.connect($Modes/HowTo.grab_focus)
	$Back.pressed.connect(_go_back)
	for button: Button in $Modes.get_children() + [$Back]:
		button.pressed.connect(Sounds.play.bind("click"))
	for i in 3:
		$Choices.get_child(i).pressed.connect(func() -> void:
			Sounds.play("click")
			var players: Array = PAGES[_page].choices[i][1]
			if _page == "pvp":
				_ask_names(players)
			else:
				_start(players, $LimitPicker.limit_for(players.size())))
	$NamesSetup.chosen.connect(func(players: Array, names: Dictionary) -> void:
		Sounds.play("click")
		Match.custom_names = names
		_start(players, $LimitPicker.limit_for(players.size())))
	$NamesSetup.cancelled.connect(_go_back)
	$LimitPicker.changed.connect(_show_limits)
	$SimulationSetup.chosen.connect(func(bots: Array, limit: int) -> void:
		Sounds.play("click")
		_start(bots, limit))
	if open_page != "":
		_open(open_page)
		open_page = ""
	else:
		$Modes/PvP.grab_focus()


func _unhandled_key_input(event: InputEvent) -> void:
	if _page != "" and event.is_action_pressed("ui_cancel"):
		_go_back()


func _open(page: String) -> void:
	_page = page
	$Modes.hide()
	_shrink_title(true)
	$Back.show()
	$Back.position.x = 660 if page == "simulation" else 870
	if page == "simulation":
		$SimulationSetup.open()
		return
	$Prompt.show()
	$Choices.show()
	$LimitPicker.show()
	$LimitPicker.mode = page
	_show_limits()
	$Prompt.text = PAGES[page].prompt
	for i in 3:
		var choice: Array = PAGES[page].choices[i]
		$Choices.get_child(i).get_node("Names").text = choice[0]
		_show_icons($Choices.get_child(i).get_node("Icons"), choice[1])
	$Choices.get_child(0).grab_focus()


func _ask_names(players: Array) -> void:
	for node: Control in [$Prompt, $Choices, $LimitPicker]:
		node.hide()
	$Back.position.x = 660
	$NamesSetup.open(players, $LimitPicker.describe(players.size()))


func _go_back() -> void:
	if $NamesSetup.visible:
		$NamesSetup.hide()
		_open(_page)
		return
	for node: Control in [
			$Prompt, $Choices, $LimitPicker, $SimulationSetup, $Back]:
		node.hide()
	$Modes.show()
	_shrink_title(false)
	$Modes.get_node({"pvp": "PvP", "pve": "PvE", "simulation": "Simulation"}[_page]).grab_focus()
	_page = ""


## The other pages need the room.
func _shrink_title(small: bool) -> void:
	$Title.add_theme_font_size_override("font_size", 130 if small else 200)
	$Title.position.y = 40.0 if small else 200.0
	$Title.size.y = 190.0 if small else 220.0


func _show_limits() -> void:
	for i in 3:
		$Choices.get_child(i).get_node("Limit").text = $LimitPicker.describe(i + 2)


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
