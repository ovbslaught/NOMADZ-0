extends Node3D
# Bayview greybox builder — builds the district from real data at runtime.
# Sources (see res://assets/norfolk/bayview/README.md):
#   USGS 3DEP 1m DEM (VA_HamptonRoads_B23, 2023 lidar) -> 4m heightmap PNG
#   OpenStreetMap footprints + streets (ODbL) -> greybox boxes + ribbons
# No heights are invented: terrain heights come from the DEM, buildings use
# one uniform 5 m greybox height because OSM carries no height tags here.
# Verify mode: run the scene with BV_VERIFY=1 — the player settles, walks
# forward on input, and the run prints BV_VERIFY lines, then quits.

const DATA_DIR := "res://assets/norfolk/bayview/"
const HM_PNG := DATA_DIR + "bayview-heightmap-4m.png"
const HM_BIN := DATA_DIR + "bayview-heightmap-4m.bin"
const HM_JSON := DATA_DIR + "bayview-heightmap-4m.json"
const BUILDINGS_JSON := DATA_DIR + "bayview-buildings.json"
const STREETS_JSON := DATA_DIR + "bayview-streets.json"

var _rows := 0
var _cols := 0
var _spacing := 4.0
var _h_min := -3.0
var _h_max := 14.0
var _heights := PackedFloat32Array()
var _x0 := 0.0 # local x of col 0 (west edge)
var _z0 := 0.0 # local z of row 0 (north edge)

var _verify := false
var _v_frame := 0
var _v_start := Vector3.ZERO
var _player: CharacterBody3D
var _v_reported := false

func _ready() -> void:
	var t0 := Time.get_ticks_msec()
	_load_heightmap()
	_build_terrain()
	_build_buildings()
	_build_streets()
	_build_water()
	print("BV_GREYBOX built in %d ms (terrain %dx%d @ %.0fm)" % [Time.get_ticks_msec() - t0, _cols, _rows, _spacing])
	_player = get_parent().get_node_or_null("Player") as CharacterBody3D
	if OS.has_environment("BV_VERIFY"):
		_verify = true
		if _player == null:
			print("BV_VERIFY ERROR: no Player node in scene")

func _physics_process(_delta: float) -> void:
	if not _verify or _player == null:
		return
	_v_frame += 1
	if _v_frame == 30:
		_probe_collision()
	if _v_frame == 60:
		_v_start = _player.global_position
		var gy := ground_height_at(_v_start.x, _v_start.z)
		print("BV_VERIFY settle: player=%s ground=%.2f diff=%.2f" % [_v_start, gy, _v_start.y - gy])
		Input.action_press("sol_forward", 1.0)
	if _v_frame == 240:
		var end := _player.global_position
		var gy := ground_height_at(end.x, end.z)
		var dist := Vector2(end.x - _v_start.x, end.z - _v_start.z).length()
		var speed := dist / 3.0
		print("BV_VERIFY walk: end=%s ground=%.2f diff=%.2f dist_m=%.2f speed_mps=%.2f" % [end, gy, end.y - gy, dist, speed])
		Input.action_release("sol_forward")
		var walk_ok := speed > 3.0
		print("BV_VERIFY_RESULT ", "PASS" if walk_ok else "FAIL")
		print("BV_VERIFY DONE walk_ok=", walk_ok)
		_v_reported = true
		get_tree().quit()
	if _v_frame >= 1000 and not _v_reported:
		print("BV_VERIFY_RESULT FAIL timeout")
		print("BV_VERIFY DONE walk_ok=false")
		_v_reported = true
		get_tree().quit()

func _probe_collision() -> void:
	var space := get_world_3d().direct_space_state
	# Around the E Ocean View Ave spawn (390.8, -208.0), plus district centre
	# and a water spot in the Chesapeake Bay north edge (ground -0.67 m,
	# hydro-flattened in the DEM; nodata further north is filled to -1.0 m).
	var points := [
		Vector2(390.8, -208.0), Vector2(490.8, -208.0), Vector2(290.8, -208.0),
		Vector2(390.8, -108.0), Vector2(390.8, -308.0), Vector2(0.0, 0.0),
		Vector2(0.0, -1000.0),
	]
	for p in points:
		var q := PhysicsRayQueryParameters3D.create(Vector3(p.x, 50.0, p.y), Vector3(p.x, -10.0, p.y))
		q.exclude = [_player.get_rid()]
		var hit := space.intersect_ray(q)
		var hy := -999.0
		if hit:
			hy = (hit["position"] as Vector3).y
		print("BV_PROBE (%7.1f, %7.1f) visual=%.2f ray_hit=%.2f" % [p.x, p.y, ground_height_at(p.x, p.y), hy])

