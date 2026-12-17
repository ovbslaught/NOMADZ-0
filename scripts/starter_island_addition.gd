@tool
extends Node3D
# Starter island addition, 2026-12-12. Giant 80s-fantasy floating
# island/mountain around the existing 120 m terrain: deep ocean below,
# deep space above (existing star_environment stays the sky), lagoon/pool
# resort, DJ booth, arcade + platform area. Brett's existing hub textures
# only, light Forward+ (no volumetrics, one MultiMesh, bounded nodes,
# no extra lights). Generated children are unowned: @tool preview in the
# editor, nothing baked into the .tscn. Spawn/obstacles at centre untouched.
# Flight/gliding/devices NOT wired (Brett: later). DJ audio NOT loaded.

const P := preload("res://scripts/proc_primitives.gd")

# Brett 2026-12-13 02:52 EST: random heightmap floor/terrain. Deterministic
# seed, exposed here: same island every boot until Brett reseeds it.
@export var terrain_seed: int = 1337
var _noise: FastNoiseLite
var _detail: FastNoiseLite
var _skull_tris := 0

var stats := {}
var _arcade_machines: Array = []
var rl_agents: Array = []
var _cab_prompt_layer: CanvasLayer
var _cab_prompt_lbl: Label
var _nearest_cab: Dictionary = {}

const ISLAND_GLB := "res://assets/GLB/island.glb"
const RL_AGENT_SCRIPT := preload("res://scripts/arcade_agent.gd")

func _ready() -> void:
	P.clear_generated(self)
	_arcade_machines.clear()
	rl_agents.clear()
	var g := P.gen(self, "StarterAddition")
	var real_island_ok := _load_real_island_glb(g)
	if not real_island_ok:
		_terrain(g)
		_underside(g)
		_mountain(g)
		_skull_mountain(g)
		_scatter(g)
	_ocean_and_abyss(g)
	_dj_booth(g)
	_arcade(g)
	_spawn_rl_agents(g)
	_platforms(g)
	_cove_submersible(g)
	if not Engine.is_editor_hint():
		_init_cabinet_prompt()
	stats["real_island_glb"] = real_island_ok
	stats["rl_agents"] = rl_agents.size()
	stats["rl_directive"] = "LIVE / SURVIVE"
	stats["buildings"] = 0
	stats["building_tris"] = 0
	stats["unlicensed_city"] = false
	stats["character_roster"] = ["Sol_FORGE7_106j_idle_run", "DragonSuit_CC_BY_Diuis_rig_no_clips", "SciFiRobot_local_no_clips", "DroidSprite_own", "AegisProbeSprite_own"]
	stats["encounter"] = "rpg_map_flash_to_fight_data_only"
	stats["genres"] = ["rpg_overworld", "turn_based_fight", "action_rpg", "metroidvania", "side_scroller", "shmup", "top_down_dungeon", "gauntlet_coop", "isometric_hub", "platformer_3d", "racing", "puzzle", "fighting", "rhythm_dj", "twin_stick", "stealth", "survival", "fishing_lagoon", "space_flight", "submersible"]
	stats["nodes"] = _count(g)

func _load_real_island_glb(g: Node3D) -> bool:
	var inst: Node3D = null
	if ResourceLoader.exists(ISLAND_GLB):
		var ps := ResourceLoader.load(ISLAND_GLB) as PackedScene
		if ps != null:
			inst = ps.instantiate() as Node3D
	if inst == null:
		var ap := ProjectSettings.globalize_path(ISLAND_GLB)
		if FileAccess.file_exists(ap):
			var doc := GLTFDocument.new()
			var st := GLTFState.new()
			if doc.append_from_file(ap, st) == OK:
				inst = doc.generate_scene(st) as Node3D
	if inst == null:
		return false
	inst.name = "RealIslandGLB"
	inst.position = Vector3.ZERO
	g.add_child(inst)
	# Strip Blender-only sky/mist/sea proxy cards; texture untextured Blender procedural meshes; add hero colliders
	var colliders := 0
	var rock_mat := _tex("Texture/T_RockTrim_BaseColor.png", Color(0.54, 0.50, 0.56), Vector3(8, 8, 1))
	var grass_mat := _tex("Texture/grass.jpg", Color(0.72, 0.88, 0.62), Vector3(14, 14, 1))
	var sand_mat := _tex("Texture/sand.jpg", Color(0.95, 0.86, 0.68), Vector3(24, 24, 1))
	var bark_mat := _tex("Texture/T_WoodTrim_BaseColor.png", Color(0.45, 0.36, 0.28), Vector3(4, 4, 1))
	for mi in inst.find_children("*", "MeshInstance3D", true, false):
		var m := mi as MeshInstance3D
		if m == null or m.mesh == null:
			continue
		var nm_l := m.name.to_lower()
		var nl := (m.name + " " + m.mesh.resource_name).to_lower()
		if nm_l in ["sky", "mist", "sea"] or "cube.002" in nl or "plane.004" in nl or "plane.003" in nl:
			m.visible = false
			continue
		if nm_l == "island":
			m.material_override = grass_mat
		elif nm_l == "rocks" or nm_l == "cliff":
			m.material_override = rock_mat
		elif nm_l == "ground":
			m.material_override = sand_mat
		elif nm_l == "roots":
			m.material_override = bark_mat
		if "cliff" in nl or "landscape" in nl or "rocky" in nl or "lighthouse" in nl or "vi_coast" in nl or "tof_apr" in nl or "big rock" in nl or "ground" in nl or nm_l == "island" or nm_l == "rocks" or "cube.001" in nl or "plane.005" in nl:
			m.create_trimesh_collision()
			colliders += 1
	stats["island_glb_colliders"] = colliders
	print("ARCADE_ISLAND real island.glb loaded colliders=", colliders)
	return true

func _ocean_and_abyss(g: Node3D) -> void:
	# Diveable ocean plane surrounding island.glb + deep abyssal seabed (-90 m)
	var water := MeshInstance3D.new()
	water.name = "ArcadeOcean"
	var pm := PlaneMesh.new()
	pm.size = Vector2(3200.0, 3200.0)
	pm.subdivide_width = 32
	pm.subdivide_depth = 32
	water.mesh = pm
	if ResourceLoader.exists("res://shaders/ocean_water.gdshader"):
		var sh := ResourceLoader.load("res://shaders/ocean_water.gdshader") as Shader
		if sh != null:
			var sm := ShaderMaterial.new()
			sm.shader = sh
			water.material_override = sm
		else:
			water.material_override = _water_mat(Color(0.03, 0.24, 0.42), 0.72)
	else:
		water.material_override = _water_mat(Color(0.03, 0.24, 0.42), 0.72)
	water.position = Vector3(0.0, 0.0, 0.0)
	g.add_child(water)

	# Deep abyssal seabed with collision so deep diving has a real glowing seafloor
	var bed := MeshInstance3D.new()
	bed.name = "AbyssalSeabed"
	var bm := PlaneMesh.new()
	bm.size = Vector2(3200.0, 3200.0)
	bed.mesh = bm
	bed.material_override = _tex("Texture/sand.jpg", Color(0.14, 0.22, 0.30), Vector3(80, 80, 1))
	bed.position = Vector3(0.0, -90.0, 0.0)
	g.add_child(bed)
	var sb := StaticBody3D.new(); sb.name = "AbyssalFloorBody"; bed.add_child(sb)
	var cs := CollisionShape3D.new(); var shb := BoxShape3D.new(); shb.size = Vector3(3200.0, 2.0, 3200.0)
	cs.shape = shb; cs.position = Vector3(0.0, -1.0, 0.0); sb.add_child(cs)

