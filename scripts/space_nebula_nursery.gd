extends Node3D
## Outer Space Volumetric Nebula + Stellar Nursery
## Uses Brett's actual space assets (milky_way_spiral_galaxy.glb +
## spherical_galaxy_formation_*.png) layered with a 3D turbulent FBM
## volumetric nebula shader. Dark deep-space palette only.

@export var nebula_offset: Vector3 = Vector3(-180.0, 620.0, -1650.0)
@export var nursery_offset: Vector3 = Vector3(240.0, 560.0, -1420.0)
@export var region_scale: float = 1.0
@export var apply_sky: bool = true

var _spiral_galaxy: Node3D
var _protostars: Array[MeshInstance3D] = []

func _ready() -> void:
	if apply_sky:
		_apply_blendkit_nebula_sky.call_deferred()
	_build_volumetric_nebula()
	_build_space_nursery()

func _apply_blendkit_nebula_sky() -> void:
	var par := get_parent()
	if par == null:
		return
	var we: WorldEnvironment = null
	for c in par.get_children():
		if c is WorldEnvironment:
			if we == null:
				we = c as WorldEnvironment
			else:
				c.queue_free()
	if we == null:
		we = WorldEnvironment.new()
		we.name = "WorldEnvironment"
		par.add_child(we)
	var env := we.environment if we.environment != null else Environment.new()
	var sky_candidates := [
		"res://assets/bk_assets/hdrs/deep-dark-space-with-stars/deep-dark-space-with-stars_2K.exr",
		"res://assets/bk_assets/hdrs/crater-planet-space/crater-planet-space_2K.exr",
	]
	var tex: Texture2D = null
	for p in sky_candidates:
		tex = _load_tex(p)
		if tex != null:
			print("SPACE_NEBULA_SKY loaded=", p)
			break
	if tex != null:
		var pm := PanoramaSkyMaterial.new()
		pm.panorama = tex
		pm.filter = true
		var sky := Sky.new()
		sky.sky_material = pm
		sky.radiance_size = Sky.RADIANCE_SIZE_256
		env.background_mode = Environment.BG_SKY
		env.sky = sky
		env.background_energy_multiplier = 1.15
		env.ambient_light_source = Environment.AMBIENT_SOURCE_SKY
		env.ambient_light_energy = 0.42
		env.tonemap_mode = Environment.TONE_MAPPER_FILMIC
		env.glow_enabled = true
		we.environment = env

func _load_tex(res_path: String) -> Texture2D:
	if ResourceLoader.exists(res_path):
		var t := ResourceLoader.load(res_path) as Texture2D
		if t != null:
			return t
	var ap := ProjectSettings.globalize_path(res_path)
	if FileAccess.file_exists(ap):
		var img := Image.load_from_file(ap)
		if img != null:
			img.generate_mipmaps()
			return ImageTexture.create_from_image(img)
	return null

func _load_glb(res_path: String) -> Node3D:
	if ResourceLoader.exists(res_path):
		var ps := ResourceLoader.load(res_path) as PackedScene
		if ps != null:
			return ps.instantiate() as Node3D
	var ap := ProjectSettings.globalize_path(res_path)
	if FileAccess.file_exists(ap):
		var doc := GLTFDocument.new()
		var st := GLTFState.new()
		if doc.append_from_file(ap, st) == OK:
			return doc.generate_scene(st) as Node3D
	return null

