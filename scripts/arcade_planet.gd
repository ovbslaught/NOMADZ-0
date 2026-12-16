extends Node3D
## Arcade Planet chunk (Dec 12 2026) — skeleton slice direction from Brett:
## procedural terrain, outer space nothing but stars, island planet chunk.
## Existing only: SolOS shaders/star_sky.gdshader, Brett's hub rock/grass +
## cyber-decay cabinets, Sol sheet, embodied_agent.gd Probe. No loose moon
## texture was found on PC (red-planet BlendKit .blend unextracted), so the
## chunk wears his rock texture. WASD/arrows, Space, Shift. --autotest/--shot=
const R := 34.0
var player: CharacterBody3D
var agent: CharacterBody3D
var cam: Camera3D
var counts := {"cabinets": 0, "towns": 0, "tris": 0}
var star_sky := false
var _mode := ""
var _shot_path := ""
var _frame := 0
var _start := Vector3.ZERO
var _agent_start := Vector3.ZERO
var _cache := {}

func _tex(f: String) -> Texture2D:
	if _cache.has(f): return _cache[f]
	var p := "res://assets/textures/" + f
	if not FileAccess.file_exists(p): p = "res://" + f
	var img := Image.load_from_file(ProjectSettings.globalize_path(p))
	if img == null: return null
	var t := ImageTexture.create_from_image(img); _cache[f] = t; return t

func _mat(f: String, tint := Color.WHITE) -> StandardMaterial3D:
	var m := StandardMaterial3D.new()
	m.albedo_texture = _tex(f); m.albedo_color = tint
	m.vertex_color_use_as_albedo = true
	m.texture_filter = BaseMaterial3D.TEXTURE_FILTER_NEAREST_WITH_MIPMAPS
	m.set("texture_repeat", 1); m.roughness = 0.95
	m.cull_mode = BaseMaterial3D.CULL_DISABLED
	return m

func _h(x: float, z: float) -> float:
	var r := Vector2(x, z).length() / R
	if r >= 1.0: return -2.0
	var hills := sin(x * 0.22) * cos(z * 0.19) * 1.6 + sin((x + z) * 0.09) * 1.2
	var craters := 0.0
	for c in [Vector2(-18, -10), Vector2(16, 14), Vector2(20, -16), Vector2(-12, 18)]:
		var d := Vector2(x, z).distance_to(c)
		craters += -1.4 * exp(-d * d / 18.0) + 0.5 * exp(-pow(d - 5.0, 2.0) / 4.0)
	var flat := smoothstep(0.18, 0.55, r) # playable centre for towns/Sol
	return (hills + craters) * flat + 2.2 * (1.0 - r * r) - 3.0 * smoothstep(0.82, 1.0, r)

func _ready() -> void:
	for a in OS.get_cmdline_user_args():
		if a == "--autotest": _mode = "autotest"
		elif a.begins_with("--shot="): _mode = "shot"; _shot_path = a.trim_prefix("--shot=")
	_sky(); _chunk(); _towns(); _spawn_player(); _spawn_agent()
	cam = Camera3D.new(); cam.fov = 60.0; cam.far = 800.0; cam.current = true
	add_child(cam); _place_camera(); _start = player.global_position

func _sky() -> void:
	var env := Environment.new()
	var sh = load("res://shaders/star_sky.gdshader")
	if sh != null:
		var sm := ShaderMaterial.new(); sm.shader = sh
		# nothing but stars: kill dusk/nebula wash, keep his shader
		sm.set_shader_parameter("horizon_color", Color(0.01, 0.005, 0.03))
		sm.set_shader_parameter("nebula_color", Color(0.05, 0.02, 0.08))
		sm.set_shader_parameter("star_density", 1.8)
		var sky := Sky.new(); sky.sky_material = sm
		env.background_mode = Environment.BG_SKY; env.sky = sky; star_sky = true
	else:
		env.background_mode = Environment.BG_COLOR; env.background_color = Color(0.01, 0.005, 0.03)
	env.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	env.ambient_light_color = Color(0.55, 0.6, 0.8); env.ambient_light_energy = 0.7
	var we := WorldEnvironment.new(); we.environment = env; add_child(we)
	var sun := DirectionalLight3D.new()
	sun.rotation_degrees = Vector3(-45, -35, 0); sun.light_energy = 1.2
	sun.shadow_enabled = false; add_child(sun)