func _cove_submersible(g: Node3D) -> void:
	if Engine.is_editor_hint():
		return
	var sub_script := load("res://scripts/nomadz_submersible.gd")
	if sub_script == null:
		return
	var sub := CharacterBody3D.new()
	sub.name = "ArcadeCoveSubmersible"
	sub.set_script(sub_script)
	sub.position = Vector3(48.0, -0.5, 34.0)
	g.add_child(sub)

func _count(n: Node) -> int:
	var c := 1
	for k in n.get_children():
		c += _count(k)
	return c

func _tex(file: String, tint: Color, uv: Vector3 = Vector3.ONE) -> StandardMaterial3D:
	var m := StandardMaterial3D.new()
	m.albedo_color = tint
	m.roughness = 0.9
	m.uv1_scale = uv
	m.texture_filter = BaseMaterial3D.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
	m.albedo_texture = _load_tex_img(file)
	return m

func _load_tex_img(file: String) -> Texture2D:
	for base in ["res://assets/textures/", "res://"]:
		var rp: String = String(base) + file
		if ResourceLoader.exists(rp):
			var t := ResourceLoader.load(rp) as Texture2D
			if t != null:
				return t
		var ap := ProjectSettings.globalize_path(rp)
		if FileAccess.file_exists(ap):
			var img := Image.load_from_file(ap)
			if img != null:
				img.generate_mipmaps()
				return ImageTexture.create_from_image(img)
	return null

func _crt_mat(tex: Texture2D, tint: Color) -> ShaderMaterial:
	var sh := Shader.new()
	sh.code = """shader_type spatial;
render_mode unshaded;
uniform sampler2D art_tex : source_color, filter_linear_mipmap;
uniform vec4 glow_tint : source_color = vec4(1.0);
void fragment() {
	vec3 tex = texture(art_tex, UV).rgb;
	float scan = 0.78 + 0.22 * sin(UV.y * 220.0 + TIME * 4.0);
	float vig = 1.0 - smoothstep(0.35, 0.78, length(UV - 0.5));
	ALBEDO = tex * glow_tint.rgb * scan * (0.65 + 0.65 * vig) * 1.45;
}
"""
	var sm := ShaderMaterial.new()
	sm.shader = sh
	if tex != null:
		sm.set_shader_parameter("art_tex", tex)
	sm.set_shader_parameter("glow_tint", tint)
	return sm

func _water_mat(color: Color, alpha: float) -> StandardMaterial3D:
	var m := StandardMaterial3D.new()
	m.albedo_color = Color(color, alpha)
	m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	m.roughness = 0.15
	m.metallic = 0.1
	m.cull_mode = BaseMaterial3D.CULL_DISABLED
	return m

# Low-poly displaced cone: mountain peaks and the island underside.
func _cone(parent: Node3D, n: String, pos: Vector3, radius: float, height: float,
		material: Material, seed_v: int, rings: int = 7, segs: int = 28) -> MeshInstance3D:
	var rng := RandomNumberGenerator.new()
	rng.seed = seed_v
	var verts := PackedVector3Array()
	var uvs := PackedVector2Array()
	var ring_pts: Array = []
	for r in rings + 1:
		var t := float(r) / rings
		var pts: Array = []
		for s in segs:
			var a := TAU * float(s) / segs
			var wob := 1.0 + 0.22 * sin(a * 3.0 + seed_v) + 0.12 * sin(a * 7.0 + t * 5.0) \
					+ rng.randf_range(-0.06, 0.06)
			var rad: float = radius * pow(1.0 - t, 1.25) * wob if r < rings else 0.0
			pts.append(Vector3(cos(a) * rad, height * t, sin(a) * rad))
		ring_pts.append(pts)
	for r in rings:
		for s in segs:
			var s2 := (s + 1) % segs
			var quad: Array = [ring_pts[r][s], ring_pts[r][s2], ring_pts[r + 1][s2],
					ring_pts[r][s], ring_pts[r + 1][s2], ring_pts[r + 1][s]]
			if height < 0.0:
				quad.reverse()
			for v in quad:
				verts.append(v)
				uvs.append(Vector2(v.x * 0.05, v.y * 0.05))
	var arrays := []
	arrays.resize(Mesh.ARRAY_MAX)
	arrays[Mesh.ARRAY_VERTEX] = verts
	arrays[Mesh.ARRAY_TEX_UV] = uvs
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	for i in verts.size():
		st.set_uv(uvs[i])
		st.add_vertex(verts[i])
	st.generate_normals()
	var mi := MeshInstance3D.new()
	mi.name = n
	mi.mesh = st.commit()
	mi.material_override = material
	mi.position = pos
	parent.add_child(mi)
	stats[n + "_tris"] = verts.size() / 3
	return mi

# Terrain first (Brett 21:54-21:56 EST): existing arcade_planet.gd heightfield
# pattern scaled up, no new system. 360 m across, flat playable centre under
# the existing 120 m scene, rolling ground, walkable north mountainside with
# a carved switchback-ish path, rim falling into space. No castle: structures
# are for the ML agents later if they figure it out. Original 80s fantasy.
const TERRAIN_R := 180.0
func _make_noise() -> void:
	if _noise != null and _noise.seed == terrain_seed:
		return
	_noise = FastNoiseLite.new()
	_noise.seed = terrain_seed
	_noise.noise_type = FastNoiseLite.TYPE_SIMPLEX_SMOOTH
	_noise.frequency = 0.011
	_noise.fractal_type = FastNoiseLite.FRACTAL_FBM
	_noise.fractal_octaves = 5
	_detail = FastNoiseLite.new()
	_detail.seed = terrain_seed + 777
	_detail.noise_type = FastNoiseLite.TYPE_SIMPLEX
	_detail.frequency = 0.055
	_detail.fractal_type = FastNoiseLite.FRACTAL_RIDGED
	_detail.fractal_octaves = 3