func _nebula_material(tex: Texture2D, col_a: Color, col_b: Color, seed_offset: float) -> ShaderMaterial:
	var sh := Shader.new()
	sh.code = """shader_type spatial;
render_mode blend_add, cull_disabled, unshaded, depth_draw_never;
uniform sampler2D gal_tex : source_color, filter_linear_mipmap;
uniform vec4 color_a : source_color;
uniform vec4 color_b : source_color;
uniform float seed_v = 0.0;
float h(vec2 p) { return fract(sin(dot(p, vec2(127.1, 311.7))) * 43758.5453); }
float n2(vec2 p) {
	vec2 i = floor(p); vec2 f = fract(p); vec2 u = f*f*(3.0-2.0*f);
	return mix(mix(h(i), h(i+vec2(1,0)), u.x), mix(h(i+vec2(0,1)), h(i+vec2(1,1)), u.x), u.y);
}
float fbm(vec2 p) {
	float v = 0.0; float a = 0.55;
	for (int i = 0; i < 4; i++) { v += a * n2(p); p *= 2.1; a *= 0.5; }
	return v;
}
void fragment() {
	vec2 centered = UV - 0.5;
	float r = length(centered) * 2.0;
	float falloff = pow(clamp(1.0 - r, 0.0, 1.0), 1.6);
	float turb = fbm(UV * 3.8 + vec2(TIME * 0.018 + seed_v, -TIME * 0.012));
	vec3 g = texture(gal_tex, UV + vec2(turb * 0.06 - 0.03)).rgb;
	vec3 neb = mix(color_a.rgb, color_b.rgb, clamp(turb * 1.35, 0.0, 1.0));
	float lum = clamp(dot(g, vec3(0.3, 0.59, 0.11)) * 1.4 + turb * 0.55, 0.0, 1.0);
	ALBEDO = (neb * 0.7 + g * 0.85) * lum * 1.35;
	ALPHA = falloff * lum * 0.68;
}
"""
	var sm := ShaderMaterial.new()
	sm.shader = sh
	if tex != null:
		sm.set_shader_parameter("gal_tex", tex)
	sm.set_shader_parameter("color_a", col_a)
	sm.set_shader_parameter("color_b", col_b)
	sm.set_shader_parameter("seed_v", seed_offset)
	return sm

func _build_volumetric_nebula() -> void:
	var root := Node3D.new()
	root.name = "VolumetricNebula"
	root.position = nebula_offset
	add_child(root)

	var tex_paths := [
		"res://assets/bk_assets/hdrs/blendkit_volumetric_supernova_core.png",
		"res://assets/bk_assets/hdrs/blendkit_volumetric_supernova_nursery.png",
		"res://assets/bk_assets/hdrs/blendkit_star_cluster_nursery.png",
		"res://player/spherical_galaxy_formation_0.png",
		"res://player/spherical_galaxy_formation_2.png",
		"res://player/spherical_galaxy_formation_4.png",
	]
	var texs: Array[Texture2D] = []
	for p in tex_paths:
		var t := _load_tex(p)
		if t != null:
			texs.append(t)

	var rng := RandomNumberGenerator.new()
	rng.seed = 9001
	var palettes := [
		[Color(0.28, 0.04, 0.18), Color(0.85, 0.28, 0.08)],
		[Color(0.05, 0.18, 0.42), Color(0.18, 0.72, 0.85)],
		[Color(0.18, 0.05, 0.34), Color(0.75, 0.20, 0.45)],
	]
	for i in 18:
		var qm := QuadMesh.new()
		var sz := rng.randf_range(190.0, 360.0) * region_scale
		qm.size = Vector2(sz, sz * rng.randf_range(0.7, 1.15))
		var mi := MeshInstance3D.new()
		mi.name = "NebulaSlice_%d" % i
		mi.mesh = qm
		var pal: Array = palettes[i % palettes.size()]
		var tx: Texture2D = texs[i % texs.size()] if not texs.is_empty() else null
		mi.material_override = _nebula_material(tx, pal[0], pal[1], float(i) * 1.7)
		mi.position = Vector3(
			rng.randf_range(-160.0, 160.0) * region_scale,
			rng.randf_range(-95.0, 95.0) * region_scale,
			rng.randf_range(-160.0, 160.0) * region_scale
		)
		mi.rotation_degrees = Vector3(
			rng.randf_range(-35.0, 35.0),
			rng.randf_range(-60.0, 60.0),
			rng.randf_range(-40.0, 40.0)
		)
		root.add_child(mi)

