class_name Sounds
## Plays the sounds in assets/sounds and remembers whether they are muted.
##
##     Sounds.play("card")

## D minor pentatonic, so rising points always sound in tune.
const SCALE: Array[int] = [-12, -9, -7, -5, -2, 0, 3, 5, 7, 10, 12]

static var settings_path := "user://settings.cfg" ## the tests use their own
static var _player: AudioStreamPlayer


static func play(sound: String, pitch := 1.0, volume_db := 0.0) -> void:
	if _player == null or not _player.is_inside_tree():
		return
	var playback: AudioStreamPlaybackPolyphonic = _player.get_stream_playback()
	playback.play_stream(load("res://assets/sounds/%s.wav" % sound), 0.0, volume_db, pitch)


## Card sounds vary a little, so that they don't sound mechanical.
static func play_card(sound: String, volume_db := 0.0) -> void:
	play(sound, randf_range(0.92, 1.08), volume_db)


## The closer the sum is to the limit, the higher the note.
static func play_points(sum: int, limit: int) -> void:
	var step := clampi(roundi(float(sum) / limit * (SCALE.size() - 1)), 0, SCALE.size() - 1)
	play("points", pow(2.0, SCALE[step] / 12.0))


static func is_muted() -> bool:
	return AudioServer.is_bus_mute(0)


static func set_muted(muted: bool) -> void:
	AudioServer.set_bus_mute(0, muted)
	var settings := ConfigFile.new()
	settings.load(settings_path)
	settings.set_value("sound", "muted", muted)
	settings.save(settings_path)


## Each scene's sound button calls this. The player outlives scene changes, so
## a sound isn't cut off when a match starts.
static func start(tree: SceneTree) -> void:
	if _player != null:
		return
	var settings := ConfigFile.new()
	settings.load(settings_path)
	AudioServer.set_bus_mute(0, settings.get_value("sound", "muted", false))
	var stream := AudioStreamPolyphonic.new()
	stream.polyphony = 32
	_player = AudioStreamPlayer.new()
	_player.stream = stream
	_player.volume_db = -4.0 # room for sounds that overlap
	_player.autoplay = true
	_player.process_mode = Node.PROCESS_MODE_ALWAYS # for the pause menu
	tree.root.add_child.call_deferred(_player)
