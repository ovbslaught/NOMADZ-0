extends Node3D
## SPIRAL DESCENT 2.5D — island only (Dec 14 2026).
## Brett: 3D models go into 2D spaces, 2D models go into 3D spaces.
## Real 3D chibi Cooper/Riahn/Fritz side-scrolling on a locked plane
## through 2D parallax art; 2D sprite NPCs billboarded in the 3D space.
## Chibi + retro grit shader ONLY here on the island; NOMADZ-0 real
## world characters stay full size, untouched.
## Modes from res://scripts/nomadz_mode_controller.gd (real file, canon
## worktree Nov 23): SIDE_SCROLL_25D locked z=0, top-down unlocked.
## The mode script extends CharacterBody3D so it cannot also be the body
## script over the proven player_3d stack; its enum/plane rule is used,
## movement/animation stay the proven player stack. Honest, not faked.
## Controls: stick move, A jump, X dig, Y swap character, LB/RB mode.

const CHARS := [
	["Sol", "res://player/player_sol_chibi25d.tscn"],
	["Riahn", "res://player/player_riahn_chibi25d.tscn"],
	["Fritz", "res://player/player_fritz_chibi25d.tscn"],
]
var player: CharacterBody3D
var char_i := 0
var mode := 2  # NomadzModeController.GameMode.SIDE_SCROLL_25D
var cam: Camera3D
var hud: Label
var layers: Array = []
var sprites: Array = []
var coil: Sprite3D
var has_coil := false
var door: StaticBody3D
var door_open := false
var dig_blocks: Array = []
var water: MeshInstance3D
var flooding := false
var spawn := Vector3(0, 1.2, 0)
var testing := false
var t := 0.0
var prev_y := false
var prev_rb := false
var prev_x := false

func tex(n: String) -> Texture2D:
	var p := "res://assets/textures/" + n
	return load(p) if ResourceLoader.exists(p) else null

func mat(n: String, tint := Color.WHITE, rep := Vector3(4, 1, 1), outline := false) -> StandardMaterial3D:
	var m := StandardMaterial3D.new()
	m.albedo_texture = tex(n)
	m.albedo_color = tint
	m.texture_filter = BaseMaterial3D.TEXTURE_FILTER_NEAREST
	m.set("texture_repeat", 1)
	m.uv1_scale = rep
	m.roughness = 0.9
	m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	if outline:
		# Brett own hub toon_outline (inverted hull), buildings/edges only, not skinned characters
		var o := ShaderMaterial.new()
		o.shader = load("res://shaders/toon_outline.gdshader")
		o.set_shader_parameter("outline_width", 0.05)
		o.set_shader_parameter("outline_color", Color(0.03, 0.03, 0.07))
		m.next_pass = o
	return m

func platform(pos: Vector3, size: Vector3, n: String, tint := Color.WHITE) -> StaticBody3D:
	var b := StaticBody3D.new()
	b.position = pos
	var c := CollisionShape3D.new()
	var s := BoxShape3D.new(); s.size = size; c.shape = s; b.add_child(c)
	var mi := MeshInstance3D.new()
	var box := BoxMesh.new(); box.size = size
	box.material = mat(n, tint, Vector3(maxf(1.0, size.x / 2.0), maxf(1.0, size.y), 1), true)
	mi.mesh = box; b.add_child(mi)
	add_child(b)
	return b

func layer(n: String, z: float, factor: float, tint: Color, rep: Vector3) -> void:
	var mi := MeshInstance3D.new()
	var q := QuadMesh.new(); q.size = Vector2(90, 34)
	var m := mat(n, tint, rep)
	m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	q.material = m; mi.mesh = q
	mi.position = Vector3(14, -6, z)
	add_child(mi)
	layers.append([mi, factor, mi.position])

func billboard(n: String, pos: Vector3, frames: int, px := 0.035, tint := Color.WHITE) -> Sprite3D:
	var s := Sprite3D.new()
	s.texture = tex(n); s.hframes = frames; s.pixel_size = px
	s.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	s.texture_filter = BaseMaterial3D.TEXTURE_FILTER_NEAREST
	s.modulate = tint; s.position = pos; s.shaded = false
	add_child(s); sprites.append(s)
	return s

