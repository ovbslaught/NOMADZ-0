extends Node3D
## Norfolk / Bayview living-city slice (VM, Dec 12 2026).
## Real data only: bayview-city.json (1,282 OSM footprints, 405 streets,
## uniform 5 m per the file's own note) + bayview-heightmap.png (USGS DEM,
## -3..14 m at TRUE 1:1 metres, STEP 3 -- same math as norfolk_graybox.gd /
## bayview_city.gd). Dec 12 2026 scale fix: terrain was x5 while footprints,
## 5 m buildings and Sol stayed 1:1, and roofs were anchored to the LOWEST
## footprint vertex, so slopes swallowed buildings. Not sunken yet: roofs
## now sit the data height above the HIGHEST sampled grade, intact.
## Brett's own art only: NOMADZ-0 hub baked pixel textures (grass/plaster/
## roof/rock) + NOMADZ pixel suite cyber-decay + Sol sheet, as proven in
## arcade-island reskin. No demo boilerplate, no third-party pack.
## Direction: textured living green (shader sway), intact textured buildings
## with retro outline pass, light depth fog, Sol sprite player.
## WASD/arrows move, Space jump, Shift run. --autotest / --shot=<path>.
const W := 2710.0
const D := 2396.0
const STEP := 3
const VERTICAL_SCALE := 1.0 # 1 unit = 1 m on every axis; never exaggerate DEM alone
const SPAWN := Vector2(-165.8, -429.2) # real street vertex, dense Bayview block (probed: 15 buildings <45 m)
const VIEW := Vector3(0.52, 0, -0.85) # along that street, toward the block
var _img: Image
var _nx := 1
var _nz := 1
var _data := {}
var _tex_cache := {}
var counts := {"buildings": 0, "streets": 0, "grass": 0, "shrubs": 0, "damaged": 0, "decay": 0, "roofed": 0}
var scale_stats := {"min_exposed_m": 1e9, "max_grade_range_m": 0.0}
var player: CharacterBody3D
var cam: Camera3D
var env: Environment
var sol_sprite := false
var _mode := ""
var _shot_path := ""
var _frame := 0
var _start := Vector3.ZERO
var agent: CharacterBody3D
var _agent_start := Vector3.ZERO

func _tex(file: String) -> Texture2D:
	if _tex_cache.has(file): return _tex_cache[file]
	var path := "res://assets/textures/" + file
	if not FileAccess.file_exists(path): path = "res://" + file
	var img := Image.load_from_file(ProjectSettings.globalize_path(path))
	if img == null: return null
	var t := ImageTexture.create_from_image(img)
	_tex_cache[file] = t
	return t

func _v(i: int, j: int) -> float:
	return lerpf(-3.0, 14.0, _img.get_pixel(clampi(i, 0, _nx - 1) * STEP, clampi(j, 0, _nz - 1) * STEP).r) * VERTICAL_SCALE

func _ground(x: float, z: float) -> float:
	var fx := clampf((x + W / 2.0) / W * float(_nx - 1), 0.0, float(_nx - 1) - 0.001)
	var fz := clampf((z + D / 2.0) / D * float(_nz - 1), 0.0, float(_nz - 1) - 0.001)
	var i := int(fx); var j := int(fz)
	return lerpf(lerpf(_v(i, j), _v(i + 1, j), fx - i), lerpf(_v(i, j + 1), _v(i + 1, j + 1), fx - i), fz - j)

func _mat(file: String, outlined := false) -> StandardMaterial3D:
	var m := StandardMaterial3D.new()
	m.albedo_texture = _tex(file)
	m.vertex_color_use_as_albedo = true
	m.texture_filter = BaseMaterial3D.TEXTURE_FILTER_NEAREST_WITH_MIPMAPS
	m.set("texture_repeat", 1) # enabled
	m.roughness = 0.95
	m.cull_mode = BaseMaterial3D.CULL_DISABLED
	if outlined: # retro outline: same cheap next-pass as the island ruins
		var sh := Shader.new()
		sh.code = "shader_type spatial;\nrender_mode unshaded, cull_front;\nvoid vertex() { VERTEX += NORMAL * 0.07; }\nvoid fragment() { ALBEDO = vec3(0.02, 0.01, 0.05); }\n"
		var o := ShaderMaterial.new(); o.shader = sh
		m.next_pass = o
	return m

