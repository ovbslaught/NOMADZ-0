extends Node3D
# Ocean View greybox builder — builds the district from real data at runtime.
# Sources (see res://assets/norfolk/ocean-view/README.md):
#   USGS 3DEP 1m DEM (VA_HamptonRoads_B23, 2023 lidar) -> 4m heightmap PNG
#   OpenStreetMap footprints + streets (ODbL) -> greybox boxes + ribbons
# No heights are invented: terrain heights come from the DEM, buildings use
# one uniform 5 m greybox height because OSM carries no height tags here.
# Verify mode: run the scene with OV_VERIFY=1 — the player settles, walks
# forward on input, and the run prints OV_VERIFY lines, then quits.

const DATA_DIR := "res://assets/norfolk/ocean-view/"
const HM_PNG := DATA_DIR + "ocean-view-heightmap-4m.png"
const HM_BIN := DATA_DIR + "ocean-view-heightmap-4m.bin"
const HM_JSON := DATA_DIR + "ocean-view-heightmap-4m.json"
const BUILDINGS_JSON := DATA_DIR + "ocean-view-buildings.json"
const STREETS_JSON := DATA_DIR + "ocean-view-streets.json"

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
# Traversal verify (build-queue 8, 2026-11-22): after the walk check,
# mount the hoverboard, ride, hop, dismount, walk again, then the
# bicycle with a turn, dismount, and a water forced-dismount.
var _v_walk_speed := 0.0
var _v_hover_start := Vector3.ZERO
var _v_hover_max := 0.0
var _v_hover_dist := 0.0
var _v_hover_coast := 0.0
var _v_hop_base := 0.0
var _v_hop_peak := -999.0
var _v_walk2_start := Vector3.ZERO
var _v_walk2_dist := 0.0
var _v_bike_start := Vector3.ZERO
var _v_bike_max := 0.0
var _v_bike_dist := 0.0
var _v_bike_path := 0.0
var _v_bike_prev := Vector3.ZERO
var _v_bike_yaw0 := 0.0
var _v_bike_yaw_delta := 0.0
var _v_water_ok := false
var _v_reported := false
# Water test spot, from the OV_PROBE line: ground -0.67 m here, so
# 0.67 m under the y=0 water plane (Chesapeake Bay, east of the pier).
const WATER_SPOT := Vector3(61.7, 0.5, -387.6)

func _ready() -> void:
	var t0 := Time.get_ticks_msec()
	_load_heightmap()
	_build_terrain()
	_build_buildings()
	_build_streets()
	_build_water()
	print("OV_GREYBOX built in %d ms (terrain %dx%d @ %.0fm)" % [Time.get_ticks_msec() - t0, _cols, _rows, _spacing])
	# The Player ref is needed in real play too: riding into water
	# forces a dismount (see _physics_process), not just in verify.
	_player = get_parent().get_node_or_null("Player") as CharacterBody3D
	if OS.has_environment("OV_VERIFY"):
		_verify = true
		if _player == null:
			print("OV_VERIFY ERROR: no Player node in scene")

func _hspeed() -> float:
	var v := _player.velocity
	return Vector2(v.x, v.z).length()