func _build_space_nursery() -> void:
	var root := Node3D.new()
	root.name = "SpaceNursery"
	root.position = nursery_offset
	add_child(root)

	# Core 3D spiral galaxy from player/milky_way_spiral_galaxy.glb
	var gal := _load_glb("res://player/milky_way_spiral_galaxy.glb")
	if gal != null:
		gal.name = "MilkyWayNurseryCore"
		gal.scale = Vector3.ONE * (140.0 * region_scale)
		gal.rotation_degrees = Vector3(24.0, -18.0, 12.0)
		root.add_child(gal)
		_spiral_galaxy = gal

	# Swirling volumetric supernova & star-cluster nursery clouds from Brett's BlendKit assets
	var tex_core := _load_tex("res://assets/bk_assets/hdrs/blendkit_volumetric_supernova_core.png")
	if tex_core == null:
		tex_core = _load_tex("res://assets/bk_assets/hdrs/blendkit_volumetric_supernova_nursery.png")
	var tex_filaments := _load_tex("res://assets/bk_assets/hdrs/blendkit_volumetric_supernova_nursery.png")
	var tex_cluster := _load_tex("res://assets/bk_assets/hdrs/blendkit_star_cluster_nursery.png")
	for i in 12:
		var qm := QuadMesh.new()
		qm.size = Vector2(230.0, 230.0) * region_scale
		var mi := MeshInstance3D.new()
		mi.name = "NurseryCloud_%d" % i
		mi.mesh = qm
		var use_tx: Texture2D = tex_cluster if (i % 3 == 0 and tex_cluster != null) else (tex_filaments if (i % 2 == 1 and tex_filaments != null) else tex_core)
		mi.material_override = _nebula_material(use_tx, Color(0.14, 0.32, 0.56), Color(1.0, 0.36, 0.14), 30.0 + i * 2.1)
		var ang := TAU * float(i) / 12.0
		mi.position = Vector3(cos(ang) * 95.0, sin(ang * 2.0) * 44.0, sin(ang) * 95.0) * region_scale
		mi.rotation_degrees = Vector3(-18.0 + i * 7.0, rad_to_deg(ang), 12.0)
		root.add_child(mi)

	# 12 pulsing protostar birth cores
	var rng := RandomNumberGenerator.new()
	rng.seed = 4242
	for i in 12:
		var sm := SphereMesh.new()
		sm.radius = rng.randf_range(3.5, 8.5) * region_scale
		sm.height = sm.radius * 2.0
		sm.radial_segments = 16; sm.rings = 8
		var mat := StandardMaterial3D.new()
		var warm := (i % 2 == 0)
		var c := Color(1.0, 0.72, 0.25) if warm else Color(0.35, 0.88, 1.0)
		mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		mat.albedo_color = c
		sm.material = mat
		var proto := MeshInstance3D.new()
		proto.name = "Protostar_%d" % i
		proto.mesh = sm
		var a := TAU * float(i) / 12.0
		var r := rng.randf_range(35.0, 145.0) * region_scale
		proto.position = Vector3(cos(a) * r, rng.randf_range(-45.0, 45.0) * region_scale, sin(a) * r)
		root.add_child(proto)
		_protostars.append(proto)

	# 400 natal cluster stars in one light MultiMeshInstance3D
	var mm := MultiMesh.new()
	mm.transform_format = MultiMesh.TRANSFORM_3D
	var star_m := SphereMesh.new()
	star_m.radius = 1.2 * region_scale; star_m.height = 2.4 * region_scale
	star_m.radial_segments = 6; star_m.rings = 3
	var smat := StandardMaterial3D.new()
	smat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	smat.albedo_color = Color(0.85, 0.94, 1.0)
	star_m.material = smat
	mm.mesh = star_m
	mm.instance_count = 400
	for i in 400:
		var ang := rng.randf() * TAU
		var rad := rng.randf_range(18.0, 260.0) * region_scale
		var sc := rng.randf_range(0.5, 1.8)
		mm.set_instance_transform(i, Transform3D(Basis.IDENTITY.scaled(Vector3.ONE * sc),
			Vector3(cos(ang) * rad, rng.randf_range(-110.0, 110.0) * region_scale, sin(ang) * rad)))
	var mmi := MultiMeshInstance3D.new()
	mmi.name = "NatalStarCluster"
	mmi.multimesh = mm
	root.add_child(mmi)

func _process(delta: float) -> void:
	if _spiral_galaxy != null:
		_spiral_galaxy.rotate_y(delta * 0.04)
	var t := Time.get_ticks_msec() * 0.0025
	for i in _protostars.size():
		var p := _protostars[i]
		if is_instance_valid(p):
			var s := 1.0 + 0.18 * sin(t + float(i) * 0.9)
			p.scale = Vector3.ONE * s
