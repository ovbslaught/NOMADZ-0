extends Node
## VULTURE:AI — In-Game Matrix-Style Agentic Copilot (Local Ollama + Remote Colab/Kaggle Boost).
## Press F9 (or Switch Pro Back + R1) while running around NOMADZ-0 to talk to your AI copilot
## and spawn rigged enemies, NPCs, destructible voxel structures, RetroArch cabinets, vehicles,
## switch visual shaders (Norfolk Fever-Dream / Animal Well 2.5D), teleport, or eval live GDScript!

const CFG_PATH := "user://vulture_copilot_cfg.json"
const SPAWN_SAVE_PATH := "user://vulture_matrix_spawns.json"
const DEFAULT_ENDPOINT := "http://127.0.0.1:11434"
const DEFAULT_MODEL := "qwen2.5-coder:3b"

const RIG_DRIVER := preload("res://scripts/rig_locomotion_driver.gd")
const AI_NPC_SCRIPT := preload("res://scripts/ai_test_npc.gd")
const SUB_SCRIPT := preload("res://scripts/nomadz_submersible.gd")
const SHIP_SCRIPT := preload("res://scripts/nomadz_ship.gd")

const ENEMY_MODELS := {
	"cyclops": ["CYCLOPS RAIDER", "res://enemy/baddies/cyclops_rig.glb", 1.85],
	"mech": ["RED MECH SENTINEL", "res://enemy/red_robot/model/red_robot.glb", 2.45],
	"robot": ["RED MECH SENTINEL", "res://enemy/red_robot/model/red_robot.glb", 2.45],
	"arachnid": ["ARACHNID WARRIOR", "res://player/starship_troopers_arachnid_warrior.glb", 1.95],
	"bug": ["ARACHNID WARRIOR", "res://player/starship_troopers_arachnid_warrior.glb", 1.95],
	"paratroopa": ["PARATROOPA DRONE", "res://player/paratroopa.glb", 1.55],
	"bloodfang": ["BLOODFANG HUNTER", "res://assets/bk_assets/models/bloodfang_monster/bloodfang.glb", 2.1],
	"golem": ["STONE GOLEM BRUTE", "res://assets/bk_assets/models/stone_golem/stone_golem.glb", 2.6],
	"cockroach": ["CYBER COCKROACH", "res://assets/bk_assets/models/cockroach/cockroach.glb", 1.55],
}

const NPC_MODELS := {
	"echo": ["ECHO", "res://player/female_anime.glb", 1.75],
	"fritz": ["FRITZ", "res://player/robot_cyberpunk_character.glb", 1.95],
	"jonah": ["JONAH", "res://player/astronaut_v2.glb", 1.85],
	"spiff": ["SPIFF", "res://player/cyberpunk_character.glb", 1.82],
	"shell": ["SHELL", "res://player/dragon_armor_character.glb", 2.05],
	"surfer": ["SILVER SURFER", "res://player/silver_surfer_character.glb", 1.88],
	"coat": ["COAT NOMAD", "res://assets/bk_assets/models/cyberpunk-rigged-character/cyberpunk_coat_opt.glb", 1.85],
}

const TELEPORT_SPOTS := {
	"norfolk": Vector3(0.0, 4.5, 0.0),
	"spawn": Vector3(0.0, 4.5, 0.0),
	"pier": Vector3(-40.0, 5.5, -620.0),
	"beach": Vector3(12.0, 4.5, -585.0),
	"ocean": Vector3(16.0, 2.5, -650.0),
	"crater": Vector3(0.0, -34.0, -1750.0),
	"willoughby": Vector3(-6400.0, 14.0, -1850.0),
	"naval": Vector3(-5400.0, 10.0, 200.0),
	"arcade": Vector3(600.0, 12.0, -4200.0),
	"space": Vector3(0.0, 240.0, -400.0),
}

var endpoint_url: String = DEFAULT_ENDPOINT
var active_model: String = DEFAULT_MODEL
var available_models: PackedStringArray = PackedStringArray()
var ollama_online: bool = false
var _busy: bool = false
var _chat_history: Array[Dictionary] = []
var _spawned_records: Array[Dictionary] = []
var _spawned_nodes: Array[Node] = []

var _http_tags: HTTPRequest
var _http_chat: HTTPRequest
var _layer: CanvasLayer
var _panel: PanelContainer
var _status_lbl: Label
var _endpoint_edit: LineEdit
var _model_opt: OptionButton
var _log_rtl: RichTextLabel
var _input_edit: LineEdit
var _send_btn: Button
var _prev_mouse_mode: int = Input.MOUSE_MODE_VISIBLE
var _open: bool = false

func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	_load_cfg()
	_http_tags = HTTPRequest.new()
	_http_tags.timeout = 5.0
	_http_tags.request_completed.connect(_on_tags_done)
	add_child(_http_tags)

	_http_chat = HTTPRequest.new()
	_http_chat.timeout = 45.0
	_http_chat.request_completed.connect(_on_chat_done)
	add_child(_http_chat)

	_build_ui()
	call_deferred("ping_ollama")

