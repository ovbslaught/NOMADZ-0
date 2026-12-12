extends Node3D
# ROBOT WORKSHOP — kid-safe co-op slice for Sol + Ari's robot buddy (2026-12-11).
# No combat, no likeness, text only. Reuses Dec 10 proc_primitives + Sol
# controller/camera/HUD patterns. Inputs read directly (no project.godot edit).
# P1 Sol: WASD + Space (pad 0). P2 robot buddy: arrows + Enter (pad 1).
# F toggles buddy follow for solo play. Autotest: --autotest  Shot: --shot=path
const P = preload("res://scripts/proc_primitives.gd")
const TEAL := Color(0.1, 0.9, 0.95)
const PINK := Color(1.0, 0.35, 0.75)
const ORANGE := Color(1.0, 0.62, 0.15)
const STEEL := Color(0.16, 0.19, 0.28)
const DARK := Color(0.07, 0.08, 0.14)

var sol: CharacterBody3D
var buddy: CharacterBody3D
var camera: Camera3D
var hud: Label
var door: MeshInstance3D
var door_body: StaticBody3D
var beacon: Node3D
var gears: Array = []       # {node, taken}
var cores: Array = []       # {node, taken, who}
var robots: Array = []      # {node, home, phase, range}
var spinners: Array = []
var platforms: Array = []   # {node, home, axis, phase}
var switch_on := {"sol": false, "buddy": false}
var switch_pads := {}
var door_open := false
var won := false
var follow := false
var _t := 0.0
var _prev := {}
var _vy := {"sol": 0.0, "buddy": 0.0}
var _jumps := {"sol": 0, "buddy": 0}
var _test := {"sol": Vector2.ZERO, "buddy": Vector2.ZERO}
var _shot := false
const SPAWN := {"sol": Vector3(-2.2, 0.3, 12.0), "buddy": Vector3(2.2, 0.3, 12.0)}
const SWITCH_POS := {"sol": Vector3(-13.0, 0.0, -6.0), "buddy": Vector3(13.0, 0.0, -6.0)}
const FINISH := Vector3(0, 0, -14.5)

func _ready() -> void:
	P.environment(self, false, Color(0.03, 0.035, 0.09), 0.55)
	camera = get_node_or_null("Camera3D")
	if camera == null:
		camera = Camera3D.new(); camera.fov = 58.0; camera.far = 300.0; add_child(camera)
	camera.current = true
	camera.global_position = Vector3(0, 10, 26)
	_build_factory()
	sol = _make_sol()
	buddy = _make_buddy()
	_make_hud()
	for a in OS.get_cmdline_user_args():
		if a == "--autotest": _autotest()
		elif a.begins_with("--shot="): _shot = true; _take_shot(a.substr(7))