func _tri(st: SurfaceTool, c: Color, n: Vector3, pts: Array, uvs: Array) -> void:
	st.set_color(c); st.set_normal(n)
	for k in 3:
		st.set_uv(uvs[k]); st.add_vertex(pts[k])

func _mesh_node(name: String, st: SurfaceTool, m: Material) -> MeshInstance3D:
	var mi := MeshInstance3D.new(); mi.name = name
	mi.mesh = st.commit(); mi.material_override = m
	add_child(mi)
	return mi

func _ready() -> void:
	for a in OS.get_cmdline_user_args():
		if a == "--autotest": _mode = "autotest"
		elif a.begins_with("--shot="): _mode = "shot"; _shot_path = a.trim_prefix("--shot=")
	var base := "res://assets/norfolk/" if FileAccess.file_exists("res://assets/norfolk/bayview-city.json") else "res://"
	_img = Image.load_from_file(ProjectSettings.globalize_path(base + "bayview-heightmap.png"))
	_nx = _img.get_width() / STEP; _nz = _img.get_height() / STEP
	_data = JSON.parse_string(FileAccess.get_file_as_string(base + "bayview-city.json"))
	_environment(); _terrain(); _city(); _living_green(); _spawn_player(); _spawn_agent()
	cam = Camera3D.new(); cam.fov = 62.0; cam.far = 700.0; cam.current = true
	add_child(cam); _place_camera()
	_start = player.global_position

func _environment() -> void:
	env = Environment.new()
	env.background_mode = Environment.BG_COLOR
	env.background_color = Color(0.30, 0.16, 0.34) # dusk purple
	env.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	env.ambient_light_color = Color(0.72, 0.58, 0.72); env.ambient_light_energy = 0.6
	env.fog_enabled = true; env.fog_mode = Environment.FOG_MODE_DEPTH
	env.fog_light_color = Color(0.52, 0.32, 0.46); env.fog_sky_affect = 0.0
	env.fog_depth_begin = 30.0; env.fog_depth_end = 220.0 # light, non-volumetric
	env.volumetric_fog_enabled = false
	var we := WorldEnvironment.new(); we.environment = env; add_child(we)
	var sun := DirectionalLight3D.new()
	sun.rotation_degrees = Vector3(-42, -35, 0)
	sun.light_color = Color(1.0, 0.78, 0.60); sun.light_energy = 1.15
	sun.shadow_enabled = false
	add_child(sun)

func _terrain() -> void:
	# Hub grass texture over all the green; vertex colour keeps water/shore.
	var st := SurfaceTool.new(); st.begin(Mesh.PRIMITIVE_TRIANGLES)
	for z in _nz - 1:
		for x in _nx - 1:
			for q in [Vector2i(x, z), Vector2i(x + 1, z), Vector2i(x, z + 1),
					Vector2i(x + 1, z), Vector2i(x + 1, z + 1), Vector2i(x, z + 1)]:
				var h: float = lerpf(-3.0, 14.0, _img.get_pixel(q.x * STEP, q.y * STEP).r)
				var c := Color(0.85, 1.25, 0.85) # planet healing / overdrive green
				if h < 0.0: c = Color(0.10, 0.32, 0.55)
				elif h < 0.8: c = Color(1.15, 0.95, 0.60)
				elif h > 6.0: c = Color(0.65, 1.0, 0.70)
				var p := Vector3(float(q.x) / float(_nx - 1) * W - W / 2.0, h * VERTICAL_SCALE,
					float(q.y) / float(_nz - 1) * D - D / 2.0)
				st.set_color(c); st.set_uv(Vector2(p.x, p.z) / 7.0); st.add_vertex(p)
	st.generate_normals()
	var mi := _mesh_node("BayviewTerrainGrass", st, _mat("nomadz-hub-grass.png"))
	mi.create_trimesh_collision()