func _ready() -> void:
	testing = OS.get_environment("CHIBI25D_AUTOTEST") == "1"
	process_physics_priority = 100
	RenderingServer.set_default_clear_color(Color(0.02, 0.03, 0.08))
	var we := WorldEnvironment.new()
	var env := Environment.new()
	env.background_mode = Environment.BG_COLOR
	env.background_color = Color(0.02, 0.03, 0.08)
	env.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	env.ambient_light_color = Color(0.75, 0.8, 1.0)
	env.ambient_light_energy = 0.9
	we.environment = env; add_child(we)
	var sun := DirectionalLight3D.new()
	sun.rotation_degrees = Vector3(-35, -25, 0); sun.light_energy = 1.1
	add_child(sun)
	# 2D art layers in 3D space, parallax with depth
	layer("nomadz-skyline.png", -22.0, 0.15, Color(0.55, 0.65, 1.0), Vector3(6, 2, 1))
	layer("nomadz-hub-rock.png", -13.0, 0.45, Color(0.20, 0.23, 0.34), Vector3(14, 6, 1))
	layer("nomadz-cyber-decay-tileset.png", -7.0, 0.70, Color(0.30, 0.33, 0.45, 0.9), Vector3(10, 4, 1))
	# Building silhouettes behind the plane, outlined edges
	for i in 12:
		var bh := 4.0 + float((i * 37) % 7)
		var bmi := MeshInstance3D.new()
		var bb := BoxMesh.new(); bb.size = Vector3(3.2, bh, 2.0)
		bb.material = mat("nomadz-cyber-decay-tileset.png", Color(0.35, 0.4, 0.6), Vector3(2, 3, 1), true)
		bmi.mesh = bb; bmi.position = Vector3(-4.0 + i * 5.0, bh / 2.0 - 3.0 - i * 0.7, -4.5)
		add_child(bmi)
	# Spiral descent in metres: island lip, 10 ledges down, chamber
	platform(Vector3(2, -0.3, 0), Vector3(16, 0.6, 3), "nomadz-hub-grass.png")
	var x := 10.0
	var y := 0.0
	for i in 10:
		y -= 2.2
		x += 5.0 if i % 2 == 0 else 3.0
		platform(Vector3(x, y - 0.3, 0), Vector3(6.5 - (i % 3), 0.6, 3),
			"nomadz-hub-rock.png" if i % 2 == 0 else "nomadz-cyber-decay-tileset.png")
	platform(Vector3(x + 7, y - 2.5, 0), Vector3(18, 0.6, 8), "nomadz-hub-rock.png")
	# Dig blocks: real shortcut + false ocean path
	for spec in [[Vector3(7.5, 1.0, 0), false], [Vector3(x + 3, y - 1.2, 0), true]]:
		var b := platform(spec[0], Vector3(1.4, 2.0, 2), "nomadz-hub-wood.png", Color(1, 0.75, 0.45))
		dig_blocks.append([b, spec[1]])
	door = platform(Vector3(x + 14, y - 0.4, 0), Vector3(0.8, 3.6, 3), "nomadz-cyber-decay-tileset.png", Color(0.4, 0.9, 1))
	# 2D sprites billboarded in 3D: coil probe, droid NPCs, probe NPC
	coil = billboard("nomadz-aegis-probe-spritesheet.png", Vector3(18, -1.2, 0), 6, 0.045, Color(1, 0.85, 0.3))
	billboard("nomadz-scifi-droid-spritesheet.png", Vector3(x + 7, y - 1.2, 0), 8, 0.04, Color(1, 0.6, 0.55))
	billboard("nomadz-scifi-droid-spritesheet.png", Vector3(24, -5.4, -1), 8, 0.04)
	billboard("nomadz-aegis-probe-spritesheet.png", Vector3(4, 1.2, -1), 6, 0.04)
	water = MeshInstance3D.new()
	var wq := QuadMesh.new(); wq.size = Vector2(40, 6)
	var wm := StandardMaterial3D.new()
	wm.albedo_color = Color(0.05, 0.35, 0.65, 0.72)
	wm.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	wm.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	wq.material = wm; water.mesh = wq; water.visible = false
	add_child(water)
	cam = Camera3D.new()
	cam.projection = Camera3D.PROJECTION_ORTHOGONAL
	cam.size = 9.0; cam.far = 80.0
	add_child(cam)
	_spawn_char(0, spawn)
	cam.current = true
	# Retro grit post shader, island only
	var cl := CanvasLayer.new(); cl.layer = 10; add_child(cl)
	var rect := ColorRect.new()
	rect.set_anchors_preset(Control.PRESET_FULL_RECT)
	rect.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var sh := ShaderMaterial.new()
	sh.shader = load("res://shaders/nomadz_retro_grit.gdshader")
	sh.set_shader_parameter("pixel_size", 3.0)
	rect.material = sh; cl.add_child(rect)
	var cl2 := CanvasLayer.new(); cl2.layer = 11; add_child(cl2)
	hud = Label.new(); hud.position = Vector2(24, 16)
	hud.add_theme_font_size_override("font_size", 26)
	hud.add_theme_color_override("font_color", Color(0.75, 0.95, 1))
	cl2.add_child(hud); _hud()
	if testing:
		_autotest()

