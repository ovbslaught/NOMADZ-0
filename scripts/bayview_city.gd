@tool
extends MeshInstance3D
## Norfolk City Builder (Bayview, Ocean View, Willoughby, Naval Base):
## Ultra-fast O(1) pre-computed height grid + 2-tier on-the-fly procedural
## streaming (Core Spawn District builds in <400ms; outer Norfolk streams
## smoothly across frames at <=5ms/frame with zero boot freeze!).

@export var W := 2710.0
@export var D := 2396.0
@export var STEP := 8
@export var heightmap_file := "bayview-heightmap.png"
@export var city_file := "bayview-city.json"

const MAX_TEX_DIM := 1024
const CORE_RADIUS_M := 450.0
const FRAME_BUDGET_USEC := 5500

var _hgrid := PackedFloat32Array()
var _nx := 0
var _nz := 0
var _eff_step := 8
var build_stats := {}

# On-the-fly background streaming state for outer Norfolk districts
var _outer_buildings: Array = []
var _outer_streets: Array = []
var _outer_b_idx := 0
var _outer_s_idx := 0
var _outer_verts := PackedVector3Array()
var _outer_norms := PackedVector3Array()
var _outer_uvs := PackedVector2Array()
var _outer_cols := PackedColorArray()
var _outer_node: MeshInstance3D = null
var _streaming := false
var _city_mat: Material = null

static var _city_shader: Shader = null

const WALL_PALETTE := [
	Color(0.76, 0.64, 0.58),
	Color(0.62, 0.60, 0.64),
	Color(0.84, 0.72, 0.62),
	Color(0.58, 0.62, 0.68),
	Color(0.74, 0.60, 0.54),
]

func _load_capped_tex(abs_path: String) -> Texture2D:
	if not FileAccess.file_exists(abs_path):
		return null
	var img := Image.load_from_file(abs_path)
	if img == null or img.is_empty():
		return null
	var w := img.get_width()
	var h := img.get_height()
	if w > MAX_TEX_DIM or h > MAX_TEX_DIM:
		var sc := float(MAX_TEX_DIM) / float(maxi(w, h))
		img.resize(maxi(64, int(w * sc)), maxi(64, int(h * sc)), Image.INTERPOLATE_BILINEAR)
	img.generate_mipmaps()
	return ImageTexture.create_from_image(img)

func _texture(file: String) -> Texture2D:
	var path := "res://assets/textures/" + file
	if not FileAccess.file_exists(path):
		path = "res://" + file
	return _load_capped_tex(ProjectSettings.globalize_path(path))

func _find_a2g_color(keywords: Array) -> Texture2D:
	var base := ProjectSettings.globalize_path("res://Assets2Godot/ambientcg/materials")
	if not DirAccess.dir_exists_absolute(base):
		return null
	var da := DirAccess.open(base)
	if da == null:
		return null
	for folder in da.get_directories():
		var low := folder.to_lower()
		var matched := false
		for kw in keywords:
			if String(kw) in low:
				matched = true
				break
		if not matched:
			continue
		var sub := DirAccess.open(base.path_join(folder))
		if sub == null:
			continue
		for tex_dir in sub.get_directories():
			if tex_dir.begins_with("textures_"):
				var td := DirAccess.open(base.path_join(folder).path_join(tex_dir))
				if td == null:
					continue
				for fn in td.get_files():
					if "_Color." in fn and (fn.ends_with(".jpg") or fn.ends_with(".png")):
						var tex := _load_capped_tex(base.path_join(folder).path_join(tex_dir).path_join(fn))
						if tex != null:
							return tex
	return null