func _physics_process(_delta: float) -> void:
	# Water forces a dismount in real play too, not just verify:
	# ground below -0.5 m is more than 0.5 m under the y=0 water
	# plane. The rider then walks / swims — never rides on water.
	if _player != null and _player.get("vehicle_mode") != null \
			and str(_player.get("vehicle_mode")) != "":
		var g := ground_height_at(_player.global_position.x, _player.global_position.z)
		if g < -0.5 and _player.global_position.y < 0.6:
			if _player.has_method("dismount_vehicle"):
				_player.call("dismount_vehicle", "water")
				_v_water_ok = true
	if not _verify or _player == null:
		return
	_v_frame += 1
	if _v_frame == 30:
		_probe_collision()
	if _v_frame == 60:
		_v_start = _player.global_position
		var gy := ground_height_at(_v_start.x, _v_start.z)
		print("OV_VERIFY settle: player=%s ground=%.2f diff=%.2f" % [_v_start, gy, _v_start.y - gy])
		Input.action_press("sol_forward", 1.0)
	if _v_frame == 240:
		var end := _player.global_position
		var gy := ground_height_at(end.x, end.z)
		var dist := Vector2(end.x - _v_start.x, end.z - _v_start.z).length()
		_v_walk_speed = dist / 3.0
		print("OV_VERIFY walk: end=%s ground=%.2f diff=%.2f dist_m=%.2f speed_mps=%.2f" % [end, gy, end.y - gy, dist, _v_walk_speed])
		Input.action_release("sol_forward")
	# --- Traversal phases (build-queue 8) ---
	if _v_frame == 250:
		Input.action_press("sol_hoverboard")
	if _v_frame == 255:
		Input.action_release("sol_hoverboard")
	if _v_frame == 260:
		var m := str(_player.get("vehicle_mode"))
		print("OV_TRAVERSAL_CHECK hoverboard mount mode=", m)
		if m == "hoverboard":
			_v_hover_start = _player.global_position
			Input.action_press("sol_forward", 1.0)
	if _v_frame > 260 and _v_frame <= 445:
		_v_hover_max = maxf(_v_hover_max, _hspeed())
	if _v_frame == 445:
		Input.action_release("sol_forward")
		var end := _player.global_position
		var gy := ground_height_at(end.x, end.z)
		_v_hover_dist = Vector2(end.x - _v_hover_start.x, end.z - _v_hover_start.z).length()
		_v_hop_base = end.y
		print("OV_TRAVERSAL_CHECK hoverboard ride dist_m=%.2f avg_mps=%.2f max_mps=%.2f ground_diff=%.2f" % [_v_hover_dist, _v_hover_dist / 3.0, _v_hover_max, end.y - gy])
	if _v_frame == 455:
		Input.action_press("sol_jump")
	if _v_frame == 460:
		Input.action_release("sol_jump")
	if _v_frame >= 455 and _v_frame <= 515:
		_v_hop_peak = maxf(_v_hop_peak, _player.global_position.y)
	if _v_frame == 475:
		_v_hover_coast = _hspeed()
		print("OV_TRAVERSAL_CHECK hoverboard coast 0.5s_after_release speed_mps=%.2f" % _v_hover_coast)
	if _v_frame == 520:
		Input.action_press("sol_hoverboard")
	if _v_frame == 525:
		Input.action_release("sol_hoverboard")
	if _v_frame == 530:
		var m := str(_player.get("vehicle_mode"))
		print("OV_TRAVERSAL_CHECK hoverboard dismount mode='%s' hop_rise_m=%.2f" % [m, _v_hop_peak - _v_hop_base])
		_v_walk2_start = _player.global_position
		Input.action_press("sol_forward", 1.0)
	if _v_frame == 655:
		Input.action_release("sol_forward")
		var end := _player.global_position
		_v_walk2_dist = Vector2(end.x - _v_walk2_start.x, end.z - _v_walk2_start.z).length()
		print("OV_TRAVERSAL_CHECK walk_after_dismount dist_m=%.2f over 2s" % _v_walk2_dist)
	if _v_frame == 665:
		Input.action_press("sol_bicycle")
	if _v_frame == 670:
		Input.action_release("sol_bicycle")
	if _v_frame == 675:
		var m := str(_player.get("vehicle_mode"))
		print("OV_TRAVERSAL_CHECK bicycle mount mode=", m)
		if m == "bicycle":
			_v_bike_start = _player.global_position
			_v_bike_prev = _player.global_position
			_v_bike_path = 0.0
			_v_bike_yaw0 = float(_player.get("vehicle_heading"))
			Input.action_press("sol_forward", 1.0)
	if _v_frame == 735:
		Input.action_press("sol_right", 1.0)
	if _v_frame > 675 and _v_frame <= 795:
		_v_bike_max = maxf(_v_bike_max, _hspeed())
		# Path length, not just displacement: the turn curls the
		# bike around, so displacement understates distance ridden.
		var cur := _player.global_position
		_v_bike_path += Vector2(cur.x - _v_bike_prev.x, cur.z - _v_bike_prev.z).length()
		_v_bike_prev = cur
	if _v_frame == 795:
		Input.action_release("sol_forward")
		Input.action_release("sol_right")
		var end := _player.global_position
		var gy := ground_height_at(end.x, end.z)
		_v_bike_dist = Vector2(end.x - _v_bike_start.x, end.z - _v_bike_start.z).length()
		var yaw1 := float(_player.get("vehicle_heading"))
		_v_bike_yaw_delta = absf(wrapf(yaw1 - _v_bike_yaw0, -PI, PI))
		print("OV_TRAVERSAL_CHECK bicycle ride dist_m=%.2f path_m=%.2f avg_mps=%.2f max_mps=%.2f yaw_delta_rad=%.2f ground_diff=%.2f" % [_v_bike_dist, _v_bike_path, _v_bike_path / 2.0, _v_bike_max, _v_bike_yaw_delta, end.y - gy])
	if _v_frame == 805:
		Input.action_press("sol_bicycle")
	if _v_frame == 810:
		Input.action_release("sol_bicycle")
	if _v_frame == 815:
		print("OV_TRAVERSAL_CHECK bicycle dismount mode='%s'" % str(_player.get("vehicle_mode")))
	if _v_frame == 825:
		Input.action_press("sol_hoverboard")
	if _v_frame == 830:
		Input.action_release("sol_hoverboard")
	if _v_frame == 835:
		Input.action_release("sol_forward")
		if str(_player.get("vehicle_mode")) == "hoverboard":
			_player.set("velocity", Vector3.ZERO)
			_player.global_position = WATER_SPOT
			print("OV_TRAVERSAL_CHECK water teleport_to pos=", WATER_SPOT, " ground=", snapped(ground_height_at(WATER_SPOT.x, WATER_SPOT.z), 0.01))
		else:
			print("OV_TRAVERSAL_CHECK water SKIP mount_failed mode=", str(_player.get("vehicle_mode")))
	if _v_frame == 900:
		var mode_now := str(_player.get("vehicle_mode"))
		var hop_rise := _v_hop_peak - _v_hop_base
		var hover_ok := _v_hover_max > _v_walk_speed and _v_hover_dist > 15.0 \
			and _v_hover_coast > 1.0 and hop_rise > 0.1
		var walkback_ok := _v_walk2_dist > 5.0
		var bike_ok := _v_bike_max > _v_walk_speed and _v_bike_max < _v_hover_max \
			and _v_bike_path > 10.0 and _v_bike_yaw_delta > 0.2
		var walk_ok := _v_walk_speed > 3.0
		var trav_ok := walk_ok and hover_ok and walkback_ok and bike_ok and _v_water_ok
		print("OV_TRAVERSAL_CHECK water forced_dismount=", _v_water_ok, " mode_now='", mode_now, "'")
		print("OV_TRAVERSAL_CHECK walk_ok=", walk_ok, " hover_ok=", hover_ok,
			" walkback_ok=", walkback_ok, " bike_ok=", bike_ok, " water_ok=", _v_water_ok)
		print("OV_TRAVERSAL_RESULT ", "PASS" if trav_ok else "FAIL")
		print("OV_VERIFY DONE traversal_ok=", trav_ok)
		_v_reported = true
		get_tree().quit()
	if _v_frame >= 1000 and not _v_reported:
		print("OV_TRAVERSAL_RESULT FAIL timeout")
		print("OV_VERIFY DONE traversal_ok=false")
		_v_reported = true
		get_tree().quit()

