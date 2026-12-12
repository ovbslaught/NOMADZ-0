extends Node3D
# ARCADE ISLAND — playable slice, 2026-12-10. Heals the sprint cabinet
# island (proc_primitives, MultiMesh rows) + Nov 22 training agents into
# one dark cold-space floating island: you spawn and walk it, agents
# train/teach/rest, you influence them (1/2/3), the island upgrades
# itself from real learned score, and the GRATEFALL cabinet is a real
# original playable room whose score feeds the upgrade. No ROMs/BIOS,
# no franchise assets/characters, no addons, no project.godot edits
# (keys + joy axes read directly). Autotest: --autotest or ARCADE_AUTOTEST=1
const P := preload("res://scripts/proc_primitives.gd")
const AgentScript := preload("res://scripts/arcade_agent.gd")
const SewerScript := preload("res://scripts/sewer_cabinet.gd")

@export var pico_path: String = ""
@export var mame_path: String = ""
@export var nes_path: String = ""
@export var snes_path: String = ""
@export var arcade_path: String = ""

const ROWS := [
	["VOID", Color(1.0, 0.25, 0.65)], ["ORBIT", Color(1.0, 0.6, 0.15)],
	["NEON", Color(0.95, 0.2, 0.35)], ["ABYSS", Color(0.55, 0.4, 1.0)],
	["ARCADE", Color(0.15, 0.9, 1.0)]]
const PER_ROW := 5
const SEWER_POS := Vector3(7.0, 0.0, 11.0)

var machines: Array = []
var agents: Array = []
var player: CharacterBody3D
var camera: Camera3D
var hud: Label
var sewer: Control
var screens_mm: MultiMesh
var marquee: Label3D
var halo: MeshInstance3D
var lamps: Array = []
var mode := "CALM"
var sewer_points := 0
var upgrade_level := 1
var _test_move := Vector2.ZERO
var _prev := {}
var _vy := 0.0
var _t := 0.0

func _ready() -> void:
	P.clear_generated(self)
	P.environment(self, false, Color(0.012, 0.016, 0.045), 0.5)
	var g: Node3D = P.gen(self, "Island")
	_space(g); _island(g); _cabinets(g); _neon(g); _sewer_cabinet(g)
	_spawn_agents(g); _spawn_player()
	camera = get_node_or_null("Camera3D")
	if camera == null:
		camera = Camera3D.new(); camera.fov = 60.0; camera.far = 800.0; add_child(camera)
	camera.current = true
	camera.global_position = player.global_position + Vector3(0, 7.5, 13)
	var layer := CanvasLayer.new(); add_child(layer)
	hud = Label.new(); hud.position = Vector2(18, 12)
	hud.add_theme_font_size_override("font_size", 20)
	hud.add_theme_color_override("font_color", Color(0.75, 0.95, 1.0))
	hud.add_theme_color_override("font_shadow_color", Color(0, 0, 0.08))
	hud.add_theme_constant_override("shadow_offset_x", 2)
	hud.add_theme_constant_override("shadow_offset_y", 2)
	layer.add_child(hud)
	sewer = SewerScript.new(); layer.add_child(sewer)
	sewer.finished.connect(_on_sewer_finished)
	_apply_upgrade(true)
	if "--autotest" in OS.get_cmdline_user_args() or OS.get_environment("ARCADE_AUTOTEST") == "1":
		_autotest()
	elif OS.get_environment("ARCADE_SHOT") != "":
		_shot(OS.get_environment("ARCADE_SHOT"), OS.get_environment("ARCADE_SHOT_SEWER") == "1")