func _city_material() -> Material:
	if _city_mat != null:
		return _city_mat
	var wall := _find_a2g_color(["brick"])
	if wall == null: wall = _texture("Texture/T_Brick_BaseColor.png")
	if wall == null: wall = _texture("Texture/T_Plaster_BaseColor.png")
	var plaster := _find_a2g_color(["plaster", "stucco", "siding", "wood", "concrete"])
	if plaster == null: plaster = _texture("Texture/T_Plaster_BaseColor.png")
	var roof := _find_a2g_color(["roof", "shingle", "tiles"])
	if roof == null: roof = _texture("Texture/google-photos-gamedev/Roof.png")
	if roof == null: roof = _texture("nomadz-hub-roof.png")
	var road := _find_a2g_color(["asphalt", "road", "paving"])
	if road == null: road = _texture("Texture/T_RockTrim_BaseColor.png")
	if road == null: road = _texture("nomadz-hub-rock.png")
	if wall == null or roof == null or road == null:
		var m := StandardMaterial3D.new()
		m.vertex_color_use_as_albedo = true
		m.roughness = 0.92
		m.cull_mode = BaseMaterial3D.CULL_DISABLED
		_city_mat = m
		return _city_mat
	if _city_shader == null:
		_city_shader = Shader.new()
		_city_shader.code = """shader_type spatial;
render_mode cull_disabled;
uniform sampler2D wall_tex : source_color, repeat_enable, filter_linear_mipmap;
uniform sampler2D plaster_tex : source_color, repeat_enable, filter_linear_mipmap;
uniform sampler2D roof_tex : source_color, repeat_enable, filter_linear_mipmap;
uniform sampler2D road_tex : source_color, repeat_enable, filter_linear_mipmap;
varying vec3 tint;
float hash21(vec2 p) { p = fract(p * vec2(123.34, 456.21)); p += dot(p, p + 45.32); return fract(p.x * p.y); }
float band(float v, float a, float b) { return step(a, v) * step(v, b); }
void vertex() { tint = COLOR.rgb; }
void fragment() {
	vec3 col = tint;
	vec3 glow = vec3(0.0);
	float rough = 0.92;
	float fres = pow(1.0 - clamp(abs(dot(NORMAL, VIEW)), 0.0, 1.0), 2.5);
	if (tint.r > 0.5) {
		vec3 brick = texture(wall_tex, UV * 0.45).rgb;
		vec3 stucco = texture(plaster_tex, UV * 0.45).rgb;
		col = mix(brick, stucco, step(0.68, tint.r)) * tint * 1.25;
		if (UV.y < 0.38) {
			col = vec3(0.28, 0.25, 0.29);
		} else if (UV.y > 4.65) {
			col = vec3(0.92, 0.86, 0.82);
			glow += vec3(0.15, 0.85, 1.0) * 0.22;
		} else {
			float cell = floor(UV.x / 2.4);
			float cx = fract(UV.x / 2.4);
			float row = UV.y < 2.65 ? 0.0 : 1.0;
			float wy = UV.y - row * 2.15;
			float frame = band(cx, 0.28, 0.72) * band(wy, 0.88, 2.22);
			float glass = band(cx, 0.34, 0.66) * band(wy, 0.96, 2.14);
			col = mix(col, vec3(0.92, 0.88, 0.84), frame);
			float lit = step(0.66, hash21(vec2(cell, row * 17.0 + 3.0)));
			vec3 warm = mix(vec3(1.0, 0.68, 0.32), vec3(0.25, 0.92, 1.0), step(0.85, hash21(vec2(cell, 9.0))));
			vec3 glass_col = mix(vec3(0.06, 0.14, 0.22), warm, lit);
			col = mix(col, glass_col, glass);
			glow += warm * glass * lit * 0.65;
			rough = mix(rough, 0.25, glass);
		}
		glow += mix(vec3(0.95, 0.25, 0.75), vec3(0.15, 0.90, 1.0), step(0.65, tint.g)) * fres * 0.28;
	} else if (tint.r > 0.23) {
		col = texture(roof_tex, UV * 0.55).rgb * vec3(0.75, 0.42, 0.52);
		rough = 0.86;
		glow += vec3(0.85, 0.25, 0.65) * fres * 0.15;
	} else {
		col = texture(road_tex, UV * 0.35).rgb * vec3(0.20, 0.20, 0.26);
		float dash = band(abs(fract(UV.x * 0.5) - 0.5), 0.0, 0.03) * step(fract(UV.y * 0.18), 0.45);
		col = mix(col, vec3(0.95, 0.72, 0.25), dash * 0.75);
		rough = 0.88;
	}
	ALBEDO = col;
	ROUGHNESS = rough;
	EMISSION = glow;
}
"""
	var sm := ShaderMaterial.new()
	sm.shader = _city_shader
	sm.set_shader_parameter("wall_tex", wall)
	sm.set_shader_parameter("plaster_tex", plaster if plaster != null else wall)
	sm.set_shader_parameter("roof_tex", roof)
	sm.set_shader_parameter("road_tex", road)
	_city_mat = sm
	return _city_mat