func terrain_height(x: float, z: float) -> float:
	_make_noise()
	var r := Vector2(x, z).length()
	var outside := smoothstep(52.0, 88.0, r)
	# Seeded random heightmap: broad FBM rolls + ridged rocky detail,
	# faded out under the flat playable centre/spawn.
	var hills := (_noise.get_noise_2d(x, z) * 10.0 \
		+ _detail.get_noise_2d(x, z) * 2.4) * outside
	var north := smoothstep(35.0, 175.0, -z) * 42.0 * (1.0 - clampf(absf(x) / 190.0, 0.0, 1.0) * 0.45)
	var h := -0.45 + hills + north * outside
	# Carved climbing path north so the mountainside is runnable, not a wall.
	if z < -30.0:
		var px := sin(z * 0.035) * 26.0
		var d := absf(x - px)
		var ramp := -0.45 + smoothstep(30.0, 175.0, -z) * 30.0
		h = lerpf(ramp, h, smoothstep(4.0, 13.0, d))
	return h - 30.0 * smoothstep(164.0, 180.0, r)

func _terrain(g: Node3D) -> void:
	var st := SurfaceTool.new(); st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var n := 120
	var tris := 0
	for j in n:
		for i in n:
			var pts := []
			for q in [Vector2i(i,j), Vector2i(i+1,j), Vector2i(i,j+1), Vector2i(i+1,j), Vector2i(i+1,j+1), Vector2i(i,j+1)]:
				var x := lerpf(-TERRAIN_R, TERRAIN_R, float(q.x)/n)
				var z := lerpf(-TERRAIN_R, TERRAIN_R, float(q.y)/n)
				pts.append(Vector3(x, terrain_height(x,z), z))
			if Vector2(pts[0].x,pts[0].z).length() > TERRAIN_R and Vector2(pts[4].x,pts[4].z).length() > TERRAIN_R: continue
			for v in pts:
				var c := Color(0.45,0.85,0.5)
				if v.y > 24.0: c = Color(1.0,0.55,0.85)
				elif v.y > 10.0: c = Color(0.62,0.42,0.78)
				elif v.y > 3.0: c = Color(0.35,0.65,0.62)
				st.set_color(c); st.set_uv(Vector2(v.x,v.z)*0.08); st.add_vertex(v)
			tris += 2
	st.generate_normals()
	var mi := MeshInstance3D.new(); mi.name = "CosmicTerrain"
	mi.mesh = st.commit()
	var m := _tex("Texture/T_RockTrim_BaseColor.png", Color.WHITE)
	m.vertex_color_use_as_albedo = true
	mi.material_override = m
	g.add_child(mi); mi.create_trimesh_collision()
	stats["terrain_tris"] = tris
	stats["terrain_diameter_m"] = TERRAIN_R * 2.0
	stats["terrain_peak_y"] = snappedf(terrain_height(0.0,-160.0),0.1)
	stats["water"] = false
	stats["castle"] = false
	stats["terrain_seed"] = terrain_seed
	stats["terrain_heightmap"] = "fastnoise_fbm5_ridged3"

func _ocean(g: Node3D) -> void:
	var o := Node3D.new(); o.name = "DeepOcean"; g.add_child(o)
	var plane := MeshInstance3D.new(); plane.name = "OceanSurface"
	var pm := PlaneMesh.new(); pm.size = Vector2(1400, 1400)
	plane.mesh = pm
	plane.material_override = _water_mat(Color(0.01, 0.10, 0.22), 0.92)
	plane.position = Vector3(0, -72, 0)
	o.add_child(plane)
	# Abyss glow far below, readable from the rim without a light.
	P.sphere(o, "AbyssGlow", 60.0, Vector3(0, -150, -120), P.glow(Color(0.0, 0.25, 0.45), 0.7), 16)
	for i in 6:
		var a := TAU * i / 6.0 + 0.4
		_cone(o, "SeaSpire%d" % i, Vector3(cos(a) * 260.0, -74, sin(a) * 260.0),
				22.0, 46.0 + (i % 3) * 14.0, _tex("Texture/T_RockTrim_BaseColor.png", Color(0.35, 0.45, 0.7)), 300 + i, 5, 16)
	stats["ocean_y"] = -72.0

func _underside(g: Node3D) -> void:
	_cone(g, "IslandUnderside", Vector3(0, 1.5, 0), 64.0, -58.0,
			_tex("Texture/T_RockTrim_BaseColor.png", Color(0.5, 0.35, 0.65)), 80, 8, 36)
	# Hanging crystal cluster at the point.
	for i in 7:
		var a := TAU * i / 7.0
		var c := P.cylinder(g, "RootCrystal%d" % i, 0.0, 1.1, 7.0,
				Vector3(cos(a) * 4.0, -56, sin(a) * 4.0), P.glow(Color(0.2, 0.9, 1.0), 1.4))
		c.rotation.z = cos(a) * 0.35
		c.rotation.x = -sin(a) * 0.35

func _mountain(g: Node3D) -> void:
	var m := Node3D.new(); m.name = "FantasyMountain"; g.add_child(m)
	var rock := _tex("Texture/T_RockTrim_BaseColor.png", Color(0.62, 0.38, 0.72))
	_cone(m, "MainPeak", Vector3(-6, -2, -108), 58.0, 92.0, rock, 1984, 9, 36)
	_cone(m, "WestPeak", Vector3(-62, -2, -88), 34.0, 58.0, rock, 1985, 7, 28)
	_cone(m, "EastPeak", Vector3(52, -2, -92), 38.0, 66.0, rock, 1986, 7, 28)
	_cone(m, "MountainUnderside", Vector3(-6, 0, -100), 70.0, -52.0,
			_tex("Texture/T_RockTrim_BaseColor.png", Color(0.45, 0.3, 0.6)), 1987, 7, 28)
	# 80s cover-art caps and a ring gate on the main peak. No flight wiring.
	P.cylinder(m, "PeakCap", 0.0, 7.0, 16.0, Vector3(-6, 82, -108), P.glow(Color(1.0, 0.35, 0.75), 0.9))
	var gate := MeshInstance3D.new(); gate.name = "SkyRing"
	var torus := TorusMesh.new(); torus.inner_radius = 9.0; torus.outer_radius = 10.2
	torus.rings = 32; torus.ring_segments = 8
	gate.mesh = torus
	gate.material_override = P.glow(Color(0.2, 0.95, 1.0), 1.6)
	gate.position = Vector3(-6, 102, -108)
	m.add_child(gate)
	for i in 9:
		var a := -0.9 + i * 0.22
		P.cylinder(m, "SlopeCrystal%d" % i, 0.0, 0.9, 5.0 + (i % 3) * 2.0,
				Vector3(-6 + sin(a) * 44.0, 10.0 + (i % 4) * 6.0, -108 + cos(a) * 40.0),
				P.glow(Color(1.0, 0.3, 0.85) if i % 2 else Color(0.2, 0.9, 1.0), 1.3))
	stats["peak_height"] = 92.0
	_volcano(m)

