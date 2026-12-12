extends "res://scripts/real_scenes.gd"
## Ocean View real district (2026-12-10 slice 6). Separate safe scene;
## plain ocean_view.tscn / district builders / real_scenes.gd untouched.
## Reuses the PC district_terrain + district_city builders and their exact
## data (USGS 1m DEM 4m heightmap x5, OSM subset 1,039/9,189 buildings
## within 800 m of the pier + 286 streets, uniform 5 m - OSM has no
## heights here), then the Bayview slice-4 treatment: exact wall+roof
## trimesh collision, procedural facade/asphalt shader, ocean shader,
## fever-dream sky, Sol controller + crew, portal ring back to Bayview.
## Spawn: nearest street centreline to the recorded pier marker
## (-438.3,-387.62, E Ocean View Ave by Ocean View Fishing Pier), probed
## 2026-12-10 - nearest building 33 m, beach/bay ~250 m north (-Z).
const OV_SPAWN := Vector2(-433.15, -382.60)
const OV_W := 3621.0
const OV_D := 4392.0
const OV_STEP := 4
var _ov_nx := 1
var _ov_nz := 1

func _ready() -> void:
	_sky_and_light()
	_ocean_view()
	_make_sol(Vector3(0, 0.3, 8))
	player.name = "Player"
	_portal()
	cam = Camera3D.new(); cam.far = _cam_far; add_child(cam); cam.current = true
	var layer := CanvasLayer.new(); add_child(layer)
	var hud := Label.new(); hud.position = Vector2(16, 12)
	hud.text = "OCEAN VIEW  WASD/stick move  Shift/RT run  Space/A jump  BOARD H/Y: W/S thrust  A/D steer  Space up  C/LT down  Shift boost  Esc menu"
	hud.add_theme_color_override("font_color", Color(0.55, 0.95, 1.0))
	hud.add_theme_color_override("font_shadow_color", Color.BLACK)
	layer.add_child(hud)
	_init_tests() # slice 8: shared hoverboard + board autotest

func _ov_v(i: int, j: int) -> float:
	# Same math as district_city.gd _v/_ground. Keep in sync.
	return lerpf(-3.0, 14.0, _hm.get_pixel(clampi(i, 0, _ov_nx - 1) * OV_STEP, clampi(j, 0, _ov_nz - 1) * OV_STEP).r) * 5.0

func _ov_ground(x: float, z: float) -> float:
	var fx := clampf((x + OV_W / 2.0) / OV_W * _ov_nx, 0.0, _ov_nx - 1.01)
	var fz := clampf((z + OV_D / 2.0) / OV_D * _ov_nz, 0.0, _ov_nz - 1.01)
	var i := int(fx); var j := int(fz)
	return lerpf(lerpf(_ov_v(i, j), _ov_v(i + 1, j), fx - i), lerpf(_ov_v(i, j + 1), _ov_v(i + 1, j + 1), fx - i), fz - j)

func _ov_y(x: float, z: float) -> float:
	return _ov_ground(x + OV_SPAWN.x, z - 8.0 + OV_SPAWN.y) - _hm_g0 + (0.25 if _on_street(x, z) else 0.0)

func _ov_ground_y(x: float, z: float) -> float:
	return _ov_ground(x + OV_SPAWN.x, z - 8.0 + OV_SPAWN.y) - _hm_g0 # bare terrain

func _ocean_view() -> void:
	var need := ["res://scripts/district_terrain.gd", "res://scripts/district_city.gd",
		"res://assets/norfolk/ocean-view-city.json", "res://assets/norfolk/ocean-view-heightmap.png"]
	for n in need:
		if not _exists(n):
			push_warning("Ocean View builder/data missing, floor fallback: " + n)
			_floor(Vector3.ZERO, Vector2(80, 80), NEB + "diffuse.jpg", NEB + "normal.jpg")
			_lineup(2.5)
			_label("OCEAN VIEW - city data missing, fallback floor", Vector3(0, 6, -10))
			return
	_hm = Image.load_from_file(need[3])
	_ov_nx = _hm.get_width() / OV_STEP; _ov_nz = _hm.get_height() / OV_STEP
	_hm_g0 = _ov_ground(OV_SPAWN.x, OV_SPAWN.y)
	var world := Node3D.new(); world.name = "OceanViewWorld"
	world.position = Vector3(-OV_SPAWN.x, -_hm_g0, 8.0 - OV_SPAWN.y)
	add_child(world)
	var city: MeshInstance3D
	for pair in [["OceanViewTerrain", need[0]], ["OceanViewCity", need[1]]]:
		var n: Node3D = (load(pair[1]) as GDScript).new()
		n.name = pair[0]
		n.set("heightmap_path", need[3]); n.set("width_m", OV_W)
		n.set("depth_m", OV_D); n.set("step", OV_STEP)
		if pair[0] == "OceanViewCity":
			n.set("city_json_path", need[2]); city = n as MeshInstance3D
		world.add_child(n)
	var ocean := MeshInstance3D.new(); ocean.name = "Ocean"
	var pm := PlaneMesh.new(); pm.size = Vector2(OV_W, OV_D)
	pm.subdivide_width = 128; pm.subdivide_depth = 128
	if _exists("res://shaders/ocean_water.gdshader"):
		var sm := ShaderMaterial.new(); sm.shader = load("res://shaders/ocean_water.gdshader")
		pm.material = sm
	else:
		var m := StandardMaterial3D.new(); m.albedo_color = Color(0.02, 0.25, 0.45)
		m.roughness = 0.15; pm.material = m
	ocean.mesh = pm; world.add_child(ocean) # y=0 data space = sea level
	var data: Dictionary = JSON.parse_string(FileAccess.get_file_as_string(need[2]))
	placed.append("oceanview_buildings_%d_streets_%d" % [data.buildings.size(), data.streets.size()])
	_dress_ov(city, data)
	_street_life(data, OV_SPAWN, 13132, _ov_ground_y) # slice 9, shared code
	_lift = 0.25
	if _exists("res://shaders/fever_dream_sky.gdshader"):
		var sky := Sky.new(); var sm2 := ShaderMaterial.new()
		sm2.shader = load("res://shaders/fever_dream_sky.gdshader")
		sky.sky_material = sm2
		_env.background_mode = Environment.BG_SKY; _env.sky = sky
		_env.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
		_env.ambient_light_color = Color(0.705882, 0.501961, 0.607843); _env.ambient_light_energy = 0.35
		placed.append("fever_dream_sky")
	_env.fog_enabled = true; _env.fog_mode = Environment.FOG_MODE_DEPTH
	_env.fog_light_color = Color(0.901961, 0.415686, 0.478431); _env.fog_sky_affect = 0.0
	_env.fog_depth_begin = 350.0; _env.fog_depth_end = 1800.0
	_sun.light_color = Color(1, 0.76, 0.58); _sun.directional_shadow_max_distance = 250.0
	_cam_far = 3000.0
	_lineup(2.5, _ov_y)
	_model(TANTALUS, Vector3(-12, _ov_y(-12, 4), 4), 1.0, 0.4, "walk")
	_model(MEKA, Vector3(-12, _ov_y(-12, -6), -6), 2.4, 0.7)
	_model(SURVIVOR, Vector3(11, _ov_y(11, 6), 6), 1.0, 0.0, "idle")
	_label("NORFOLK - OCEAN VIEW, pier + beach north, real buildings + streets", Vector3(0, 8, -18))

