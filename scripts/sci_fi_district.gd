extends Node3D
# Original NOMADZ sci-fi district blended into the existing island terrain.
# The found sci-fi_city pack is not used: no license/readme, missing .mtl files.
# Panels/screens are the existing downscaled CC BY 4.0 Julio Sillet textures
# already in res://assets/textures (credit recorded in island PROOF).
const C := Vector2(0.0, 112.0)
const R := 46.0
var top_y := 0.0
var building_count := 0
var island: Node

func _ready() -> void:
	island = $Island
	var samples: Array[float] = []
	for x in range(-40, 41, 8):
		for z in range(-40, 41, 8):
			if Vector2(x, z).length() <= R:
				samples.append(island.terrain_height(C.x + x, C.y + z))
	samples.sort()
	top_y = samples[int(samples.size() * 0.9)] + 0.35
	_terrace(); _ramp(); _roads(); _buildings(); _lamps()
	var p := $Player as CharacterBody3D
	p.global_position = Vector3(C.x, top_y + 1.2, C.y - 38.0)
	p.velocity = Vector3.ZERO
	print("CITY_READY center=", C, " radius=", R, " top_y=", top_y, " terrain_center=", island.terrain_height(C.x, C.y), " buildings=", building_count, " spawn=", p.global_position)

func _mat(tex: String, tint: Color, uv := Vector3.ONE, rough := 0.85) -> StandardMaterial3D:
	var m := StandardMaterial3D.new()
	m.albedo_color = tint; m.roughness = rough; m.uv1_scale = uv
	m.texture_filter = BaseMaterial3D.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
	if tex != "" and ResourceLoader.exists("res://assets/textures/" + tex):
		m.albedo_texture = load("res://assets/textures/" + tex)
	return m

func _glow(c: Color) -> StandardMaterial3D:
	var m := StandardMaterial3D.new()
	m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED; m.albedo_color = c
	return m

func _mesh(n: String, mesh: Mesh, mat: Material, pos := Vector3.ZERO) -> MeshInstance3D:
	var mi := MeshInstance3D.new(); mi.name = n; mi.mesh = mesh
	mi.material_override = mat; mi.position = pos; add_child(mi); return mi

func _box(n: String, size: Vector3, pos: Vector3, mat: Material, collision := false, yaw := 0.0) -> MeshInstance3D:
	var b := BoxMesh.new(); b.size = size
	var mi := _mesh(n, b, mat, pos); mi.rotation.y = yaw
	if collision:
		var body := StaticBody3D.new(); mi.add_child(body)
		var cs := CollisionShape3D.new(); var s := BoxShape3D.new(); s.size = size
		cs.shape = s; body.add_child(cs)
	return mi

