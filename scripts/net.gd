extends Node
## Connecting players, plus a built-in "bad connection" simulator.
##
## Every message handler passes through receive(). With the simulator off that
## is a plain call. With it on, messages arrive late, unevenly, or not at all,
## so problems show up on one PC instead of on a friend's.

signal started
signal failed(reason: String)
signal peer_left(id: int)
signal ended(reason: String)

const DEFAULT_PORT := 24545
const MAX_PLAYERS := 6

## One-way simulated delay in milliseconds, applied on the receiving side.
var lag_ms := 0.0
## Extra random delay on top, in milliseconds.
var jitter_ms := 0.0
## Percent of unreliable messages thrown away.
var loss_percent := 0.0

## The time at the start of this frame. All playback uses it, so everything on
## screen belongs to the same instant even if the PC hiccups mid-frame.
var frame_time := 0.0

static var _held := 0.0         # when the clock was stopped, or 0
static var _lost := 0.0         # how long it has stood still in all
var _waiting: Array[Dictionary] = []
var _last_reliable_due := 0.0


func _ready() -> void:
	lag_ms = Args.number("lag")
	jitter_ms = Args.number("jitter")
	loss_percent = Args.number("loss")
	multiplayer.connected_to_server.connect(func() -> void:
		_steady(1)
		started.emit())
	multiplayer.peer_connected.connect(func(id: int) -> void:
		if is_host():
			_steady(id))
	multiplayer.connection_failed.connect(func() -> void:
		_drop()
		failed.emit("Could not reach that address."))
	multiplayer.server_disconnected.connect(func() -> void:
		_drop()
		ended.emit("The host left, so the flight is over."))
	multiplayer.peer_disconnected.connect(func(id: int) -> void: peer_left.emit(id))


## The network library drops quick updates on purpose when replies take uneven
## time, in a pattern that can block one kind (the fighters) for seconds. We
## send little, at a fixed rate, so it must never do that.
func _steady(id: int) -> void:
	var peer := multiplayer.multiplayer_peer as ENetMultiplayerPeer
	if peer and peer.get_peer(id):
		if Args.has("throttle"):        # tests bring the problem back with --throttle=32
			peer.get_peer(id).throttle_configure(100, 0, int(Args.number("throttle")))
		else:
			peer.get_peer(id).throttle_configure(5000, ENetPacketPeer.PACKET_THROTTLE_SCALE, 0)


## How much the library lets through, from 0 to 1, on the worst connection.
func let_through() -> float:
	var out := 1.0
	var peer := multiplayer.multiplayer_peer as ENetMultiplayerPeer
	if peer:
		for one: ENetPacketPeer in peer.host.get_peers():
			if one.is_active():
				out = minf(out, one.get_statistic(ENetPacketPeer.PEER_PACKET_THROTTLE) / ENetPacketPeer.PACKET_THROTTLE_SCALE)
	return out


func _exit_tree() -> void:
	# Say goodbye properly, so the others are told at once.
	if is_online():
		multiplayer.multiplayer_peer.close()


static func now() -> float:
	return (_held if _held > 0.0 else Time.get_ticks_usec() / 1000000.0) - _lost


## Stops the clock, while a player who is alone has the menu open.
static func hold(yes: bool) -> void:
	var time := Time.get_ticks_usec() / 1000000.0
	if yes and _held == 0.0:
		_held = time
	elif not yes and _held > 0.0:
		_lost += time - _held
		_held = 0.0


func host(port := DEFAULT_PORT) -> bool:
	var peer := ENetMultiplayerPeer.new()
	var error := peer.create_server(port, MAX_PLAYERS - 1)
	if error != OK:
		failed.emit("Could not host on port %d. Is the game already hosting?" % port)
		return false
	multiplayer.multiplayer_peer = peer
	started.emit()
	return true


func join(address: String, port := DEFAULT_PORT) -> bool:
	var peer := ENetMultiplayerPeer.new()
	if peer.create_client(address, port) != OK:
		failed.emit("That address does not look right.")
		return false
	multiplayer.multiplayer_peer = peer
	return true


func leave() -> void:
	_drop()


func is_online() -> bool:
	return multiplayer.has_multiplayer_peer() \
		and not multiplayer.multiplayer_peer is OfflineMultiplayerPeer


func my_id() -> int:
	return multiplayer.get_unique_id()


func is_host() -> bool:
	return multiplayer.is_server()


func receive(reliable: bool, action: Callable) -> void:
	if lag_ms <= 0.0 and jitter_ms <= 0.0 and loss_percent <= 0.0:
		action.call()
		return
	if not reliable and randf() * 100.0 < loss_percent:
		return
	var due := now() + (lag_ms + randf() * jitter_ms) / 1000.0
	if reliable:
		# Reliable messages must keep their order, exactly like the real thing.
		due = maxf(due, _last_reliable_due)
		_last_reliable_due = due
	_waiting.append({"due": due, "action": action})


func _process(_delta: float) -> void:
	frame_time = now()
	if _waiting.is_empty():
		return
	var time := now()
	var ready_now: Array[Dictionary] = []
	var later: Array[Dictionary] = []
	for item in _waiting:
		if item.due <= time:
			ready_now.append(item)
		else:
			later.append(item)
	_waiting = later
	# Appending order breaks ties, which keeps reliable messages in sequence.
	for item in ready_now:
		item.action.call()


func _drop() -> void:
	_waiting.clear()
	_last_reliable_due = 0.0
	if multiplayer.multiplayer_peer:
		multiplayer.multiplayer_peer.close()
	multiplayer.multiplayer_peer = OfflineMultiplayerPeer.new()