# ---------- factory ----------
func _build_factory() -> void:
	var w := P.gen(self, "Factory")
	P.box(w, "Floor", Vector3(40, 0.5, 34), Vector3(0, -0.25, 0), P.mat(Color(0.11, 0.13, 0.2), 0.6), true)
	for i in range(-19, 20, 2):  # floor light grid
		P.box(w, "Grid", Vector3(0.06, 0.02, 34), Vector3(i, 0.02, 0), P.glow(Color(0.05, 0.3, 0.4), 0.8))
	for i in range(-16, 17, 2):
		P.box(w, "Grid", Vector3(40, 0.02, 0.06), Vector3(0, 0.02, i), P.glow(Color(0.05, 0.3, 0.4), 0.8))
	# walls + sign + windows
	P.box(w, "BackWall", Vector3(40, 11, 0.6), Vector3(0, 5.5, -17), P.mat(STEEL, 0.7), true)
	P.box(w, "WallL", Vector3(0.6, 8, 34), Vector3(-20, 4, 0), P.mat(STEEL.darkened(0.15), 0.7), true)
	P.box(w, "WallR", Vector3(0.6, 8, 34), Vector3(20, 4, 0), P.mat(STEEL.darkened(0.15), 0.7), true)
	for i in range(-16, 17, 4):
		P.box(w, "Window", Vector3(2.6, 1.6, 0.1), Vector3(i, 8.6, -16.6), P.glow(Color(0.12, 0.35, 0.55), 1.1))
		P.box(w, "Beam", Vector3(0.35, 11, 0.2), Vector3(i + 2, 5.5, -16.6), P.mat(DARK, 0.5))
	P.label(w, "ROBOT WORKSHOP", Vector3(0, 7.0, -16.2), TEAL, 160)
	P.label(w, "fix it together!", Vector3(0, 5.9, -16.2), PINK, 72)
	# giant wall gears (spinning)
	for g in [[Vector3(-15, 5.2, -16.3), 2.2, ORANGE], [Vector3(15, 5.2, -16.3), 2.2, TEAL], [Vector3(-8.5, 3.4, -16.3), 1.2, PINK]]:
		spinners.append(_gear(w, g[0], g[1], g[2], true))
	# pipes along back + side tanks
	for y in [9.8, 10.4]:
		var pipe := P.cylinder(w, "Pipe", 0.22, 0.22, 38.0, Vector3(0, y, -16.2), P.mat(Color(0.35, 0.4, 0.5), 0.35))
		pipe.rotation_degrees.z = 90
	for x in [-18.2, 18.2]:
		for z in [-12.0, 6.0]:
			P.cylinder(w, "Tank", 1.1, 1.1, 4.6, Vector3(x, 2.3, z), P.mat(Color(0.2, 0.3, 0.42), 0.35))
			P.cylinder(w, "TankBand", 1.16, 1.16, 0.25, Vector3(x, 3.6, z), P.glow(ORANGE if x < 0 else TEAL, 1.2))
	# machines with screens, buttons, chimneys
	var cols := [TEAL, PINK, ORANGE, Color(0.5, 1.0, 0.55)]
	for i in 8:
		var x := -17.5 if i < 4 else 17.5
		var z := -6.0 + float(i % 4) * 4.5
		var m := Node3D.new(); m.position = Vector3(x, 0, z); m.rotation.y = PI / 2.0 if x < 0 else -PI / 2.0; w.add_child(m)
		P.box(m, "Machine", Vector3(2.6, 2.6, 1.2), Vector3(0, 1.3, 0), P.mat(Color(0.2, 0.23, 0.34), 0.45), true)
		P.box(m, "Screen", Vector3(1.7, 1.0, 0.08), Vector3(0, 1.85, 0.64), P.glow(cols[i % 4].darkened(0.25), 1.5))
		for b in 4:
			P.sphere(m, "Button", 0.09, Vector3(-0.7 + b * 0.45, 1.05, 0.64), P.glow(cols[(i + b) % 4], 1.8), 10)
		P.cylinder(m, "Chimney", 0.18, 0.24, 1.4, Vector3(0.8, 3.3, 0), P.mat(Color(0.4, 0.45, 0.55), 0.35))
	# conveyors with rollers + crates riding (visual, crates loop)
	for c in [[Vector3(-9, 0, 3.0), TEAL], [Vector3(9, 0, 3.0), PINK]]:
		var base: Vector3 = c[0]
		P.box(w, "Conveyor", Vector3(10, 0.35, 1.8), base + Vector3(0, 0.85, 0), P.mat(DARK, 0.5), true)
		for i in 11:
			var r := P.cylinder(w, "Roller", 0.16, 0.16, 1.7, base + Vector3(-4.5 + i * 0.9, 1.05, 0), P.mat(Color(0.45, 0.5, 0.6), 0.3))
			r.rotation_degrees.x = 90; spinners.append(r)
		for i in 4:
			P.box(w, "Leg", Vector3(0.18, 0.85, 0.18), base + Vector3(-4.5 + i * 3.0, 0.42, 0.7), P.mat(STEEL))
		P.box(w, "BeltGlow", Vector3(10, 0.06, 0.12), base + Vector3(0, 1.06, 0.95), P.glow(c[1], 1.4))
		for i in 3:
			var crate := P.box(w, "Crate", Vector3(0.9, 0.9, 0.9), base + Vector3(-4 + i * 3.5, 1.65, 0), P.mat(Color(0.55, 0.38, 0.2), 0.8))
			P.box(crate, "Stripe", Vector3(0.94, 0.16, 0.94), Vector3.ZERO, P.glow(c[1], 1.0))
			platforms.append({"node": crate, "home": crate.position, "axis": Vector3(1.4, 0, 0), "phase": float(i) * 2.1, "speed": 0.7})
	# steps + moving platforms up to cores
	for s in [[-13.0, TEAL], [13.0, PINK]]:
		for i in 3:
			P.box(w, "Step", Vector3(3.2, 0.4, 1.4), Vector3(s[0], 0.5 + i * 0.9, 9.5 - i * 1.6), P.mat(STEEL.lightened(0.1), 0.5), true)
			P.box(w, "StepGlow", Vector3(3.2, 0.07, 0.12), Vector3(s[0], 0.72 + i * 0.9, 10.2 - i * 1.6), P.glow(s[1], 1.3))
		var plat := AnimatableBody3D.new(); plat.position = Vector3(s[0], 3.0, 1.5); w.add_child(plat)
		var mi := P.box(plat, "Platform", Vector3(3.0, 0.3, 2.2), Vector3.ZERO, P.mat(Color(0.25, 0.3, 0.45), 0.4))
		P.box(plat, "PlatGlow", Vector3(3.05, 0.08, 2.25), Vector3(0, -0.18, 0), P.glow(s[1], 1.6))
		var cs := CollisionShape3D.new(); var bs := BoxShape3D.new(); bs.size = Vector3(3.0, 0.3, 2.2); cs.shape = bs; plat.add_child(cs)
		platforms.append({"node": plat, "home": plat.position, "axis": Vector3(0, 0, 2.4), "phase": 0.0 if s[0] < 0 else PI, "speed": 0.55})
		P.box(w, "CoreDeck", Vector3(4.2, 0.4, 3.2), Vector3(s[0], 3.0, -3.2), P.mat(STEEL.lightened(0.12), 0.5), true)
	# jump pads (easy way up too — kids first)
	for j in [[Vector3(-8.5, 0, -3.2), TEAL], [Vector3(8.5, 0, -3.2), PINK], [Vector3(0, 0, 7.0), ORANGE]]:
		P.cylinder(w, "JumpPad", 0.95, 1.15, 0.28, j[0] + Vector3(0, 0.14, 0), P.glow(j[1], 1.7))
		P.label(w, "BOING", j[0] + Vector3(0, 0.7, 0), j[1], 48)
	# switches, door, finish
	for who in ["sol", "buddy"]:
		var col := TEAL if who == "sol" else PINK
		var pad := P.cylinder(w, "Switch", 1.25, 1.4, 0.22, SWITCH_POS[who] + Vector3(0, 0.11, 0), P.glow(col.darkened(0.45), 1.0))
		switch_pads[who] = pad
		P.label(w, "SOL STANDS HERE" if who == "sol" else "BUDDY STANDS HERE", SWITCH_POS[who] + Vector3(0, 1.1, 0), col, 56)
	door = P.box(w, "Door", Vector3(7.0, 5.0, 0.5), Vector3(0, 2.5, -11.5), P.mat(Color(0.28, 0.2, 0.38), 0.4))
	for i in 5:
		P.box(door, "DoorStripe", Vector3(0.35, 5.0, 0.1), Vector3(-2.8 + i * 1.4, 0, 0.3), P.glow(ORANGE, 1.4))
	P.label(w, "2 CORES + 2 SWITCHES", Vector3(0, 5.6, -11.2), ORANGE, 72)
	door_body = StaticBody3D.new(); door_body.position = Vector3(0, 2.5, -11.5); w.add_child(door_body)
	var dcs := CollisionShape3D.new(); var dbs := BoxShape3D.new(); dbs.size = Vector3(7.0, 5.0, 0.5); dcs.shape = dbs; door_body.add_child(dcs)
	for x in [-11.75, 11.75]:  # fence beside door so the goal means something
		P.box(w, "Fence", Vector3(16.5, 2.2, 0.25), Vector3(x, 1.1, -11.5), P.mat(STEEL, 0.5), true)
	beacon = Node3D.new(); beacon.position = FINISH; w.add_child(beacon)
	P.cylinder(beacon, "BeaconBase", 1.6, 1.9, 0.3, Vector3(0, 0.15, 0), P.glow(Color(0.5, 1.0, 0.55), 1.5))
	var beam := P.cylinder(beacon, "Beam", 0.35, 0.9, 7.0, Vector3(0, 3.8, 0), P.glow(Color(0.5, 1.0, 0.55, 0.55), 1.2))
	P.sphere(beacon, "BeaconStar", 0.55, Vector3(0, 3.2, 0), P.glow(Color(1, 0.9, 0.35), 2.0), 18)
	P.label(beacon, "FINISH - BOTH OF YOU!", Vector3(0, 4.4, 0), Color(0.6, 1.0, 0.65), 72)
	# lamps
	for x in [-12.0, 0.0, 12.0]:
		var l := OmniLight3D.new(); l.position = Vector3(x, 7.5, 2); l.light_energy = 1.6
		l.light_color = Color(0.75, 0.85, 1.0); l.omni_range = 17.0; w.add_child(l)
		P.sphere(w, "Lamp", 0.3, Vector3(x, 7.5, 2), P.glow(Color(1, 0.9, 0.7), 2.0), 14)
	# pickups: 2 cores on decks, 6 gears around
	cores.append({"node": _core(w, Vector3(-13, 4.3, -3.2), TEAL), "taken": false})
	cores.append({"node": _core(w, Vector3(13, 4.3, -3.2), PINK), "taken": false})
	var gear_pos := [Vector3(-5, 1.2, 8), Vector3(5, 1.2, 8), Vector3(0, 1.2, 0), Vector3(-9, 2.4, 3), Vector3(9, 2.4, 3), Vector3(0, 1.2, -8.5)]
	for i in gear_pos.size():
		gears.append({"node": _gear(w, gear_pos[i], 0.55, ORANGE if i % 2 == 0 else Color(1, 0.85, 0.3), false), "taken": false})
	# friendly worker robots
	var spots := [[Vector3(-6, 0, -8), 4.0], [Vector3(6, 0, -8), 4.0], [Vector3(0, 0, 14.5), 7.0], [Vector3(-15, 0, 12), 3.0], [Vector3(15, 0, 12), 3.0]]
	for i in spots.size():
		var r := _robot(w, cols[i % 4], 0.85)
		r.position = spots[i][0]
		robots.append({"node": r, "home": spots[i][0], "phase": float(i) * 1.7, "range": spots[i][1]})