# Brett 2026-12-13 00:41 EST: island with a volcano in the middle of space.
# Crater + lava on the existing main peak, surreal pink waterfalls off the
# rim (scrolling alpha shader, water reads real against pixel ground),
# soft smoke puffs. Original, existing textures/primitives only.
func _volcano(m: Node3D) -> void:
	var v := Node3D.new(); v.name = "Volcano"; m.add_child(v)
	var rim := MeshInstance3D.new(); rim.name = "CraterRim"
	var tm := TorusMesh.new(); tm.inner_radius = 8.0; tm.outer_radius = 13.0
	tm.rings = 36; tm.ring_segments = 8
	rim.mesh = tm
	rim.material_override = _tex("Texture/T_RockTrim_BaseColor.png", Color(0.35, 0.2, 0.4))
	rim.position = Vector3(-6, 88, -108)
	v.add_child(rim)
	P.cylinder(v, "LavaLake", 8.5, 8.5, 0.6, Vector3(-6, 87.5, -108),
			P.glow(Color(1.0, 0.32, 0.08), 2.2))
	# Lava rivulets down the south face.
	for i in 5:
		var a := -0.7 + i * 0.35
		var r = P.box(v, "LavaFlow%d" % i, Vector3(1.4, 34.0, 0.3),
				Vector3(-6 + sin(a) * 26.0, 68.0, -108 + cos(a) * 24.0),
				P.glow(Color(1.0, 0.4, 0.1), 1.6))
		r.rotation.x = 0.55; r.rotation.y = a
	# Pink waterfalls: scrolling shader, surreal color, real-water shine.
	var sh := Shader.new()
	sh.code = "shader_type spatial;\nrender_mode blend_mix, depth_draw_always, cull_disabled, specular_schlick_ggx;\nvoid fragment(){\n float s = sin((UV.x*40.0)+sin(UV.y*18.0-TIME*2.2)*2.0)*0.5+0.5;\n float f = fract(UV.y*3.0+TIME*0.55+s*0.15);\n ALBEDO = mix(vec3(1.0,0.25,0.65), vec3(1.0,0.75,0.9), f);\n ALPHA = 0.55+0.35*s;\n ROUGHNESS = 0.08; SPECULAR = 1.0;\n EMISSION = vec3(0.9,0.15,0.5)*0.35;\n}\n"
	var sm := ShaderMaterial.new(); sm.shader = sh
	for i in 3:
		var a := 0.9 + i * 1.1
		var w := MeshInstance3D.new(); w.name = "PinkWaterfall%d" % i
		var pm := PlaneMesh.new(); pm.size = Vector2(4.5, 62.0)
		pm.orientation = PlaneMesh.FACE_Z
		w.mesh = pm; w.material_override = sm
		w.position = Vector3(-6 + sin(a) * 48.0, 48.0, -108 + cos(a) * 44.0)
		w.rotation.y = a
		v.add_child(w)
	# Real-feeling smoke: soft alpha puffs rising from the crater.
	var smoke := StandardMaterial3D.new()
	smoke.albedo_color = Color(0.75, 0.7, 0.8, 0.32)
	smoke.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	smoke.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	for i in 10:
		P.sphere(v, "Smoke%d" % i, 3.0 + i * 0.9,
				Vector3(-6 + sin(i * 1.7) * 4.0 + i * 1.2, 96.0 + i * 5.0, -108 + cos(i * 2.3) * 3.0),
				smoke, 12)
	stats["volcano"] = true
	stats["pink_waterfalls"] = 3
	stats["volcano_in_space"] = true

# Original procedural skull mountain (Brett 2026-12-13 02:52 EST). No usable
# licensed skull mesh was in hand, so this is mesh math: displaced cranium,
# brow, dark eye sockets with glow, nasal cavity, cheekbones, teeth, jaw.
# Beside the volcano, face turned to spawn, gray rock.
func _ellipsoid(parent: Node3D, n: String, pos: Vector3, radii: Vector3,
		material: Material, cranium: bool = false, segs: int = 32, rings: int = 20) -> MeshInstance3D:
	var st := SurfaceTool.new(); st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var pts: Array = []
	for j in rings + 1:
		var phi := PI * float(j) / rings
		var row: Array = []
		for i in segs:
			var a := TAU * float(i) / segs
			var d := Vector3(sin(phi) * cos(a), cos(phi), sin(phi) * sin(a))
			var wob := 1.0 + 0.035 * sin(a * 5.0 + phi * 7.0) + 0.025 * sin(a * 11.0 - phi * 4.0)
			var v := Vector3(d.x * radii.x, d.y * radii.y, d.z * radii.z) * wob
			if cranium:
				var low := clampf(-d.y, 0.0, 1.0)
				v.x *= 1.0 - 0.30 * low * low
				if d.z > 0.0:
					v.z *= 1.0 - 0.16 * low
				v.y -= 2.0 * low * absf(d.x)
			row.append(v)
		pts.append(row)
	var tris := 0
	for j in rings:
		for i in segs:
			var i2 := (i + 1) % segs
			for v in [pts[j][i], pts[j + 1][i], pts[j][i2], pts[j][i2], pts[j + 1][i], pts[j + 1][i2]]:
				st.set_uv(Vector2(v.x * 0.06, v.y * 0.06)); st.add_vertex(v)
			tris += 2
	st.generate_normals()
	var mi := MeshInstance3D.new(); mi.name = n; mi.mesh = st.commit()
	mi.material_override = material; mi.position = pos; parent.add_child(mi)
	_skull_tris += tris
	return mi