func is_open() -> bool:
	return _open

func toggle_ui() -> void:
	if _open:
		close_ui()
	else:
		open_ui()

func open_ui() -> void:
	if _layer == null:
		return
	_prev_mouse_mode = Input.mouse_mode
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
	_layer.visible = true
	_open = true
	if _input_edit != null:
		_input_edit.grab_focus()
	ping_ollama()

func close_ui() -> void:
	if _layer == null:
		return
	_layer.visible = false
	_open = false
	Input.mouse_mode = _prev_mouse_mode

func _unhandled_input(event: InputEvent) -> void:
	if event is InputEventKey and (event as InputEventKey).pressed and not (event as InputEventKey).echo:
		var kc := (event as InputEventKey).physical_keycode
		if kc == KEY_F9:
			toggle_ui()
			get_viewport().set_input_as_handled()
		elif kc == KEY_ESCAPE and _open:
			close_ui()
			get_viewport().set_input_as_handled()

func _process(_delta: float) -> void:
	# Switch Pro Controller chord: Back/Minus + R1 toggles VULTURE Copilot
	for dev in Input.get_connected_joypads():
		if Input.is_joy_button_pressed(dev, JOY_BUTTON_BACK) and Input.is_joy_button_pressed(dev, JOY_BUTTON_RIGHT_SHOULDER):
			if not has_meta("_joy_toggle_lock"):
				set_meta("_joy_toggle_lock", true)
				toggle_ui()
			return
	if has_meta("_joy_toggle_lock"):
		remove_meta("_joy_toggle_lock")

func _load_cfg() -> void:
	if not FileAccess.file_exists(CFG_PATH):
		return
	var f := FileAccess.open(CFG_PATH, FileAccess.READ)
	if f == null:
		return
	var parsed = JSON.parse_string(f.get_as_text())
	f.close()
	if parsed is Dictionary:
		endpoint_url = String(parsed.get("endpoint", DEFAULT_ENDPOINT)).rstrip("/")
		active_model = String(parsed.get("model", DEFAULT_MODEL))

func _save_cfg() -> void:
	var f := FileAccess.open(CFG_PATH, FileAccess.WRITE)
	if f == null:
		return
	f.store_string(JSON.stringify({"endpoint": endpoint_url, "model": active_model}, "\t"))
	f.close()

func ping_ollama() -> void:
	if _http_tags == null:
		return
	_http_tags.cancel_request()
	var url := endpoint_url.rstrip("/") + "/api/tags"
	var err := _http_tags.request(url)
	if err != OK:
		ollama_online = false
		_update_status("OLLAMA OFFLINE (err %d) — Local Matrix commands still work" % err, Color(1.0, 0.5, 0.35))

func _on_tags_done(result: int, code: int, _headers: PackedStringArray, body: PackedByteArray) -> void:
	if result != HTTPRequest.RESULT_SUCCESS or code < 200 or code >= 300:
		ollama_online = false
		_update_status("OLLAMA OFFLINE (%s) — Local Matrix commands active" % endpoint_url, Color(1.0, 0.52, 0.32))
		return
	var parsed = JSON.parse_string(body.get_string_from_utf8())
	available_models.clear()
	if parsed is Dictionary and parsed.get("models") is Array:
		for m in (parsed["models"] as Array):
			if m is Dictionary and m.has("name"):
				available_models.append(String(m["name"]))
	ollama_online = available_models.size() > 0
	if _model_opt != null:
		_model_opt.clear()
		var sel_idx := 0
		for i in available_models.size():
			_model_opt.add_item(available_models[i])
			if available_models[i] == active_model:
				sel_idx = i
		if available_models.size() > 0:
			_model_opt.select(sel_idx)
			active_model = available_models[sel_idx]
	_update_status("OLLAMA LIVE (%d models @ %s)" % [available_models.size(), endpoint_url], Color(0.28, 1.0, 0.65))