func _city() -> void:
	var walls := SurfaceTool.new(); walls.begin(Mesh.PRIMITIVE_TRIANGLES)
	var decay := SurfaceTool.new(); decay.begin(Mesh.PRIMITIVE_TRIANGLES)
	var roofs := SurfaceTool.new(); roofs.begin(Mesh.PRIMITIVE_TRIANGLES)
	var roads := SurfaceTool.new(); roads.begin(Mesh.PRIMITIVE_TRIANGLES)
	# Dystopian tints over Brett's plaster: worn pink, blue, ash, rust.
	var tints := [Color(0.82, 0.50, 0.58), Color(0.42, 0.52, 0.82), Color(0.55, 0.52, 0.60),
		Color(0.78, 0.56, 0.42), Color(0.50, 0.42, 0.68)]
	var i := 0
	for b in _data.buildings:
		i += 1
		var poly := PackedVector2Array(); var g_min := 1e9; var g_max := -1e9
		for q in b[1]:
			poly.append(Vector2(q[0], q[1]))
			var gy := _ground(q[0], q[1]); g_min = minf(g_min, gy); g_max = maxf(g_max, gy)
		# Foundation below low grade; full data height above HIGH grade.
		var base := g_min - 1.2
		var roof_y := g_max + float(b[0])
		scale_stats.min_exposed_m = minf(scale_stats.min_exposed_m, roof_y - g_max)
		scale_stats.max_grade_range_m = maxf(scale_stats.max_grade_range_m, g_max - g_min)
		var is_decay := i % 3 == 0 # cyber-decay tileset skin
		if is_decay: counts.decay += 1
		var st: SurfaceTool = decay if is_decay else walls
		var c: Color = Color(1.25, 1.15, 1.35) if is_decay else tints[i % tints.size()]
		var tops := []
		for k in poly.size(): tops.append(roof_y) # intact, not sunken yet
		for k in poly.size():
			var a2 := poly[k]; var b2 := poly[(k + 1) % poly.size()]
			var e := (b2 - a2).normalized()
			var n := Vector3(e.y, 0, -e.x)
			var a := Vector3(a2.x, base, a2.y); var bb := Vector3(b2.x, base, b2.y)
			var at := Vector3(a2.x, tops[k], a2.y)
			var bt := Vector3(b2.x, tops[(k + 1) % poly.size()], b2.y)
			var u := a2.distance_to(b2) / 4.0
			_tri(st, c, n, [a, bb, bt], [Vector2(0, 1.6), Vector2(u, 1.6), Vector2(u, 0)])
			_tri(st, c, n, [a, bt, at], [Vector2(0, 1.6), Vector2(u, 0), Vector2(0, 0)])
		if true:
			var idx := Geometry2D.triangulate_polygon(poly)
			if idx.size() >= 3: counts.roofed += 1
			for k in range(0, idx.size(), 3):
				var pts := []; var uvs := []
				for j in 3:
					var q := poly[idx[k + j]]
					pts.append(Vector3(q.x, roof_y, q.y)); uvs.append(q / 4.0)
				_tri(roofs, Color(0.75, 0.62, 0.72), Vector3.UP, pts, uvs)
	counts.buildings = _data.buildings.size()
	for s in _data.streets:
		var hw := float(s[0]) / 2.0
		for k in s[1].size() - 1:
			var a2 := Vector2(s[1][k][0], s[1][k][1])
			var b2 := Vector2(s[1][k + 1][0], s[1][k + 1][1])
			if a2.distance_to(b2) < 0.1: continue
			var side := (b2 - a2).normalized().orthogonal() * hw
			var v := []; var uv := []
			for q in [a2 - side, a2 + side, b2 + side, b2 - side]:
				v.append(Vector3(q.x, _ground(q.x, q.y) + 0.25, q.y)); uv.append(q / 5.0)
			_tri(roads, Color(0.34, 0.32, 0.40), Vector3.UP, [v[0], v[1], v[2]], [uv[0], uv[1], uv[2]])
			_tri(roads, Color(0.34, 0.32, 0.40), Vector3.UP, [v[0], v[2], v[3]], [uv[0], uv[2], uv[3]])
	counts.streets = _data.streets.size()
	_mesh_node("DystopianWalls", walls, _mat("nomadz-hub-plaster.png", true))
	_mesh_node("CyberDecayWalls", decay, _mat("nomadz-cyber-decay-tileset.png", true))
	_mesh_node("Roofs", roofs, _mat("nomadz-hub-roof.png"))
	_mesh_node("CrackedStreets", roads, _mat("nomadz-hub-rock.png"))