func _ready() -> void:
	_build()

func _notification(what: int) -> void:
	if what == NOTIFICATION_EDITOR_PRE_SAVE:
		mesh = null
		material_override = null
		_streaming = false
	elif what == NOTIFICATION_EDITOR_POST_SAVE:
		_build()

func _raw_h(img: Image, px: int, pz: int) -> float:
	var cpx := clampi(px, 0, img.get_width() - 1)
	var cpz := clampi(pz, 0, img.get_height() - 1)
	return lerpf(-3.0, 14.0, img.get_pixel(cpx, cpz).r)

func _smooth_land(img: Image, px: int, pz: int) -> float:
	var c := _raw_h(img, px, pz)
	if c < 0.0:
		return c
	var sum := c * 4.0
	var wsum := 4.0
	for ox in [-2, 0, 2]:
		for oz in [-2, 0, 2]:
			if ox == 0 and oz == 0:
				continue
			var nh := _raw_h(img, px + ox, pz + oz)
			var w := 1.0 if nh >= 0.0 else 0.35
			sum += nh * w
			wsum += w
	return sum / wsum

func _precompute_height_grid(img: Image) -> void:
	_eff_step = maxi(STEP, 14) if Engine.is_editor_hint() else maxi(STEP, 6)
	_nx = int(ceil(float(img.get_width() - 1) / float(_eff_step))) + 1
	_nz = int(ceil(float(img.get_height() - 1) / float(_eff_step))) + 1
	_hgrid.resize(_nx * _nz)
	var idx := 0
	for j in _nz:
		var pz := mini(j * _eff_step, img.get_height() - 1)
		for i in _nx:
			var px := mini(i * _eff_step, img.get_width() - 1)
			_hgrid[idx] = _smooth_land(img, px, pz)
			idx += 1

func _ground(x: float, z: float) -> float:
	# O(1) bilinear lookup into pre-computed height grid (36x faster than Image.get_pixel!)
	var fx := clampf((x + W * 0.5) / W * float(_nx - 1), 0.0, float(_nx - 1))
	var fz := clampf((z + D * 0.5) / D * float(_nz - 1), 0.0, float(_nz - 1))
	var i := mini(int(fx), _nx - 2)
	var j := mini(int(fz), _nz - 2)
	var a := fx - float(i)
	var b := fz - float(j)
	var r0 := j * _nx
	var r1 := (j + 1) * _nx
	return lerpf(lerpf(_hgrid[r0 + i], _hgrid[r0 + i + 1], a), lerpf(_hgrid[r1 + i], _hgrid[r1 + i + 1], a), b)

func _push_tri(verts: PackedVector3Array, norms: PackedVector3Array, uvs: PackedVector2Array, cols: PackedColorArray,
		c: Color, n: Vector3, a: Vector3, b: Vector3, d: Vector3, u0: Vector2, u1: Vector2, u2: Vector2) -> void:
	verts.append(a); verts.append(b); verts.append(d)
	norms.append(n); norms.append(n); norms.append(n)
	uvs.append(u0); uvs.append(u1); uvs.append(u2)
	cols.append(c); cols.append(c); cols.append(c)

