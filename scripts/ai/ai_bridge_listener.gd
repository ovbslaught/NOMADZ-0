extends Node
class_name AiBridgeListener

signal command_received(cmd: String, payload: Dictionary)

@export var listen_port: int = 19081
@export var auto_start: bool = true

var _server: TCPServer = TCPServer.new()
var _peers: Array[StreamPeerTCP] = []


func _ready() -> void:
	if auto_start:
		start_listener()


func start_listener() -> int:
	var err: int = _server.listen(listen_port, "127.0.0.1")
	if err != OK:
		push_warning("AiBridgeListener failed on port %d (err=%d)" % [listen_port, err])
	return err


func _process(_delta: float) -> void:
	if _server.is_listening() and _server.is_connection_available():
		var peer: StreamPeerTCP = _server.take_connection()
		if peer != null:
			_peers.append(peer)
	for i in range(_peers.size() - 1, -1, -1):
		var peer: StreamPeerTCP = _peers[i]
		peer.poll()
		if peer.get_status() != StreamPeerTCP.STATUS_CONNECTED:
			_peers.remove_at(i)
			continue
		var avail: int = peer.get_available_bytes()
		if avail > 0:
			var raw: String = peer.get_utf8_string(avail).strip_edges()
			_handle_packet(peer, raw)


func _handle_packet(peer: StreamPeerTCP, raw: String) -> void:
	var parsed: Variant = JSON.parse_string(raw)
	if typeof(parsed) != TYPE_DICTIONARY:
		peer.put_utf8_string("{"ok":false,"error":"invalid_json"}\n")
		return
	var data: Dictionary = parsed
	var cmd: String = str(data.get("cmd", "ping"))
	if cmd == "ping":
		peer.put_utf8_string("{"ok":true,"service":"nomadz0_ai_bridge"}\n")
		return
	command_received.emit(cmd, data)
	peer.put_utf8_string("{"ok":true,"dispatched":true}\n")


func _exit_tree() -> void:
	for peer in _peers:
		peer.disconnect_from_host()
	_peers.clear()
	if _server.is_listening():
		_server.stop()