func _dress_ov(city: MeshInstance3D, data: Dictionary) -> void:
	# Bayview slice-4 post-process, district_city vertex order (edges
	# <0.05 m skipped there, so skipped here too). Mismatch = plain mesh.
	if city == null or city.mesh == null or city.mesh.get_surface_count() == 0: return
	var arrays := city.mesh.surface_get_arrays(0)
	var verts: PackedVector3Array = arrays[Mesh.ARRAY_VERTEX]
	var cols: PackedColorArray = arrays[Mesh.ARRAY_COLOR]
	if verts.is_empty() or cols.size() != verts.size(): return
	var faces := PackedVector3Array()
	for i in range(0, verts.size() - 2, 3):
		if cols[i].r > 0.23:
			faces.append(verts[i]); faces.append(verts[i + 1]); faces.append(verts[i + 2])
	if faces.size() > 0:
		var body := StaticBody3D.new(); body.name = "OceanViewBuildingCollision"
		var cs := CollisionShape3D.new()
		var shape := ConcavePolygonShape3D.new()
		shape.set_faces(faces); shape.backface_collision = true
		cs.shape = shape; body.add_child(cs); city.add_child(body)
		_bld_tris = faces.size() / 3
		placed.append("building_collision_tris_%d" % _bld_tris)
	var uv := PackedVector2Array()
	var bi := 0
	for b in data.buildings:
		bi += 1
		var poly := PackedVector2Array()
		for q in b[1]: poly.append(Vector2(q[0], q[1]))
		var top := float(b[0]); var per := float(bi) * 7.31
		for k in poly.size():
			var a2 := poly[k]; var b2 := poly[(k + 1) % poly.size()]
			if a2.distance_to(b2) < 0.05: continue
			var u1 := per + a2.distance_to(b2)
			for t in [Vector2(per, -1.2), Vector2(u1, -1.2), Vector2(u1, top),
					Vector2(per, -1.2), Vector2(u1, top), Vector2(per, top)]:
				uv.append(t)
			per = u1
		var idx := Geometry2D.triangulate_polygon(poly)
		for k in range(0, idx.size(), 3):
			for j in 3: uv.append(poly[idx[k + j]])
	for st in data.streets:
		var hw := float(st[0]) / 2.0; var pts: Array = st[1]; var along := 0.0
		for k in pts.size() - 1:
			var a2 := Vector2(pts[k][0], pts[k][1])
			var b2 := Vector2(pts[k + 1][0], pts[k + 1][1])
			if a2.distance_to(b2) < 0.1: continue
			var v1 := along + a2.distance_to(b2)
			for t in [Vector2(-1, along), Vector2(1, along), Vector2(1, v1),
					Vector2(-1, along), Vector2(1, v1), Vector2(-1, v1)]:
				uv.append(t)
			along = v1
			_street_segs.append([a2.x - OV_SPAWN.x, a2.y - OV_SPAWN.y + 8.0,
				b2.x - OV_SPAWN.x, b2.y - OV_SPAWN.y + 8.0, hw])
	if uv.size() != verts.size():
		push_warning("Ocean View UV replay %d != mesh %d, plain colours kept" % [uv.size(), verts.size()])
		return
	arrays[Mesh.ARRAY_TEX_UV] = uv
	var m := ArrayMesh.new()
	m.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays)
	city.mesh = m
	if _exists("res://shaders/bayview_city.gdshader"):
		var sm := ShaderMaterial.new()
		sm.shader = load("res://shaders/bayview_city.gdshader")
		city.material_override = sm
		placed.append("bayview_city_shader")

func _portal() -> void:
	# Slice 7: shared ring, moved onto a real street centreline (was a
	# fixed 24 m east guess) -> dressed Bayview.
	if _hm == null: return
	var p := _street_portal_point()
	_portal_ring("Portal_Bayview", "BAYVIEW", Vector3(p.x, _ov_y(p.x, p.y) + 2.2, p.y), Color(1.0, 0.4, 0.7), "res://norfolk_real_dressing.tscn")