func _gear(parent: Node3D, pos: Vector3, radius: float, col: Color, flat: bool) -> Node3D:
	var g := Node3D.new(); g.position = pos; parent.add_child(g)
	var disc := P.cylinder(g, "Gear", radius, radius, 0.22, Vector3.ZERO, P.glow(col, 1.1))
	disc.rotation_degrees.x = 90
	for i in 8:
		var a := TAU * float(i) / 8.0
		var tooth := P.box(g, "Tooth", Vector3(radius * 0.34, radius * 0.34, 0.2), Vector3(cos(a) * radius * 1.08, sin(a) * radius * 1.08, 0), P.glow(col, 1.1))
		tooth.rotation.z = a
	var hub := P.cylinder(g, "Hub", radius * 0.35, radius * 0.35, 0.3, Vector3.ZERO, P.mat(DARK, 0.4))
	hub.rotation_degrees.x = 90
	return g

func _core(parent: Node3D, pos: Vector3, col: Color) -> Node3D:
	var n := Node3D.new(); n.position = pos; parent.add_child(n)
	P.sphere(n, "Core", 0.5, Vector3.ZERO, P.glow(col, 2.2), 20)
	for i in 3:
		var ring := _gear(n, Vector3.ZERO, 0.8, col.lightened(0.3), false)
		ring.rotation.y = float(i) * PI / 3.0
	P.label(n, "CORE", Vector3(0, 1.2, 0), col, 64)
	return n

