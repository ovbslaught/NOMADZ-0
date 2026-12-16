@tool
extends MeshInstance3D
# Bayview, Norfolk VA - USGS 1M DEM, 4m heightmap, -3..14m.
# @tool: terrain is VISIBLE in the editor, not runtime-only.
# TRUE 1:1 metres (Dec 12 2026): x5 DEM against 1:1 buildings/Sol was the
# sunken-building bug. Brett hub-grass texture; collision is runtime-only.
# 2026-12-16 registration fix: integer width/STEP dropped the last DEM
# rows/cols (north tile: pixels 0..2568 of 2571, 0..1372 of 1375) and
# stretched the rest over the full 10287x5502 m UTM extent (+0.15%/+0.26%,
# up to ~12 m at the east/south edges). Grid now ends on the last DEM
# pixel and vertices sit at their true pixel fraction of W/D. Vertical:
# 8-bit DEM -3..14 m, pixel 45 = 0.0 m, HEIGHT_SCALE 1.0, no exaggeration.
@export var W := 2710.0
@export var D := 2396.0
@export var heightmap_file := "bayview-heightmap.png"
const H_MIN := -3.0
const H_MAX := 14.0
const HEIGHT_SCALE := 1.0 # 1 unit = 1 m on every axis
@export var STEP := 3
var build_stats := {}

func _texture(file: String) -> Texture2D:
	var path := "res://assets/textures/" + file
	if not FileAccess.file_exists(path): path = "res://" + file
	var img := Image.load_from_file(ProjectSettings.globalize_path(path))
	if img != null:
		img.generate_mipmaps()
		return ImageTexture.create_from_image(img)
	return null

func _ready() -> void:
	_build()
	if not Engine.is_editor_hint():
		_scatter_spawn_grass()

func _notification(what: int) -> void:
	# Never serialize the generated mesh into the .tscn (keeps the scene small).
	if what == NOTIFICATION_EDITOR_PRE_SAVE:
		mesh = null
		material_override = null
	elif what == NOTIFICATION_EDITOR_POST_SAVE:
		_build()