func _build_ui() -> void:
	_layer = CanvasLayer.new()
	_layer.name = "VultureCopilotUI"
	_layer.layer = 32
	_layer.visible = false
	add_child(_layer)

	_panel = PanelContainer.new()
	_panel.set_anchors_preset(Control.PRESET_RIGHT_WIDE)
	_panel.offset_left = -520
	_panel.offset_top = 18
	_panel.offset_right = -18
	_panel.offset_bottom = -18
	var sb := StyleBoxFlat.new()
	sb.bg_color = Color(0.03, 0.045, 0.08, 0.92)
	sb.border_color = Color(0.18, 0.96, 0.88, 0.9)
	sb.set_border_width_all(2)
	sb.set_corner_radius_all(8)
	sb.set_content_margin_all(12)
	_panel.add_theme_stylebox_override("panel", sb)
	_layer.add_child(_panel)

	var vbox := VBoxContainer.new()
	vbox.add_theme_constant_override("separation", 8)
	_panel.add_child(vbox)

	# Header
	var hdr := HBoxContainer.new()
	vbox.add_child(hdr)
	var title := Label.new()
	title.text = "VULTURE:AI MATRIX COPILOT  [F9]"
	title.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	title.add_theme_font_size_override("font_size", 17)
	title.add_theme_color_override("font_color", Color(0.22, 1.0, 0.90))
	hdr.add_child(title)
	var close_btn := Button.new()
	close_btn.text = "X"
	close_btn.pressed.connect(close_ui)
	hdr.add_child(close_btn)

	_status_lbl = Label.new()
	_status_lbl.text = "Connecting to Ollama..."
	_status_lbl.add_theme_font_size_override("font_size", 12)
	vbox.add_child(_status_lbl)

	# Endpoint + Model bar (supports Local Ollama OR Colab/Kaggle GPU Ollama URL!)
	var ep_row := HBoxContainer.new()
	ep_row.add_theme_constant_override("separation", 6)
	vbox.add_child(ep_row)
	_endpoint_edit = LineEdit.new()
	_endpoint_edit.text = endpoint_url
	_endpoint_edit.placeholder_text = "http://127.0.0.1:11434 or Colab/Kaggle URL"
	_endpoint_edit.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	ep_row.add_child(_endpoint_edit)
	var conn_btn := Button.new()
	conn_btn.text = "Ping"
	conn_btn.pressed.connect(func():
		endpoint_url = _endpoint_edit.text.strip_edges().rstrip("/")
		if endpoint_url.is_empty():
			endpoint_url = DEFAULT_ENDPOINT
		_save_cfg()
		ping_ollama()
	)
	ep_row.add_child(conn_btn)
	_model_opt = OptionButton.new()
	_model_opt.custom_minimum_size = Vector2(145, 0)
	_model_opt.item_selected.connect(func(idx: int):
		if idx >= 0 and idx < available_models.size():
			active_model = available_models[idx]
			_save_cfg()
	)
	ep_row.add_child(_model_opt)

	# Quick Matrix Spawn Strip
	var qrow := HFlowContainer.new()
	qrow.add_theme_constant_override("h_separation", 4)
	qrow.add_theme_constant_override("v_separation", 4)
	vbox.add_child(qrow)
	var quicks := [
		["+Mech", "/spawn mech"],
		["+Cyclops", "/spawn cyclops"],
		["+VoxelTower", "/voxel tower"],
		["+Cabinet", "/cabinet"],
		["+Sub", "/vehicle sub"],
		["+Echo", "/npc echo"],
		["2.5D Well", "/style arcade_25d"],
		["Norfolk 3D", "/style norfolk"],
		["Save", "/save"],
		["Clear", "/clear"],
	]
	for q in quicks:
		var b := Button.new()
		b.text = String(q[0])
		var cmd := String(q[1])
		b.pressed.connect(func(): submit_prompt(cmd))
		qrow.add_child(b)

	# Chat / World Execution Log
	_log_rtl = RichTextLabel.new()
	_log_rtl.bbcode_enabled = true
	_log_rtl.scroll_following = true
	_log_rtl.size_flags_vertical = Control.SIZE_EXPAND_FILL
	vbox.add_child(_log_rtl)
	_append_log("[color=#38ffd8]VULTURE:AI ready.[/color] Ask in plain English or use [color=#ff88dd]/spawn, /voxel, /cabinet, /npc, /vehicle, /style, /tp, /25d, /fly, /gd <code>[/color].")

	# Prompt Input
	var in_row := HBoxContainer.new()
	in_row.add_theme_constant_override("separation", 6)
	vbox.add_child(in_row)
	_input_edit = LineEdit.new()
	_input_edit.placeholder_text = "Spawn a voxel fort, red mech, arcade cabinet, or ask AI..."
	_input_edit.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_input_edit.text_submitted.connect(func(t: String): submit_prompt(t))
	in_row.add_child(_input_edit)
	_send_btn = Button.new()
	_send_btn.text = "EXEC"
	_send_btn.pressed.connect(func(): submit_prompt(_input_edit.text))
	in_row.add_child(_send_btn)

func _update_status(msg: String, col: Color) -> void:
	if _status_lbl != null:
		_status_lbl.text = msg
		_status_lbl.add_theme_color_override("font_color", col)

func _append_log(bbcode: String) -> void:
	if _log_rtl != null:
		_log_rtl.append_text(bbcode + "\n")

func submit_prompt(raw_text: String) -> void:
	var txt := raw_text.strip_edges()
	if txt.is_empty():
		return
	if _input_edit != null:
		_input_edit.text = ""
	_append_log("[color=#a6d8ff]> " + txt.replace("[", "(") + "[/color]")

	# Fast-path direct Matrix slash commands (0 ms latency, works even offline)
	if txt.begins_with("/"):
		var msg := _run_slash_command(txt)
		_append_log("[color=#4cff9a]" + msg + "[/color]")
		return

	# If Ollama is online, ask local/remote LLM for reply + structured Matrix actions!
	if ollama_online and not _busy:
		_query_ollama(txt)
	else:
		# Fallback deterministic Matrix intent parser so live spawning never stalls
		var fallback := _fallback_parse_and_exec(txt)
		_append_log("[color=#ffcc66]" + fallback + "[/color]")