func _chunk() -> void:
	var st := SurfaceTool.new(); st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var n := 56
	for j in n:
		for i in n:
			var pts := []
			for q in [Vector2i(i, j), Vector2i(i + 1, j), Vector2i(i, j + 1),
					Vector2i(i + 1, j), Vector2i(i + 1, j + 1), Vector2i(i, j + 1)]:
				var x := lerpf(-R, R, float(q.x) / n); var z := lerpf(-R, R, float(q.y) / n)
				pts.append(Vector3(x, _h(x, z), z))
			if Vector2(pts[0].x, pts[0].z).length() > R and Vector2(pts[4].x, pts[4].z).length() > R: continue
			for p in pts:
				var r := Vector2(p.x, p.z).length() / R
				st.set_color(Color(0.75, 1.1, 0.75) if r < 0.55 else Color(0.9, 0.9, 1.0))
				st.set_uv(Vector2(p.x, p.z) * 0.25); st.add_vertex(p)
			counts.tris += 2
	# underside: tapered rock cone to a point, planet chunk not a disc
	var seg := 48
	for i in seg:
		var a := TAU * i / seg; var b := TAU * (i + 1) / seg
		var p1 := Vector3(cos(a) * R * 0.98, _h(cos(a) * R * 0.98, sin(a) * R * 0.98), sin(a) * R * 0.98)
		var p2 := Vector3(cos(b) * R * 0.98, _h(cos(b) * R * 0.98, sin(b) * R * 0.98), sin(b) * R * 0.98)
		var m1 := Vector3(cos(a) * R * 0.45, -10.0 - fmod(float(i) * 1.7, 3.0), sin(a) * R * 0.45)
		var m2 := Vector3(cos(b) * R * 0.45, -10.0 - fmod(float(i + 1) * 1.7, 3.0), sin(b) * R * 0.45)
		for p in [p1, p2, m1, p2, m2, m1, m1, m2, Vector3(0, -20, 0)]:
			st.set_color(Color(0.55, 0.5, 0.65)); st.set_uv(Vector2(p.x, p.y) * 0.2); st.add_vertex(p)
		counts.tris += 3
	st.generate_normals()
	var mi := MeshInstance3D.new(); mi.name = "PlanetChunk"
	mi.mesh = st.commit(); mi.material_override = _mat("nomadz-hub-rock.png")
	add_child(mi); mi.create_trimesh_collision()

func _box(parent: Node3D, pos: Vector3, size: Vector3, f: String, tint := Color.WHITE) -> void:
	var mi := MeshInstance3D.new(); var b := BoxMesh.new(); b.size = size
	mi.mesh = b; mi.material_override = _mat(f, tint); mi.position = pos; parent.add_child(mi)

func _towns() -> void:
	var names := ["SIDE-SCROLLER", "SHMUP", "TOP-DOWN", "METROIDVANIA", "ISOMETRIC"]
	for t in 5:
		var a := TAU * t / 5.0 + 0.4
		var c := Vector3(cos(a) * 15.0, 0, sin(a) * 15.0); c.y = _h(c.x, c.z)
		var town := Node3D.new(); town.name = names[t]; town.position = c
		town.rotation.y = -a + PI / 2.0; add_child(town); counts.towns += 1
		var tag := Label3D.new(); tag.text = names[t]; tag.font_size = 64
		tag.pixel_size = 0.008; tag.position = Vector3(0, 4.2, 0)
		tag.billboard = BaseMaterial3D.BILLBOARD_ENABLED; town.add_child(tag)
		for k in 5: # his cyber-decay cabinets, master in the middle
			var x := (k - 2) * 1.6; var big := k == 2
			_box(town, Vector3(x, 1.1, 0), Vector3(1.2, 2.6 if big else 2.2, 0.8), "nomadz-cyber-decay-tileset.png")
			_box(town, Vector3(x, 1.55, -0.43), Vector3(0.9, 0.8, 0.06), "nomadz-hub-plaster.png", Color(0.4, 1.4, 1.6))
			counts.cabinets += 1