func _robot(parent: Node3D, col: Color, s: float) -> Node3D:
	var r := Node3D.new(); r.scale = Vector3.ONE * s; parent.add_child(r)
	P.cylinder(r, "Wheel", 0.34, 0.34, 0.2, Vector3(0, 0.34, 0), P.mat(DARK, 0.4)).rotation_degrees.z = 90
	P.box(r, "Body", Vector3(0.72, 0.8, 0.5), Vector3(0, 1.05, 0), P.mat(Color(0.75, 0.8, 0.9), 0.35))
	P.box(r, "Belly", Vector3(0.5, 0.45, 0.06), Vector3(0, 1.05, -0.27), P.glow(col.darkened(0.2), 1.5))
	P.sphere(r, "Heart", 0.11, Vector3(0, 1.12, -0.32), P.glow(PINK, 2.0), 12)
	P.box(r, "Head", Vector3(0.62, 0.5, 0.5), Vector3(0, 1.78, 0), P.mat(Color(0.82, 0.86, 0.95), 0.3))
	P.box(r, "Face", Vector3(0.5, 0.34, 0.05), Vector3(0, 1.78, -0.27), P.mat(Color(0.04, 0.06, 0.12), 0.3))
	for x in [-0.13, 0.13]:
		P.sphere(r, "Eye", 0.075, Vector3(x, 1.84, -0.31), P.glow(col, 2.2), 10)
	P.box(r, "Smile", Vector3(0.2, 0.045, 0.04), Vector3(0, 1.68, -0.31), P.glow(col, 2.0))
	var ant := P.cylinder(r, "Antenna", 0.025, 0.025, 0.45, Vector3(0, 2.25, 0), P.mat(STEEL))
	P.sphere(r, "AntBall", 0.11, Vector3(0, 2.52, 0), P.glow(col, 2.0), 12)
	for x in [-0.48, 0.48]:
		var arm := P.cylinder(r, "Arm", 0.07, 0.07, 0.62, Vector3(x, 1.15, 0), P.mat(Color(0.5, 0.56, 0.68), 0.35))
		arm.rotation_degrees.z = 18.0 if x < 0 else -18.0
		P.sphere(r, "Hand", 0.13, Vector3(x * 1.18, 0.82, 0), P.glow(col, 1.4), 12)
	return r