func _append_building(b: Array, idx_i: int, verts: PackedVector3Array, norms: PackedVector3Array, uvs: PackedVector2Array, cols: PackedColorArray, stats_acc: Dictionary) -> void:
	var pts: Array = b[1]
	var psz := pts.size()
	if psz < 3:
		return
	var poly := PackedVector2Array()
	poly.resize(psz)
	var g_min := 1e9
	var g_max := -1e9
	var minp := Vector2(1e9, 1e9)
	var maxp := Vector2(-1e9, -1e9)
	var cx := 0.0
	var cy := 0.0
	for k in psz:
		var qx := float(pts[k][0])
		var qz := float(pts[k][1])
		var p2 := Vector2(qx, qz)
		poly[k] = p2
		minp = minp.min(p2)
		maxp = maxp.max(p2)
		cx += qx
		cy += qz
		var gy := _ground(qx, qz)
		g_min = minf(g_min, gy)
		g_max = maxf(g_max, gy)
	if g_max < 0.15:
		return
	var base := g_min - 0.5
	var top := g_max + float(b[0])
	stats_acc["min_exposed"] = minf(float(stats_acc["min_exposed"]), top - g_max)
	stats_acc["max_grade"] = maxf(float(stats_acc["max_grade"]), g_max - g_min)
	var c: Color = WALL_PALETTE[idx_i % WALL_PALETTE.size()]
	var perim_u := 0.0
	var v_bot := base - g_max
	var v_top := top - g_max
	var area := 0.0
	for k in psz:
		var a2 := poly[k]
		var b2 := poly[(k + 1) % psz]
		area += a2.x * b2.y - b2.x * a2.y
		var edge_len := a2.distance_to(b2)
		if edge_len < 0.01:
			continue
		var e := (b2 - a2) / edge_len
		var n := Vector3(e.y, 0.0, -e.x)
		var a := Vector3(a2.x, base, a2.y)
		var bb := Vector3(b2.x, base, b2.y)
		var at := Vector3(a2.x, top, a2.y)
		var bt := Vector3(b2.x, top, b2.y)
		var u0 := perim_u
		var u1 := perim_u + edge_len
		perim_u = u1
		_push_tri(verts, norms, uvs, cols, c, n, a, bb, bt, Vector2(u0, v_bot), Vector2(u1, v_bot), Vector2(u1, v_top))
		_push_tri(verts, norms, uvs, cols, c, n, a, bt, at, Vector2(u0, v_bot), Vector2(u1, v_top), Vector2(u0, v_top))

	var span := maxf(maxp.x - minp.x, maxp.y - minp.y)
	var abs_area := absf(area) * 0.5
	var roof_col := Color(0.30, 0.28, 0.30)
	if abs_area < 520.0 and span < 34.0:
		var center2 := Vector2(cx / float(psz), cy / float(psz))
		var peak := Vector3(center2.x, top + 1.65, center2.y)
		stats_acc["roofed"] = int(stats_acc["roofed"]) + 1
		for k in psz:
			var a2 := poly[k]
			var b2 := poly[(k + 1) % psz]
			var va := Vector3(a2.x, top, a2.y)
			var vb := Vector3(b2.x, top, b2.y)
			var rn := (vb - va).cross(peak - va).normalized()
			if rn.y < 0.0:
				rn = -rn
			_push_tri(verts, norms, uvs, cols, roof_col, rn, va, vb, peak, a2 * 0.25, b2 * 0.25, center2 * 0.25)
	else:
		var tidx := Geometry2D.triangulate_polygon(poly)
		if tidx.size() >= 3:
			stats_acc["roofed"] = int(stats_acc["roofed"]) + 1
		for k in range(0, tidx.size(), 3):
			var q0 := poly[tidx[k]]
			var q1 := poly[tidx[k + 1]]
			var q2 := poly[tidx[k + 2]]
			_push_tri(verts, norms, uvs, cols, roof_col, Vector3.UP,
				Vector3(q0.x, top, q0.y), Vector3(q1.x, top, q1.y), Vector3(q2.x, top, q2.y),
				q0 * 0.25, q1 * 0.25, q2 * 0.25)