func _sway_material(tint: Color, sway: float) -> ShaderMaterial:
	var sh := Shader.new()
	sh.code = "shader_type spatial;\nrender_mode diffuse_lambert, specular_disabled;\nuniform sampler2D tex : repeat_enable, filter_nearest;\nuniform vec4 tint : source_color;\nuniform float sway = 0.12;\nvoid vertex() { float ph = MODEL_MATRIX[3][0] * 1.7 + MODEL_MATRIX[3][2]; VERTEX.x += sin(TIME * 2.2 + ph) * sway * max(VERTEX.y + 0.3, 0.0); VERTEX.z += cos(TIME * 1.7 + ph) * sway * 0.6 * max(VERTEX.y + 0.3, 0.0); }\nvoid fragment() { ALBEDO = texture(tex, UV).rgb * tint.rgb; ROUGHNESS = 0.9; }\n"
	var m := ShaderMaterial.new(); m.shader = sh
	m.set_shader_parameter("tex", _tex("nomadz-hub-grass.png"))
	m.set_shader_parameter("tint", tint); m.set_shader_parameter("sway", sway)
	return m

func _living_green() -> void:
	# Swaying textured grass blades + shrubbery near the slice, kept off
	# footprints and street ribbons (real polygons/segments, not guessed).
	var polys := []; var segs := []
	for b in _data.buildings:
		var poly := PackedVector2Array()
		for q in b[1]: poly.append(Vector2(q[0], q[1]))
		if poly[0].distance_to(SPAWN) < 160.0: polys.append(poly)
	for s in _data.streets:
		for k in s[1].size() - 1:
			var a := Vector2(s[1][k][0], s[1][k][1])
			if a.distance_to(SPAWN) < 160.0:
				segs.append([a, Vector2(s[1][k + 1][0], s[1][k + 1][1]), float(s[0]) / 2.0 + 0.4])
	var rng := RandomNumberGenerator.new(); rng.seed = 1212
	var spots := func(want: int, radius: float) -> Array:
		var out := []; var tries := 0
		while out.size() < want and tries < want * 30:
			tries += 1
			var p := SPAWN + Vector2(rng.randf_range(-radius, radius), rng.randf_range(-radius, radius))
			var ok := true
			for poly in polys:
				if Geometry2D.is_point_in_polygon(p, poly): ok = false; break
			if ok:
				for sg in segs:
					if p.distance_to(Geometry2D.get_closest_point_to_segment(p, sg[0], sg[1])) < sg[2]:
						ok = false; break
			if ok: out.append(p)
		return out
	var grass_spots: Array = spots.call(6000, 95.0)
	var mm := MultiMesh.new(); mm.transform_format = MultiMesh.TRANSFORM_3D
	var blade := BoxMesh.new(); blade.size = Vector3(0.05, 0.68, 0.05)
	blade.material = _sway_material(Color(0.55, 1.25, 0.55), 0.16)
	mm.mesh = blade; mm.instance_count = grass_spots.size(); counts.grass = grass_spots.size()
	for i in grass_spots.size():
		var p: Vector2 = grass_spots[i]
		mm.set_instance_transform(i, Transform3D(
			Basis(Vector3.UP, rng.randf() * TAU).scaled(Vector3.ONE * rng.randf_range(0.8, 1.9)),
			Vector3(p.x, _ground(p.x, p.y) + 0.35, p.y)))
	var mmi := MultiMeshInstance3D.new(); mmi.name = "LivingGrass"; mmi.multimesh = mm
	add_child(mmi)
	var shrub_spots: Array = spots.call(220, 95.0)
	var sm := MultiMesh.new(); sm.transform_format = MultiMesh.TRANSFORM_3D
	var ball := SphereMesh.new(); ball.radius = 0.7; ball.height = 1.1
	ball.radial_segments = 8; ball.rings = 5
	ball.material = _sway_material(Color(0.45, 1.15, 0.5), 0.05)
	sm.mesh = ball; sm.instance_count = shrub_spots.size(); counts.shrubs = shrub_spots.size()
	for i in shrub_spots.size():
		var p: Vector2 = shrub_spots[i]
		sm.set_instance_transform(i, Transform3D(
			Basis(Vector3.UP, rng.randf() * TAU).scaled(Vector3.ONE * rng.randf_range(0.7, 1.8)),
			Vector3(p.x, _ground(p.x, p.y) + 0.45, p.y)))
	var smi := MultiMeshInstance3D.new(); smi.name = "Shrubbery"; smi.multimesh = sm
	add_child(smi)