func _space(g: Node3D) -> void:
	var rng := RandomNumberGenerator.new(); rng.seed = 1313
	var mm := MultiMesh.new(); mm.transform_format = MultiMesh.TRANSFORM_3D
	mm.use_colors = true
	var sm := SphereMesh.new(); sm.radius = 0.35; sm.height = 0.7
	sm.radial_segments = 6; sm.rings = 3
	var m := StandardMaterial3D.new()
	m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	m.vertex_color_use_as_albedo = true; sm.material = m; mm.mesh = sm
	mm.instance_count = 500
	for i in 500:
		var d := Vector3(rng.randf_range(-1, 1), rng.randf_range(-0.55, 1), rng.randf_range(-1, 1)).normalized()
		var sc := rng.randf_range(0.5, 2.2)
		mm.set_instance_transform(i, Transform3D(Basis.IDENTITY.scaled(Vector3.ONE * sc), d * rng.randf_range(160.0, 320.0)))
		mm.set_instance_color(i, Color(0.7, 0.85, 1.0).lerp(Color(1, 0.8, 0.6), rng.randf()))
	var mmi := MultiMeshInstance3D.new(); mmi.name = "Stars"; mmi.multimesh = mm; g.add_child(mmi)
	var planet := P.sphere(g, "ColdOceanBelow", 34.0, Vector3(-120, -85, -190), P.mat(Color(0.05, 0.18, 0.38), 0.35), 32)
	planet.scale.y = 0.92
	P.sphere(g, "Moon", 7.0, Vector3(95, 48, -170), P.mat(Color(0.55, 0.58, 0.66)), 24)
	P.sphere(g, "RedWorld", 11.0, Vector3(150, -30, -150), P.mat(Color(0.42, 0.13, 0.09)), 24)

func _island(g: Node3D) -> void:
	# Floating rock: dark cone + shoulders under a neon-gridded deck.
	P.cylinder(g, "UnderRock", 19.0, 0.8, 15.0, Vector3(0, -8.0, 0), P.mat(Color(0.13, 0.11, 0.17)))
	var rng := RandomNumberGenerator.new(); rng.seed = 1986
	for i in 14:
		var a := TAU * float(i) / 14.0
		var r := P.sphere(g, "RockShoulder", rng.randf_range(1.6, 3.4),
			Vector3(cos(a) * rng.randf_range(10, 18), rng.randf_range(-6.5, -1.5), sin(a) * rng.randf_range(8, 14)),
			P.mat(Color(0.16, 0.13, 0.20)), 10)
		r.scale.y = 0.65
	P.floor_box(g, "Deck", Vector2(44, 36), Color(0.07, 0.06, 0.13), -0.25)
	var cyan: Material = P.glow(Color(0.1, 0.75, 0.95), 1.4)
	var pink: Material = P.glow(Color(1.0, 0.25, 0.7), 1.4)
	for x in range(-20, 21, 4):
		P.box(g, "Grid", Vector3(0.07, 0.03, 35.0), Vector3(x, 0.02, 0), cyan)
	for z in range(-16, 17, 4):
		P.box(g, "Grid", Vector3(43.0, 0.03, 0.07), Vector3(0, 0.025, z), pink)
	# Rim shards instead of palms: cold crystal.
	for i in 10:
		var a := TAU * float(i) / 10.0 + 0.3
		var c := P.cylinder(g, "Crystal", 0.02, 0.35, rng.randf_range(1.6, 3.2),
			Vector3(cos(a) * 20.5, 1.1, sin(a) * 16.5), P.glow(Color(0.2, 0.5, 0.9), 0.9))
		c.rotation.z = rng.randf_range(-0.2, 0.2)