func _probe_collision() -> void:
	var space := get_world_3d().direct_space_state
	var points := [
		Vector2(-438.3, -387.6), Vector2(-438.3, -487.6), Vector2(-438.3, -287.6),
		Vector2(61.7, -387.6), Vector2(-938.3, -387.6), Vector2(0.0, 0.0),
		Vector2(-438.3, -402.1),
	]
	for p in points:
		var q := PhysicsRayQueryParameters3D.create(Vector3(p.x, 50.0, p.y), Vector3(p.x, -10.0, p.y))
		q.exclude = [_player.get_rid()]
		var hit := space.intersect_ray(q)
		var hy := -999.0
		if hit:
			hy = (hit["position"] as Vector3).y
		print("OV_PROBE (%7.1f, %7.1f) visual=%.2f ray_hit=%.2f" % [p.x, p.y, ground_height_at(p.x, p.y), hy])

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
			print("OV_GREYBOX heights from .bin (exact): min=%.2f max=%.2f" % [lo, hi])
			return
		push_error("OV_GREYBOX .bin size mismatch: %d vs %d" % [floats.size(), _rows * _cols])
	var img := Image.load_from_file(HM_PNG)
	if img != null:
		print("OV_GREYBOX heightmap PNG format=%s size=%s" % [img.get_format(), img.get_size()])
		for r in range(_rows):
			for c in range(_cols):
				var v := img.get_pixel(c, r).r
				_heights[r * _cols + c] = _h_min + v * (_h_max - _h_min)
		var lo := 1e9
		var hi := -1e9
		for h in _heights:
			lo = minf(lo, h)
			hi = maxf(hi, h)
		print("OV_GREYBOX heights from PNG: min=%.2f max=%.2f" % [lo, hi])
		return
	push_error("OV_GREYBOX could not load heightmap from .bin or .png")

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
	# the 906x1098 map spans 906x1098 units. The visual terrain is the same
	# grid at 4 m spacing, so the collision shape is scaled x4 in X/Z.
	# Scaled nodes land at -1812+4c / -2196+4r; visual vertices are at
	# -1810.5+4c / -2196+4r, so the shape is shifted +1.5 in X to align.
	var shape := HeightMapShape3D.new()
	shape.map_width = _cols
	shape.map_depth = _rows
	shape.map_data = _heights
	var body := StaticBody3D.new()
	body.name = "TerrainBody"
	var col := CollisionShape3D.new()
	col.shape = shape
	col.scale = Vector3(4.0, 1.0, 4.0)
	col.position = Vector3(1.5, 0.0, 0.0)
	body.add_child(col)
	add_child(body)
	print("OV_GREYBOX terrain: %d verts, %d tris" % [verts.size(), tris])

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
	print("OV_GREYBOX buildings: %d boxes, %d tris, %d skipped" % [list.size(), tris, skipped])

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
	print("OV_GREYBOX streets: %d ways, %d tris" % [list.size(), tris])

func _build_water() -> void:
	var mat := StandardMaterial3D.new()
	mat.albedo_color = Color(0.12, 0.32, 0.5, 0.75)
	mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	mat.roughness = 0.3
	var plane := PlaneMesh.new()
	plane.size = Vector2(4200.0, 5000.0)
	plane.material = mat
	var mi := MeshInstance3D.new()
	mi.name = "Water"
	mi.mesh = plane
	mi.position = Vector3(0.0, 0.0, 0.0)
	add_child(mi)
	print("OV_GREYBOX water plane at y=0 (NAVD88 sea level)")