func _body(n: String, pos: Vector3) -> CharacterBody3D:
	var b := CharacterBody3D.new(); b.name = n; b.position = pos
	var cs := CollisionShape3D.new(); var cap := CapsuleShape3D.new()
	cap.radius = 0.34; cap.height = 1.8; cs.shape = cap; cs.position = Vector3(0, 0.95, 0); b.add_child(cs)
	add_child(b); return b

func _make_sol() -> CharacterBody3D:
	var b := _body("Sol", SPAWN["sol"])
	var suit := Color(0.82, 0.84, 0.9)
	var parts := [
		[Vector3(0.15, 0.9, 0.17), Vector3(-0.12, 0.45, 0), suit.darkened(0.35), false],
		[Vector3(0.15, 0.9, 0.17), Vector3(0.12, 0.45, 0), suit.darkened(0.35), false],
		[Vector3(0.46, 0.66, 0.27), Vector3(0, 1.22, 0), suit, false],
		[Vector3(0.11, 0.62, 0.13), Vector3(-0.33, 1.2, 0), suit.darkened(0.2), false],
		[Vector3(0.11, 0.62, 0.13), Vector3(0.33, 1.2, 0), suit.darkened(0.2), false],
		[Vector3(0.36, 0.5, 0.16), Vector3(0, 1.25, 0.22), Color(0.16, 0.18, 0.24), false],
		[Vector3(0.3, 0.08, 0.05), Vector3(0, 1.78, -0.14), TEAL, true],
		[Vector3(0.34, 0.07, 0.04), Vector3(0, 1.32, -0.15), TEAL, true]]
	for q in parts:
		P.box(b, "Figure", q[0], q[1], P.glow(q[2], 1.8) if q[3] else P.mat(q[2], 0.55))
	var head := P.sphere(b, "Helmet", 0.17, Vector3(0, 1.76, 0), P.mat(Color(0.75, 0.78, 0.85), 0.3), 18)
	head.scale.y = 1.12
	P.label(b, "SOL", Vector3(0, 2.3, 0), TEAL, 64)
	return b