func _cabinets(g: Node3D) -> void:
	var bodies := MultiMesh.new(); bodies.transform_format = MultiMesh.TRANSFORM_3D
	bodies.use_colors = true
	var bm := BoxMesh.new(); bm.size = Vector3(0.95, 2.0, 0.85)
	var bmat := StandardMaterial3D.new()
	bmat.vertex_color_use_as_albedo = true; bmat.roughness = 0.5; bm.material = bmat
	bodies.mesh = bm; bodies.instance_count = ROWS.size() * PER_ROW
	screens_mm = MultiMesh.new(); screens_mm.transform_format = MultiMesh.TRANSFORM_3D
	screens_mm.use_colors = true
	var sm := BoxMesh.new(); sm.size = Vector3(0.74, 0.6, 0.06)
	var smat := StandardMaterial3D.new()
	smat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	smat.vertex_color_use_as_albedo = true; sm.material = smat
	screens_mm.mesh = sm; screens_mm.instance_count = bodies.instance_count
	var i := 0
	for r in ROWS.size():
		var color: Color = ROWS[r][1]
		var z := -13.0 + float(r) * 4.6
		P.label(g, ROWS[r][0], Vector3(-12.5, 2.8, z), color, 110)
		for c in PER_ROW:
			var x := -7.5 + float(c) * 3.6
			bodies.set_instance_transform(i, Transform3D(Basis.IDENTITY, Vector3(x, 1.0, z)))
			bodies.set_instance_color(i, color.darkened(0.5))
			screens_mm.set_instance_transform(i, Transform3D(
				Basis(Vector3.RIGHT, deg_to_rad(-12.0)), Vector3(x, 1.45, z + 0.45)))
			screens_mm.set_instance_color(i, color)
			machines.append({"pos": Vector3(x, 0, z), "front": Vector3(x, 0, z + 1.15),
				"occupant": null, "color": color})
			i += 1
	for pair in [["CabinetBodies", bodies], ["CabinetScreens", screens_mm]]:
		var mmi := MultiMeshInstance3D.new()
		mmi.name = pair[0]; mmi.multimesh = pair[1]; g.add_child(mmi)

func _neon(g: Node3D) -> void:
	var pink: Material = P.glow(Color(1.0, 0.25, 0.75), 2.2)
	for sx in [-1.0, 1.0]:
		P.cylinder(g, "ArchPost", 0.12, 0.12, 6.0, Vector3(sx * 9.0, 3.0, -16.0), pink)
	var top := P.cylinder(g, "ArchTop", 0.12, 0.12, 18.0, Vector3(0, 6.0, -16.0), pink)
	top.rotation.z = PI / 2.0
	marquee = P.label(g, "ARCADE ISLAND  Lv1", Vector3(0, 8.0, -15.5), Color(1.0, 0.35, 0.8), 170)
	P.label(g, "DEEP OCEAN BELOW - COLD SPACE ABOVE", Vector3(0, 6.7, -15.5), Color(0.5, 0.85, 1.0), 64)
	# Halo ring: hidden until the island upgrades itself to Lv2.
	halo = MeshInstance3D.new(); halo.name = "UpgradeHalo"
	var tor := TorusMesh.new(); tor.inner_radius = 23.0; tor.outer_radius = 23.35
	tor.rings = 64; tor.ring_segments = 6; tor.material = P.glow(Color(0.15, 0.9, 1.0), 2.0)
	halo.mesh = tor; halo.position = Vector3(0, 3.5, 0); halo.visible = false
	g.add_child(halo)
	for pos in [Vector3(0, 6, 10), Vector3(0, 6, -8), Vector3(-12, 5, 0), Vector3(12, 5, 0)]:
		var l := OmniLight3D.new(); l.position = pos
		l.light_color = Color(0.75, 0.55, 1.0); l.light_energy = 1.2
		l.omni_range = 20.0; l.shadow_enabled = false; g.add_child(l); lamps.append(l)

func _sewer_cabinet(g: Node3D) -> void:
	P.box(g, "GratefallCabinet", Vector3(1.3, 2.3, 1.0), SEWER_POS + Vector3(0, 1.15, 0),
		P.mat(Color(0.05, 0.22, 0.16), 0.4), true)
	P.box(g, "GratefallScreen", Vector3(1.0, 0.8, 0.07), SEWER_POS + Vector3(0, 1.6, 0.53),
		P.glow(Color(0.15, 1.0, 0.45), 2.0))
	P.label(g, "GRATEFALL\nE / A  PLAY", SEWER_POS + Vector3(0, 3.1, 0), Color(0.3, 1.0, 0.55), 96)

func _spawn_agents(g: Node3D) -> void:
	var cols := [Color(0.9, 0.35, 0.3), Color(0.2, 0.7, 0.95), Color(0.95, 0.75, 0.2),
		Color(0.6, 0.4, 1.0), Color(0.25, 0.9, 0.55), Color(1.0, 0.5, 0.8),
		Color(0.9, 0.9, 0.9), Color(1.0, 0.6, 0.2), Color(0.3, 0.5, 1.0)]
	for i in 9:
		var a = AgentScript.new()
		agents.append(a); g.add_child(a)
		a.setup(i, Vector3(-10.0 + i * 2.4, 0, 8.5 - float(i % 3) * 2.0),
			55.0 + float(i * 5), 2.6 + float(i % 3) * 0.35, cols[i], machines, agents)

