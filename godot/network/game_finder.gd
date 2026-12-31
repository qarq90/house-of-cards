class_name GameFinder
extends Node
## Finds the PvP games on this network. It asks every computer once a second,
## and the ones that host a game answer with its details.

signal changed

## Hosts listen on the first free one, so a computer can host more than one.
const PORTS: Array[int] = [47600, 47601, 47602, 47603]
const QUESTION := "house-of-cards?"
const ASK_EVERY := 1.0
const FORGET_AFTER := 3500 ## milliseconds without an answer

var games := {} ## id -> what the host answered, plus its "address"

var _socket := PacketPeerUDP.new()
var _seen := {} # id -> when
var _next := 0.0


## The host's side.
class Beacon:
	var _socket := PacketPeerUDP.new()
	var _id := ""

	func open() -> void:
		_id = str(randi())
		for port in PORTS:
			if _socket.bind(port, "0.0.0.0") == OK:
				# Android only passes on broadcasts to apps that ask for them.
				_socket.set_broadcast_enabled(true)
				return

	func close() -> void:
		_socket.close()

	func answer(details: Dictionary) -> void:
		while _socket.is_bound() and _socket.get_available_packet_count() > 0:
			if _socket.get_packet().get_string_from_utf8() != QUESTION:
				continue
			_socket.set_dest_address(_socket.get_packet_ip(), _socket.get_packet_port())
			details.merge({"id": _id, "version": Room.VERSION})
			_socket.put_packet(JSON.stringify(details).to_utf8_buffer())


func _ready() -> void:
	set_process(false)


func start() -> void:
	stop()
	games = {}
	_seen = {}
	_next = 0.0
	_socket.bind(0, "0.0.0.0")
	_socket.set_broadcast_enabled(true)
	set_process(true)


func stop() -> void:
	_socket.close()
	set_process(false)


func _process(delta: float) -> void:
	_next -= delta / Engine.time_scale
	if _next <= 0:
		_next = ASK_EVERY
		_ask()
	var before := games.duplicate()
	while _socket.get_available_packet_count() > 0:
		var packet := _socket.get_packet()
		_read(packet.get_string_from_utf8(), _socket.get_packet_ip())
	for id: String in _seen.keys():
		if Time.get_ticks_msec() - _seen[id] > FORGET_AFTER:
			_seen.erase(id)
			games.erase(id)
	if games != before:
		changed.emit()


func _ask() -> void:
	var targets := {"127.0.0.1": true, "255.255.255.255": true}
	# The last one only goes out through one adapter, so ask on each network too.
	for address in IP.get_local_addresses():
		if address.count(".") == 3 and not address.begins_with("127."):
			targets[address.get_basename() + ".255"] = true
	for target: String in targets:
		for port in PORTS:
			_socket.set_dest_address(target, port)
			_socket.put_packet(QUESTION.to_utf8_buffer())


## Anything can arrive here, so nothing is taken for granted.
func _read(text: String, address: String) -> void:
	var json := JSON.new()
	if json.parse(text) != OK or not json.data is Dictionary:
		return
	var answer: Dictionary = json.data
	for key: String in ["version", "players", "size", "limit", "port"]:
		if not answer.get(key) is float:
			return
	if int(answer.version) != Room.VERSION or not answer.get("playing") is bool:
		return
	var id := str(answer.get("id"))
	_seen[id] = Time.get_ticks_msec()
	games[id] = {
		# A host on this computer answers on several addresses: keep the first.
		"address": games[id].address if id in games else address,
		"port": int(answer.port),
		"title": Room.clean(answer.get("title"), Room.MAX_TITLE),
		"host": Room.clean(answer.get("host"), Room.MAX_NAME),
		"players": int(answer.players),
		"size": int(answer.size),
		"limit": int(answer.limit),
		"playing": answer.playing,
	}