func _spawn_player() -> void:
	player = CharacterBody3D.new(); player.name = "Sol"
	player.position = Vector3(SPAWN.x, _ground(SPAWN.x, SPAWN.y) + 0.6, SPAWN.y)
	var cs := CollisionShape3D.new(); var cap := CapsuleShape3D.new()
	cap.radius = 0.32; cap.height = 1.85; cs.shape = cap; cs.position = Vector3(0, 0.95, 0)
	player.add_child(cs)
	var tex := _tex("nomadz-sol-cope-spritesheet.png")
	if tex != null:
		for layer in 4: # extruded sprite, island pattern
			var sp := Sprite3D.new(); sp.name = "NomadzSheet%d" % layer
			sp.texture = tex; sp.hframes = 8; sp.frame = 0
			sp.pixel_size = 1.95 / float(tex.get_height())
			sp.position = Vector3(0, 1.0, -0.035 * float(layer))
			sp.modulate = Color.WHITE.darkened(0.22 * float(layer))
			sp.texture_filter = BaseMaterial3D.TEXTURE_FILTER_NEAREST
			sp.billboard = BaseMaterial3D.BILLBOARD_FIXED_Y
			sp.shaded = false; sp.alpha_cut = SpriteBase3D.ALPHA_CUT_DISCARD
			player.add_child(sp)
		sol_sprite = true
	add_child(player)

func _spawn_agent() -> void:
	var script = load("res://scripts/embodied_agent.gd")
	if script == null: return
	agent = script.new()
	var d := VIEW.normalized()
	var right := Vector3(-d.z, 0, d.x)
	var xz := Vector2(SPAWN.x, SPAWN.y) + Vector2(d.x, d.z) * 7.0 + Vector2(right.x, right.z) * 3.0
	agent.setup(Vector3(xz.x, _ground(xz.x, xz.y) + 0.6, xz.y), _tex("nomadz-aegis-probe-spritesheet.png"), player)
	add_child(agent)
	_agent_start = agent.global_position