func _figure(parent: Node3D, suit: Color, accent: Color) -> void:
	# Taller (~1.9 m) original suited figure: legs/arms/torso/head/visor/pack.
	var parts := [
		[Vector3(0.15, 0.9, 0.17), Vector3(-0.12, 0.45, 0), suit.darkened(0.35), false],
		[Vector3(0.15, 0.9, 0.17), Vector3(0.12, 0.45, 0), suit.darkened(0.35), false],
		[Vector3(0.46, 0.66, 0.27), Vector3(0, 1.22, 0), suit, false],
		[Vector3(0.11, 0.62, 0.13), Vector3(-0.33, 1.2, 0), suit.darkened(0.2), false],
		[Vector3(0.11, 0.62, 0.13), Vector3(0.33, 1.2, 0), suit.darkened(0.2), false],
		[Vector3(0.36, 0.5, 0.16), Vector3(0, 1.25, 0.22), Color(0.16, 0.18, 0.24), false],
		[Vector3(0.3, 0.08, 0.05), Vector3(0, 1.78, -0.14), accent, true],
		[Vector3(0.34, 0.07, 0.04), Vector3(0, 1.32, -0.15), accent, true]]
	for q in parts:
		P.box(parent, "Figure", q[0], q[1], P.glow(q[2], 1.8) if q[3] else P.mat(q[2], 0.55))
	var head := P.sphere(parent, "Helmet", 0.17, Vector3(0, 1.76, 0), P.mat(Color(0.75, 0.78, 0.85), 0.3), 18)
	head.scale.y = 1.12

func _spawn_player() -> void:
	player = CharacterBody3D.new(); player.name = "Sol"
	player.position = Vector3(0, 0.2, 13.0)
	var cs := CollisionShape3D.new(); var cap := CapsuleShape3D.new()
	cap.radius = 0.32; cap.height = 1.85; cs.shape = cap
	cs.position = Vector3(0, 0.95, 0); player.add_child(cs)
	_figure(player, Color(0.82, 0.84, 0.9), Color(0.15, 0.9, 1.0))
	P.label(player, "SOL", Vector3(0, 2.25, 0), Color(0.6, 0.95, 1.0), 64)
	add_child(player)

func total_score() -> int:
	var s := sewer_points
	for a in agents: s += a.score
	return s

func learned_count() -> int:
	var n := 0
	for a in agents: n += 1 if a.learned else 0
	return n

func _apply_upgrade(force: bool = false) -> void:
	var lv := 1 + int(total_score() / 3000) + (1 if learned_count() >= 6 else 0)
	if lv == upgrade_level and not force: return
	upgrade_level = lv
	marquee.text = "ARCADE ISLAND  Lv%d" % lv
	halo.visible = lv >= 2
	for i in machines.size():  # screens visibly brighten/shift per level
		var c: Color = machines[i]["color"]
		screens_mm.set_instance_color(i, c.lerp(Color(1, 1, 1), clampf(0.18 * float(lv - 1), 0.0, 0.65)))
	for l in lamps: l.light_energy = 1.2 + 0.25 * float(lv - 1)

func influence(what: String) -> void:
	mode = what
	for a in agents:
		match what:
			"ENERGY": a.energy = minf(100.0, a.energy + 45.0); a.train_mult = 1.0; a.speed_mult = 1.15
			"STORM": a.train_mult = 0.35; a.speed_mult = 0.55
			"OVERDRIVE": a.train_mult = 3.0; a.speed_mult = 1.4
			_: a.train_mult = 1.0; a.speed_mult = 1.0
	for l in lamps:
		l.light_color = Color(0.35, 0.4, 0.9) if what == "STORM" else \
			(Color(1.0, 0.6, 0.3) if what == "OVERDRIVE" else Color(0.75, 0.55, 1.0))

func _on_sewer_finished(points: int) -> void:
	sewer_points += points
	_apply_upgrade()

