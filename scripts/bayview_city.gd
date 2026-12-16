@tool
extends MeshInstance3D
## Norfolk City Builder (Bayview, Ocean View, Willoughby, Naval Base):
## Real 1:1 smoothed terrain ground-match, non-buried 5m walls above highest
## grade, pitched hipped roofs on residential houses, real brick/plaster/roof/
## asphalt textures + Atomic-Age retro illuminated windows & neon edge glow.

@export var W := 2710.0
@export var D := 2396.0
@export var STEP := 3
@export var heightmap_file := "bayview-heightmap.png"
@export var city_file := "bayview-city.json"
var _img: Image
var _nx := 1
var _nz := 1
var _eff_step := 4
var build_stats := {}

func _texture(file: String) -> Texture2D:
	var path := "res://assets/textures/" + file
	if not FileAccess.file_exists(path): path = "res://" + file
	var img := Image.load_from_file(ProjectSettings.globalize_path(path))
	if img != null:
		img.generate_mipmaps()
		return ImageTexture.create_from_image(img)
	return null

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
						var img := Image.load_from_file(base.path_join(folder).path_join(tex_dir).path_join(fn))
						if img != null:
							img.generate_mipmaps()
							return ImageTexture.create_from_image(img)
	return null

func _city_material() -> Material:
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
		return m
	var sh := Shader.new()
	sh.code = """shader_type spatial;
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
		// Real brick/plaster house wall (UV.x = horizontal metres, UV.y = height above ground 0..5m)
		vec3 brick = texture(wall_tex, UV * 0.45).rgb;
		vec3 stucco = texture(plaster_tex, UV * 0.45).rgb;
		col = mix(brick, stucco, step(0.68, tint.r)) * tint * 1.25;
		if (UV.y < 0.38) {
			col = vec3(0.28, 0.25, 0.29); // clean concrete foundation plinth
		} else if (UV.y > 4.65) {
			col = vec3(0.92, 0.86, 0.82); // crisp fascia trim
			glow += vec3(0.15, 0.85, 1.0) * 0.22; // subtle Atomic-Age eave accent
		} else {
			// Window bays every 2.4 m on 1st & 2nd floor
			float cell = floor(UV.x / 2.4);
			float cx = fract(UV.x / 2.4);
			float row = UV.y < 2.65 ? 0.0 : 1.0;
			float wy = UV.y - row * 2.15; // glass band 0.95..2.15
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
		// Pitched/flat roof shingles
		col = texture(roof_tex, UV * 0.55).rgb * vec3(0.75, 0.42, 0.52);
		rough = 0.86;
		glow += vec3(0.85, 0.25, 0.65) * fres * 0.15;
	} else {
		// Norfolk asphalt street with dashes & edge lines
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
	sm.shader = sh
	sm.set_shader_parameter("wall_tex", wall)
	sm.set_shader_parameter("plaster_tex", plaster if plaster != null else wall)
	sm.set_shader_parameter("roof_tex", roof)
	sm.set_shader_parameter("road_tex", road)
	return sm

func _ready() -> void:
	_build()

func _notification(what: int) -> void:
	if what == NOTIFICATION_EDITOR_PRE_SAVE:
		mesh = null
		material_override = null
	elif what == NOTIFICATION_EDITOR_POST_SAVE:
		_build()

func _raw_h(px: int, pz: int) -> float:
	var cpx := clampi(px, 0, _img.get_width() - 1)
	var cpz := clampi(pz, 0, _img.get_height() - 1)
	return lerpf(-3.0, 14.0, _img.get_pixel(cpx, cpz).r)

func _smooth_land(px: int, pz: int) -> float:
	var c := _raw_h(px, pz)
	if c < 0.0:
		return c
	var sum := c * 4.0
	var wsum := 4.0
	for ox in [-2, 0, 2]:
		for oz in [-2, 0, 2]:
			if ox == 0 and oz == 0:
				continue
			var nh := _raw_h(px + ox, pz + oz)
			var w := 1.0 if nh >= 0.0 else 0.35
			sum += nh * w
			wsum += w
	return sum / wsum

func _v(i: int, j: int) -> float:
	var px := mini(clampi(i, 0, _nx - 1) * _eff_step, _img.get_width() - 1)
	var pz := mini(clampi(j, 0, _nz - 1) * _eff_step, _img.get_height() - 1)
	return _smooth_land(px, pz)

func _ground(x: float, z: float) -> float:
	var px := clampf((x + W * 0.5) / W * float(_img.get_width() - 1), 0.0, float(_img.get_width() - 1))
	var pz := clampf((z + D * 0.5) / D * float(_img.get_height() - 1), 0.0, float(_img.get_height() - 1))
	var i := mini(int(px / float(_eff_step)), _nx - 2)
	var j := mini(int(pz / float(_eff_step)), _nz - 2)
	var x0 := float(i * _eff_step)
	var x1 := float(mini((i + 1) * _eff_step, _img.get_width() - 1))
	var z0 := float(j * _eff_step)
	var z1 := float(mini((j + 1) * _eff_step, _img.get_height() - 1))
	var a := (px - x0) / maxf(x1 - x0, 0.001)
	var b := (pz - z0) / maxf(z1 - z0, 0.001)
	return lerpf(lerpf(_v(i, j), _v(i + 1, j), a), lerpf(_v(i, j + 1), _v(i + 1, j + 1), a), b)

func _tri(st: SurfaceTool, c: Color, n: Vector3, a: Vector3, b: Vector3, d: Vector3, uvs: Array) -> void:
	st.set_color(c)
	st.set_normal(n)
	var pts := [a, b, d]
	for k in 3:
		st.set_uv(uvs[k])
		st.add_vertex(pts[k])

func _poly_area_and_center(poly: PackedVector2Array) -> Dictionary:
	var minp := poly[0]
	var maxp := poly[0]
	var cx := 0.0
	var cy := 0.0
	for p in poly:
		minp = minp.min(p)
		maxp = maxp.max(p)
		cx += p.x
		cy += p.y
	var n := float(poly.size())
	var span := (maxp - minp)
	var area := 0.0
	for k in poly.size():
		var p0 := poly[k]
		var p1 := poly[(k + 1) % poly.size()]
		area += p0.x * p1.y - p1.x * p0.y
	return {"area": absf(area) * 0.5, "center": Vector2(cx / n, cy / n), "max_span": maxf(span.x, span.y)}

func _build() -> void:
	var base_path := "res://assets/norfolk/" if FileAccess.file_exists("res://assets/norfolk/" + city_file) else "res://"
	_img = Image.load_from_file(ProjectSettings.globalize_path(base_path + heightmap_file))
	_eff_step = maxi(STEP, 12) if Engine.is_editor_hint() else STEP
	_nx = int(ceil(float(_img.get_width() - 1) / float(_eff_step))) + 1 if _img != null else 0
	_nz = int(ceil(float(_img.get_height() - 1) / float(_eff_step))) + 1 if _img != null else 0
	var f := FileAccess.open(base_path + city_file, FileAccess.READ)
	if _img == null or _nx < 2 or _nz < 2 or f == null:
		push_error("Bayview city data missing or heightmap too small")
		return
	var parsed: Variant = JSON.parse_string(f.get_as_text())
	if not (parsed is Dictionary) or not parsed.has("buildings") or not parsed.has("streets"):
		push_error("Bayview city JSON invalid or malformed: %s" % (base_path + city_file))
		return
	var data: Dictionary = parsed
	var st := SurfaceTool.new()
	if st == null:
		return
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var walls := [Color(0.76, 0.64, 0.58), Color(0.62, 0.60, 0.64), Color(0.84, 0.72, 0.62), Color(0.58, 0.62, 0.68), Color(0.74, 0.60, 0.54)]
	var i := 0
	var roofed := 0
	var min_exposed := 1e9
	var max_grade_range := 0.0
	var ed_only := Engine.is_editor_hint()
	var ed_center := Vector2(-position.x, -300.0 - position.z)
	for b in data.buildings:
		i += 1
		var pts: Array = b[1]
		if pts.size() < 3:
			continue
		if ed_only and Vector2(pts[0][0], pts[0][1]).distance_to(ed_center) > 950.0:
			continue
		var poly := PackedVector2Array()
		var g_min := 1e9
		var g_max := -1e9
		for q in pts:
			poly.append(Vector2(q[0], q[1]))
			var gy := _ground(q[0], q[1])
			g_min = minf(g_min, gy)
			g_max = maxf(g_max, gy)
		for k in poly.size():
			var e0 := poly[k]
			var e1 := poly[(k + 1) % poly.size()]
			var segs := maxi(1, int(ceil(e0.distance_to(e1) / 8.0)))
			for m in range(1, segs):
				var q2 := e0.lerp(e1, float(m) / float(segs))
				var gy2 := _ground(q2.x, q2.y)
				g_min = minf(g_min, gy2)
				g_max = maxf(g_max, gy2)
		if g_max < 0.15:
			continue # never place sunken houses in deep water
		var base := g_min - 0.5
		var top := g_max + float(b[0]) # full 5.0m wall cleanly above highest ground grade (never buried!)
		min_exposed = minf(min_exposed, top - g_max)
		max_grade_range = maxf(max_grade_range, g_max - g_min)
		var c: Color = walls[i % walls.size()]
		var perim_u := 0.0
		var v_bot := base - g_max # negative below grade, 0.0 at grade, 5.0 at eave
		var v_top := top - g_max
		for k in poly.size():
			var a2 := poly[k]
			var b2 := poly[(k + 1) % poly.size()]
			var edge_len := a2.distance_to(b2)
			var e := (b2 - a2).normalized()
			var n := Vector3(e.y, 0, -e.x)
			var a := Vector3(a2.x, base, a2.y)
			var bb := Vector3(b2.x, base, b2.y)
			var at := Vector3(a2.x, top, a2.y)
			var bt := Vector3(b2.x, top, b2.y)
			var u0 := perim_u
			var u1 := perim_u + edge_len
			perim_u = u1
			_tri(st, c, n, a, bb, bt, [Vector2(u0, v_bot), Vector2(u1, v_bot), Vector2(u1, v_top)])
			_tri(st, c, n, a, bt, at, [Vector2(u0, v_bot), Vector2(u1, v_top), Vector2(u0, v_top)])
		# Real pitched hipped roof on houses (residential footprints < 520 m2), flat roof on large structures
		var info := _poly_area_and_center(poly)
		if float(info["area"]) < 520.0 and float(info["max_span"]) < 34.0:
			var center2: Vector2 = info["center"]
			var peak := Vector3(center2.x, top + 1.65, center2.y)
			roofed += 1
			for k in poly.size():
				var a2 := poly[k]
				var b2 := poly[(k + 1) % poly.size()]
				var va := Vector3(a2.x, top, a2.y)
				var vb := Vector3(b2.x, top, b2.y)
				var rn := (vb - va).cross(peak - va).normalized()
				if rn.y < 0.0:
					rn = -rn
				_tri(st, Color(0.30, 0.28, 0.30), rn, va, vb, peak, [a2 * 0.25, b2 * 0.25, center2 * 0.25])
		else:
			var idx := Geometry2D.triangulate_polygon(poly)
			if idx.size() >= 3:
				roofed += 1
			for k in range(0, idx.size(), 3):
				var v := []
				var uv := []
				for j in 3:
					var q := poly[idx[k + j]]
					v.append(Vector3(q.x, top, q.y))
					uv.append(q / 4.0)
				_tri(st, Color(0.30, 0.28, 0.30), Vector3.UP, v[0], v[1], v[2], uv)
	for s in data.streets:
		var hw := float(s[0]) * 0.5
		var pts: Array = s[1]
		if ed_only and not pts.is_empty():
			if Vector2(pts[0][0], pts[0][1]).distance_to(ed_center) > 950.0:
				continue
		for k in pts.size() - 1:
			var a2 := Vector2(pts[k][0], pts[k][1])
			var b2 := Vector2(pts[k + 1][0], pts[k + 1][1])
			if a2.distance_to(b2) < 0.1:
				continue
			var side := (b2 - a2).normalized().orthogonal() * hw
			var v := []
			var uv := []
			for q in [a2 - side, a2 + side, b2 + side, b2 - side]:
				v.append(Vector3(q.x, _ground(q.x, q.y) + 0.22, q.y))
				uv.append(q / 5.0)
			_tri(st, Color(0.16, 0.16, 0.18), Vector3.UP, v[0], v[1], v[2], [uv[0], uv[1], uv[2]])
			_tri(st, Color(0.16, 0.16, 0.18), Vector3.UP, v[0], v[2], v[3], [uv[0], uv[2], uv[3]])
	mesh = st.commit()
	build_stats = {
		"buildings": data.buildings.size(),
		"streets": data.streets.size(),
		"roofed": roofed,
		"min_exposed_m": min_exposed,
		"max_grade_range_m": max_grade_range,
		"aabb": mesh.get_aabb(),
		"surfaces": mesh.get_surface_count()
	}
	material_override = _city_material()
