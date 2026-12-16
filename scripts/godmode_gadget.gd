extends Node3D
## SOL god-mode dev gadget (own code, 2026-12-10). Brett: press a button,
## calm walkie-talkie sound, give a prompt, it materializes in game --
## developer only, not for all players.
## F9 or pad Back/Select opens the dark prompt panel. Prompts only match an
## allowlist of deterministic templates below; nothing typed (or later
## model-suggested) is ever executed as code. Unknown prompts are logged
## as wishes in user://godmode.jsonl, not guessed at.
## Dev gate: running from the editor, --godmode, or user://godmode.on.
## Examples: "3 shadow cryptids" "tree" "lamp" "portal" "nodes widget"
## "fritz" "ship" "rock" "bush" "hoverboard" "undo" "clear" "help"

const COAT := "res://assets/bk_assets/models/cyberpunk-rigged-character/cyberpunk-rigged-character_gltf_godot.glb"
const MEKA := "res://assets/vehicles/meka.glb"
const RENDERER := "res://scripts/vulture_widget_renderer.gd"
const CREW := ["fritz", "nora", "node", "spiff", "ash", "nova", "widget"]
const MAX_PER_PROMPT := 12
var enabled_dev := false
var spawned: Array = []
var _panel: PanelContainer
var _edit: LineEdit
var _status: Label
var _audio: AudioStreamPlayer
var _prev_mouse := Input.MOUSE_MODE_VISIBLE
var spawn_override := Vector3.INF  # tests only

func _ready() -> void:
	enabled_dev = OS.has_feature("editor") or "--godmode" in OS.get_cmdline_user_args() \
		or "--godmode" in OS.get_cmdline_args() or FileAccess.file_exists("user://godmode.on")
	if not enabled_dev:
		return
	_audio = AudioStreamPlayer.new(); _audio.stream = _beep(); add_child(_audio)
	_build_panel()
	print("GODMODE_READY F9/pad-Back")

func _unhandled_input(e: InputEvent) -> void:
	if not enabled_dev: return
	var hit: bool = (e is InputEventKey and e.pressed and not e.echo and e.keycode == KEY_F9) \
		or (e is InputEventJoypadButton and e.pressed and e.button_index == JOY_BUTTON_BACK)
	if hit:
		_toggle()
		get_viewport().set_input_as_handled()
	elif _panel.visible and e is InputEventKey and e.pressed and e.keycode == KEY_ESCAPE:
		_toggle(); get_viewport().set_input_as_handled()

func _toggle() -> void:
	_panel.visible = not _panel.visible
	_audio.play()  # calm walkie chirp, generated in code
	if _panel.visible:
		_prev_mouse = Input.mouse_mode; Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
		_edit.clear(); _edit.grab_focus()
	else:
		Input.mouse_mode = _prev_mouse

func run_prompt(prompt: String) -> Dictionary:
	## Public so tests / a later validated model lane call the same gate.
	var p := prompt.strip_edges().to_lower()
	var count := 1
	for w in p.split(" "):
		if w.is_valid_int(): count = clampi(w.to_int(), 1, MAX_PER_PROMPT)
	var kind := ""
	if "undo" in p: kind = "undo"
	elif "clear" in p: kind = "clear"
	elif "help" in p: kind = "help"
	elif "cryptid" in p or "shadow" in p: kind = "cryptid"
	elif "widget" in p or "nodes" in p: kind = "widget"
	elif "portal" in p: kind = "portal"
	elif "lamp" in p or "light" in p: kind = "lamp"
	elif "tree" in p: kind = "tree"
	elif "bush" in p: kind = "bush"
	elif "rock" in p or "stone" in p: kind = "rock"
	elif "hoverboard" in p or "board" in p: kind = "hoverboard"
	elif "ship" in p or "meka" in p or "mech" in p: kind = "ship"
	else:
		for c in CREW:
			if c in p: kind = "crew:" + c
	var ok := kind != ""
	var made := 0
	if kind == "undo" and not spawned.is_empty():
		var n = spawned.pop_back(); if is_instance_valid(n): n.queue_free()
	elif kind == "clear":
		for n in spawned: if is_instance_valid(n): n.queue_free()
		spawned.clear()
	elif kind == "help":
		_say("cryptid tree lamp portal nodes fritz ship rock bush hoverboard undo clear")
	elif ok:
		for i in count:
			var n := _make(kind)
			n.position = _front() + Vector3((i - (count - 1) / 2.0) * 2.2, 0, 0)
			add_child(n); spawned.append(n); made += 1
			_materialize(n)
		_audio.play()
	_say(("materialized %s x%d" % [kind, made]) if made else (kind if ok else "logged as a wish -- no template yet"))
	var rec := {"ts": Time.get_datetime_string_from_system(), "prompt": prompt, "kind": kind, "made": made, "ok": ok}
	_log(rec); print("GODMODE ", JSON.stringify(rec))
	return rec

