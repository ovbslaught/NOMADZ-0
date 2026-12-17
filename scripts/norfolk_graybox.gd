@tool
extends MeshInstance3D
## Norfolk, VA (Bayview, Ocean View, Willoughby, Naval Base) — 1:1 USGS DEM
## Fast O(1) pre-computed height grid + indexed ArrayMesh (zero SurfaceTool bloat),
## 3x3 land smoothing, golden Ocean View sandy beach, deep diveable -55m
## Chesapeake Bay, Impact Crater, and 1024px VRAM-capped PBR textures.

@export var W := 10287.0
@export var D := 5502.0
@export var heightmap_file := "north-norfolk-heightmap.png"
const H_MIN := -3.0
const H_MAX := 14.0
const HEIGHT_SCALE := 1.0
const MAX_TEX_DIM := 1024
@export var STEP := 8

var build_stats := {}
var _hgrid := PackedFloat32Array()
var _nx := 0
var _nz := 0

static var _terrain_shader: Shader = null
static var _grass_shader: Shader = null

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

func _raw_h(img: Image, px: int, pz: int) -> float:
	var cpx := clampi(px, 0, img.get_width() - 1)
	var cpz := clampi(pz, 0, img.get_height() - 1)
	return lerpf(H_MIN, H_MAX, img.get_pixel(cpx, cpz).r)

func _smooth_land_h(img: Image, px: int, pz: int) -> float:
	var center := _raw_h(img, px, pz)
	if center < 0.0:
		return center
	var sum := center * 4.0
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

func _sample_elev(img: Image, px: int, pz: int, pos_x: float, pos_z: float) -> float:
	var h := _smooth_land_h(img, px, pz)
	if h < 0.0:
		var wx := pos_x + position.x
		var wz := pos_z + position.z
		var offshore := clampf((-wz - 610.0) / 520.0, 0.0, 1.0)
		var deep_bay := smoothstep(-0.35, -1.0, h)
		var depth_t := clampf(maxf(offshore, deep_bay * 0.65), 0.0, 1.0)
		h = lerpf(h, -55.0, depth_t * depth_t)
		var cr_dist := Vector2(wx, wz + 1750.0).length()
		if cr_dist < 280.0:
			var bowl := -12.0 * (1.0 - smoothstep(40.0, 220.0, cr_dist))
			var peak_ring := 9.0 * exp(-pow((cr_dist - 115.0) / 22.0, 2.0))
			var rim := 7.5 * exp(-pow((cr_dist - 225.0) / 26.0, 2.0))
			var central := 8.0 * exp(-pow(cr_dist / 32.0, 2.0))
			h = clampf(h + bowl + peak_ring + rim + central, -60.0, -3.0)
	return h * HEIGHT_SCALE

func _grid_h(lx: float, lz: float) -> float:
	if _hgrid.is_empty() or _nx < 2 or _nz < 2:
		return 4.0
	var fx := clampf((lx + W * 0.5) / W * float(_nx - 1), 0.0, float(_nx - 1))
	var fz := clampf((lz + D * 0.5) / D * float(_nz - 1), 0.0, float(_nz - 1))
	var ix := mini(int(fx), _nx - 2)
	var iz := mini(int(fz), _nz - 2)
	var a := fx - float(ix)
	var b := fz - float(iz)
	var h00 := _hgrid[iz * _nx + ix]
	var h10 := _hgrid[iz * _nx + ix + 1]
	var h01 := _hgrid[(iz + 1) * _nx + ix]
	var h11 := _hgrid[(iz + 1) * _nx + ix + 1]
	return lerpf(lerpf(h00, h10, a), lerpf(h01, h11, a), b)

func _ready() -> void:
	_build()
	if not Engine.is_editor_hint():
		_scatter_spawn_grass.call_deferred()

func _notification(what: int) -> void:
	if what == NOTIFICATION_EDITOR_PRE_SAVE:
		mesh = null
		material_override = null
	elif what == NOTIFICATION_EDITOR_POST_SAVE:
		_build()