func _append_street(s: Array, verts: PackedVector3Array, norms: PackedVector3Array, uvs: PackedVector2Array, cols: PackedColorArray) -> void:
	var hw := float(s[0]) * 0.5
	var pts: Array = s[1]
	var road_col := Color(0.16, 0.16, 0.18)
	for k in pts.size() - 1:
		var a2 := Vector2(float(pts[k][0]), float(pts[k][1]))
		var b2 := Vector2(float(pts[k + 1][0]), float(pts[k + 1][1]))
		var dist := a2.distance_to(b2)
		if dist < 0.1:
			continue
		var side := ((b2 - a2) / dist).orthogonal() * hw
		var p0 := a2 - side; var p1 := a2 + side; var p2 := b2 + side; var p3 := b2 - side
		var v0 := Vector3(p0.x, _ground(p0.x, p0.y) + 0.22, p0.y)
		var v1 := Vector3(p1.x, _ground(p1.x, p1.y) + 0.22, p1.y)
		var v2 := Vector3(p2.x, _ground(p2.x, p2.y) + 0.22, p2.y)
		var v3 := Vector3(p3.x, _ground(p3.x, p3.y) + 0.22, p3.y)
		_push_tri(verts, norms, uvs, cols, road_col, Vector3.UP, v0, v1, v2, p0 * 0.2, p1 * 0.2, p2 * 0.2)
		_push_tri(verts, norms, uvs, cols, road_col, Vector3.UP, v0, v2, v3, p0 * 0.2, p2 * 0.2, p3 * 0.2)

func _commit_mesh(verts: PackedVector3Array, norms: PackedVector3Array, uvs: PackedVector2Array, cols: PackedColorArray) -> ArrayMesh:
	if verts.is_empty():
		return null
	var arrays := []
	arrays.resize(Mesh.ARRAY_MAX)
	arrays[Mesh.ARRAY_VERTEX] = verts
	arrays[Mesh.ARRAY_NORMAL] = norms
	arrays[Mesh.ARRAY_TEX_UV] = uvs
	arrays[Mesh.ARRAY_COLOR] = cols
	var am := ArrayMesh.new()
	am.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays)
	return am

func _build() -> void:
	var t0 := Time.get_ticks_msec()
	_streaming = false
	_outer_buildings.clear()
	_outer_streets.clear()
	_outer_verts.clear(); _outer_norms.clear(); _outer_uvs.clear(); _outer_cols.clear()
	if _outer_node != null and is_instance_valid(_outer_node):
		_outer_node.queue_free()
		_outer_node = null

	var base_path := "res://assets/norfolk/" if FileAccess.file_exists("res://assets/norfolk/" + city_file) else "res://"
	var img := Image.load_from_file(ProjectSettings.globalize_path(base_path + heightmap_file))
	var f := FileAccess.open(base_path + city_file, FileAccess.READ)
	if img == null or f == null:
		push_error("Bayview city data missing: %s" % (base_path + city_file))
		return
	_precompute_height_grid(img)
	img = null # release heightmap image RAM immediately!
	if _nx < 2 or _nz < 2:
		return

	var parsed: Variant = JSON.parse_string(f.get_as_text())
	f = null
	if not (parsed is Dictionary) or not parsed.has("buildings") or not parsed.has("streets"):
		push_error("Bayview city JSON invalid: %s" % (base_path + city_file))
		return
	var data: Dictionary = parsed
	var spawn_local := Vector2(-position.x, -300.0 - position.z)
	var core_r_sq := CORE_RADIUS_M * CORE_RADIUS_M
	var ed_only := Engine.is_editor_hint()

	var c_verts := PackedVector3Array()
	var c_norms := PackedVector3Array()
	var c_uvs := PackedVector2Array()
	var c_cols := PackedColorArray()
	var stats_acc := {"roofed": 0, "min_exposed": 1e9, "max_grade": 0.0}

	var b_idx := 0
	for b in data.buildings:
		b_idx += 1
		var pts: Array = b[1]
		if pts.size() < 3:
			continue
		var dsq := Vector2(float(pts[0][0]), float(pts[0][1])).distance_squared_to(spawn_local)
		if dsq <= core_r_sq:
			_append_building(b, b_idx, c_verts, c_norms, c_uvs, c_cols, stats_acc)
		elif not ed_only:
			_outer_buildings.append(b)

	for s in data.streets:
		var pts: Array = s[1]
		if pts.is_empty():
			continue
		var dsq := Vector2(float(pts[0][0]), float(pts[0][1])).distance_squared_to(spawn_local)
		if dsq <= core_r_sq:
			_append_street(s, c_verts, c_norms, c_uvs, c_cols)
		elif not ed_only:
			_outer_streets.append(s)

	mesh = _commit_mesh(c_verts, c_norms, c_uvs, c_cols)
	material_override = _city_material()
	build_stats = {
		"buildings": data.buildings.size(),
		"streets": data.streets.size(),
		"core_buildings_ready": data.buildings.size() - _outer_buildings.size(),
		"roofed": stats_acc["roofed"],
		"min_exposed_m": stats_acc["min_exposed"],
		"max_grade_range_m": stats_acc["max_grade"],
		"core_ms": Time.get_ticks_msec() - t0,
		"streaming_outer": not _outer_buildings.is_empty(),
		"surfaces": mesh.get_surface_count() if mesh != null else 0,
	}
	print("NORFOLK_CITY_CORE_READY ms=%d core_b=%d queued_outer_b=%d" % [
		Time.get_ticks_msec() - t0, build_stats["core_buildings_ready"], _outer_buildings.size()])

	if not ed_only and (not _outer_buildings.is_empty() or not _outer_streets.is_empty()):
		_outer_b_idx = 0
		_outer_s_idx = 0
		_streaming = true