func _skull_mountain(g: Node3D) -> void:
	var s := Node3D.new(); s.name = "SkullMountain"; g.add_child(s)
	var at := Vector2(100.0, -58.0)
	var base_y := terrain_height(at.x, at.y) - 3.0
	s.position = Vector3(at.x, base_y, at.y)
	s.rotation.y = atan2(-at.x, -at.y)
	s.scale = Vector3.ONE * 1.3
	var gray := _tex("Texture/T_RockTrim_BaseColor.png", Color(0.72, 0.72, 0.76), Vector3(3, 3, 1))
	var dark := P.mat(Color(0.015, 0.01, 0.03), 1.0)
	var bone := _tex("Texture/T_RockTrim_BaseColor.png", Color(0.88, 0.86, 0.80), Vector3(2, 2, 1))
	_cone(s, "SkullPlinth", Vector3(0, 0, -4), 36.0, 20.0, gray, 666, 7, 32)
	_skull_tris += int(stats["SkullPlinth_tris"])
	_ellipsoid(s, "Cranium", Vector3(0, 38, 0), Vector3(21, 20, 18), gray, true, 40, 26)
	_ellipsoid(s, "BrowRidge", Vector3(0, 40, 14), Vector3(17, 4.0, 5.0), gray, false, 28, 14)
	_ellipsoid(s, "Maxilla", Vector3(0, 21, 11), Vector3(11.5, 8.0, 8.5), gray, false, 28, 18)
	for sx in [-1.0, 1.0]:
		var side := "L" if sx < 0.0 else "R"
		_ellipsoid(s, "EyeSocket" + side, Vector3(sx * 8.8, 33, 15.2), Vector3(5.6, 6.4, 3.2), dark, false, 24, 16)
		P.sphere(s, "EyeGlow" + side, 1.25, Vector3(sx * 8.8, 33, 17.8), P.glow(Color(0.2, 0.95, 1.0), 2.4), 12)
		_ellipsoid(s, "Cheekbone" + side, Vector3(sx * 13.5, 26, 11), Vector3(6.5, 3.6, 5.0), gray, false, 20, 12)
		var ramus = P.box(s, "JawRamus" + side, Vector3(3.2, 17.0, 5.0), Vector3(sx * 11.5, 13, 5), gray)
		ramus.rotation.x = -0.22; ramus.rotation.z = sx * 0.10
		_skull_tris += 12
	_ellipsoid(s, "NasalCavity", Vector3(0, 26.5, 17.0), Vector3(2.8, 5.6, 2.6), dark, false, 20, 14)
	_ellipsoid(s, "MouthDark", Vector3(0, 15.5, 14.5), Vector3(10.0, 4.2, 3.0), dark, false, 20, 12)
	for i in 9:
		var t := (float(i) - 4.0) / 4.0
		var h := 5.2 - absf(t) * 1.4 + (1.6 if i in [1, 7] else 0.0)
		var tooth = P.box(s, "UpperTooth%d" % i, Vector3(1.7, h, 1.5),
				Vector3(t * 9.0, 17.5 - h * 0.5, 17.2 - absf(t) * 2.4), bone)
		tooth.rotation.y = -t * 0.35
		_skull_tris += 12
	_ellipsoid(s, "Chin", Vector3(0, 7.5, 11), Vector3(10.5, 4.5, 6.5), gray, false, 24, 14)
	for i in 7:
		var t := (float(i) - 3.0) / 3.0
		P.box(s, "LowerTooth%d" % i, Vector3(1.5, 3.2, 1.3),
				Vector3(t * 7.5, 11.5, 15.8 - absf(t) * 2.0), bone)
		_skull_tris += 12
	for i in 4:
		var crack = P.box(s, "CraniumCrack%d" % i, Vector3(0.45, 8.0 - i, 0.35),
				Vector3(-7.0 + i * 4.5, 50.0 - i * 1.5, 14.5 - i * 0.8), dark)
		crack.rotation.z = 0.5 - i * 0.3; crack.rotation.x = -0.35
		_skull_tris += 12
	for i in 7:
		var a := -1.2 + i * 0.4
		_cone(s, "SkullSpike%d" % i, Vector3(sin(a) * 30.0, 2.0, -8.0 - cos(a) * 12.0),
				3.2, 13.0 + (i % 3) * 5.0, gray, 700 + i, 4, 10)
		_skull_tris += int(stats["SkullSpike%d_tris" % i])
	var body := StaticBody3D.new(); body.name = "SkullCollision"; s.add_child(body)
	var cs := CollisionShape3D.new(); var cyl := CylinderShape3D.new()
	cyl.radius = 19.0; cyl.height = 52.0; cs.shape = cyl; cs.position = Vector3(0, 26, 0)
	body.add_child(cs)
	stats["skull_mountain"] = true
	stats["skull_tris"] = _skull_tris
	stats["skull_height_m"] = 75.4
	stats["skull_at"] = Vector3(at.x, base_y, at.y)
	stats["skull_beside_volcano"] = true

func _space(g: Node3D) -> void:
	var s := Node3D.new(); s.name = "DeepSpace"; g.add_child(s)
	# One MultiMesh of near stars above; the sky shader carries the rest.
	var mm := MultiMesh.new()
	mm.transform_format = MultiMesh.TRANSFORM_3D
	var sm := SphereMesh.new(); sm.radius = 0.7; sm.height = 1.4
	sm.radial_segments = 6; sm.rings = 3
	sm.material = P.glow(Color(0.85, 0.92, 1.0), 2.0)
	mm.mesh = sm
	mm.instance_count = 350
	var rng := RandomNumberGenerator.new(); rng.seed = 13
	for i in 350:
		var a := rng.randf() * TAU
		var d := rng.randf_range(220.0, 520.0)
		mm.set_instance_transform(i, Transform3D(Basis.IDENTITY.scaled(
				Vector3.ONE * rng.randf_range(0.6, 2.2)),
				Vector3(cos(a) * d, rng.randf_range(60.0, 340.0), sin(a) * d)))
	var mmi := MultiMeshInstance3D.new(); mmi.name = "NearStars"; mmi.multimesh = mm
	s.add_child(mmi)
	P.sphere(s, "RedWorld", 34.0, Vector3(-330, 150, -380), _tex("Texture/T_RockTrim_BaseColor.png", Color(1.0, 0.35, 0.4), Vector3(4, 2, 1)), 24)
	P.sphere(s, "Moon", 16.0, Vector3(300, 190, -320), _tex("Texture/T_RockTrim_BaseColor.png", Color(0.8, 0.85, 1.0), Vector3(3, 2, 1)), 24)
	stats["stars"] = 350

func _deck(g: Node3D, n: String, pos: Vector3, size: Vector3) -> Node3D:
	var d := Node3D.new(); d.name = n; d.position = pos; g.add_child(d)
	P.box(d, "Deck", size, Vector3.ZERO, _tex("Texture/T_WoodTrim_BaseColor.png", Color(1, 1, 1), Vector3(6, 1, 6)), true)
	for sx in [-1.0, 1.0]:
		for sz in [-1.0, 1.0]:
			P.cylinder(d, "Post", 0.25, 0.25, 4.0,
					Vector3(sx * (size.x / 2.0 - 0.6), -2.0, sz * (size.z / 2.0 - 0.6)),
					_tex("Texture/T_WoodTrim_BaseColor.png", Color(0.7, 0.6, 0.6)))
	return d

func _lagoon(g: Node3D) -> void:
	var d := _deck(g, "LagoonResort", Vector3(-36, 3.4, 22), Vector3(26, 0.5, 20))
	var basin := P.cylinder(d, "LagoonBasin", 8.0, 7.0, 1.0, Vector3(-3, 0.5, 0),
			_tex("Texture/T_RockTrim_BaseColor.png", Color(0.6, 0.7, 0.9)))
	basin.scale.z = 0.75
	var water := P.cylinder(d, "LagoonWater", 7.4, 7.4, 0.15, Vector3(-3, 1.02, 0),
			_water_mat(Color(0.05, 0.65, 0.85), 0.78))
	water.scale.z = 0.75
	for i in 5:
		var a := i * 1.25
		P.sphere(d, "RimRock%d" % i, 1.0 + (i % 2) * 0.5,
				Vector3(-3 + cos(a) * 8.2, 0.8, sin(a) * 6.2), _tex("Texture/T_RockTrim_BaseColor.png", Color(0.8, 0.7, 0.95)), 10)
	for i in 4:
		P.box(d, "Lounger%d" % i, Vector3(0.8, 0.25, 2.0), Vector3(6.5 + (i % 2) * 2.2, 0.45, -5.0 + (i / 2) * 5.0),
				_tex("Texture/T_Plaster_BaseColor.png", Color(1.0, 0.6, 0.85)), true)
	P.label(d, "LAGOON", Vector3(-3, 4.2, 0), Color(0.3, 0.95, 1.0), 72)