func _make_buddy() -> CharacterBody3D:
	var b := _body("AriRobotBuddy", SPAWN["buddy"])
	_robot(b, PINK, 1.0)
	P.label(b, "ARI'S ROBOT", Vector3(0, 3.0, 0), PINK, 64)
	return b

func _make_hud() -> void:
	var layer := CanvasLayer.new(); add_child(layer)
	hud = Label.new(); hud.position = Vector2(18, 12)
	hud.add_theme_font_size_override("font_size", 24)
	hud.add_theme_color_override("font_color", Color(0.85, 0.95, 1.0))
	hud.add_theme_color_override("font_shadow_color", Color(0, 0, 0.05))
	hud.add_theme_constant_override("shadow_offset_x", 2); hud.add_theme_constant_override("shadow_offset_y", 2)
	layer.add_child(hud)

# ---------- play ----------
func _pressed(id: String, down: bool) -> bool:
	var was: bool = _prev.get(id, false); _prev[id] = down
	return down and not was

func _pad_move(device: int) -> Vector2:
	var mv := Vector2(Input.get_joy_axis(device, JOY_AXIS_LEFT_X), Input.get_joy_axis(device, JOY_AXIS_LEFT_Y))
	if mv.length() < 0.22: mv = Vector2.ZERO
	if Input.is_joy_button_pressed(device, JOY_BUTTON_DPAD_LEFT): mv.x = -1.0
	if Input.is_joy_button_pressed(device, JOY_BUTTON_DPAD_RIGHT): mv.x = 1.0
	if Input.is_joy_button_pressed(device, JOY_BUTTON_DPAD_UP): mv.y = -1.0
	if Input.is_joy_button_pressed(device, JOY_BUTTON_DPAD_DOWN): mv.y = 1.0
	return mv

func _move(who: String, b: CharacterBody3D, mv: Vector2, jump: bool, delta: float) -> void:
	mv = mv.limit_length(1.0)
	var dir := Vector3(mv.x, 0, mv.y)
	if b.is_on_floor():
		_jumps[who] = 0
		if _vy[who] < 0.0: _vy[who] = 0.0
	else:
		_vy[who] -= 22.0 * delta
	if jump and _jumps[who] < 2:
		_vy[who] = 9.0; _jumps[who] += 1
	# jump pads
	for pad in [Vector3(-8.5, 0, -3.2), Vector3(8.5, 0, -3.2), Vector3(0, 0, 7.0)]:
		if Vector2(b.global_position.x - pad.x, b.global_position.z - pad.z).length() < 1.0 and b.global_position.y < 0.6:
			_vy[who] = 13.5; _jumps[who] = 1
	b.velocity = dir * 7.0 + Vector3(0, _vy[who], 0)
	b.move_and_slide()
	b.global_position.x = clampf(b.global_position.x, -19.0, 19.0)
	b.global_position.z = clampf(b.global_position.z, -16.0, 16.0)
	if b.global_position.y < -2.0: b.global_position = SPAWN[who]; _vy[who] = 0.0
	if dir.length() > 0.05: b.rotation.y = atan2(-dir.x, -dir.z)