func _query_ollama(user_prompt: String) -> void:
	_busy = true
	if _send_btn != null:
		_send_btn.disabled = true
	_update_status("Thinking (%s)..." % active_model, Color(1.0, 0.85, 0.35))

	var player := _find_player()
	var ppos := player.global_position if player != null else Vector3.ZERO
	var scene_name: String = String(get_tree().current_scene.name) if (get_tree() != null and get_tree().current_scene != null) else "Unknown"
	var sys_prompt := """You are VULTURE:AI, an in-game Matrix-style Godot 4.8 copilot inside NOMADZ-0 (player pos: %.1f, %.1f, %.1f in scene %s).
Respond ONLY with valid JSON:
{"reply": "short 1-sentence answer", "actions": [{"op": "...", ...}]}
Allowed ops:
- {"op":"spawn_enemy","kind":"cyclops|mech|arachnid|paratroopa|bloodfang|golem|cockroach","count":1,"dist":8.0}
- {"op":"spawn_npc","kind":"echo|fritz|jonah|spiff|shell|surfer|coat","dist":5.0}
- {"op":"spawn_voxel","shape":"tower|wall|ramp|arch|monolith|bunker","dist":8.0}
- {"op":"spawn_cabinet","name":"MATRIX ARCADE","system":"snes|nes|atari2600|gba|genesis|n64|psx|mame","dist":5.0}
- {"op":"spawn_vehicle","kind":"sub|ship","dist":10.0}
- {"op":"set_style","profile":"norfolk|arcade_25d|clean"}
- {"op":"teleport","place":"norfolk|pier|beach|crater|willoughby|naval|arcade|space"}
- {"op":"player_mod","cmd":"heal|fly|25d|3d|speed|jump"}
- {"op":"eval_gdscript","code":"single or multi-line GDScript body using variables player, root"}
If user just asks a question, return actions: [].""" % [ppos.x, ppos.y, ppos.z, scene_name]

	_chat_history.append({"role": "user", "content": user_prompt})
	if _chat_history.size() > 8:
		_chat_history = _chat_history.slice(_chat_history.size() - 8)
	var msgs: Array = [{"role": "system", "content": sys_prompt}]
	for m in _chat_history:
		msgs.append(m)

	var payload := {
		"model": active_model,
		"messages": msgs,
		"stream": false,
		"format": "json",
		"options": {"temperature": 0.35, "num_predict": 320},
	}
	var headers := PackedStringArray(["Content-Type: application/json"])
	var url := endpoint_url.rstrip("/") + "/api/chat"
	var err := _http_chat.request(url, headers, HTTPClient.METHOD_POST, JSON.stringify(payload))
	if err != OK:
		_busy = false
		if _send_btn != null:
			_send_btn.disabled = false
		_append_log("[color=#ff6666]Ollama request failed (%d); using local parser.[/color]" % err)
		_append_log("[color=#ffcc66]" + _fallback_parse_and_exec(user_prompt) + "[/color]")

func _on_chat_done(result: int, code: int, _headers: PackedStringArray, body: PackedByteArray) -> void:
	_busy = false
	if _send_btn != null:
		_send_btn.disabled = false
	_update_status("OLLAMA LIVE (%s)" % active_model, Color(0.28, 1.0, 0.65))
	if result != HTTPRequest.RESULT_SUCCESS or code < 200 or code >= 300:
		_append_log("[color=#ff6666]Ollama HTTP %d (result %d).[/color]" % [code, result])
		return
	var outer: Variant = JSON.parse_string(body.get_string_from_utf8())
	if not (outer is Dictionary):
		return
	var content := ""
	if outer.has("message") and outer["message"] is Dictionary:
		content = String((outer["message"] as Dictionary).get("content", ""))
	elif outer.has("response"):
		content = String(outer["response"])
	content = content.strip_edges()
	_chat_history.append({"role": "assistant", "content": content})

	var parsed: Variant = JSON.parse_string(content)
	if parsed is Dictionary:
		var reply := String(parsed.get("reply", ""))
		if not reply.is_empty():
			_append_log("[color=#38ffd8]AI:[/color] " + reply)
		var acts = parsed.get("actions", [])
		if acts is Array:
			for act in acts:
				if act is Dictionary:
					var res_str := execute_action(act)
					_append_log("[color=#4cff9a]  -> " + res_str + "[/color]")
	else:
		_append_log("[color=#38ffd8]AI:[/color] " + content)

