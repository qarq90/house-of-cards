class_name Menu
extends Control
## The start screen: pick a mode, then who plays.

## Players clockwise from the bottom of the table. See Match.mode.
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
	"simulation": {
		"prompt": "Who do you want to watch?",
		"choices": [
			["2 bots", ["hedwig", "crookshanks"]],
			["3 bots", ["hedwig", "crookshanks", "dobby"]],
			["4 bots", ["hedwig", "crookshanks", "dobby", "trevor"]],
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
		$Choices.get_child(i).pressed.connect(_start.bind(i))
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
	_show_choices(true)
	$Prompt.text = PAGES[page].prompt
	for i in 3:
		var choice: Array = PAGES[page].choices[i]
		$Choices.get_child(i).get_node("Names").text = choice[0]
		_show_icons($Choices.get_child(i).get_node("Icons"), choice[1])
	$Choices.get_child(0).grab_focus()


func _go_back() -> void:
	_show_choices(false)
	$Modes.get_node({"pvp": "PvP", "pve": "PvE", "simulation": "Simulation"}[_page]).grab_focus()
	_page = ""


func _show_choices(shown: bool) -> void:
	$Modes.visible = not shown
	for node: Control in [$Prompt, $Choices, $Back]:
		node.visible = shown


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
		icon.custom_minimum_size = Vector2(100, 100) if shown.size() < 4 else Vector2(80, 100)
		icon.mouse_filter = Control.MOUSE_FILTER_IGNORE
		row.add_child(icon)


func _start(choice: int) -> void:
	Sounds.play("click")
	Match.mode = _page
	Match.players = PAGES[_page].choices[choice][1]
	get_tree().change_scene_to_file("res://match/match.tscn")