func _dj_booth(g: Node3D) -> void:
	# Same shape as the proven arcade_island.gd booth. Stems reference only:
	# no audio loaded, no mixer wiring, agents_make_music stays false.
	var d := Node3D.new(); d.name = "DJBooth"; d.position = Vector3(10.0, 3.05, 22.0); g.add_child(d)
	P.box(d, "Booth", Vector3(3.2, 1.1, 1.0), Vector3(0, 0.55, 0), _tex("Texture/T_WoodTrim_BaseColor.png", Color(0.8, 0.7, 1.0), Vector3(2, 1, 1)), true)
	P.box(d, "Mixer", Vector3(0.9, 0.12, 0.7), Vector3(0, 1.16, 0), P.glow(Color(0.15, 0.9, 1.0), 1.2))
	for sx in [-1.0, 1.0]:
		P.cylinder(d, "Deck", 0.42, 0.42, 0.08, Vector3(sx * 1.0, 1.14, 0), P.mat(Color(0.05, 0.05, 0.08), 0.3))
		P.box(d, "Speaker", Vector3(0.7, 1.6, 0.6), Vector3(sx * 2.2, 0.8, -0.3), P.mat(Color(0.1, 0.08, 0.2)), true)
	P.label(d, "DJ BOOTH", Vector3(0, 2.6, 0), Color(0.3, 0.95, 1.0), 72)
	stats["audio_loaded"] = false

func _arcade(g: Node3D) -> void:
	var d := _deck(g, "ArcadeArea", Vector3(24.0, 2.8, 16.0), Vector3(26, 0.5, 18))
	var trim_dark := P.mat(Color(0.05, 0.05, 0.09), 0.35)
	var specs := [
		["COSMIC KEY", "bg_island_cosmic_key.png", "sign_cosmic_key_poster.png", Color(0.25, 0.9, 1.0), "atari2600"],
		["STARFORGE", "bg_spiral_starforge.png", "wall_starforge_ember_tile.png", Color(1.0, 0.5, 0.25), "nes"],
		["FRITZ CORE", "bg_fritz_cosmic_glow.png", "water_fritz_glow_tile.png", Color(0.3, 1.0, 0.75), "snes"],
		["NORFOLK NET", "bg_norfolk_nomadz_diagram.png", "sign_nomadz_architecture.png", Color(0.45, 0.8, 1.0), "gba"],
		["GOTHICVANIA", "gothicvania-background.png", "gothicvania-tileset.png", Color(0.95, 0.35, 0.55), "genesis"],
		["GLITCH CAVERN", "glitch-cavern-bg1.png", "glitch-cavern-sky.png", Color(0.75, 0.4, 1.0), "n64"],
		["CYBER DECAY", "nomadz-cyber-decay-tileset.png", "nomadz-skyline.png", Color(0.2, 0.95, 0.5), "psx"],
		["CANTINA PINBALL", "cantina_pinball_atlas.png", "wall_bytez_tech_tile.png", Color(1.0, 0.8, 0.2), "mame"],
	]
	for i in specs.size():
		var sp: Array = specs[i]
		var cname := String(sp[0])
		var scr_tex := _load_tex_img(String(sp[1]))
		var side_tex := _load_tex_img(String(sp[2]))
		var accent: Color = sp[3]
		var sys_key := String(sp[4])
		var side_mat := StandardMaterial3D.new()
		side_mat.albedo_texture = side_tex if side_tex != null else scr_tex
		side_mat.roughness = 0.6
		var c := Node3D.new(); c.name = "Cabinet_" + cname.replace(" ", "_")
		c.position = Vector3(-9.5 + (i % 4) * 6.3, 0.25, -4.8 + (i / 4) * 9.6)
		c.rotation.y = 0.0 if i < 4 else PI
		d.add_child(c)
		# Lower pedestal & coin door
		P.box(c, "Base", Vector3(1.26, 1.05, 0.95), Vector3(0, 0.525, 0), side_mat, true)
		P.box(c, "CoinDoor", Vector3(0.56, 0.48, 0.06), Vector3(0, 0.45, 0.49), trim_dark)
		P.box(c, "CoinSlotGlow", Vector3(0.16, 0.10, 0.07), Vector3(0, 0.52, 0.50), P.glow(accent, 1.8))
		# Protruding control deck + joystick + arcade buttons
		P.box(c, "ControlDeck", Vector3(1.32, 0.14, 0.52), Vector3(0, 1.08, 0.52), trim_dark, true)
		P.cylinder(c, "StickShaft", 0.02, 0.02, 0.14, Vector3(-0.28, 1.20, 0.55), trim_dark)
		P.sphere(c, "StickBall", 0.055, Vector3(-0.28, 1.28, 0.55), P.glow(accent, 1.6), 10)
		for b in 3:
			P.cylinder(c, "Btn%d" % b, 0.035, 0.035, 0.04, Vector3(0.05 + b * 0.13, 1.16, 0.55),
					P.glow(Color.from_hsv(float(b) * 0.28, 0.9, 1.0), 1.5))
		# Upper CRT housing + angled CRT retro-art screen + backlit marquee
		P.box(c, "UpperHousing", Vector3(1.26, 1.22, 0.78), Vector3(0, 1.72, -0.06), side_mat)
		var scr := MeshInstance3D.new(); scr.name = "CRTScreen"
		var qm := QuadMesh.new(); qm.size = Vector2(1.02, 0.76)
		scr.mesh = qm
		scr.material_override = _crt_mat(scr_tex, accent)
		scr.position = Vector3(0, 1.62, 0.34)
		scr.rotation_degrees.x = -12.0
		c.add_child(scr)
		var marq := MeshInstance3D.new(); marq.name = "Marquee"
		var mq := QuadMesh.new(); mq.size = Vector2(1.18, 0.30)
		marq.mesh = mq
		var mm := StandardMaterial3D.new(); mm.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		mm.albedo_texture = side_tex if side_tex != null else scr_tex
		marq.material_override = mm
		marq.position = Vector3(0, 2.20, 0.39)
		marq.rotation_degrees.x = 18.0
		c.add_child(marq)
		P.label(c, "%s [%s]" % [cname, sys_key.to_upper()], Vector3(0, 2.65, 0.25), accent, 48)
		var cab_pos := d.position + c.position
		var front_dir := Vector3(0.0, 0.0, 1.35) if i < 4 else Vector3(0.0, 0.0, -1.35)
		_arcade_machines.append({
			"name": cname,
			"system": sys_key,
			"node": c,
			"pos": cab_pos,
			"front": cab_pos + front_dir,
			"occupant": null,
		})
	stats["cabinets"] = specs.size()
	stats["retro_art_cabinets"] = true
	stats["retroarch_wired"] = true