func _pressed(id: String, down: bool) -> bool:
	var was: bool = _prev.get(id, false); _prev[id] = down
	return down and not was

func _physics_process(delta: float) -> void:
	if sewer != null and sewer.visible: return
	var mv := _test_move
	if mv == Vector2.ZERO:
		mv = Vector2(
			(1.0 if Input.is_key_pressed(KEY_D) else 0.0) - (1.0 if Input.is_key_pressed(KEY_A) else 0.0),
			(1.0 if Input.is_key_pressed(KEY_S) else 0.0) - (1.0 if Input.is_key_pressed(KEY_W) else 0.0))
		var ax := Vector2(Input.get_joy_axis(0, JOY_AXIS_LEFT_X), Input.get_joy_axis(0, JOY_AXIS_LEFT_Y))
		if ax.length() > 0.22: mv = ax
		if Input.is_joy_button_pressed(0, JOY_BUTTON_DPAD_LEFT): mv.x = -1.0
		if Input.is_joy_button_pressed(0, JOY_BUTTON_DPAD_RIGHT): mv.x = 1.0
		if Input.is_joy_button_pressed(0, JOY_BUTTON_DPAD_UP): mv.y = -1.0
		if Input.is_joy_button_pressed(0, JOY_BUTTON_DPAD_DOWN): mv.y = 1.0
	mv = mv.limit_length(1.0)
	var dir := Vector3(mv.x, 0, mv.y)
	_vy = 0.0 if player.is_on_floor() and _vy < 0.0 else _vy - 22.0 * delta
	var near := player.global_position.distance_to(SEWER_POS) < 3.2
	var a_btn := _pressed("a", Input.is_joy_button_pressed(0, JOY_BUTTON_A))
	if _pressed("e", Input.is_key_pressed(KEY_E)) and near: sewer.open_game()
	elif a_btn and near: sewer.open_game()
	elif (Input.is_key_pressed(KEY_SPACE) or a_btn) and player.is_on_floor(): _vy = 8.5
	player.velocity = dir * 6.5 + Vector3(0, _vy, 0)
	player.move_and_slide()
	player.global_position.x = clampf(player.global_position.x, -21.0, 21.0)
	player.global_position.z = clampf(player.global_position.z, -17.0, 17.0)
	if player.global_position.y < -2.0: player.global_position = Vector3(0, 0.2, 13)
	if dir.length() > 0.05: player.rotation.y = atan2(-dir.x, -dir.z)

func _process(delta: float) -> void:
	_t += delta
	if sewer == null or not sewer.visible:
		if _pressed("1", Input.is_key_pressed(KEY_1) or Input.is_joy_button_pressed(0, JOY_BUTTON_LEFT_SHOULDER)): influence("ENERGY")
		if _pressed("2", Input.is_key_pressed(KEY_2)): influence("STORM")
		if _pressed("3", Input.is_key_pressed(KEY_3) or Input.is_joy_button_pressed(0, JOY_BUTTON_RIGHT_SHOULDER)): influence("OVERDRIVE")
		if _pressed("0", Input.is_key_pressed(KEY_0)): influence("CALM")
		if _pressed("esc", Input.is_key_pressed(KEY_ESCAPE) or Input.is_joy_button_pressed(0, JOY_BUTTON_START)):
			if ResourceLoader.exists("res://entry.tscn"): get_tree().change_scene_to_file("res://entry.tscn")
	_apply_upgrade()
	if halo.visible: halo.rotation.y += delta * 0.15
	var want := player.global_position + Vector3(0, 7.5, 13.0)
	camera.global_position = camera.global_position.lerp(want, clampf(delta * 4.0, 0.0, 1.0))
	camera.look_at(player.global_position + Vector3(0, 1.4, -2.0), Vector3.UP)
	var near := player.global_position.distance_to(SEWER_POS) < 3.2
	hud.text = "ARCADE ISLAND Lv%d   %s   score %d   learned %d/9   GRATEFALL %d\nWASD/stick move  Space/A jump  E play green cabinet  1 ENERGY  2 STORM  3 OVERDRIVE  0 calm  Esc menu%s" % [
		upgrade_level, mode, total_score(), learned_count(), sewer_points,
		"\n>> E / A : PLAY GRATEFALL" if near else ""]