func _build() -> void:
	var hm := "res://assets/norfolk/" + heightmap_file
	if not FileAccess.file_exists(hm): hm = "res://" + heightmap_file
	var img := Image.load_from_file(ProjectSettings.globalize_path(hm))
	var eff_step: int = maxi(STEP, 16) if Engine.is_editor_hint() else STEP
	var nx := int(ceil(float(img.get_width() - 1) / float(eff_step))) + 1 if img != null else 0
	var nz := int(ceil(float(img.get_height() - 1) / float(eff_step))) + 1 if img != null else 0
	if img == null or nx < 2 or nz < 2:
		push_error("Norfolk heightmap missing or too small")
		return
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	for z in nz - 1:
		for x in nx - 1:
			var p := [Vector2i(x, z), Vector2i(x + 1, z), Vector2i(x, z + 1),
					Vector2i(x + 1, z), Vector2i(x + 1, z + 1), Vector2i(x, z + 1)]
			for q in p:
				var px := mini(q.x * eff_step, img.get_width() - 1)
				var pz := mini(q.y * eff_step, img.get_height() - 1)
				var h: float = lerpf(H_MIN, H_MAX, img.get_pixel(px, pz).r)
				var c: Color
				if h < -0.2:
					c = Color(0.12, 0.30, 0.48) # bay floor
				elif h < 0.85:
					c = Color(0.86, 0.78, 0.56) # coastal shore / sand
				else:
					c = Color(1.0, 1.0, 1.0) # pure crisp grass.jpg on land
				var pos := Vector3(float(px) / float(img.get_width() - 1) * W - W / 2.0, h * HEIGHT_SCALE, float(pz) / float(img.get_height() - 1) * D - D / 2.0)
				st.set_color(c); st.set_uv(Vector2(pos.x, pos.z) / 5.5)
				st.add_vertex(pos)
	st.generate_normals()
	mesh = st.commit()
	build_stats = {"width_m": W, "depth_m": D, "vertical_scale": HEIGHT_SCALE, "grid": Vector2i(nx, nz), "aabb": mesh.get_aabb()}
	var grass_tex := _texture("Texture/grass.jpg")
	if grass_tex != null:
		var sh := Shader.new()
		sh.code = """shader_type spatial;
render_mode specular_schlick_ggx;
uniform sampler2D grass_tex : source_color, filter_linear_mipmap_anisotropic, repeat_enable;
varying float world_y;
varying vec3 v_col;
void vertex() {
	world_y = VERTEX.y;
	v_col = COLOR.rgb;
}
void fragment() {
	vec3 g1 = texture(grass_tex, UV).rgb;
	vec3 g2 = texture(grass_tex, UV * 0.23 + vec2(0.37, 0.71)).rgb;
	vec3 grass_col = mix(g1, g2, 0.42);
	float land_mask = smoothstep(0.15, 1.15, world_y);
	float sand_mask = smoothstep(-0.35, 0.2, world_y) * (1.0 - smoothstep(0.6, 1.35, world_y));
	vec3 shore = mix(vec3(0.10, 0.28, 0.45), vec3(0.76, 0.69, 0.48), smoothstep(-0.4, 0.25, world_y));
	vec3 land = grass_col * mix(vec3(0.95, 1.02, 0.92), vec3(1.04, 1.06, 0.96), clamp(world_y / 10.0, 0.0, 1.0));
	ALBEDO = mix(mix(shore, land, land_mask), grass_col * vec3(0.95, 0.88, 0.66), sand_mask * 0.65);
	ROUGHNESS = mix(0.88, 0.94, land_mask);
}
"""
		var sm := ShaderMaterial.new()
		sm.shader = sh
		sm.set_shader_parameter("grass_tex", grass_tex)
		material_override = sm
	else:
		var m := StandardMaterial3D.new()
		m.vertex_color_use_as_albedo = true
		m.roughness = 0.95
		material_override = m
	if not Engine.is_editor_hint():
		create_trimesh_collision()

func _scatter_spawn_grass() -> void:
	if get_node_or_null("SpawnGrassTufts") != null:
		return
	var hm := "res://assets/norfolk/" + heightmap_file
	if not FileAccess.file_exists(hm): hm = "res://" + heightmap_file
	var img := Image.load_from_file(ProjectSettings.globalize_path(hm))
	var grass_tex := _texture("Texture/grass.jpg")
	if img == null or grass_tex == null:
		return
	var qm := QuadMesh.new()
	qm.size = Vector2(0.95, 0.55)
	var sh := Shader.new()
	sh.code = """shader_type spatial;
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
	ALBEDO = tex * mix(vec3(0.55, 0.78, 0.45), vec3(0.92, 1.08, 0.72), 1.0 - UV.y);
	ROUGHNESS = 0.85;
}
"""
	var sm := ShaderMaterial.new()
	sm.shader = sh
	sm.set_shader_parameter("grass_tex", grass_tex)
	qm.material = sm
	var rng := RandomNumberGenerator.new()
	rng.seed = 20261216
	# Spawn in world is (0, 4.9, -300); terrain node is at (-3788.5, 0, -835) -> local (3788.5, 535.0)
	var center := Vector2(-position.x, -300.0 - position.z)
	var xforms: Array[Transform3D] = []
	for _i in 900:
		var ang := rng.randf() * TAU
		var rad := sqrt(rng.randf()) * 72.0
		var lx := center.x + cos(ang) * rad
		var lz := center.y + sin(ang) * rad
		var px := clampi(int((lx + W * 0.5) / W * float(img.get_width() - 1)), 0, img.get_width() - 1)
		var pz := clampi(int((lz + D * 0.5) / D * float(img.get_height() - 1)), 0, img.get_height() - 1)
		var h := lerpf(H_MIN, H_MAX, img.get_pixel(px, pz).r) * HEIGHT_SCALE
		if h < 0.9:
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
