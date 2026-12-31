class_name Sounds
## Plays the sounds in assets/sounds and remembers how loud they should be.
##
##     Sounds.play("card")

## D minor pentatonic, so rising points always sound in tune.
const SCALE: Array[int] = [-12, -9, -7, -5, -2, 0, 3, 5, 7, 10, 12]

## Each has its own volume, on top of the one for everything.
const GROUPS := {
	"cards": ["card", "draw", "shuffle"],
	"specials": ["swap", "echo", "mirror", "shield", "hallows"],
	"match": ["points", "turn", "limit", "bust", "place", "win", "lose"],
	"buttons": ["click"],
}

static var settings_path := "user://settings.cfg" ## the tests use their own
static var _player: AudioStreamPlayer
static var _volumes := {} # in percent, for "all" and each group. 100 if missing


static func play(sound: String, pitch := 1.0, volume_db := 0.0) -> void:
	if _player == null or not _player.is_inside_tree():
		return
	var gain := gain_of(sound)
	if gain == 0.0:
		return
	var playback: AudioStreamPlaybackPolyphonic = _player.get_stream_playback()
	playback.play_stream(
		load("res://assets/sounds/%s.wav" % sound), 0.0, volume_db + linear_to_db(gain), pitch)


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
	_save("muted", muted)


## The volume of a group, or of "all", from 0 to 100.
static func volume(group: String) -> int:
	return _volumes.get(group, 100)


static func set_volume(group: String, percent: int) -> void:
	_volumes[group] = percent
	_save("volume_" + group, percent)


## From 0 to 1. Squared, because half as loud needs much less than half.
static func gain_of(sound: String) -> float:
	var group: String = GROUPS.keys().filter(
		func(key: String) -> bool: return sound in GROUPS[key])[0]
	return pow(volume("all") / 100.0 * volume(group) / 100.0, 2.0)


static func load_settings() -> void:
	var settings := ConfigFile.new()
	settings.load(settings_path)
	AudioServer.set_bus_mute(0, settings.get_value("sound", "muted", false))
	for group: String in ["all"] + GROUPS.keys():
		_volumes[group] = clampi(int(settings.get_value("sound", "volume_" + group, 100)), 0, 100)


static func _save(key: String, value: Variant) -> void:
	var settings := ConfigFile.new()
	settings.load(settings_path)
	settings.set_value("sound", key, value)
	settings.save(settings_path)


## Each scene's sound button calls this. The player outlives scene changes, so
## a sound isn't cut off when a match starts.
static func start(tree: SceneTree) -> void:
	if _player != null:
		return
	load_settings()
	var stream := AudioStreamPolyphonic.new()
	stream.polyphony = 32
	_player = AudioStreamPlayer.new()
	_player.stream = stream
	_player.playback_type = AudioServer.PLAYBACK_TYPE_STREAM # a browser can't do this otherwise
	_player.volume_db = -4.0 # room for sounds that overlap
	_player.autoplay = true
	_player.process_mode = Node.PROCESS_MODE_ALWAYS # for the pause menu
	tree.root.add_child.call_deferred(_player)