func _build() -> void:
	var t0 := Time.get_ticks_msec()
	var hm := "res://assets/norfolk/" + heightmap_file
	if not FileAccess.file_exists(hm):
		hm = "res://" + heightmap_file
	var img := Image.load_from_file(ProjectSettings.globalize_path(hm))
	var eff_step: int = maxi(STEP, 14) if Engine.is_editor_hint() else maxi(STEP, 6)
	_nx = int(ceil(float(img.get_width() - 1) / float(eff_step))) + 1 if img != null else 0
	_nz = int(ceil(float(img.get_height() - 1) / float(eff_step))) + 1 if img != null else 0
	if img == null or _nx < 2 or _nz < 2:
		push_error("Norfolk heightmap missing or too small: %s" % hm)
		return

	var iw := float(img.get_width() - 1)
	var ih := float(img.get_height() - 1)
	var vcount := _nx * _nz
	_hgrid.resize(vcount)
	var verts := PackedVector3Array(); verts.resize(vcount)
	var uvs := PackedVector2Array(); uvs.resize(vcount)
	var cols := PackedColorArray(); cols.resize(vcount)
	var norms := PackedVector3Array(); norms.resize(vcount)

	# Pass 1: Pre-compute smoothed heights & shared vertices ONCE (O(nx*nz), zero duplicate get_pixel!)
	var idx := 0
	for z in _nz:
		var pz := mini(z * eff_step, img.get_height() - 1)
		var pos_z := float(pz) / ih * D - D * 0.5
		for x in _nx:
			var px := mini(x * eff_step, img.get_width() - 1)
			var pos_x := float(px) / iw * W - W * 0.5
			var h := _sample_elev(img, px, pz, pos_x, pos_z)
			_hgrid[idx] = h
			verts[idx] = Vector3(pos_x, h, pos_z)
			uvs[idx] = Vector2(pos_x, pos_z) / 5.5
			if h < -4.0:
				cols[idx] = Color(0.28, 0.45, 0.62)
			elif h < 1.3:
				cols[idx] = Color(1.0, 0.92, 0.72)
			else:
				cols[idx] = Color(1.0, 1.0, 1.0)
			idx += 1

	# Pass 2: Fast central-difference vertex normals directly from _hgrid
	var dx_m := W / float(_nx - 1)
	var dz_m := D / float(_nz - 1)
	for z in _nz:
		var zm := maxi(z - 1, 0)
		var zp := mini(z + 1, _nz - 1)
		var span_z := float(zp - zm) * dz_m
		for x in _nx:
			var xm := maxi(x - 1, 0)
			var xp := mini(x + 1, _nx - 1)
			var span_x := float(xp - xm) * dx_m
			var dhdx := (_hgrid[z * _nx + xp] - _hgrid[z * _nx + xm]) / maxf(span_x, 0.01)
			var dhdz := (_hgrid[zp * _nx + x] - _hgrid[zm * _nx + x]) / maxf(span_z, 0.01)
			norms[z * _nx + x] = Vector3(-dhdx, 1.0, -dhdz).normalized()

	# Pass 3: Indexed triangle list (6x smaller vertex buffer!)
	var quads := (_nx - 1) * (_nz - 1)
	var indices := PackedInt32Array(); indices.resize(quads * 6)
	var k := 0
	for z in _nz - 1:
		var r0 := z * _nx
		var r1 := (z + 1) * _nx
		for x in _nx - 1:
			var a := r0 + x
			var b := r0 + x + 1
			var c := r1 + x
			var d := r1 + x + 1
			indices[k] = a; indices[k + 1] = b; indices[k + 2] = c
			indices[k + 3] = b; indices[k + 4] = d; indices[k + 5] = c
			k += 6

	var arrays := []
	arrays.resize(Mesh.ARRAY_MAX)
	arrays[Mesh.ARRAY_VERTEX] = verts
	arrays[Mesh.ARRAY_NORMAL] = norms
	arrays[Mesh.ARRAY_TEX_UV] = uvs
	arrays[Mesh.ARRAY_COLOR] = cols
	arrays[Mesh.ARRAY_INDEX] = indices
	var am := ArrayMesh.new()
	am.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays)
	mesh = am
	build_stats = {
		"width_m": W,
		"depth_m": D,
		"vertical_scale": HEIGHT_SCALE,
		"grid": Vector2i(_nx, _nz),
		"aabb": am.get_aabb(),
		"build_ms": Time.get_ticks_msec() - t0
	}

	var grass_tex := _find_a2g_color(["grass"])
	if grass_tex == null: grass_tex = _texture("Texture/grass.jpg")
	var sand_tex := _find_a2g_color(["sand", "beach"])
	if sand_tex == null: sand_tex = _texture("Texture/sand.jpg")
	var rock_tex := _find_a2g_color(["moss", "rock", "ground", "basalt"])
	if rock_tex == null: rock_tex = _texture("Texture/T_RockTrim_BaseColor.png")
	if grass_tex != null:
		if _terrain_shader == null:
			_terrain_shader = Shader.new()
			_terrain_shader.code = """shader_type spatial;
render_mode specular_schlick_ggx;
uniform sampler2D grass_tex : source_color, filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D sand_tex : source_color, filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D rock_tex : source_color, filter_linear_mipmap_anisotropic, repeat_enable;
varying float world_y;
void vertex() { world_y = VERTEX.y; }
void fragment() {
	vec3 g = mix(texture(grass_tex, UV).rgb, texture(grass_tex, UV * 0.23 + vec2(0.37, 0.71)).rgb, 0.42);
	vec3 s = mix(texture(sand_tex, UV * 1.1).rgb, texture(sand_tex, UV * 0.31).rgb, 0.35);
	vec3 r = mix(texture(rock_tex, UV * 0.35).rgb, texture(rock_tex, UV * 0.09).rgb, 0.45);
	float abyss_mask = 1.0 - smoothstep(-6.0, -1.0, world_y);
	float land_mask = smoothstep(0.95, 2.1, world_y);
	vec3 shore_mix = mix(s * vec3(1.10, 0.98, 0.80), g * vec3(0.96, 1.04, 0.90), land_mask);
	vec3 abyss_col = r * mix(vec3(0.18, 0.32, 0.45), vec3(0.45, 0.18, 0.48), clamp((-world_y - 30.0) / 30.0, 0.0, 1.0));
	vec3 base_col = mix(shore_mix, abyss_col, abyss_mask);
	float fres = pow(1.0 - clamp(dot(NORMAL, VIEW), 0.0, 1.0), 3.0);
	ALBEDO = base_col;
	EMISSION = vec3(0.45, 0.14, 0.32) * fres * 0.22;
	ROUGHNESS = mix(0.86, 0.95, land_mask);
}
"""
		var sm := ShaderMaterial.new()
		sm.shader = _terrain_shader
		sm.set_shader_parameter("grass_tex", grass_tex)
		sm.set_shader_parameter("sand_tex", sand_tex if sand_tex != null else grass_tex)
		sm.set_shader_parameter("rock_tex", rock_tex if rock_tex != null else grass_tex)
		material_override = sm
	else:
		var m := StandardMaterial3D.new()
		m.vertex_color_use_as_albedo = true
		m.roughness = 0.95
		material_override = m

	if not Engine.is_editor_hint():
		# Remove any stale collider before creating fresh one
		for c in get_children():
			if c is StaticBody3D:
				c.queue_free()
		create_trimesh_collision()
	print("NORFOLK_TERRAIN_READY ms=%d grid=%dx%d" % [Time.get_ticks_msec() - t0, _nx, _nz])

