@tool
extends EditorPlugin
## NOMADZ Control — JSON-lines server inside the Godot editor.
## Lets agents drive the editor without touching the mouse:
##   status, scene_tree, open_scene, run, run_current, stop,
##   reload, screenshot, get_script, set_script, ping
## Listens on 0.0.0.0:8931. One JSON object per line, one reply per line.
## No auth — bind is for the tailnet / localhost only. Never expose publicly.

const PORT := 8931
const VERSION := "nomadz_control 1.0"

var _server: TCPServer = null
var _clients: Array = []


func _enter_tree() -> void:
	_server = TCPServer.new()
	var err := _server.listen(PORT, "*")
	if err != OK:
		push_error("[nomadz_control] listen failed: %s" % err)
	else:
		print("[nomadz_control] listening on 0.0.0.0:%d" % PORT)


func _exit_tree() -> void:
	for c in _clients:
		(c["peer"] as StreamPeerTCP).disconnect_from_host()
	_clients.clear()
	if _server != null:
		_server.stop()
		_server = null


func _process(_delta: float) -> void:
	if _server != null and _server.is_connection_available():
		var peer := _server.take_connection()
		_clients.append({"peer": peer, "buf": PackedByteArray()})
	var dead: Array = []
	for c in _clients:
		var peer: StreamPeerTCP = c["peer"]
		if peer.get_status() != StreamPeerTCP.STATUS_CONNECTED:
			dead.append(c)
			continue
		var n := peer.get_available_bytes()
		if n > 0:
			var res := peer.get_data(n)
			if res[0] == OK:
				(c["buf"] as PackedByteArray).append_array(res[1])
				_drain_lines(c)
	for c in dead:
		_clients.erase(c)


func _drain_lines(c: Dictionary) -> void:
	var peer: StreamPeerTCP = c["peer"]
	while true:
		var buf: PackedByteArray = c["buf"]
		var idx := buf.find(10)
		if idx < 0:
			return
		var line_bytes := buf.slice(0, idx)
		c["buf"] = buf.slice(idx + 1, buf.size())
		var text := line_bytes.get_string_from_utf8().strip_edges()
		if text == "":
			continue
		var reply := _dispatch(text)
		peer.put_data((reply + "\n").to_utf8_buffer())


func _dispatch(text: String) -> String:
	var parsed := JSON.parse_string(text)
	if typeof(parsed) != TYPE_DICTIONARY:
		return _err("bad json")
	var cmd := str(parsed.get("cmd", ""))
	match cmd:
		"ping":
			return _ok({"pong": true, "version": VERSION})
		"status":
			return _ok(_status())
		"scene_tree":
			return _ok({"tree": _tree()})
		"open_scene":
			var p := str(parsed.get("path", ""))
			if p == "":
				return _err("path required")
			EditorInterface.open_scene_from_path(p)
			return _ok({"opened": p})
		"run":
			EditorInterface.play_main_scene()
			return _ok({"playing": true})
		"run_current":
			EditorInterface.play_current_scene()
			return _ok({"playing": true})
		"stop":
			EditorInterface.stop_playing_scene()
			return _ok({"playing": false})
		"reload":
			EditorInterface.get_resource_filesystem().scan()
			return _ok({"rescanned": true})
		"screenshot":
			return _screenshot(str(parsed.get("path", "user://nomadz_control_shot.png")))
		"get_script":
			var gp := str(parsed.get("path", ""))
			if gp == "" or not FileAccess.file_exists(gp):
				return _err("no such file: " + gp)
			return _ok({"path": gp, "text": FileAccess.get_file_as_string(gp)})
		"set_script":
			var sp := str(parsed.get("path", ""))
			var stext := str(parsed.get("text", ""))
			if sp == "":
				return _err("path required")
			var f := FileAccess.open(sp, FileAccess.WRITE)
			if f == null:
				return _err("cannot write: " + sp)
			f.store_string(stext)
			f.close()
			EditorInterface.get_resource_filesystem().scan()
			return _ok({"wrote": sp, "bytes": stext.length()})
		_:
			return _err("unknown cmd: " + cmd)


func _status() -> Dictionary:
	var scene := EditorInterface.get_edited_scene_root()
	return {
		"godot": str(Engine.get_version_info().get("string", "")),
		"playing": EditorInterface.is_playing_scene(),
		"edited_scene": scene.get_scene_file_path() if scene != null else "",
	}


func _tree() -> Dictionary:
	var root := EditorInterface.get_edited_scene_root()
	if root == null:
		return {"error": "no edited scene"}
	return _node_dict(root, 0)


func _node_dict(n: Node, depth: int) -> Dictionary:
	var d := {"name": n.name, "type": n.get_class(), "path": str(n.get_path())}
	if depth < 6:
		var kids: Array = []
		for ch in n.get_children():
			kids.append(_node_dict(ch, depth + 1))
		d["children"] = kids
	return d


func _screenshot(path: String) -> String:
	var vp := get_viewport()
	if vp == null:
		return _err("no viewport")
	var img := vp.get_texture().get_image()
	var err := img.save_png(path)
	if err != OK:
		return _err("save failed: %s" % err)
	return _ok({"saved": path, "size": [img.get_width(), img.get_height()]})


func _ok(data: Dictionary) -> String:
	var d := {"ok": true}
	d.merge(data)
	return JSON.stringify(d)


func _err(msg: String) -> String:
	return JSON.stringify({"ok": false, "error": msg})