func _physics_process(delta: float) -> void:
	var m1: Vector2 = _test["sol"]
	if m1 == Vector2.ZERO:
		m1 = Vector2((1.0 if Input.is_key_pressed(KEY_D) else 0.0) - (1.0 if Input.is_key_pressed(KEY_A) else 0.0),
			(1.0 if Input.is_key_pressed(KEY_S) else 0.0) - (1.0 if Input.is_key_pressed(KEY_W) else 0.0))
		var p := _pad_move(0); if p != Vector2.ZERO: m1 = p
	var m2: Vector2 = _test["buddy"]
	if m2 == Vector2.ZERO:
		m2 = Vector2((1.0 if Input.is_key_pressed(KEY_RIGHT) else 0.0) - (1.0 if Input.is_key_pressed(KEY_LEFT) else 0.0),
			(1.0 if Input.is_key_pressed(KEY_DOWN) else 0.0) - (1.0 if Input.is_key_pressed(KEY_UP) else 0.0))
		var p2 := _pad_move(1); if p2 != Vector2.ZERO: m2 = p2
		if m2 == Vector2.ZERO and follow:
			var d := sol.global_position - buddy.global_position; d.y = 0
			if d.length() > 2.6: m2 = Vector2(d.x, d.z).normalized()
	_move("sol", sol, m1, _pressed("j1", Input.is_key_pressed(KEY_SPACE) or Input.is_joy_button_pressed(0, JOY_BUTTON_A)), delta)
	_move("buddy", buddy, m2, _pressed("j2", Input.is_key_pressed(KEY_ENTER) or Input.is_key_pressed(KEY_KP_ENTER) or Input.is_joy_button_pressed(1, JOY_BUTTON_A)), delta)
	_check_logic()

func _near(b: CharacterBody3D, pos: Vector3, r: float) -> bool:
	return (b.global_position + Vector3(0, 1.0, 0)).distance_to(pos) < r

func _check_logic() -> void:
	for c in cores:
		if not c["taken"] and (_near(sol, c["node"].global_position, 1.7) or _near(buddy, c["node"].global_position, 1.7)):
			c["taken"] = true; c["node"].visible = false
	for g in gears:
		if not g["taken"] and (_near(sol, g["node"].global_position, 1.4) or _near(buddy, g["node"].global_position, 1.4)):
			g["taken"] = true; g["node"].visible = false
	if _near(sol, SWITCH_POS["sol"], 1.8): switch_on["sol"] = true
	if _near(buddy, SWITCH_POS["buddy"], 1.8): switch_on["buddy"] = true
	if not door_open and core_count() == 2 and switch_on["sol"] and switch_on["buddy"]:
		door_open = true; door_body.queue_free()
	if door_open and not won and _near(sol, FINISH, 2.4) and _near(buddy, FINISH, 2.4):
		won = true

func core_count() -> int:
	var n := 0
	for c in cores: n += 1 if c["taken"] else 0
	return n

func gear_count() -> int:
	var n := 0
	for g in gears: n += 1 if g["taken"] else 0
	return n

func _process(delta: float) -> void:
	_t += delta
	if _pressed("f", Input.is_key_pressed(KEY_F)): follow = not follow
	if _pressed("esc", Input.is_key_pressed(KEY_ESCAPE) or Input.is_joy_button_pressed(0, JOY_BUTTON_START)):
		if ResourceLoader.exists("res://entry.tscn"): get_tree().change_scene_to_file("res://entry.tscn")
	for s in spinners: s.rotation.z += delta * 0.7
	for c in cores:
		if not c["taken"]: c["node"].rotation.y += delta * 1.6; c["node"].position.y = 4.3 + sin(_t * 2.0) * 0.18
	for g in gears:
		if not g["taken"]: g["node"].rotation.z += delta * 1.2
	for p in platforms:
		p["node"].position = p["home"] + p["axis"] * sin(_t * p["speed"] + p["phase"])
	for r in robots:
		var n: Node3D = r["node"]
		n.position = r["home"] + Vector3(sin(_t * 0.45 + r["phase"]) * r["range"], absf(sin(_t * 4.0 + r["phase"])) * 0.07, 0)
		n.rotation.y = PI / 2.0 if cos(_t * 0.45 + r["phase"]) > 0.0 else -PI / 2.0
	if door_open and door.position.y > -2.4: door.position.y -= delta * 2.2
	beacon.rotation.y += delta * 0.8
	if not _shot:
		var mid := (sol.global_position + buddy.global_position) * 0.5
		var spread := sol.global_position.distance_to(buddy.global_position)
		var want := mid + Vector3(0, 8.5 + spread * 0.35, 14.5 + spread * 0.55)
		camera.global_position = camera.global_position.lerp(want, clampf(delta * 3.5, 0.0, 1.0))
		camera.look_at(mid + Vector3(0, 1.2, -2.0), Vector3.UP)
	var goal := "YOU DID IT TOGETHER!  gears %d/6" % gear_count() if won else \
		("Door open - both of you to the green finish!" if door_open else "Get 2 cores, then each stand on your own switch")
	hud.text = "ROBOT WORKSHOP   cores %d/2   gears %d/6   switches Sol %s  Buddy %s\n%s\nSol WASD+Space/pad1   Ari's robot arrows+Enter/pad2   jump twice!   F buddy-follow %s   Esc menu" % [
		core_count(), gear_count(), "ON" if switch_on["sol"] else "--", "ON" if switch_on["buddy"] else "--",
		goal, "ON" if follow else "off"]