func _run_slash_command(cmd: String) -> String:
	var parts := cmd.split(" ", false)
	if parts.is_empty():
		return "Empty command."
	var verb := parts[0].to_lower()
	var arg1 := parts[1].to_lower() if parts.size() > 1 else ""
	var rest := cmd.substr(verb.length()).strip_edges()
	match verb:
		"/spawn", "/enemy":
			return execute_action({"op": "spawn_enemy", "kind": arg1 if not arg1.is_empty() else "mech", "count": 1, "dist": 8.0})
		"/npc":
			return execute_action({"op": "spawn_npc", "kind": arg1 if not arg1.is_empty() else "echo", "dist": 5.0})
		"/voxel", "/build":
			return execute_action({"op": "spawn_voxel", "shape": arg1 if not arg1.is_empty() else "tower", "dist": 8.0})
		"/cabinet", "/arcade":
			return execute_action({"op": "spawn_cabinet", "name": "MATRIX CABINET", "system": arg1 if not arg1.is_empty() else "snes", "dist": 4.5})
		"/vehicle":
			return execute_action({"op": "spawn_vehicle", "kind": arg1 if not arg1.is_empty() else "sub", "dist": 9.0})
		"/style":
			return execute_action({"op": "set_style", "profile": arg1 if not arg1.is_empty() else "arcade_25d"})
		"/tp", "/teleport":
			return execute_action({"op": "teleport", "place": arg1 if not arg1.is_empty() else "pier"})
		"/heal":
			return execute_action({"op": "player_mod", "cmd": "heal"})
		"/fly":
			return execute_action({"op": "player_mod", "cmd": "fly"})
		"/25d":
			return execute_action({"op": "player_mod", "cmd": "25d"})
		"/3d":
			return execute_action({"op": "player_mod", "cmd": "3d"})
		"/gd", "/eval":
			return execute_action({"op": "eval_gdscript", "code": rest})
		"/save":
			return save_matrix_spawns()
		"/clear":
			return clear_matrix_spawns()
		_:
			return "Unknown command: %s (try /spawn, /npc, /voxel, /cabinet, /vehicle, /style, /tp, /25d, /fly, /gd, /save, /clear)" % verb

func _fallback_parse_and_exec(txt: String) -> String:
	var low := txt.to_lower()
	for k in ENEMY_MODELS.keys():
		if k in low:
			return execute_action({"op": "spawn_enemy", "kind": k, "count": 1, "dist": 8.0})
	for k in NPC_MODELS.keys():
		if k in low:
			return execute_action({"op": "spawn_npc", "kind": k, "dist": 5.0})
	if "cabinet" in low or "arcade" in low and "teleport" not in low and "style" not in low:
		return execute_action({"op": "spawn_cabinet", "name": "MATRIX CABINET", "system": "snes", "dist": 4.5})
	if "voxel" in low or "tower" in low or "wall" in low or "ramp" in low or "bunker" in low:
		var shape := "wall" if "wall" in low else ("ramp" if "ramp" in low else ("bunker" if "bunker" in low else "tower"))
		return execute_action({"op": "spawn_voxel", "shape": shape, "dist": 8.0})
	if "sub" in low or "ship" in low:
		return execute_action({"op": "spawn_vehicle", "kind": "ship" if "ship" in low else "sub", "dist": 9.0})
	if "animal well" in low or "2.5d" in low or "pixel" in low:
		return execute_action({"op": "set_style", "profile": "arcade_25d"})
	if "norfolk" in low and "style" in low:
		return execute_action({"op": "set_style", "profile": "norfolk"})
	if "heal" in low:
		return execute_action({"op": "player_mod", "cmd": "heal"})
	if "fly" in low:
		return execute_action({"op": "player_mod", "cmd": "fly"})
	return "Local Matrix parser ready — use /spawn, /voxel, /cabinet, /npc, /vehicle, /style, /tp, or connect Ollama."

func execute_action(act: Dictionary) -> String:
	var op := String(act.get("op", "")).to_lower()
	var dist := clampf(float(act.get("dist", 7.0)), 2.5, 40.0)
	var pos := _spawn_point_in_front(dist)
	match op:
		"spawn_enemy":
			var kind := String(act.get("kind", "mech")).to_lower()
			var cnt := clampi(int(act.get("count", 1)), 1, 5)
			var ok_n := 0
			for i in cnt:
				if _spawn_rigged_actor(kind, true, pos + Vector3(float(i) * 2.5, 0.0, 0.0)) != null:
					ok_n += 1
			return "Matrix spawned %d rigged enemy (%s) at %s" % [ok_n, kind, str(pos.snapped(Vector3(0.1, 0.1, 0.1)))]
		"spawn_npc":
			var kind := String(act.get("kind", "echo")).to_lower()
			var n := _spawn_rigged_actor(kind, false, pos)
			return "Matrix spawned NPC (%s) at %s" % [kind, str(pos.snapped(Vector3(0.1, 0.1, 0.1)))] if n != null else "NPC model missing: " + kind
		"spawn_voxel":
			var shape := String(act.get("shape", "tower")).to_lower()
			var cnt := _spawn_voxel_structure(shape, pos)
			return "Matrix materialized destructible voxel %s (%d blocks)" % [shape, cnt]
		"spawn_cabinet":
			var cname := String(act.get("name", "MATRIX CABINET"))
			var sys := String(act.get("system", "snes"))
			_spawn_matrix_cabinet(cname, sys, pos)
			return "Matrix dropped playable RetroArch cabinet '%s' (%s)" % [cname, sys.to_upper()]
		"spawn_vehicle":
			var kind := String(act.get("kind", "sub")).to_lower()
			_spawn_vehicle(kind, pos)
			return "Matrix materialized pilotable %s" % kind
		"set_style":
			var prof := String(act.get("profile", "arcade_25d")).to_lower()
			return _apply_style(prof)
		"teleport":
			var place := String(act.get("place", "norfolk")).to_lower()
			return _teleport_player(place)
		"player_mod":
			return _apply_player_mod(String(act.get("cmd", "heal")).to_lower())
		"eval_gdscript":
			return _eval_live_gdscript(String(act.get("code", "")))
		_:
			return "Ignored op: " + op

