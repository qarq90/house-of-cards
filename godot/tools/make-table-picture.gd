extends SceneTree
## Takes the picture of the table for the How to Play page. Run it again when the
## table looks different, then import. It needs a window: no --headless.
## godot --script res://tools/make-table-picture.gd


func _init() -> void:
	_run.call_deferred()


func _run() -> void:
	Sounds.settings_path = "user://table_picture.cfg"
	DisplaySettings.start(self) # for the usual zoom
	await process_frame
	seed(11)
	Match.mode = "pve"
	Match.players = ["you", "hedwig", "crookshanks"]
	Match.limit = 0
	change_scene_to_file("res://match/match.tscn")
	await create_timer(1.0).timeout
	var game: Match = current_scene
	while not game._my_turn or game.state.sum < 8:
		if game._my_turn:
			game._play(game._hands["you"][0])
		await create_timer(0.1).timeout
	await create_timer(1.0).timeout
	var view: CardView = game._hands["you"][0]
	var event := InputEventMouseMotion.new()
	event.position = view.position + root.canvas_transform.origin
	event.global_position = event.position
	root.push_input(event, true)
	await create_timer(0.5).timeout
	await RenderingServer.frame_post_draw
	var image := root.get_texture().get_image()
	image.resize(1400, 788, Image.INTERPOLATE_LANCZOS)
	image.save_jpg("res://assets/how_to_play/table.jpg", 0.9)
	quit()