func _spawn_rl_agents(g: Node3D) -> void:
	if Engine.is_editor_hint() or _arcade_machines.is_empty():
		return
	var host := Node3D.new()
	host.name = "RLSurvivalAgents"
	g.add_child(host)
	var colors := [
		Color(0.15, 0.95, 1.0),
		Color(1.0, 0.32, 0.78),
		Color(0.28, 1.0, 0.55),
		Color(1.0, 0.78, 0.22),
		Color(0.68, 0.42, 1.0),
		Color(1.0, 0.45, 0.28),
	]
	for i in 6:
		var ag: Node3D = RL_AGENT_SCRIPT.new()
		host.add_child(ag)
		var spawn_pos := Vector3(17.5 + float(i % 3) * 6.5, 3.05, 14.2 + float(i / 3) * 3.6)
		ag.call("setup", i, spawn_pos, 65.0 + float(i) * 5.0, 3.1 + float(i % 2) * 0.4, colors[i], _arcade_machines, rl_agents)
		rl_agents.append(ag)

func _init_cabinet_prompt() -> void:
	_cab_prompt_layer = CanvasLayer.new()
	_cab_prompt_layer.name = "ArcadeCabinetPrompt"
	_cab_prompt_layer.layer = 12
	add_child(_cab_prompt_layer)
	_cab_prompt_lbl = Label.new()
	_cab_prompt_lbl.set_anchors_preset(Control.PRESET_CENTER_BOTTOM)
	_cab_prompt_lbl.offset_left = -360
	_cab_prompt_lbl.offset_right = 360
	_cab_prompt_lbl.offset_top = -108
	_cab_prompt_lbl.offset_bottom = -72
	_cab_prompt_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_cab_prompt_lbl.add_theme_font_size_override("font_size", 18)
	_cab_prompt_lbl.add_theme_color_override("font_color", Color(0.25, 1.0, 0.92))
	_cab_prompt_lbl.add_theme_color_override("font_outline_color", Color(0.02, 0.02, 0.06))
	_cab_prompt_lbl.add_theme_constant_override("outline_size", 5)
	_cab_prompt_lbl.visible = false
	_cab_prompt_layer.add_child(_cab_prompt_lbl)

func _process(_delta: float) -> void:
	if Engine.is_editor_hint() or _arcade_machines.is_empty():
		return
	var player := get_tree().get_first_node_in_group("player") as Node3D
	if player == null and get_parent() != null:
		player = get_parent().get_node_or_null("Player") as Node3D
	if player == null:
		return
	var best: Dictionary = {}
	var best_d := 3.8
	for m in _arcade_machines:
		var node := m.get("node") as Node3D
		if node == null or not is_instance_valid(node):
			continue
		var d := player.global_position.distance_to(node.global_position)
		if d < best_d:
			best_d = d
			best = m
	_nearest_cab = best
	var copilot := get_node_or_null("/root/VultureCopilot")
	var copilot_open := copilot != null and bool(copilot.call("is_open"))
	var ra := get_node_or_null("/root/RetroArchBridge")
	var ra_open := ra != null and bool(ra.call("is_ui_open"))
	if _cab_prompt_lbl != null:
		if not best.is_empty() and not ra_open and not copilot_open:
			_cab_prompt_lbl.visible = true
			_cab_prompt_lbl.text = "[E / T / L1] PLAY %s (%s) — RETROARCH & ROM BROWSER" % [
				String(best.get("name", "ARCADE")), String(best.get("system", "ALL")).to_upper()
			]
		else:
			_cab_prompt_lbl.visible = false
	if not best.is_empty() and not ra_open and not copilot_open and Input.is_action_just_pressed("interact"):
		interact_nearest_cabinet()

func interact_nearest_cabinet() -> bool:
	var ra := get_node_or_null("/root/RetroArchBridge")
	if ra == null:
		return false
	var target: Dictionary = _nearest_cab if not _nearest_cab.is_empty() else (_arcade_machines[0] if not _arcade_machines.is_empty() else {})
	if target.is_empty():
		return false
	ra.call("open_cabinet_ui", String(target.get("name", "ARCADE CABINET")), String(target.get("system", "all")))
	return true

func _platforms(g: Node3D) -> void:
	var p := Node3D.new(); p.name = "PlatformCourse"; g.add_child(p)
	var tops: Array = []
	for i in 7:
		var pos := Vector3(28.0 + i * 9.0, 7.0 + i * 2.4, -14.0 - i * 7.0)
		var disc := P.cylinder(p, "Platform%d" % i, 3.4, 2.6, 0.7, pos,
				_tex("Texture/grass.jpg", Color(1, 1, 1), Vector3(3, 1, 3)))
		var body := StaticBody3D.new()
		var shape := CollisionShape3D.new()
		var cyl := CylinderShape3D.new(); cyl.radius = 3.4; cyl.height = 0.7
		shape.shape = cyl; body.add_child(shape); disc.add_child(body)
		_cone(p, "PlatformRock%d" % i, pos + Vector3(0, -0.3, 0), 2.6, -6.0,
				_tex("Texture/T_RockTrim_BaseColor.png", Color(0.85, 0.65, 0.95)), 500 + i, 4, 14)
		P.sphere(p, "Coin%d" % i, 0.45, pos + Vector3(0, 1.4, 0), P.glow(Color(1.0, 0.8, 0.2), 1.8), 12)
		tops.append(pos + Vector3(0, 0.35, 0))
	stats["platforms"] = tops.size()
	stats["platform_tops"] = tops

# Noise scatter (Brett 21:58 EST): world_config seed 1337, FastNoiseLite
# like Nov terrain.gd. Instanced only (MultiMesh), agents WAIT until lawful
# games are wired: cabinets are original shells, content dir empty, no
# ROM/BIOS. Existing billboard_trees.gd reused, repositioned onto terrain.
func _spots(count: int, seed_v: int, r_min: float, r_max: float, thresh: float) -> Array:
	var noise := FastNoiseLite.new()
	noise.seed = 1337 + seed_v
	noise.noise_type = FastNoiseLite.TYPE_SIMPLEX
	noise.frequency = 0.018
	var rng := RandomNumberGenerator.new(); rng.seed = 1337 + seed_v
	var out := []; var tries := 0
	while out.size() < count and tries < count * 60:
		tries += 1
		var a := rng.randf() * TAU
		var r := sqrt(rng.randf()) * (r_max - r_min) + r_min
		var x := cos(a) * r; var z := sin(a) * r
		if noise.get_noise_2d(x, z) < thresh: continue
		var h := terrain_height(x, z)
		if h < -2.0 or h > 26.0: continue
		if absf(terrain_height(x + 3.0, z) - h) > 2.2: continue
		out.append(Vector3(x, h, z))
	return out