func _spawn_char(i: int, pos: Vector3) -> void:
	char_i = i
	if player and is_instance_valid(player):
		remove_child(player); player.queue_free()
	player = (load(CHARS[i][1]) as PackedScene).instantiate() as CharacterBody3D
	player.position = pos
	add_child(player)
	var pc := player.get_node_or_null("CameraHolder/Camera3D") as Camera3D
	if pc:
		pc.current = false
	if cam:
		cam.current = true

func _hud() -> void:
	if hud:
		hud.text = "SPIRAL 2.5D  %s  %s  COIL %s  stick move · A jump · X dig · Y swap · RB mode" % [
			CHARS[char_i][0], "SIDE-SCROLL" if mode == 2 else "TOP-DOWN",
			"YES" if has_coil else "—"]

func dig() -> bool:
	for d in dig_blocks:
		if is_instance_valid(d[0]) and player.global_position.distance_to(d[0].global_position) < 3.0:
			var false_path: bool = d[1]
			var at: Vector3 = d[0].global_position
			d[0].queue_free(); dig_blocks.erase(d)
			if false_path:
				flooding = true; water.visible = true
				water.position = Vector3(at.x + 4, at.y - 3.5, 0.8)
			_hud(); return true
	return false

func _physics_process(delta: float) -> void:
	t += delta
	if player == null:
		return
	var holder := player.get_node_or_null("CameraHolder") as Node3D
	if holder:
		holder.rotation.y = 0.0
	if mode == 2:
		# SIDE_SCROLL_25D plane rule: locked to z=0
		var p := player.global_position; p.z = 0.0; player.global_position = p
		player.velocity.z = 0.0
	if not testing:
		var yb := Input.is_joy_button_pressed(0, JOY_BUTTON_Y) or Input.is_key_pressed(KEY_TAB)
		if yb and not prev_y:
			_spawn_char((char_i + 1) % CHARS.size(), player.global_position); _hud()
		prev_y = yb
		var rb := Input.is_joy_button_pressed(0, JOY_BUTTON_RIGHT_SHOULDER) or Input.is_joy_button_pressed(0, JOY_BUTTON_LEFT_SHOULDER)
		if rb and not prev_rb:
			mode = 3 if mode == 2 else 2; _hud()
		prev_rb = rb
		var xb := Input.is_joy_button_pressed(0, JOY_BUTTON_X) or Input.is_key_pressed(KEY_F)
		if xb and not prev_x:
			dig()
		prev_x = xb
	if is_instance_valid(coil) and player.global_position.distance_to(coil.global_position) < 1.6:
		has_coil = true; coil.queue_free(); _hud()
	if has_coil and not door_open and is_instance_valid(door) and player.global_position.distance_to(door.global_position) < 3.5:
		door_open = true; door.queue_free(); _hud()
	if flooding and water.visible:
		water.position.y += 0.35 * delta
	if player.global_position.y < -34.0:
		player.global_position = spawn; player.velocity = Vector3.ZERO
	for s in sprites:
		if is_instance_valid(s):
			s.frame = int(t * 8.0) % s.hframes