func _autotest() -> void:
	await get_tree().physics_frame
	var s0 := sol.global_position; var b0 := buddy.global_position
	_test["sol"] = Vector2(0, -1); _test["buddy"] = Vector2(0, -1)
	for i in 50: await get_tree().physics_frame
	_test["sol"] = Vector2.ZERO; _test["buddy"] = Vector2.ZERO
	var moved_s := Vector2(sol.global_position.x - s0.x, sol.global_position.z - s0.z).length()
	var moved_b := Vector2(buddy.global_position.x - b0.x, buddy.global_position.z - b0.z).length()
	var locked_first := not door_open
	# real logic: place each on a core, a gear, own switch, then finish together
	sol.global_position = cores[0]["node"].global_position - Vector3(0, 1.0, 0)
	buddy.global_position = cores[1]["node"].global_position - Vector3(0, 1.0, 0)
	_check_logic()
	sol.global_position = gears[0]["node"].global_position - Vector3(0, 1.0, 0); _check_logic()
	sol.global_position = SWITCH_POS["sol"]; buddy.global_position = SWITCH_POS["buddy"]; _check_logic()
	var opened := door_open
	sol.global_position = FINISH + Vector3(-0.8, 0, 0); _check_logic()
	var solo_no_win := not won
	buddy.global_position = FINISH + Vector3(0.8, 0, 0); _check_logic()
	var ok: bool = moved_s > 2.5 and moved_b > 2.5 and locked_first and core_count() == 2 \
		and gear_count() >= 1 and switch_on["sol"] and switch_on["buddy"] and opened and solo_no_win and won \
		and robots.size() == 5 and gears.size() == 6
	print("ROBOT-AUTOTEST moved_sol=%.2f moved_buddy=%.2f locked_first=%s cores=%d gears=%d switches=%s/%s door=%s solo_no_win=%s won=%s robots=%d" % [
		moved_s, moved_b, locked_first, core_count(), gear_count(), switch_on["sol"], switch_on["buddy"], opened, solo_no_win, won, robots.size()])
	print("ROBOT-AUTOTEST ", "PASS" if ok else "FAIL")
	get_tree().quit(0 if ok else 1)

func _take_shot(path: String) -> void:
	sol.global_position = Vector3(-2.0, 0.3, 9.0); buddy.global_position = Vector3(2.0, 0.3, 9.0)
	for i in 14: await get_tree().process_frame
	camera.global_position = Vector3(7.5, 7.5, 23.0)
	camera.look_at(Vector3(0, 1.6, -6.0), Vector3.UP)
	await RenderingServer.frame_post_draw
	var img := get_viewport().get_texture().get_image()
	print("ROBOT-SHOT ", path, " err=", img.save_png(path), " size=", img.get_size())
	get_tree().quit(0)