func _front() -> Vector3:
	if spawn_override != Vector3.INF: return spawn_override
	var cam := get_viewport().get_camera_3d()
	if cam == null: return global_position + Vector3(0, 0, -5)
	var f := -cam.global_transform.basis.z; f.y = 0
	f = f.normalized() if f.length() > 0.01 else Vector3(0, 0, -1)
	var p := cam.global_position + f * 6.0
	p.y = cam.global_position.y - 1.6  # feet-ish; terrain snap is next slice
	return to_local(p)

func _make(kind: String) -> Node3D:
	var root := Node3D.new(); root.name = "God_" + kind.replace(":", "_")
	if kind == "cryptid":
		var s := _glb(COAT)
		if s:
			s.position.y = 0.0; root.add_child(s)
			var m := _mat(Color(0.03, 0.03, 0.05)); m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
			for mi in s.find_children("*", "MeshInstance3D", true, false): mi.material_override = m
		else: root.add_child(_figure(Color(0.03, 0.03, 0.05)))
		root.add_child(_label("SHADOW CRYPTID", 2.15, Color(0.6, 0.5, 0.9)))
	elif kind.begins_with("crew:"):
		var who := kind.substr(5)
		var s: Node3D = null
		var glb := "res://assets/avatars/%s.glb" % who
		if ResourceLoader.exists(glb) and ResourceLoader.exists("res://scripts/avatar_skin.gd"):
			s = (load("res://scripts/avatar_skin.gd") as GDScript).new()  # project's own skin/fit
			s.set("model_path", glb)
			var card := "res://assets/avatars/%s_card.png" % who
			s.set("card_path", card if ResourceLoader.exists(card) else "")
			s.set("character_height_m", 1.75); s.rotation.y = PI
		root.add_child(s if s else _figure(Color(0.2, 0.5, 0.8)))
		root.add_child(_label(who.to_upper(), 2.15, Color(0.5, 0.85, 1.0)))
	elif kind == "widget" and ResourceLoader.exists(RENDERER):
		root.add_child(load(RENDERER).new())  # real vulture specs, data only
	elif kind == "portal":
		var mi := MeshInstance3D.new(); var t := TorusMesh.new()
		t.inner_radius = 2.82; t.outer_radius = 3.0; t.rings = 32; t.ring_segments = 8; mi.mesh = t
		var m := _mat(Color(1.0, 0.4, 0.7)); m.emission_enabled = true; m.emission = Color(1.0, 0.4, 0.7)
		m.emission_energy_multiplier = 2.0; m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		mi.material_override = m; mi.rotation.x = PI / 2.0; mi.position.y = 3.0; root.add_child(mi)
		root.add_child(_label("PORTAL", 6.4, Color(1.0, 0.4, 0.7)))  # decorative; no scene jump wired
	elif kind == "lamp":
		root.add_child(_cyl(0.06, 4.2, Color(0.15, 0.15, 0.18), 2.1))
		var l := OmniLight3D.new(); l.position.y = 4.3; l.light_color = Color(1.0, 0.8, 0.55)
		l.omni_range = 12.0; root.add_child(l)
		var bulb := _ball(0.18, Color(1.0, 0.85, 0.6), 4.3); root.add_child(bulb)
	elif kind == "tree":
		root.add_child(_cyl(0.16, 2.6, Color(0.25, 0.16, 0.1), 1.3))
		root.add_child(_ball(1.5, Color(0.08, 0.3, 0.14), 3.8))
		root.add_child(_ball(1.0, Color(0.1, 0.38, 0.18), 5.0))
	elif kind == "bush": root.add_child(_ball(0.7, Color(0.09, 0.32, 0.15), 0.6))
	elif kind == "rock":
		var r := _ball(0.9, Color(0.32, 0.3, 0.34), 0.55); r.scale = Vector3(1.2, 0.75, 1.0); root.add_child(r)
	elif kind == "hoverboard":
		var mi := MeshInstance3D.new(); var b := BoxMesh.new(); b.size = Vector3(0.45, 0.08, 1.6)
		mi.mesh = b; mi.material_override = _mat(Color(0.6, 0.65, 0.75)); mi.position.y = 0.35; root.add_child(mi)
	elif kind == "ship":
		var s := _glb(MEKA)
		if s: root.add_child(s)
		else:
			var mi := MeshInstance3D.new(); var c := CapsuleMesh.new(); c.radius = 1.2; c.height = 5.0
			mi.mesh = c; mi.material_override = _mat(Color(0.5, 0.55, 0.65))
			mi.rotation.x = PI / 2.0; mi.position.y = 3.0; root.add_child(mi)
		root.add_child(_label("SHIP", 6.0, Color(0.5, 0.85, 1.0)))
	return root

