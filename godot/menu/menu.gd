extends Control
## The start screen: pick how many bots to play against.


func _ready() -> void:
	for bots in [1, 2, 3]:
		var choice: Button = $Choices.get_child(bots - 1)
		choice.pressed.connect(_start.bind(bots))
		var icons: HBoxContainer = choice.get_node("Icons")
		for id: String in Match.LINE_UPS[bots]:
			if id == "you":
				continue
			var icon := TextureRect.new()
			icon.texture = load("res://assets/icons/%s.png" % id)
			icon.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
			icon.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
			icon.custom_minimum_size = Vector2(100, 100)
			icon.mouse_filter = Control.MOUSE_FILTER_IGNORE
			icons.add_child(icon)
	$Choices.get_child(Match.bot_count - 1).grab_focus()


func _start(bots: int) -> void:
	Sounds.play("click")
	Match.bot_count = bots
	get_tree().change_scene_to_file("res://match/match.tscn")