func _scatter_spawn_grass() -> void:
	if get_node_or_null("SpawnGrassTufts") != null or _hgrid.is_empty():
		return
	var grass_tex := _texture("Texture/grass.jpg")
	if grass_tex == null:
		return
	var qm := QuadMesh.new()
	qm.size = Vector2(0.95, 0.55)
	if _grass_shader == null:
		_grass_shader = Shader.new()
		_grass_shader.code = """shader_type spatial;
render_mode cull_disabled, depth_draw_opaque;
uniform sampler2D grass_tex : source_color, filter_linear_mipmap, repeat_enable;
void vertex() {
	float sway = sin(TIME * 2.1 + NODE_POSITION_WORLD.x * 0.7 + NODE_POSITION_WORLD.z * 0.5) * 0.14;
	VERTEX.x += sway * max(0.0, 1.0 - UV.y);
}
void fragment() {
	vec3 tex = texture(grass_tex, UV * vec2(0.45, 0.7)).rgb;
	float arch = smoothstep(0.98, 0.25, abs(UV.x - 0.5) * 2.0 + (1.0 - UV.y) * 0.45);
	if (arch < 0.28) discard;
	ALBEDO = tex * mix(vec3(0.58, 0.80, 0.48), vec3(0.96, 1.08, 0.76), 1.0 - UV.y);
	ROUGHNESS = 0.85;
}
"""
	var sm := ShaderMaterial.new()
	sm.shader = _grass_shader
	sm.set_shader_parameter("grass_tex", grass_tex)
	qm.material = sm
	var rng := RandomNumberGenerator.new()
	rng.seed = 20261216
	var center := Vector2(-position.x, -300.0 - position.z)
	var xforms: Array[Transform3D] = []
	for _i in 650:
		var ang := rng.randf() * TAU
		var rad := sqrt(rng.randf()) * 68.0
		var lx := center.x + cos(ang) * rad
		var lz := center.y + sin(ang) * rad
		var h := _grid_h(lx, lz)
		if h < 1.4:
			continue
		var s := rng.randf_range(0.75, 1.45)
		var b := Basis(Vector3.UP, rng.randf() * TAU).scaled(Vector3(s, s, s))
		xforms.append(Transform3D(b, Vector3(lx, h + 0.22 * s, lz)))
	if xforms.is_empty():
		return
	var mm := MultiMesh.new()
	mm.transform_format = MultiMesh.TRANSFORM_3D
	mm.mesh = qm
	mm.instance_count = xforms.size()
	for i in xforms.size():
		mm.set_instance_transform(i, xforms[i])
	var mmi := MultiMeshInstance3D.new()
	mmi.name = "SpawnGrassTufts"
	mmi.multimesh = mm
	mmi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(mmi)