func _autotest() -> void:
	await get_tree().physics_frame
	var start := player.global_position
	_test_move = Vector2(0, -1)
	for i in 70: await get_tree().physics_frame
	_test_move = Vector2.ZERO
	var moved := Vector2(player.global_position.x - start.x, player.global_position.z - start.z).length()
	# Agents: real stepped sim (their own _process), then influence checks.
	for s in 260:
		for a in agents: a._process(0.1)
	var inter := 0; var agent_score := 0
	for a in agents: inter += a.interactions; agent_score += a.score
	var e0: float = agents[0].energy
	influence("ENERGY"); var energy_up: bool = agents[0].energy > e0 or agents[0].energy >= 99.0
	influence("STORM"); var storm: bool = agents[0].train_mult < 1.0 and mode == "STORM"
	influence("OVERDRIVE"); var over: bool = agents[0].train_mult == 3.0
	for s in 200:
		for a in agents: a._process(0.1)
	# GRATEFALL: autopilot through the real step() — run, jump the sludge.
	sewer.manual = true; sewer.open_game()
	var steps := 0
	while not sewer.won and steps < 2400:
		var jump: bool = sewer.on_floor and sewer.pos.x > 372.0 and sewer.pos.x < 405.0
		sewer.step(1.0 / 60.0, 1.0, jump, sewer.has_dash and sewer.pos.x > 700.0)
		steps += 1
	_apply_upgrade()
	var ok: bool = moved > 3.0 and inter >= 5 and learned_count() >= 5 and agent_score > 0 \
		and energy_up and storm and over and sewer.won and sewer.keys.is_empty() \
		and sewer.has_dash and sewer_points > 0 and upgrade_level >= 2 and halo.visible
	print("ARCADE-AUTOTEST moved_m=%.2f agents=%d interactions=%d learned=%d agent_score=%d energy=%s storm=%s overdrive=%s" % [
		moved, agents.size(), inter, learned_count(), agent_score, energy_up, storm, over])
	print("ARCADE-AUTOTEST gratefall_won=%s keys_left=%d dash=%s falls=%d steps=%d sewer_points=%d upgrade_lv=%d halo=%s total=%d" % [
		sewer.won, sewer.keys.size(), sewer.has_dash, sewer.deaths, steps, sewer_points, upgrade_level, halo.visible, total_score()])
	print("ARCADE-AUTOTEST ", "PASS" if ok else "FAIL")
	get_tree().quit(0 if ok else 1)

func _shot(path: String, sewer_shot: bool) -> void:
	influence("OVERDRIVE")
	for s in 160:
		for a in agents: a._process(0.1)
	_apply_upgrade()
	if sewer_shot:
		sewer.manual = true; sewer.open_game()
		for s in 55: sewer.step(1.0 / 60.0, 1.0, false)
	else:
		player.global_position = Vector3(0, 0.2, 12.0)
		camera.global_position = Vector3(9, 8.5, 24)
	for i in 12: await get_tree().process_frame
	if not sewer_shot:  # _process lerps camera; re-pin for the frame
		camera.global_position = Vector3(9, 8.5, 24)
		camera.look_at(Vector3(0, 1.0, -4), Vector3.UP)
		await RenderingServer.frame_post_draw
	else:
		await RenderingServer.frame_post_draw
	var img := get_viewport().get_texture().get_image()
	print("ARCADE-SHOT sewer_visible=", sewer.visible, " sewer_size=", sewer.size, " pos=", sewer.pos)
	print("ARCADE-SHOT ", path, " err=", img.save_png(path), " size=", img.get_size())
	get_tree().quit(0)

## Sprint compatibility: empty/missing path = no-op. Never downloads anything.
func try_launch(system: String) -> bool:
	var paths := {"PICO": pico_path, "MAME": mame_path, "NES": nes_path,
		"SNES": snes_path, "ARCADE": arcade_path}
	var path: String = paths.get(system.to_upper(), "")
	if path.is_empty() or not FileAccess.file_exists(path):
		print("ARCADE_ISLAND no legit path configured for ", system)
		return false
	return OS.create_process(path, []) > 0