func _place_camera() -> void:
	var d := VIEW.normalized()
	cam.global_position = player.global_position - d * 8.0 + Vector3(0, 3.6, 0)
	cam.look_at(player.global_position + d * 16.0 + Vector3(0, 2.2, 0), Vector3.UP)

func _physics_process(delta: float) -> void:
	_frame += 1
	var d := VIEW.normalized()
	var right := Vector3(-d.z, 0, d.x)
	var wish := Vector3.ZERO
	if _mode == "autotest" and _frame > 10: wish = d
	elif _mode == "":
		if Input.is_key_pressed(KEY_W) or Input.is_key_pressed(KEY_UP): wish += d
		if Input.is_key_pressed(KEY_S) or Input.is_key_pressed(KEY_DOWN): wish -= d
		if Input.is_key_pressed(KEY_A) or Input.is_key_pressed(KEY_LEFT): wish -= right
		if Input.is_key_pressed(KEY_D) or Input.is_key_pressed(KEY_RIGHT): wish += right
	var speed := 8.0 if Input.is_key_pressed(KEY_SHIFT) else 4.5
	player.velocity.x = wish.normalized().x * speed if wish.length() > 0.0 else 0.0
	player.velocity.z = wish.normalized().z * speed if wish.length() > 0.0 else 0.0
	if not player.is_on_floor(): player.velocity.y -= 22.0 * delta
	elif _mode == "" and Input.is_key_pressed(KEY_SPACE): player.velocity.y = 7.5
	player.move_and_slide()
	_place_camera()
	if _mode == "shot" and _frame == 35:
		await RenderingServer.frame_post_draw
		var img := get_viewport().get_texture().get_image()
		print("NORFOLK-SHOT ", _shot_path, " err=", img.save_png(_shot_path), " size=", img.get_size(),
			" pos=", player.global_position)
		get_tree().quit(0)
	elif _mode == "autotest" and _frame == 130:
		var moved := Vector2(player.global_position.x - _start.x, player.global_position.z - _start.z).length()
		var ok: bool = counts.buildings == 1282 and counts.streets == 405 and counts.grass >= 5000 \
			and counts.shrubs >= 180 and counts.damaged == 0 and counts.roofed > 0 and scale_stats.min_exposed_m >= 4.999 and counts.decay > 0 \
			and env.fog_enabled and not env.volumetric_fog_enabled and sol_sprite \
			and moved > 3.0 and player.global_position.y > _ground(player.global_position.x, player.global_position.z) - 1.0 \
			and agent != null and agent.sensed_sol and agent.memory_lines >= 1 \
			and Vector2(agent.global_position.x - _agent_start.x, agent.global_position.z - _agent_start.z).length() > 0.5
		print("NORFOLK-AUTOTEST buildings=%d streets=%d grass=%d shrubs=%d damaged=%d roofed=%d min_exposed_m=%.3f max_grade_range_m=%.3f spawn_ground_m=%.3f decay_skin=%d fog=%s volumetric=%s sol_sprite=%s moved_m=%.2f on_floor=%s pos=%s" % [
			counts.buildings, counts.streets, counts.grass, counts.shrubs, counts.damaged, counts.roofed, scale_stats.min_exposed_m, scale_stats.max_grade_range_m, _ground(SPAWN.x, SPAWN.y), counts.decay,
			env.fog_enabled, env.volumetric_fog_enabled, sol_sprite, moved, player.is_on_floor(), player.global_position])
		print("AGENT-AUTOTEST name=%s sensed_sol=%s memory_lines=%d agent_moved_m=%.2f brain_enabled=%s pos=%s" % [agent.identity_name, agent.sensed_sol, agent.memory_lines, Vector2(agent.global_position.x - _agent_start.x, agent.global_position.z - _agent_start.z).length(), agent.brain_enabled, agent.global_position])
		print("NORFOLK-AUTOTEST ", "PASS" if ok else "FAIL")
		get_tree().quit(0 if ok else 1)