func _materialize(n: Node3D) -> void:
	var flash := OmniLight3D.new(); flash.light_color = Color(0.4, 0.9, 1.0)
	flash.omni_range = 7.0; flash.position.y = 1.5; n.add_child(flash)
	n.scale = Vector3.ONE * 0.05
	var tw := create_tween().set_parallel()
	tw.tween_property(n, "scale", Vector3.ONE, 0.55).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	tw.tween_property(flash, "light_energy", 0.0, 0.8)
	tw.chain().tween_callback(flash.queue_free)

func _glb(path: String) -> Node3D:
	if not ResourceLoader.exists(path): return null
	var ps := ResourceLoader.load(path) as PackedScene
	return ps.instantiate() as Node3D if ps else null

func _figure(col: Color) -> Node3D:
	var r := Node3D.new()
	var mi := MeshInstance3D.new(); var c := CapsuleMesh.new(); c.radius = 0.32; c.height = 1.81
	mi.mesh = c; mi.material_override = _mat(col); mi.position.y = 0.9; r.add_child(mi); return r

func _mat(col: Color) -> StandardMaterial3D:
	var m := StandardMaterial3D.new(); m.albedo_color = col; m.roughness = 0.7; return m

func _cyl(r: float, h: float, col: Color, y: float) -> MeshInstance3D:
	var mi := MeshInstance3D.new(); var c := CylinderMesh.new()
	c.top_radius = r; c.bottom_radius = r * 1.3; c.height = h; mi.mesh = c
	mi.material_override = _mat(col); mi.position.y = y; return mi

func _ball(r: float, col: Color, y: float) -> MeshInstance3D:
	var mi := MeshInstance3D.new(); var s := SphereMesh.new(); s.radius = r; s.height = r * 2.0
	mi.mesh = s; mi.material_override = _mat(col); mi.position.y = y; return mi

func _label(txt: String, y: float, col: Color) -> Label3D:
	var l := Label3D.new(); l.text = txt; l.position.y = y; l.font_size = 64; l.pixel_size = 0.005
	l.modulate = col; l.outline_size = 10; l.billboard = BaseMaterial3D.BILLBOARD_ENABLED; return l

func _beep() -> AudioStreamWAV:
	var rate := 22050; var data := PackedByteArray()
	for i in int(rate * 0.22):
		var t := float(i) / rate
		var f := 880.0 if t < 0.09 else 1320.0
		var env := sin(PI * clampf(t / 0.22, 0.0, 1.0)) * 0.25
		var v := int(sin(TAU * f * t) * env * 32767.0)
		data.append(v & 0xff); data.append((v >> 8) & 0xff)
	var w := AudioStreamWAV.new(); w.format = AudioStreamWAV.FORMAT_16_BITS
	w.mix_rate = rate; w.data = data; return w

func _build_panel() -> void:
	var layer := CanvasLayer.new(); layer.layer = 90; add_child(layer)
	_panel = PanelContainer.new(); _panel.visible = false
	_panel.set_anchors_preset(Control.PRESET_CENTER_BOTTOM)
	_panel.position = Vector2(-340, -150); _panel.custom_minimum_size = Vector2(680, 0)
	var sb := StyleBoxFlat.new(); sb.bg_color = Color(0.04, 0.03, 0.08, 0.95)
	sb.border_color = Color(0.3, 0.85, 1.0); sb.set_border_width_all(2); sb.set_content_margin_all(14)
	_panel.add_theme_stylebox_override("panel", sb)
	var vb := VBoxContainer.new(); _panel.add_child(vb)
	var t := Label.new(); t.text = "SOL // GOD MODE  (F9 closes, Enter builds)"
	t.add_theme_color_override("font_color", Color(0.5, 0.9, 1.0)); t.add_theme_font_size_override("font_size", 20)
	vb.add_child(t)
	_edit = LineEdit.new(); _edit.placeholder_text = "3 shadow cryptids / lamp / nodes widget / help"
	_edit.add_theme_font_size_override("font_size", 22)
	_edit.text_submitted.connect(func(s: String) -> void: run_prompt(s); _edit.clear())
	vb.add_child(_edit)
	_status = Label.new(); _status.add_theme_color_override("font_color", Color(0.8, 0.8, 0.9))
	vb.add_child(_status); layer.add_child(_panel)

func _say(s: String) -> void:
	if _status: _status.text = s

func _log(rec: Dictionary) -> void:
	var f := FileAccess.open("user://godmode.jsonl", FileAccess.READ_WRITE)
	if f == null: f = FileAccess.open("user://godmode.jsonl", FileAccess.WRITE)
	if f: f.seek_end(); f.store_line(JSON.stringify(rec))