func _find_player() -> Node3D:
	if get_tree() == null:
		return null
	var p := get_tree().get_first_node_in_group("player") as Node3D
	if p != null:
		return p
	var sc := get_tree().current_scene
	if sc != null:
		var cand := sc.find_child("Player", true, false) as Node3D
		if cand != null:
			return cand
	return null

func _spawn_point_in_front(dist: float) -> Vector3:
	var p := _find_player()
	if p == null:
		return Vector3(0.0, 2.0, -dist)
	var fwd := -p.global_basis.z
	fwd.y = 0.0
	if fwd.length() < 0.01:
		fwd = Vector3.FORWARD
	else:
		fwd = fwd.normalized()
	return p.global_position + fwd * dist

func _spawn_matrix_beam(pos: Vector3, col: Color = Color(0.18, 1.0, 0.72)) -> void:
	var sc := get_tree().current_scene if get_tree() != null else null
	if sc == null:
		return
	var mi := MeshInstance3D.new()
	var cm := CylinderMesh.new()
	cm.top_radius = 0.75; cm.bottom_radius = 0.75; cm.height = 18.0; cm.radial_segments = 12
	mi.mesh = cm
	var m := StandardMaterial3D.new()
	m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	m.albedo_color = Color(col.r, col.g, col.b, 0.72)
	m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	mi.material_override = m
	sc.add_child(mi)
	mi.global_position = pos + Vector3(0.0, 9.0, 0.0)
	var tw := mi.create_tween()
	tw.tween_property(mi, "scale:x", 0.05, 0.55)
	tw.parallel().tween_property(mi, "scale:z", 0.05, 0.55)
	tw.parallel().tween_property(m, "albedo_color:a", 0.0, 0.55)
	tw.tween_callback(mi.queue_free)

func _load_glb_scene(res_path: String) -> Node3D:
	if not res_path.begins_with("res://enemy/") and ResourceLoader.exists(res_path):
		var ps := ResourceLoader.load(res_path) as PackedScene
		if ps != null:
			return ps.instantiate() as Node3D
	var ap := ProjectSettings.globalize_path(res_path)
	if FileAccess.file_exists(ap):
		var doc := GLTFDocument.new()
		var st := GLTFState.new()
		if doc.append_from_file(ap, st) == OK:
			return doc.generate_scene(st) as Node3D
	return null

func _spawn_rigged_actor(kind: String, hostile: bool, pos: Vector3) -> Node3D:
	var sc := get_tree().current_scene if get_tree() != null else null
	if sc == null:
		return null
	var table: Dictionary = ENEMY_MODELS if hostile else NPC_MODELS
	var spec: Array = table.get(kind, table.values()[0])
	var label_name := String(spec[0])
	var path := String(spec[1])
	var target_h := float(spec[2])
	var model := _load_glb_scene(path)
	if model == null:
		return null

	var npc := CharacterBody3D.new()
	npc.set_script(AI_NPC_SCRIPT)
	npc.name = "Matrix_%s_%d" % [kind.to_upper(), _spawned_nodes.size()]
	npc.set("npc_name", label_name)
	npc.set("is_hostile", hostile)
	if hostile:
		npc.set("max_health", 100.0)
	var col := CollisionShape3D.new()
	var cap := CapsuleShape3D.new()
	cap.radius = 0.45; cap.height = target_h
	col.shape = cap
	col.position.y = target_h * 0.5
	npc.add_child(col)
	npc.add_child(model)
	sc.add_child(npc)
	npc.global_position = pos

	# Normalize AABB height to target_h so cm-authored GLBs (e.g. cyclops_rig.glb) never spawn 15m tall!
	model.force_update_transform()
	var inv := model.global_transform.affine_inverse()
	var box := AABB()
	var first := true
	for mn in model.find_children("*", "MeshInstance3D", true, false):
		var mi := mn as MeshInstance3D
		if mi != null and mi.mesh != null:
			var b: AABB = (inv * mi.global_transform) * mi.get_aabb()
			box = b if first else box.merge(b)
			first = false
	if not first and box.size.y > 0.001:
		var sf := clampf(target_h / box.size.y, 0.005, 20.0)
		model.scale = Vector3.ONE * sf
		model.position = Vector3(0.0, -box.position.y * sf, 0.0)

	# Auto-bind Skeleton3D locomotion if GLB has no animation clips (zero T-poses!)
	var has_clip := false
	for ap_n in model.find_children("*", "AnimationPlayer", true, false):
		var ap := ap_n as AnimationPlayer
		if ap != null and ap.get_animation_list().size() > 0:
			ap.play(ap.get_animation_list()[0])
			has_clip = true
			break
	if not has_clip:
		var drv := RIG_DRIVER.new()
		if drv.call("bind", model):
			drv.name = "RigLocomotionDriver"
			npc.add_child(drv)
	_spawn_matrix_beam(pos, Color(1.0, 0.25, 0.45) if hostile else Color(0.2, 1.0, 0.85))
	_record_spawn({"op": "spawn_enemy" if hostile else "spawn_npc", "kind": kind, "pos": [pos.x, pos.y, pos.z]}, npc)
	return npc