func _process(_d: float) -> void:
	if player == null or cam == null:
		return
	var p := player.global_position
	if mode == 2:
		cam.position = Vector3(p.x + 1.5, p.y + 1.6, 18)
		cam.rotation = Vector3.ZERO
		cam.size = 9.0
	else:
		cam.position = Vector3(p.x, p.y + 18, p.z + 0.01)
		cam.rotation_degrees = Vector3(-90, 0, 0)
		cam.size = 13.0
	for l in layers:
		var base: Vector3 = l[2]
		l[0].position = base + Vector3(p.x * (1.0 - l[1]) * 0.55 + sin(p.y / 7.0) * 1.2 * l[1], p.y * (1.0 - l[1]) * 0.4, 0)

func _bones() -> int:
	var m := player.get_node_or_null("Model")
	if m:
		for n in m.find_children("*", "Skeleton3D", true, false):
			return (n as Skeleton3D).get_bone_count()
	return 0

func _foot() -> Vector3:
	var m := player.get_node_or_null("Model")
	if m:
		for n in m.find_children("*", "Skeleton3D", true, false):
			var sk := n as Skeleton3D
			for i in sk.get_bone_count():
				if "foot" in sk.get_bone_name(i).to_lower():
					return sk.get_bone_global_pose(i).origin
	return Vector3.ZERO

func _autotest() -> void:
	for i in 40: await get_tree().physics_frame
	var floored := player.is_on_floor()
	var start := player.global_position
	var foot0 := _foot()
	var foot_spread := 0.0
	Input.action_press("sol_right", 1.0)
	for i in 80:
		await get_tree().physics_frame
		foot_spread = maxf(foot_spread, _foot().distance_to(foot0))
	Input.action_release("sol_right")
	var moved := player.global_position.x - start.x
	var z_locked := absf(player.global_position.z) < 0.01
	for i in 25: await get_tree().physics_frame
	var y0 := player.global_position.y
	var peak := y0
	Input.action_press("sol_jump", 1.0)
	for i in 12: await get_tree().physics_frame
	Input.action_release("sol_jump")
	for i in 60:
		await get_tree().physics_frame
		peak = maxf(peak, player.global_position.y)
	var bones_sol := _bones()
	var clip := str(player.get("anim_playing"))
	# coil + dig + flood + door, teleported like the 2D slice test
	player.global_position = coil.global_position; player.velocity = Vector3.ZERO
	for i in 8: await get_tree().physics_frame
	player.global_position = Vector3(6, 1.2, 0)
	var dug := dig()
	player.global_position = dig_blocks[0][0].global_position + Vector3(-1.5, 0, 0) if dig_blocks else spawn
	var false_dig := dig()
	for i in 10: await get_tree().physics_frame
	# swap all characters, same treatment
	var bone_counts := [bones_sol]
	for c in [1, 2, 0]:
		_spawn_char(c, spawn)
		for i in 30: await get_tree().physics_frame
		if c != 0:
			bone_counts.append(_bones())
	# top-down: unlocked plane, move in z
	mode = 3; _hud()
	var z0 := player.global_position.z
	Input.action_press("sol_back", 1.0)
	for i in 60: await get_tree().physics_frame
	Input.action_release("sol_back")
	var z_moved := absf(player.global_position.z - z0)
	mode = 2
	print("CHIBI25D floored=", floored, " moved_m=", snapped(moved, 0.01),
		" jump_m=", snapped(peak - y0, 0.01), " z_locked=", z_locked,
		" bones=", bone_counts, " foot_spread=", snapped(foot_spread, 0.001),
		" clip=", clip, " coil=", has_coil, " dig=", dug, " false_dig=", false_dig,
		" flooding=", flooding, " topdown_z_m=", snapped(z_moved, 0.01),
		" billboards=", sprites.size(), " outline=", ResourceLoader.exists("res://shaders/toon_outline.gdshader"), " shader=", ResourceLoader.exists("res://shaders/nomadz_retro_grit.gdshader"))
	print("CHIBI25D PASS" if moved > 1.0 and peak - y0 > 0.4 and z_locked and bone_counts[0] > 20 else "CHIBI25D FAIL")
	get_tree().quit()