func _mm(g: Node3D, n: String, mesh: Mesh, transforms: Array, colors: Array = []) -> void:
	var mm := MultiMesh.new()
	mm.transform_format = MultiMesh.TRANSFORM_3D
	if not colors.is_empty(): mm.use_colors = true
	mm.mesh = mesh; mm.instance_count = transforms.size()
	for i in transforms.size():
		mm.set_instance_transform(i, transforms[i])
		if not colors.is_empty(): mm.set_instance_color(i, colors[i])
	var mmi := MultiMeshInstance3D.new(); mmi.name = n; mmi.multimesh = mm
	mmi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	g.add_child(mmi)

func _scatter(g: Node3D) -> void:
	var s := Node3D.new(); s.name = "NoiseScatter"; g.add_child(s)
	# 2.5D pixel billboard trees/bushes, existing script/draw call.
	var trees = preload("res://scripts/billboard_trees.gd").new()
	trees.name = "BillboardTrees"; trees.count = 260
	s.add_child(trees)
	var spots := _spots(260, 1, 58.0, 162.0, -0.25)
	var mm: MultiMesh = trees.get_child(0).multimesh
	mm.instance_count = spots.size()
	var rng := RandomNumberGenerator.new(); rng.seed = 1984
	for i in spots.size():
		var h := rng.randf_range(1.2, 2.0) if i % 3 == 0 else rng.randf_range(4.5, 8.5)
		mm.set_instance_transform(i, Transform3D(Basis.from_scale(Vector3(h * 0.7, h, 1)), spots[i] - Vector3(0, 0.2, 0)))
	# Scattered retro-art arcade cabinets across the island
	var cspots := _spots(48, 2, 62.0, 155.0, 0.05)
	var body := BoxMesh.new(); body.size = Vector3(1.3, 2.25, 0.88)
	body.material = _tex("bg_island_cosmic_key.png", Color.WHITE)
	var scr := BoxMesh.new(); scr.size = Vector3(1.02, 0.82, 0.08)
	var art_tex := _load_tex_img("bg_spiral_starforge.png")
	scr.material = _crt_mat(art_tex, Color(0.85, 0.95, 1.0))
	var bt := []; var st := []; var cols := []
	for i in cspots.size():
		var yaw := rng.randf() * TAU
		var b := Basis(Vector3.UP, yaw)
		bt.append(Transform3D(b, cspots[i] + Vector3(0, 1.05, 0)))
		st.append(Transform3D(b, cspots[i] + Vector3(0, 1.5, 0) + b * Vector3(0, 0, 0.48)))
		cols.append(Color.from_hsv(float(i % 12) / 12.0, 0.8, 1.0))
	_mm(s, "ScatteredCabinets", body, bt)
	_mm(s, "CabinetScreens", scr, st, cols)
	# Fauna glow-motes + crystals (decorative, NOT agents).
	var fspots := _spots(140, 3, 56.0, 165.0, -0.4)
	var orb := SphereMesh.new(); orb.radius = 0.16; orb.height = 0.32
	orb.radial_segments = 6; orb.rings = 3
	var om := StandardMaterial3D.new(); om.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	om.vertex_color_use_as_albedo = true; orb.material = om
	var ft := []; var fc := []
	for i in fspots.size():
		ft.append(Transform3D(Basis.IDENTITY, fspots[i] + Vector3(0, rng.randf_range(0.6, 2.4), 0)))
		fc.append(Color(0.3, 0.95, 1.0) if i % 2 else Color(1.0, 0.55, 0.9))
	_mm(s, "FaunaMotes", orb, ft, fc)
	stats["scatter_trees"] = spots.size()
	stats["scatter_cabinets"] = cspots.size()
	stats["scatter_fauna"] = fspots.size()
	stats["agents"] = false
	stats["cabinet_content_dir"] = ""

# Lightweight original sci-fi buildings (Brett 22:05-22:13 EST). The found
# sci-fi_city is unlicensed + 807 MB, so it is NOT integrated. One box mesh
# instanced 28x, CC BY 4.0 Julio Sillet panels/screens downscaled 4096->512
# (credit in PROOF.md), one StaticBody, shadows off. .kkrieger logic:
# seed + math generate the district, no city asset stored.
func _buildings(g: Node3D) -> void:
	var d := Node3D.new(); d.name = "SciFiDistrict"; g.add_child(d)
	var rng := RandomNumberGenerator.new(); rng.seed = 1337
	var towers := []; var screens := []; var cols := []; var tips := []
	var body := StaticBody3D.new(); body.name = "BuildingCollision"; d.add_child(body)
	var i := 0
	for row in 4:
		for col in 7:
			var x := -108.0 + col * 36.0 + rng.randf_range(-6.0, 6.0)
			var z := 82.0 + row * 22.0 + rng.randf_range(-4.0, 4.0)
			if Vector2(x, z).length() > 165.0: continue
			var h := rng.randf_range(9.0, 30.0)
			var w := rng.randf_range(7.0, 12.0)
			var y := terrain_height(x, z)
			var yaw := rng.randf_range(-0.25, 0.25)
			var b := Basis(Vector3.UP, yaw) * Basis.from_scale(Vector3(w, h, w * 0.8))
			towers.append(Transform3D(b, Vector3(x, y + h * 0.5 - 0.5, z)))
			cols.append(Color(0.45, 0.55, 0.85).lerp(Color(0.85, 0.5, 0.9), rng.randf()))
			var sb := Basis(Vector3.UP, yaw) * Basis.from_scale(Vector3(w * 0.72, h * 0.35, 1.0))
			screens.append(Transform3D(sb, Vector3(x, y + h * 0.62, z) + Basis(Vector3.UP, yaw) * Vector3(0, 0, -w * 0.41)))
			tips.append(Transform3D(Basis.IDENTITY, Vector3(x, y + h + 1.2, z)))
			var cs := CollisionShape3D.new(); var box := BoxShape3D.new()
			box.size = Vector3(w, h, w * 0.8); cs.shape = box
			cs.transform = Transform3D(Basis(Vector3.UP, yaw), Vector3(x, y + h * 0.5 - 0.5, z))
			body.add_child(cs); i += 1
	var tm := BoxMesh.new(); tm.size = Vector3.ONE
	var tmat := _tex("scifi-panels-512.jpg", Color.WHITE, Vector3(2, 4, 1))
	tmat.vertex_color_use_as_albedo = true; tm.material = tmat
	_mm(d, "Towers", tm, towers, cols)
	var qm := QuadMesh.new(); qm.size = Vector2.ONE
	var smat := _tex("scifi-screens-512.jpg", Color(0.7, 1.2, 1.3), Vector3(2, 2, 1))
	smat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED; qm.material = smat
	_mm(d, "TowerScreens", qm, screens)
	var orb := SphereMesh.new(); orb.radius = 0.35; orb.height = 0.7
	orb.radial_segments = 6; orb.rings = 3; orb.material = P.glow(Color(1.0, 0.3, 0.8), 1.8)
	_mm(d, "AntennaLights", orb, tips)
	stats["buildings"] = towers.size()
	stats["building_tris"] = towers.size() * 12 + screens.size() * 2
	stats["unlicensed_city"] = false