func _spawn_voxel_structure(shape: String, pos: Vector3) -> int:
	var sc := get_tree().current_scene if get_tree() != null else null
	if sc == null:
		return 0
	var root := Node3D.new()
	root.name = "MatrixVoxel_%s_%d" % [shape, _spawned_nodes.size()]
	sc.add_child(root)
	root.global_position = pos

	var bm := BoxMesh.new()
	bm.size = Vector3.ONE * 1.15
	var bsh := BoxShape3D.new()
	bsh.size = Vector3.ONE * 1.15
	var palette := [Color(0.15, 0.96, 1.0), Color(1.0, 0.28, 0.78), Color(0.28, 1.0, 0.55), Color(1.0, 0.72, 0.24)]
	var offsets: Array[Vector3] = []
	match shape:
		"wall":
			for x in range(-3, 4):
				for y in range(0, 3):
					offsets.append(Vector3(float(x) * 1.18, float(y) * 1.18 + 0.6, 0.0))
		"ramp":
			for z in range(0, 6):
				for x in range(-1, 2):
					offsets.append(Vector3(float(x) * 1.18, float(z) * 0.65 + 0.4, -float(z) * 1.18))
		"bunker":
			for x in range(-2, 3):
				for z in range(-2, 3):
					if absi(x) == 2 or absi(z) == 2:
						for y in range(0, 2):
							if not (z == 2 and x == 0):
								offsets.append(Vector3(float(x) * 1.18, float(y) * 1.18 + 0.6, float(z) * 1.18))
		_:
			# Neon destructible tower / monolith
			for y in range(0, 6):
				for x in range(-1, 2):
					for z in range(-1, 2):
						if absi(x) == 1 or absi(z) == 1 or y == 5:
							offsets.append(Vector3(float(x) * 1.18, float(y) * 1.18 + 0.6, float(z) * 1.18))
	for i in offsets.size():
		var col: Color = palette[i % palette.size()]
		var sb := StaticBody3D.new()
		sb.add_to_group(&"damageable")
		sb.position = offsets[i]
		var mi := MeshInstance3D.new()
		mi.mesh = bm
		var mat := StandardMaterial3D.new()
		mat.albedo_color = col
		mat.emission_enabled = true
		mat.emission = col
		mat.emission_energy_multiplier = 0.65
		mi.material_override = mat
		sb.add_child(mi)
		var cs := CollisionShape3D.new()
		cs.shape = bsh
		sb.add_child(cs)
		root.add_child(sb)
	_spawn_matrix_beam(pos, Color(0.22, 0.96, 1.0))
	_record_spawn({"op": "spawn_voxel", "shape": shape, "pos": [pos.x, pos.y, pos.z]}, root)
	return offsets.size()

func _spawn_matrix_cabinet(cname: String, sys: String, pos: Vector3) -> void:
	var sc := get_tree().current_scene if get_tree() != null else null
	if sc == null:
		return
	var c := Node3D.new()
	c.name = "MatrixCabinet_%d" % _spawned_nodes.size()
	sc.add_child(c)
	c.global_position = pos

	var body := MeshInstance3D.new()
	var bm := BoxMesh.new(); bm.size = Vector3(1.3, 2.25, 0.95)
	body.mesh = bm; body.position = Vector3(0, 1.125, 0)
	var bmat := StandardMaterial3D.new(); bmat.albedo_color = Color(0.08, 0.08, 0.14); bmat.roughness = 0.45
	body.material_override = bmat
	c.add_child(body)

	var scr := MeshInstance3D.new()
	var sm := BoxMesh.new(); sm.size = Vector3(1.02, 0.78, 0.08)
	scr.mesh = sm; scr.position = Vector3(0, 1.58, 0.48)
	var smat := StandardMaterial3D.new()
	smat.albedo_color = Color(0.18, 1.0, 0.85)
	smat.emission_enabled = true; smat.emission = Color(0.18, 1.0, 0.85); smat.emission_energy_multiplier = 2.0
	scr.material_override = smat
	c.add_child(scr)

	var lbl := Label3D.new()
	lbl.text = "%s [%s]\nRETROARCH" % [cname, sys.to_upper()]
	lbl.position = Vector3(0, 2.65, 0)
	lbl.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	lbl.modulate = Color(0.22, 1.0, 0.92)
	c.add_child(lbl)

	# Open RetroArch Cabinet UI on proximity interact
	var area := Area3D.new()
	var cs := CollisionShape3D.new()
	var sh := SphereShape3D.new(); sh.radius = 2.6
	cs.shape = sh; area.add_child(cs); c.add_child(area)
	area.body_entered.connect(func(b: Node):
		if b == _find_player():
			var ra := get_node_or_null("/root/RetroArchBridge")
			if ra != null and not bool(ra.call("is_ui_open")):
				ra.call("open_cabinet_ui", cname, sys)
	)
	_spawn_matrix_beam(pos, Color(0.95, 0.32, 1.0))
	_record_spawn({"op": "spawn_cabinet", "name": cname, "system": sys, "pos": [pos.x, pos.y, pos.z]}, c)