func ground_height_at(x: float, z: float) -> float:
	var fx := (x - _x0) / _spacing
	var fz := (z - _z0) / _spacing
	var cx := clampi(int(floor(fx)), 0, _cols - 2)
	var cz := clampi(int(floor(fz)), 0, _rows - 2)
	var tx := clampf(fx - float(cx), 0.0, 1.0)
	var tz := clampf(fz - float(cz), 0.0, 1.0)
	var h00 := _heights[cz * _cols + cx]
	var h10 := _heights[cz * _cols + cx + 1]
	var h01 := _heights[(cz + 1) * _cols + cx]
	var h11 := _heights[(cz + 1) * _cols + cx + 1]
	return lerpf(lerpf(h00, h10, tx), lerpf(h01, h11, tx), tz)

func _load_heightmap() -> void:
	var meta_text := FileAccess.get_file_as_string(HM_JSON)
	var meta: Dictionary = JSON.parse_string(meta_text)
	_rows = int(meta["rows"])
	_cols = int(meta["cols"])
	_spacing = float(meta["spacing_m"])
	_h_min = float(meta["h_min"])
	_h_max = float(meta["h_max"])
	# Local coords are centred on the bbox: x = E - E_C, z = N_C - N.
	var w_m := float(meta["width_m"])
	var h_m := float(meta["height_m"])
	_x0 = -w_m * 0.5
	_z0 = -h_m * 0.5
	_heights.resize(_rows * _cols)
	# Primary: raw float32 grid (exact heights). Godot's PNG loader
	# downconverts 16-bit PNGs to 8-bit (6.7 cm steps), so the PNG is kept
	# for inspection only and used here only if the .bin is missing.
	if FileAccess.file_exists(HM_BIN):
		var bytes := FileAccess.get_file_as_bytes(HM_BIN)
		var floats := bytes.to_float32_array()
		if floats.size() == _rows * _cols:
			_heights = floats
			var lo := 1e9
			var hi := -1e9
			for h in _heights:
				lo = minf(lo, h)
				hi = maxf(hi, h)
			print("BV_GREYBOX heights from .bin (exact): min=%.2f max=%.2f" % [lo, hi])
			return
		push_error("BV_GREYBOX .bin size mismatch: %d vs %d" % [floats.size(), _rows * _cols])
	var img := Image.load_from_file(HM_PNG)
	if img != null:
		print("BV_GREYBOX heightmap PNG format=%s size=%s" % [img.get_format(), img.get_size()])
		for r in range(_rows):
			for c in range(_cols):
				var v := img.get_pixel(c, r).r
				_heights[r * _cols + c] = _h_min + v * (_h_max - _h_min)
		var lo := 1e9
		var hi := -1e9
		for h in _heights:
			lo = minf(lo, h)
			hi = maxf(hi, h)
		print("BV_GREYBOX heights from PNG: min=%.2f max=%.2f" % [lo, hi])
		return
	push_error("BV_GREYBOX could not load heightmap from .bin or .png")

