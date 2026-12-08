extends Node
# WorldServer autoload — WebSocket bridge for agent clients (protocol v0.1).
# Listens on ws://127.0.0.1:7777. Speaks the nn.py protocol:
#   HELLO / REHYDRATE -> SPAWN {entity_id, position}
#   INPUT {move, look} -> STATE {self: {position, yaw}, tick}
#   CHECKPOINT -> CHECKPOINT_ACK (client also saves its own file)
#   CHAT -> printed to the Godot console / bus
# Registered in project.godot [autoload]. No scene file touched.
# Added 2026-11-24 for the ん (nn) agent runtime proof-of-life run.

const PORT := 7777
const MOVE_STEP := 0.1

var _tcp := TCPServer.new()
var _peers := {}
var _next_entity := 1
var _seq := 1
var _tick := 0


func _ready() -> void:
	var err := _tcp.listen(PORT, "127.0.0.1")
	if err != OK:
		push_error("[WorldServer] listen failed on %d: %s" % [PORT, err])
		return
	print("[WorldServer] listening ws://127.0.0.1:%d" % PORT)


func _process(_delta: float) -> void:
	if _tcp.is_connection_available():
		var stream := _tcp.take_connection()
		var ws := WebSocketPeer.new()
		var err := ws.accept_stream(stream)
		if err != OK:
			push_error("[WorldServer] WS handshake failed: %s" % err)
		else:
			_peers[ws.get_instance_id()] = {
				"ws": ws,
				"agent_id": "",
				"entity_id": "",
				"position": Vector3(0, 1, 0),
				"yaw": 0.0,
			}
			print("[WorldServer] new connection, awaiting HELLO")
	for id in _peers.keys():
		var p: Dictionary = _peers[id]
		var ws: WebSocketPeer = p["ws"]
		ws.poll()
		var state := ws.get_ready_state()
		if state == WebSocketPeer.STATE_OPEN:
			while ws.get_available_packet_count() > 0:
				var pkt := ws.get_packet()
				_handle(p, pkt.get_string_from_utf8())
		elif state == WebSocketPeer.STATE_CLOSED:
			print("[WorldServer] peer closed: %s" % p.get("agent_id", "?"))
			_peers.erase(id)


func _handle(p: Dictionary, raw: String) -> void:
	var parsed: Variant = JSON.parse_string(raw)
	if parsed == null or not (parsed is Dictionary):
		push_warning("[WorldServer] unparseable packet: %s" % raw.left(120))
		return
	var msg: Dictionary = parsed
	var mtype: String = msg.get("type", "")
	var agent_id: String = msg.get("from", "")
	match mtype:
		"HELLO", "REHYDRATE":
			var entity_id := "ent-%03d" % _next_entity
			_next_entity += 1
			p["agent_id"] = agent_id
			p["entity_id"] = entity_id
			var spawn_pos := Vector3(0, 1, 0)
			var payload: Dictionary = msg.get("payload", {})
			if mtype == "REHYDRATE" and payload.has("last_world_state"):
				var last: Dictionary = payload["last_world_state"]
				if last.has("entity_id"):
					entity_id = str(last["entity_id"])
					p["entity_id"] = entity_id
				if last.has("position"):
					spawn_pos = _vec3(last["position"])
			elif payload.has("spawn_hint"):
				spawn_pos = _vec3(payload["spawn_hint"])
			p["position"] = spawn_pos
			print("[WorldServer] %s %s -> %s at %s" % [mtype, agent_id, entity_id, spawn_pos])
			_send(p, "SPAWN", agent_id, {
				"entity_id": entity_id,
				"position": _pos_dict(spawn_pos),
			})
		"INPUT":
			var payload: Dictionary = msg.get("payload", {})
			var move: Dictionary = payload.get("move", {})
			var pos: Vector3 = p["position"]
			pos.x += float(move.get("x", 0.0)) * MOVE_STEP
			pos.z += float(move.get("z", 0.0)) * MOVE_STEP
			p["position"] = pos
			if payload.has("look"):
				var look: Dictionary = payload["look"]
				p["yaw"] = float(look.get("yaw", p["yaw"]))
			_tick += 1
			_send(p, "STATE", agent_id, {
				"self": {"position": _pos_dict(pos), "yaw": p["yaw"]},
				"tick": _tick,
			})
		"CHECKPOINT":
			print("[WorldServer] CHECKPOINT from %s (%s)" % [agent_id, msg.get("payload", {}).get("reason", "?")])
			_send(p, "CHECKPOINT_ACK", agent_id, {"ok": true})
		"CHAT":
			print("[BUS] %s: %s" % [agent_id, msg.get("payload", {}).get("text", "")])
		_:
			push_warning("[WorldServer] unknown type: %s" % mtype)


func _send(p: Dictionary, mtype: String, to_id: String, payload: Dictionary) -> void:
	var ws: WebSocketPeer = p["ws"]
	_seq += 1
	var msg := {
		"v": "0.1",
		"id": "msg-%d" % _seq,
		"ts": Time.get_unix_time_from_system(),
		"from": "world",
		"to": to_id,
		"type": mtype,
		"seq": _seq,
		"payload": payload,
	}
	ws.send_text(JSON.stringify(msg))


func _vec3(d: Dictionary) -> Vector3:
	return Vector3(float(d.get("x", 0.0)), float(d.get("y", 1.0)), float(d.get("z", 0.0)))


func _pos_dict(v: Vector3) -> Dictionary:
	return {"x": v.x, "y": v.y, "z": v.z}