func _spawn_player() -> void:
	player = CharacterBody3D.new(); player.name = "Sol"
	player.position = Vector3(0, _h(0, 6) + 0.6, 6)
	var cs := CollisionShape3D.new(); var cap := CapsuleShape3D.new()
	cap.radius = 0.32; cap.height = 1.85; cs.shape = cap; cs.position = Vector3(0, 0.95, 0)
	player.add_child(cs)
	var tex := _tex("nomadz-sol-cope-spritesheet.png")
	if tex != null:
		for layer in 4:
			var sp := Sprite3D.new(); sp.texture = tex; sp.hframes = 8
			sp.pixel_size = 1.95 / float(tex.get_height())
			sp.position = Vector3(0, 1.0, -0.035 * layer)
			sp.modulate = Color.WHITE.darkened(0.22 * layer)
			sp.texture_filter = BaseMaterial3D.TEXTURE_FILTER_NEAREST
			sp.billboard = BaseMaterial3D.BILLBOARD_FIXED_Y
			sp.shaded = false; sp.alpha_cut = SpriteBase3D.ALPHA_CUT_DISCARD
			player.add_child(sp)
	add_child(player)

func _spawn_agent() -> void:
	var script = load("res://scripts/embodied_agent.gd")
	if script == null: return
	agent = script.new()
	agent.setup(Vector3(4, _h(4, 0) + 0.6, 0), _tex("nomadz-aegis-probe-spritesheet.png"), player)
	add_child(agent); _agent_start = agent.global_position

func _place_camera() -> void:
	if _mode == "shot": # wide: whole chunk + stars in frame
		cam.global_position = Vector3(30, 10, 40); cam.look_at(Vector3(0, -3, 0), Vector3.UP); return
	cam.global_position = player.global_position + Vector3(0, 6, 11)
	cam.look_at(player.global_position + Vector3(0, 1.5, -8), Vector3.UP)

func _physics_process(delta: float) -> void:
	_frame += 1
	var wish := Vector3.ZERO
	if _mode == "autotest" and _frame > 10: wish = Vector3(0, 0, -1)
	elif _mode == "":
		if Input.is_key_pressed(KEY_W) or Input.is_key_pressed(KEY_UP): wish.z -= 1
		if Input.is_key_pressed(KEY_S) or Input.is_key_pressed(KEY_DOWN): wish.z += 1
		if Input.is_key_pressed(KEY_A) or Input.is_key_pressed(KEY_LEFT): wish.x -= 1
		if Input.is_key_pressed(KEY_D) or Input.is_key_pressed(KEY_RIGHT): wish.x += 1
	var speed := 8.0 if Input.is_key_pressed(KEY_SHIFT) else 4.5
	player.velocity.x = wish.normalized().x * speed if wish.length() > 0 else 0.0
	player.velocity.z = wish.normalized().z * speed if wish.length() > 0 else 0.0
	if not player.is_on_floor(): player.velocity.y -= 22.0 * delta
	elif _mode == "" and Input.is_key_pressed(KEY_SPACE): player.velocity.y = 7.5
	player.move_and_slide(); _place_camera()
	if _mode == "shot" and _frame == 35:
		await RenderingServer.frame_post_draw
		var img := get_viewport().get_texture().get_image()
		print("PLANET-SHOT ", _shot_path, " err=", img.save_png(_shot_path), " size=", img.get_size())
		get_tree().quit(0)
	elif _mode == "autotest" and _frame == 130:
		var moved := Vector2(player.global_position.x - _start.x, player.global_position.z - _start.z).length()
		var amoved := Vector2(agent.global_position.x - _agent_start.x, agent.global_position.z - _agent_start.z).length() if agent else 0.0
		var ok: bool = star_sky and counts.towns == 5 and counts.cabinets == 25 and counts.tris > 3000 \
			and moved > 3.0 and player.global_position.y > _h(player.global_position.x, player.global_position.z) - 1.5 \
			and agent != null and agent.sensed_sol and amoved > 0.5
		print("PLANET-AUTOTEST tris=%d towns=%d cabinets=%d star_sky=%s moved_m=%.2f on_floor=%s pos=%s agent=%s sensed=%s agent_moved=%.2f brain=%s" % [counts.tris, counts.towns, counts.cabinets, star_sky, moved, player.is_on_floor(), player.global_position, agent.identity_name if agent else "none", agent.sensed_sol if agent else false, amoved, agent.brain_enabled if agent else false])
		print("PLANET-AUTOTEST ", "PASS" if ok else "FAIL")
		get_tree().quit(0 if ok else 1)