func _spawn_vehicle(kind: String, pos: Vector3) -> void:
	var sc := get_tree().current_scene if get_tree() != null else null
	if sc == null:
		return
	var v := CharacterBody3D.new()
	v.name = "MatrixVehicle_%s_%d" % [kind, _spawned_nodes.size()]
	v.set_script(SHIP_SCRIPT if kind == "ship" else SUB_SCRIPT)
	sc.add_child(v)
	v.global_position = pos + Vector3(0.0, 1.2 if kind == "ship" else 0.0, 0.0)
	_spawn_matrix_beam(pos, Color(0.25, 0.88, 1.0))
	_record_spawn({"op": "spawn_vehicle", "kind": kind, "pos": [pos.x, pos.y, pos.z]}, v)

func _apply_style(profile: String) -> String:
	var sc := get_tree().current_scene if get_tree() != null else null
	if sc == null:
		return "No active scene."
	var found := false
	for n in sc.find_children("*", "CanvasLayer", true, false):
		if n.has_method("set_style_profile"):
			if profile == "clean":
				n.set("_mode", 2)
				n.call("_apply_mode")
			else:
				n.set("_mode", 0)
				n.call("set_style_profile", profile)
			found = true
	var p := _find_player()
	if p != null and p.has_method("set_25d_override"):
		if profile == "arcade_25d":
			p.call("set_25d_override", 1)
		elif profile == "norfolk" or profile == "clean":
			p.call("set_25d_override", 0)
	return "Applied visual style: %s (post_found=%s)" % [profile, str(found)]

func _teleport_player(place: String) -> String:
	var p := _find_player()
	if p == null:
		return "Player not found."
	var dest: Vector3 = TELEPORT_SPOTS.get(place, Vector3(0.0, 5.0, 0.0))
	p.global_position = dest
	_spawn_matrix_beam(dest, Color(0.25, 1.0, 0.95))
	return "Warped player to %s %s" % [place.to_upper(), str(dest)]

func _apply_player_mod(cmd: String) -> String:
	var p := _find_player()
	if p == null:
		return "Player not found."
	match cmd:
		"heal":
			p.set("current_health", float(p.get("max_health")))
			return "Player healed to 100%."
		"fly":
			var st := int(p.get("state"))
			p.call("_set_state", 5 if st != 5 else 1)
			return "Toggled flight mode."
		"25d":
			if p.has_method("set_25d_override"):
				p.call("set_25d_override", 1)
			return "Enabled 2.5D extruded pixel character mode."
		"3d":
			if p.has_method("set_25d_override"):
				p.call("set_25d_override", 0)
			return "Restored full 3D character mode."
		"speed":
			p.set("run_speed", 34.0)
			return "Super speed boost active (34 m/s)."
		"jump":
			p.set("jump_velocity", 14.0)
			return "Super jump active (14 m/s)."
		_:
			return "Unknown player_mod: " + cmd

func _eval_live_gdscript(code: String) -> String:
	if code.strip_edges().is_empty():
		return "Empty GDScript."
	var indented := ""
	for line in code.split("\n"):
		indented += "\t" + line + "\n"
	var src := "extends RefCounted\nfunc run(player: Node3D, root: Node, copilot: Node) -> String:\n%s\treturn \"GDScript executed.\"\n" % indented
	var scr := GDScript.new()
	scr.source_code = src
	var err := scr.reload()
	if err != OK:
		return "GDScript compile error (%d)." % err
	var runner: Variant = scr.new()
	if runner == null or not runner.has_method("run"):
		return "GDScript instantiation failed."
	var out: Variant = runner.call("run", _find_player(), get_tree().current_scene, self)
	return str(out)

func _record_spawn(rec: Dictionary, node: Node) -> void:
	_spawned_records.append(rec)
	_spawned_nodes.append(node)

func save_matrix_spawns() -> String:
	var f := FileAccess.open(SPAWN_SAVE_PATH, FileAccess.WRITE)
	if f == null:
		return "Failed saving spawns."
	f.store_string(JSON.stringify({"spawns": _spawned_records}, "\t"))
	f.close()
	return "Saved %d Matrix creations -> %s" % [_spawned_records.size(), SPAWN_SAVE_PATH]

func clear_matrix_spawns() -> String:
	var cnt := 0
	for n in _spawned_nodes:
		if is_instance_valid(n):
			n.queue_free()
			cnt += 1
	_spawned_nodes.clear()
	_spawned_records.clear()
	return "Cleared %d Matrix spawns." % cnt