func _build_terrain() -> void:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var mat := StandardMaterial3D.new()
	mat.albedo_color = Color(0.62, 0.64, 0.55, 1.0)
	mat.roughness = 1.0
	st.set_material(mat)
	# Vertices + analytic normals (central differences on the heightfield).
	var verts := PackedVector3Array()
	var norms := PackedVector3Array()
	verts.resize(_rows * _cols)
	norms.resize(_rows * _cols)
	for r in range(_rows):
		for c in range(_cols):
			var h := _heights[r * _cols + c]
			verts[r * _cols + c] = Vector3(_x0 + float(c) * _spacing, h, _z0 + float(r) * _spacing)
			var hl := _heights[r * _cols + maxi(c - 1, 0)]
			var hr := _heights[r * _cols + mini(c + 1, _cols - 1)]
			var hu := _heights[maxi(r - 1, 0) * _cols + c]
			var hd := _heights[mini(r + 1, _rows - 1) * _cols + c]
			var dhdx := (hr - hl) / (float(mini(c + 1, _cols - 1) - maxi(c - 1, 0)) * _spacing)
			var dhdz := (hd - hu) / (float(mini(r + 1, _rows - 1) - maxi(r - 1, 0)) * _spacing)
			norms[r * _cols + c] = Vector3(-dhdx, 1.0, -dhdz).normalized()
	var tris := 0
	for r in range(_rows - 1):
		for c in range(_cols - 1):
			var a := r * _cols + c
			var b := r * _cols + c + 1
			var d := (r + 1) * _cols + c
			var e := (r + 1) * _cols + c + 1
			# Winding for upward faces (+X east, +Z south).
			st.set_normal(norms[a])
			st.add_vertex(verts[a])
			st.set_normal(norms[d])
			st.add_vertex(verts[d])
			st.set_normal(norms[b])
			st.add_vertex(verts[b])
			st.set_normal(norms[b])
			st.add_vertex(verts[b])
			st.set_normal(norms[d])
			st.add_vertex(verts[d])
			st.set_normal(norms[e])
			st.add_vertex(verts[e])
			tris += 2
	var mesh := st.commit()
	var mi := MeshInstance3D.new()
	mi.name = "Terrain"
	mi.mesh = mesh
	add_child(mi)
	# Collision: HeightMapShape3D from the same grid (row 0 = north edge, -Z).
	# The shape has NO cell-size property: its cells are 1 world unit, so
	# the 678x599 map spans 678x599 units. The visual terrain is the same
	# grid at 4 m spacing, so the collision shape is scaled x4 in X/Z.
	# Scaled nodes land at -1356+4c / -1198+4r; visual vertices are at
	# -1355+4c / -1198+4r, so the shape is shifted +1.0 in X to align.
	# (W=2710 even but cols*4=2712, a 2 m excess -> +1.0 X; H=2396 even and
	# rows*4=2396 exactly -> no Z shift. Ocean View was +1.5 X, Naval
	# Station +1.5 Z — the shift depends on W/H parity vs the 4 m grid.)
	var shape := HeightMapShape3D.new()
	shape.map_width = _cols
	shape.map_depth = _rows
	shape.map_data = _heights
	var body := StaticBody3D.new()
	body.name = "TerrainBody"
	var col := CollisionShape3D.new()
	col.shape = shape
	col.scale = Vector3(4.0, 1.0, 4.0)
	col.position = Vector3(1.0, 0.0, 0.0)
	body.add_child(col)
	add_child(body)
	print("BV_GREYBOX terrain: %d verts, %d tris" % [verts.size(), tris])

func _build_buildings() -> void:
	var data: Dictionary = JSON.parse_string(FileAccess.get_file_as_string(BUILDINGS_JSON))
	var list: Array = data["buildings"]
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var mat := StandardMaterial3D.new()
	mat.albedo_color = Color(0.55, 0.55, 0.58, 1.0)
	mat.roughness = 0.95
	st.set_material(mat)
	var tris := 0
	var skipped := 0
	for b in list:
		var raw_pts: Array = b["pts"]
		var h: float = float(b["h"])
		var pts := PackedVector2Array()
		for p in raw_pts:
			pts.append(Vector2(float(p[0]), float(p[1])))
		if pts.size() < 3:
			skipped += 1
			continue
		var cx := 0.0
		var cz := 0.0
		for p in pts:
			cx += p.x
			cz += p.y
		cx /= pts.size()
		cz /= pts.size()
		var base := ground_height_at(cx, cz) - 0.3
		var top := base + h
		# Top face (flat, +Y). Triangulate, then fix winding per triangle
		# so the face normal is +Y (Geometry2D winding is not guaranteed).
		var top_tris := Geometry2D.triangulate_polygon(pts)
		for i in range(0, top_tris.size(), 3):
			var t0 := pts[top_tris[i]]
			var t1 := pts[top_tris[i + 1]]
			var t2 := pts[top_tris[i + 2]]
			var wy := (t1.y - t0.y) * (t2.x - t0.x) - (t1.x - t0.x) * (t2.y - t0.y)
			var order: Array = [t0, t1, t2] if wy > 0.0 else [t0, t2, t1]
			for p in order:
				st.set_normal(Vector3.UP)
				st.add_vertex(Vector3(p.x, top, p.y))
			tris += 1
		# Side faces (outward normals, one quad per edge).
		for i in range(pts.size()):
			var p0 := pts[i]
			var p1 := pts[(i + 1) % pts.size()]
			var edge := Vector3(p1.x - p0.x, 0.0, p1.y - p0.y)
			if edge.length() < 0.05:
				continue
			# Winding (v0,v1,v2) gives normal edge x up = (-ez, 0, ex).
			var w := Vector3(-edge.z, 0.0, edge.x)
			var mid := Vector3((p0.x + p1.x) * 0.5 - cx, 0.0, (p0.y + p1.y) * 0.5 - cz)
			var n := w
			var v0 := Vector3(p0.x, base, p0.y)
			var v1 := Vector3(p1.x, base, p1.y)
			var v2 := Vector3(p1.x, top, p1.y)
			var v3 := Vector3(p0.x, top, p0.y)
			var quad: Array
			if w.dot(mid) < 0.0:
				n = -w
				quad = [v0, v2, v1, v0, v3, v2]
			else:
				quad = [v0, v1, v2, v0, v2, v3]
			for v in quad:
				st.set_normal(n)
				st.add_vertex(v)
			tris += 2
	var mesh := st.commit()
	var mi := MeshInstance3D.new()
	mi.name = "Buildings"
	mi.mesh = mesh
	add_child(mi)
	mi.create_trimesh_collision()
	print("BV_GREYBOX buildings: %d boxes, %d tris, %d skipped" % [list.size(), tris, skipped])