func _terrace() -> void:
	# Top deck plus a rock skirt whose lower ring follows real terrain height,
	# so the district is grounded all the way round, never floating.
	var st := SurfaceTool.new(); st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var seg := 64
	for i in seg:
		var a0 := TAU * i / seg; var a1 := TAU * (i + 1) / seg
		var p0 := Vector3(C.x + cos(a0) * R, top_y, C.y + sin(a0) * R)
		var p1 := Vector3(C.x + cos(a1) * R, top_y, C.y + sin(a1) * R)
		st.set_normal(Vector3.UP); st.set_uv(Vector2(0.5, 0.5)); st.add_vertex(Vector3(C.x, top_y, C.y))
		st.set_normal(Vector3.UP); st.set_uv(Vector2(p1.x, p1.z) * 0.08); st.add_vertex(p1)
		st.set_normal(Vector3.UP); st.set_uv(Vector2(p0.x, p0.z) * 0.08); st.add_vertex(p0)
	_mesh("CityTerrace", st.commit(), _mat("scifi-panels-512.jpg", Color(0.42, 0.46, 0.58), Vector3.ONE, 0.7))
	var sk := SurfaceTool.new(); sk.begin(Mesh.PRIMITIVE_TRIANGLES)
	for i in seg:
		var a0 := TAU * i / seg; var a1 := TAU * (i + 1) / seg
		var t0 := Vector3(C.x + cos(a0) * R, top_y + 0.02, C.y + sin(a0) * R)
		var t1 := Vector3(C.x + cos(a1) * R, top_y + 0.02, C.y + sin(a1) * R)
		var b0 := Vector3(C.x + cos(a0) * (R + 5.0), 0, C.y + sin(a0) * (R + 5.0))
		var b1 := Vector3(C.x + cos(a1) * (R + 5.0), 0, C.y + sin(a1) * (R + 5.0))
		b0.y = island.terrain_height(b0.x, b0.z) - 1.5
		b1.y = island.terrain_height(b1.x, b1.z) - 1.5
		for v in [t0, t1, b1, t0, b1, b0]:
			sk.set_uv(Vector2(v.x, v.y + v.z) * 0.1); sk.add_vertex(v)
	sk.generate_normals()
	_mesh("TerraceRockSkirt", sk.commit(), _mat("nomadz-hub-rock.png", Color(0.5, 0.42, 0.62)))
	var body := StaticBody3D.new(); body.name = "TerraceCollision"; add_child(body)
	var cs := CollisionShape3D.new(); var cyl := CylinderShape3D.new()
	cyl.radius = R; cyl.height = 2.0; cs.shape = cyl
	cs.position = Vector3(C.x, top_y - 1.0, C.y); body.add_child(cs)
	# Orange rim light ring, NOMADZ accent
	var ring := TorusMesh.new(); ring.inner_radius = R - 0.35; ring.outer_radius = R
	ring.rings = 64; ring.ring_segments = 6
	_mesh("TerraceRim", ring, _glow(Color(1.0, 0.45, 0.08)), Vector3(C.x, top_y + 0.12, C.y))

func _ramp() -> void:
	var a := Vector3(0, top_y, C.y - R + 2.0)
	var b := Vector3(0, island.terrain_height(0, 36.0) + 0.2, 36.0)
	var mid := (a + b) * 0.5; var length := a.distance_to(b)
	var mi := _box("IslandRamp", Vector3(9.0, 0.6, length), mid - Vector3(0, 0.3, 0),
		_mat("scifi-panels-512.jpg", Color(0.5, 0.52, 0.66), Vector3(2, 8, 1), 0.7), true)
	mi.look_at_from_position(mi.position, Vector3(b.x, b.y - 0.3, b.z), Vector3.UP)
	for side in [-4.2, 4.2]:
		var rail := _box("RampRail", Vector3(0.25, 0.25, length), mid + Vector3(side, 0.7, 0), _glow(Color(0.1, 0.85, 1.0)))
		rail.look_at_from_position(rail.position, Vector3(b.x + side, b.y + 0.7, b.z), Vector3.UP)

func _roads() -> void:
	var road := _mat("", Color(0.08, 0.09, 0.13), Vector3.ONE, 0.55)
	_box("MainStreet", Vector3(10, 0.12, R * 2 - 4), Vector3(C.x, top_y + 0.06, C.y), road)
	_box("CrossStreet", Vector3(R * 2 - 4, 0.12, 10), Vector3(C.x, top_y + 0.07, C.y), road)
	for s in [-4.6, 4.6]:
		_box("StreetLightStrip", Vector3(0.22, 0.08, R * 2 - 6), Vector3(C.x + s, top_y + 0.16, C.y), _glow(Color(0.05, 0.8, 1.0)))
		_box("StreetLightStripX", Vector3(R * 2 - 6, 0.08, 0.22), Vector3(C.x, top_y + 0.17, C.y + s), _glow(Color(1.0, 0.45, 0.08)))
	var plaza := CylinderMesh.new(); plaza.top_radius = 9.0; plaza.bottom_radius = 9.5; plaza.height = 0.25; plaza.radial_segments = 32
	_mesh("CentralPlaza", plaza, _mat("scifi-panels-512.jpg", Color(0.65, 0.68, 0.82), Vector3(4, 4, 1), 0.5), Vector3(C.x, top_y + 0.13, C.y))

