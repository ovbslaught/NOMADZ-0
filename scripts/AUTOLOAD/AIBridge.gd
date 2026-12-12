extends Node

const PORT: int = 9080
var tcp_server := TCPServer.new()
var peers: Array[WebSocketPeer] = []

func _ready() -> void:
if tcp_server.listen(PORT, "127.0.0.1") != OK:
d to port %d" % PORT)
else:
t("[AIBridge] Listening for Agent connections on ws://127.0.0.1:%d" % PORT)

func _process(_delta: float) -> void:
while tcp_server.is_connection_available():
n = tcp_server.take_connection()
ew()
n)
d(ws_peer)
t("[AIBridge] Agent client connected.")

var active_peers: Array[WebSocketPeer] = []
for peer in peers:
:
d(peer)
t() > 0:
dle_rpc(peer, packet.get_string_from_utf8())
NECTING or state == WebSocketPeer.STATE_CLOSING:
d(peer)
peers = active_peers

func _handle_rpc(peer: WebSocketPeer, json_str: String) -> void:
var json = JSON.new()
if json.parse(json_str) != OK: return
var req = json.get_data()
if not req is Dictionary or not req.has("method"): return

var req_id = req.get("id", null)
var method = req.get("method", "")
var params = req.get("params", {})

match method:
gine.get_frames_per_second(),
ode_count": Performance.get_monitor(Performance.OBJECT_NODE_COUNT)
.stringify({"jsonrpc": "2.0", "id": req_id, "result": telemetry})
d_text(payload)