func _build_streets() -> void:
	var data: Dictionary = JSON.parse_string(FileAccess.get_file_as_string(STREETS_JSON))
	var list: Array = data["streets"]
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var mat := StandardMaterial3D.new()
	mat.albedo_color = Color(0.22, 0.22, 0.24, 1.0)
	mat.roughness = 1.0
	st.set_material(mat)
	var tris := 0
	for s in list:
		var raw_pts: Array = s["pts"]
		var half_w := float(s["w"]) * 0.5
		var pts := PackedVector2Array()
		for p in raw_pts:
			pts.append(Vector2(float(p[0]), float(p[1])))
		for i in range(pts.size() - 1):
			var p0 := pts[i]
			var p1 := pts[i + 1]
			var d := p1 - p0
			if d.length() < 0.05:
				continue
			var perp := Vector2(-d.y, d.x).normalized() * half_w
			var a := p0 + perp
			var b := p0 - perp
			var c := p1 + perp
			var e := p1 - perp
			var y0 := ground_height_at(p0.x, p0.y) + 0.06
			var y1 := ground_height_at(p1.x, p1.y) + 0.06
			# Winding (a,c,b) / (b,c,e) faces +Y (verified by cross product).
			st.set_normal(Vector3.UP)
			st.add_vertex(Vector3(a.x, y0, a.y))
			st.set_normal(Vector3.UP)
			st.add_vertex(Vector3(c.x, y1, c.y))
			st.set_normal(Vector3.UP)
			st.add_vertex(Vector3(b.x, y0, b.y))
			st.set_normal(Vector3.UP)
			st.add_vertex(Vector3(b.x, y0, b.y))
			st.set_normal(Vector3.UP)
			st.add_vertex(Vector3(c.x, y1, c.y))
			st.set_normal(Vector3.UP)
			st.add_vertex(Vector3(e.x, y1, e.y))
			tris += 2
	var mesh := st.commit()
	var mi := MeshInstance3D.new()
	mi.name = "Streets"
	mi.mesh = mesh
	add_child(mi)
	print("BV_GREYBOX streets: %d ways, %d tris" % [list.size(), tris])

func _build_water() -> void:
	var mat := StandardMaterial3D.new()
	mat.albedo_color = Color(0.12, 0.32, 0.5, 0.75)
	mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	mat.roughness = 0.3
	var plane := PlaneMesh.new()
	plane.size = Vector2(3200.0, 2900.0)
	plane.material = mat
	var mi := MeshInstance3D.new()
	mi.name = "Water"
	mi.mesh = plane
	mi.position = Vector3(0.0, 0.0, 0.0)
	add_child(mi)
	print("BV_GREYBOX water plane at y=0 (NAVD88 sea level)")