func _buildings() -> void:
	var rng := RandomNumberGenerator.new(); rng.seed = 20261214
	var panels := _mat("scifi-panels-512.jpg", Color.WHITE, Vector3(2, 5, 1), 0.6)
	var dark := _mat("scifi-panels-512.jpg", Color(0.45, 0.5, 0.72), Vector3(2, 5, 1), 0.6)
	var screen := _mat("scifi-screens-512.jpg", Color(0.7, 1.15, 1.25), Vector3(2, 2, 1), 0.3)
	screen.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	for gx in [-34.0, -20.0, -11.0, 11.0, 20.0, 34.0]:
		for gz in [-34.0, -20.0, -11.0, 11.0, 20.0, 34.0]:
			if Vector2(gx, gz).length() > 40.0 or (absf(gx) < 14.0 and absf(gz) < 14.0): continue
			if rng.randf() < 0.14: continue
			var edge := 1.0 - Vector2(gx, gz).length() / 55.0
			var h := rng.randf_range(10.0, 18.0) + edge * rng.randf_range(6.0, 20.0)
			var w := rng.randf_range(6.5, 8.5); var d := rng.randf_range(6.5, 8.5)
			var x: float = C.x + gx; var z: float = C.y + gz
			_box("Plinth", Vector3(w + 1.6, 0.7, d + 1.6), Vector3(x, top_y + 0.35, z), dark, true)
			_box("Tower%d" % building_count, Vector3(w, h, d), Vector3(x, top_y + 0.7 + h * 0.5, z), panels if building_count % 2 else dark, true)
			_box("Crown", Vector3(w * 0.72, 1.1, d * 0.72), Vector3(x, top_y + 0.7 + h + 0.55, z), dark)
			# Screen faces the nearest street
			var toward_x := absf(gx) <= absf(gz)
			if toward_x:
				_box("TowerScreen", Vector3(0.15, h * 0.42, d * 0.68), Vector3(x - signf(gx) * (w * 0.5 + 0.09), top_y + h * 0.62, z), screen)
			else:
				_box("TowerScreen", Vector3(w * 0.68, h * 0.42, 0.15), Vector3(x, top_y + h * 0.62, z - signf(gz) * (d * 0.5 + 0.09)), screen)
			var orb := SphereMesh.new(); orb.radius = 0.32; orb.height = 0.64; orb.radial_segments = 8; orb.rings = 4
			_mesh("AntennaLight", orb, _glow(Color(1.0, 0.3, 0.75) if building_count % 2 else Color(0.1, 0.9, 1.0)), Vector3(x, top_y + h + 2.2, z))
			building_count += 1
	# Central spire on the plaza
	var spire := CylinderMesh.new(); spire.top_radius = 0.4; spire.bottom_radius = 2.2; spire.height = 26.0; spire.radial_segments = 12
	_mesh("NomadzSpire", spire, dark, Vector3(C.x, top_y + 13.0, C.y))
	var body := StaticBody3D.new(); add_child(body)
	var cs := CollisionShape3D.new(); var cyl := CylinderShape3D.new(); cyl.radius = 2.2; cyl.height = 26.0
	cs.shape = cyl; cs.position = Vector3(C.x, top_y + 13.0, C.y); body.add_child(cs)
	var orb := SphereMesh.new(); orb.radius = 1.4; orb.height = 2.8; orb.radial_segments = 16; orb.rings = 8
	_mesh("SpireOrb", orb, _glow(Color(1.0, 0.5, 0.1)), Vector3(C.x, top_y + 27.5, C.y))

func _lamps() -> void:
	for i in range(-40, 41, 10):
		if i == 0: continue
		for pos in [Vector3(C.x - 6.2, 0, C.y + i), Vector3(C.x + 6.2, 0, C.y + i), Vector3(C.x + i, 0, C.y - 6.2), Vector3(C.x + i, 0, C.y + 6.2)]:
			_box("LampPost", Vector3(0.14, 3.4, 0.14), Vector3(pos.x, top_y + 1.7, pos.z), _mat("", Color(0.2, 0.22, 0.3)))
			var orb := SphereMesh.new(); orb.radius = 0.28; orb.height = 0.56; orb.radial_segments = 8; orb.rings = 4
			_mesh("Lamp", orb, _glow(Color(0.4, 0.95, 1.0)), Vector3(pos.x, top_y + 3.55, pos.z))
