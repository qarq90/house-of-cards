class_name Room
extends Node
## The PvP game you are in, as its host or as a guest. One player hosts, and the
## others connect to that computer. The host checks every move with the rules
## before passing it on. Every computer starts from the same seed and applies
## the same moves, so only the moves have to be sent.
##
## The node stays in the tree when the scene changes: Room.node.

signal changed ## who is here, or the settings
signal closed(reason: String) ## not after leave()
signal action_arrived

const VERSION := 5 ## raise it when the rules or the messages change
const PORTS: Array[int] = [47610, 47611, 47612, 47613] ## the first free one is used
const MAX_PLAYERS := 8
const MAX_NAME := 12
const MAX_TITLE := 24
const CONNECT_SECONDS := 6.0
## How long someone can be silent, in milliseconds. A phone that loads a match or
## shows another app for a moment is too, and the host plays for them meanwhile.
const SILENCE := 20000

static var node: Room

var title := ""
var size := MAX_PLAYERS
var limit := 0 ## 0 for the usual one for the number of players
var playing := false
var members: Array = [] ## of {"peer", "name"}, the host first
var match_options := {} ## for Rules.create_game()
var actions: Array = [] ## every move of this match so far

var _name := ""
var _port := 0
var _seats := {} # peer -> player id, in this match
var _referee := {} # the host's own copy of the match
var _beacon := GameFinder.Beacon.new()


static func start(tree: SceneTree) -> void:
	if node != null:
		return
	node = Room.new()
	node.name = "Room" # the same path on every computer
	node.process_mode = Node.PROCESS_MODE_ALWAYS
	tree.root.add_child.call_deferred(node)


static func clean(text: Variant, length: int) -> String:
	return str(text).strip_escapes().strip_edges().left(length).strip_edges()


func _ready() -> void:
	multiplayer.connected_to_server.connect(func() -> void:
		_set_timeout(1)
		_hello.rpc_id(1, VERSION, _name))
	multiplayer.connection_failed.connect(_close.bind("Could not reach that game"))
	multiplayer.server_disconnected.connect(_close.bind("The host has left"))
	multiplayer.peer_connected.connect(_set_timeout)
	multiplayer.peer_disconnected.connect(_on_peer_left)


func _notification(what: int) -> void:
	if what == NOTIFICATION_WM_CLOSE_REQUEST:
		leave()


func _process(_delta: float) -> void:
	if is_host():
		_beacon.answer({
			"title": title, "host": members[0].name, "players": members.size(),
			"size": size, "limit": limit, "playing": playing, "port": _port})


func is_open() -> bool:
	return not members.is_empty()


func is_host() -> bool:
	return is_open() and multiplayer.is_server()


## Your player id in the current match.
func my_player() -> String:
	return _seats.get(multiplayer.get_unique_id(), "")


## Whether this player left during the match. The host plays on for them.
func has_left(player: String) -> bool:
	var peer: Variant = _seats.find_key(player)
	return not members.any(func(member: Dictionary) -> bool: return member.peer == peer)


# --- Getting in and out ------------------------------------------------------

func host(player_name: String, new_title: String, new_size: int, new_limit: int) -> bool:
	leave()
	for port in PORTS:
		var peer := ENetMultiplayerPeer.new()
		if peer.create_server(port, 16) != OK:
			continue
		multiplayer.multiplayer_peer = peer
		multiplayer.server_relay = false # guests only talk to the host
		_port = port
		title = new_title
		size = new_size
		limit = new_limit
		members = [{"peer": 1, "name": player_name}]
		_beacon.open()
		return true
	return false


func join(player_name: String, address: String, port: int) -> void:
	leave()
	_name = player_name
	var peer := ENetMultiplayerPeer.new()
	if peer.create_client(address, port) != OK:
		_close("Could not reach that game")
		return
	multiplayer.multiplayer_peer = peer
	get_tree().create_timer(CONNECT_SECONDS, true, false, true).timeout.connect(
		func() -> void:
			if multiplayer.multiplayer_peer == peer and not is_open():
				_close("Could not reach that game"))


func leave() -> void:
	if multiplayer.multiplayer_peer is ENetMultiplayerPeer:
		multiplayer.multiplayer_peer.close()
		multiplayer.multiplayer_peer = OfflineMultiplayerPeer.new()
	_beacon.close()
	members = []
	playing = false