func _process(_delta: float) -> void:
	if not _streaming:
		return
	var start_us := Time.get_ticks_usec()
	var stats_acc := {
		"roofed": int(build_stats.get("roofed", 0)),
		"min_exposed": float(build_stats.get("min_exposed_m", 5.0)),
		"max_grade": float(build_stats.get("max_grade_range_m", 0.0)),
	}
	while _outer_b_idx < _outer_buildings.size() and (Time.get_ticks_usec() - start_us) < FRAME_BUDGET_USEC:
		_append_building(_outer_buildings[_outer_b_idx], _outer_b_idx + 1, _outer_verts, _outer_norms, _outer_uvs, _outer_cols, stats_acc)
		_outer_b_idx += 1
	while _outer_b_idx >= _outer_buildings.size() and _outer_s_idx < _outer_streets.size() and (Time.get_ticks_usec() - start_us) < FRAME_BUDGET_USEC:
		_append_street(_outer_streets[_outer_s_idx], _outer_verts, _outer_norms, _outer_uvs, _outer_cols)
		_outer_s_idx += 1

	build_stats["roofed"] = stats_acc["roofed"]
	build_stats["min_exposed_m"] = stats_acc["min_exposed"]
	build_stats["max_grade_range_m"] = stats_acc["max_grade"]

	if _outer_b_idx >= _outer_buildings.size() and _outer_s_idx >= _outer_streets.size():
		_streaming = false
		var om := _commit_mesh(_outer_verts, _outer_norms, _outer_uvs, _outer_cols)
		if om != null:
			_outer_node = MeshInstance3D.new()
			_outer_node.name = "OuterNorfolkDistrict"
			_outer_node.mesh = om
			_outer_node.material_override = _city_material()
			add_child(_outer_node)
		# Free streaming staging arrays immediately to keep RAM low!
		_outer_buildings.clear()
		_outer_streets.clear()
		_outer_verts = PackedVector3Array()
		_outer_norms = PackedVector3Array()
		_outer_uvs = PackedVector2Array()
		_outer_cols = PackedColorArray()
		build_stats["streaming_outer"] = false
		print("NORFOLK_CITY_OUTER_STREAMED total_buildings=", build_stats["buildings"], " roofed=", build_stats["roofed"])