func _close(reason: String) -> void:
	leave()
	closed.emit(reason)


## Notices when a device disappears without saying goodbye.
func _set_timeout(peer: int) -> void:
	var connection: ENetPacketPeer = multiplayer.multiplayer_peer.get_peer(peer)
	if connection:
		connection.set_timeout(32, SILENCE, SILENCE)


func _on_peer_left(peer: int) -> void:
	if not multiplayer.is_server():
		return
	members = members.filter(func(member: Dictionary) -> bool: return member.peer != peer)
	_sync()


@rpc("any_peer", "reliable")
func _hello(version: int, player_name: String) -> void:
	var peer := multiplayer.get_remote_sender_id()
	if not is_host() or members.any(func(member: Dictionary) -> bool: return member.peer == peer):
		return
	if version != VERSION:
		_refuse.rpc_id(peer, "That game runs a different version")
	elif playing:
		_refuse.rpc_id(peer, "That match has already started")
	elif members.size() >= size:
		_refuse.rpc_id(peer, "That game is full")
	else:
		members.append({"peer": peer, "name": _free_name(clean(player_name, MAX_NAME))})
		_sync()


## Two players with the same name become "Mimi" and "Mimi 2".
func _free_name(wanted: String) -> String:
	if wanted == "":
		wanted = "Player"
	var taken := members.map(func(member: Dictionary) -> String: return member.name.to_lower())
	var free := wanted
	var number := 2
	while free.to_lower() in taken:
		free = "%s %d" % [wanted.left(MAX_NAME - 2).strip_edges(), number]
		number += 1
	return free


@rpc("authority", "reliable")
func _refuse(reason: String) -> void:
	_close(reason)


func _sync() -> void:
	_send(_update.bind(title, size, limit, playing, members))


## Calls a function on every computer in the room, this one included.
func _send(function: Callable) -> void:
	for member: Dictionary in members:
		if member.peer != 1:
			function.rpc_id(member.peer)
	function.call()


@rpc("authority", "reliable")
func _update(new_title: String, new_size: int, new_limit: int, is_playing: bool,
		new_members: Array) -> void:
	title = new_title
	size = new_size
	limit = new_limit
	playing = is_playing
	members = new_members
	changed.emit()


# --- The match ---------------------------------------------------------------

func start_match() -> void:
	if not is_host() or members.size() < 2:
		return
	var seats := {}
	var names := {}
	for i in members.size():
		seats[members[i].peer] = "player%d" % (i + 1)
		names["player%d" % (i + 1)] = members[i].name
	var options := {"players": seats.values(), "seed": randi()}
	if limit > 0:
		options.limit = limit
	_referee = Rules.create_game(options)
	playing = true
	_sync()
	_send(_begin.bind(options, seats, names))


## The host opens the lobby again after a match.
func reopen() -> void:
	if is_host() and playing:
		playing = false
		_sync()


@rpc("authority", "reliable")
func _begin(options: Dictionary, seats: Dictionary, names: Dictionary) -> void:
	match_options = options
	_seats = seats
	actions = []
	Match.mode = "pvp"
	Match.players = options.players
	Match.custom_names = names
	get_tree().paused = false
	get_tree().change_scene_to_file("res://match/match.tscn")


## Sends your move. The turn is how many moves came before it: if the host has
## already played for you, a late move doesn't count for your next turn.
func submit(turn: int, action: Dictionary) -> void:
	if is_host():
		accept(my_player(), turn, action)
	elif is_open():
		_submit.rpc_id(1, turn, action)


@rpc("any_peer", "reliable")
func _submit(turn: int, action: Dictionary) -> void:
	if is_host():
		accept(_seats.get(multiplayer.get_remote_sender_id(), ""), turn, action)


## Host only: passes a move on to everyone if it is allowed.
func accept(player: String, turn: int, action: Dictionary) -> void:
	if (not playing or turn != actions.size() or _referee.phase == "over"
			or Rules.current_player(_referee).id != player
			or action not in Rules.legal_actions(_referee)):
		return
	Rules.apply_action(_referee, action)
	_send(_act.bind(action))


@rpc("authority", "reliable")
func _act(action: Dictionary) -> void:
	actions.append(action)
	action_arrived.emit()
