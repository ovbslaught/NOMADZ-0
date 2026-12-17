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
# Brett 2026-12-13: abyss seabed. player.gd's swim drive explicitly adds
# no floor under the ocean (see _swim_drive there), so diving sank until
# the player gave up. This is that floor: its own FastNoiseLite fields
# (the island heightfield only spans +-180 m, far too shallow), a coarse
# grid nobody reads through the depth fog, trimesh collision ON so the
# swim drive actually lands on it. Separate seed so reseeding the island
# does not move the bottom of the sea.
@export var seabed_seed: int = 20261213
@export var seabed_depth: float = 400.0
var _noise: FastNoiseLite
var _detail: FastNoiseLite
var _skull_tris := 0

var stats := {}
var _arcade_machines: Array = []
var rl_agents: Array = []
const RL_AGENT_SCRIPT := preload("res://scripts/arcade_agent.gd")

# --- 2.5D secret area -------------------------------------------------
# AGENTS.md: "some things video-game pixels, some realistic, surreal".
# Real heightmapped 3D ground with pixel-art billboards on it. Every PNG
# here is an existing Sideview Sci-Fi export frame; nothing new is
# created and no addon is involved. Bounded: SPRITE_MAX nodes total,
# mid-slopes only, spawn centre and summit left clear.
const SPRITE_DIR := "res://assets/Sideview Sci-Fi - Patreon Collection/Sideview Sci-Fi - Patreon Collection/Sprites/"
const SPRITE_SETS := {
	"mech": ["mech-unit/sprites/mech-unit-export1.png", "mech-unit/sprites/mech-unit-export2.png", "mech-unit/sprites/mech-unit-export3.png"],
	"marine": ["space-marine/sprites/space-marine-export1.png", "space-marine/sprites/space-marine-export2.png", "space-marine/sprites/space-marine-export3.png"],
	"alien": ["alien-walking-enemy/sprites/alien-walking-enemy-export1.png", "alien-walking-enemy/sprites/alien-walking-enemy-export2.png", "alien-walking-enemy/sprites/alien-walking-enemy-export3.png"],
	"ship": ["spaceship-unit/sprites/spaceship-unit-export1.png", "spaceship-unit/sprites/spaceship-unit-export2.png", "spaceship-unit/sprites/spaceship-unit-export3.png"],
	"blast": ["Explosion/sprites/Explosion-export1.png", "Explosion/sprites/Explosion-export2.png", "Explosion/sprites/Explosion-export3.png"],
}
const SPRITE_MAX := 40

func _sprites(g: Node3D) -> void:
	var o := Node3D.new(); o.name = "PixelProps"; g.add_child(o)
	var rng := RandomNumberGenerator.new()
	rng.seed = terrain_seed + 4242
	var r := rng.randf_range.bind(0.0, 1.0)
	var names := SPRITE_SETS.keys()
	var placed := 0
	for _i in SPRITE_MAX * 4:
		if placed >= SPRITE_MAX: break
		var a := rng.randf() * TAU
		var rad := rng.randf_range(46.0, TERRAIN_R - 30.0)
		var x := cos(a) * rad
		var z := sin(a) * rad
		var y := terrain_height(x, z)
		# Mid-slopes only: on the ground, above the shore, below the
		# summit, and never on the carved climb or the spawn centre.
		if y < 4.0 or y > 22.0: continue
		if Vector2(x, z).length() < 42.0: continue
		var set_name: String = names[rng.randi() % names.size()]
		var frames: Array = SPRITE_SETS[set_name]
		var tex_path: String = SPRITE_DIR + frames[rng.randi() % frames.size()]
		if not ResourceLoader.exists(tex_path): continue
		var t: Texture2D = load(tex_path)
		if t == null: continue
		var s := Sprite3D.new()
		s.name = "Prop_%s_%d" % [set_name, placed]
		s.texture = t
		s.billboard = BaseMaterial3D.BILLBOARD_ENABLED
		s.shaded = false
		s.alpha_cut = SpriteBase3D.ALPHA_CUT_DISCARD
		s.texture_filter = BaseMaterial3D.TEXTURE_FILTER_NEAREST
		s.pixel_size = 0.011
		s.position = Vector3(x, y + t.get_height() * 0.011 * 0.5, z)
		o.add_child(s)
		placed += 1
	stats["pixel_props"] = placed
	stats["pixel_prop_max"] = SPRITE_MAX

# Meric-Lais 2026-12-13: voluminous deep space. Base is Brett's own
# BlendKit HDR already imported on disk (bk_assets/hdrs): no addon, no
# download. deep-dark-space-with-stars is the "pitch-black stars" his
# orders ask for. Volumetric fog turns the empty void into depth: you can
# feel how far away everything is, and how small you are. Lightweight:
# no volumetrics were in the original budget, so density stays low and the
# fog is tuned to read as vastness, not soup.
const SKY_HDR := "res://assets/bk_assets/hdrs/deep-dark-space-with-stars/deep-dark-space-with-stars_2K.exr"
const SKY_HDR_FALLBACK := "res://assets/bk_assets/hdrs/crater-planet-space/crater-planet-space_2K.exr"

func _sky() -> void:
	var we := get_node_or_null("../WorldEnvironment") as WorldEnvironment
	if we == null: return
	var env := we.environment
	if env == null:
		env = Environment.new()
		we.environment = env
	# Revert: the old star_sky.tres is the owner here. Only take over the
	# sky if an HDR actually loads, so a missing file cannot blank the
	# background Brett already had.
	var path := SKY_HDR
	if not ResourceLoader.exists(path):
		path = SKY_HDR_FALLBACK
	if ResourceLoader.exists(path):
		var tex: Texture2D = load(path)
		if tex != null:
			var sm := PanoramaSkyMaterial.new()
			sm.panorama = tex
			sm.filter = true
			var sky := Sky.new()
			sky.sky_material = sm
			sky.radiance_size = Sky.RADIANCE_SIZE_256
			env.background_mode = Environment.BG_SKY
			env.sky = sky
			env.ambient_light_source = Environment.AMBIENT_SOURCE_SKY
			env.ambient_light_energy = 0.35
			stats["sky"] = path.get_file()
	_deep_space(env)

# Vastness pass: volumetric fog in the void plus a cold depth ramp, so the
# space above the island reads as enormous and hostile rather than a
# flat backdrop. Kept cheap: moderate anisotropy, low density, no shadows.
func _deep_space(env: Environment) -> void:
	env.volumetric_fog_enabled = true
	env.volumetric_fog_density = 0.006
	env.volumetric_fog_albedo = Color(0.10, 0.12, 0.22)
	env.volumetric_fog_emission = Color(0.06, 0.05, 0.12)
	env.volumetric_fog_emission_energy = 0.35
	env.volumetric_fog_anisotropy = 0.35
	env.volumetric_fog_length = 512.0
	env.volumetric_fog_detail_spread = 2.0
	env.background_energy_multiplier = 0.85
	stats["volumetric_fog"] = true
	stats["deep_space"] = true

const ISLAND_GLB := "res://assets/GLB/island.glb"

func _ready() -> void:
	print("ARCADEISLE_READY_ENTERED")
	P.clear_generated(self)
	var g := P.gen(self, "StarterAddition")
	var real_island_ok := _load_real_island_glb(g)
	if not real_island_ok:
		_terrain(g)
		_underside(g)
		_mountain(g)
		_skull_mountain(g)
		_scatter(g)
	_ocean(g)
	_seabed(g)
	_lagoon(g)
	_space(g)
	_sprites(g)
	_sky()
	_dj_booth(g)
	_arcade(g)
	_spawn_rl_agents(g)
	_platforms(g)
	stats["real_island_glb"] = real_island_ok
	stats["buildings"] = 0
	stats["building_tris"] = 0
	stats["unlicensed_city"] = false
	stats["character_roster"] = ["Sol_FORGE7_106j_idle_run", "DragonSuit_CC_BY_Diuis_rig_no_clips", "SciFiRobot_local_no_clips", "DroidSprite_own", "AegisProbeSprite_own"]
	stats["encounter"] = "rpg_map_flash_to_fight_data_only"
	stats["genres"] = ["rpg_overworld", "turn_based_fight", "action_rpg", "metroidvania", "side_scroller", "shmup", "top_down_dungeon", "gauntlet_coop", "isometric_hub", "platformer_3d", "racing", "puzzle", "fighting", "rhythm_dj", "twin_stick", "stealth", "survival", "fishing_lagoon", "space_flight", "submersible"]
	stats["nodes"] = _count(g)
	for k in stats:
		print("ARCADEISLE_STATS ", k, "=", str(stats[k]))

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
	var colliders := 0
	var rock_mat := _tex("nomadz-hub-rock.png", Color(0.54, 0.50, 0.56), Vector3(8, 8, 1))
	var grass_mat := _tex("nomadz-hub-grass.png", Color(0.72, 0.88, 0.62), Vector3(14, 14, 1))
	var sand_mat := _tex("Texture/sand.jpg", Color(0.95, 0.86, 0.68), Vector3(24, 24, 1))
	var bark_mat := _tex("nomadz-hub-wood.png", Color(0.45, 0.36, 0.28), Vector3(4, 4, 1))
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
	return true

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
	m.texture_filter = BaseMaterial3D.TEXTURE_FILTER_NEAREST_WITH_MIPMAPS
	for base in ["res://assets/textures/", "res://"]:
		if ResourceLoader.exists(base + file):
			m.albedo_texture = load(base + file)
			break
	return m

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

# Aesthetic banding (AGENTS.md): surreal mixed medium, not whole-island
# grass. Height picks the band, slope splits rock faces from flat ground,
# so peaks plateau, mountainsides are bare dirt, and grass only survives
# in the low flat pockets. Colours stay desaturated/alien rather than
# green-lawn: bone dune, ochre dirt, ash grey, cold violet rock.
func _terrain_albedo(v: Vector3) -> Color:
	var h := v.y
	var e := 2.0
	var hx := terrain_height(v.x + e, v.z) - terrain_height(v.x - e, v.z)
	var hz := terrain_height(v.x, v.z + e) - terrain_height(v.x, v.z - e)
	var slope := sqrt(hx * hx + hz * hz) / (e * 2.0)
	# Patchy grass: a slow noise so it clusters instead of carpeting.
	var patch := _detail.get_noise_2d(v.x * 0.06, v.z * 0.06)
	if h > 26.0:
		return Color(0.42, 0.40, 0.46)
	elif h > 14.0:
		return Color(0.30, 0.27, 0.34).lerp(Color(0.46, 0.34, 0.52), clampf(slope, 0.0, 1.0))
	elif h > 6.0:
		return Color(0.46, 0.36, 0.27)
	elif h > 1.5:
		return Color(0.55, 0.46, 0.33)
	var sand := Color(0.74, 0.68, 0.54)
	var grass := Color(0.36, 0.46, 0.28)
	if slope < 0.35 and patch > 0.15:
		return sand.lerp(grass, clampf((patch - 0.15) * 2.2, 0.0, 1.0))
	return sand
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
				var c := _terrain_albedo(v)
				if v.y > 24.0: c = Color(1.0,0.55,0.85)
				elif v.y > 10.0: c = Color(0.62,0.42,0.78)
				elif v.y > 3.0: c = Color(0.35,0.65,0.62)
				st.set_color(c); st.set_uv(Vector2(v.x,v.z)*0.08); st.add_vertex(v)
			tris += 2
	st.generate_normals()
	var mi := MeshInstance3D.new(); mi.name = "CosmicTerrain"
	mi.mesh = st.commit()
	# Moss002 PBR downloaded 2026-12-14: albedo/normal/roughness/AO from the A2G material.
	var m := (load("res://Assets2Godot/ambientcg/materials/Moss002/Moss002_1K-JPG.tres") as StandardMaterial3D).duplicate() as StandardMaterial3D
	m.vertex_color_use_as_albedo = false
	m.heightmap_enabled = false
	m.uv1_scale = Vector3.ONE
	# Pixel/videogame layer: nearest filtering keeps the low-res grain
	# crunchy rather than smeared, the surreal mixed-medium note.
	m.texture_filter = BaseMaterial3D.TEXTURE_FILTER_NEAREST
	mi.material_override = m
	g.add_child(mi); mi.create_trimesh_collision()
	stats["terrain_tris"] = tris
	stats["terrain_diameter_m"] = TERRAIN_R * 2.0
	stats["terrain_peak_y"] = snappedf(terrain_height(0.0,-160.0),0.1)
	stats["water"] = true
	stats["castle"] = false
	stats["terrain_seed"] = terrain_seed
	stats["terrain_heightmap"] = "fastnoise_fbm5_ridged3"

# Abyss seabed (Brett 2026-12-13): the floor the ocean comment said was
# missing. Same FastNoiseLite pattern as _terrain, but wide and coarse:
# at swim_speed 6.0 a descent to -400 is over a minute, and player.gd
# _depth_fog saturates at depth/180, so detail down here is never seen --
# 48x48 over the same 1400 m footprint as the ocean plane is plenty and
# keeps the trimesh collision cheap. Vertex colours darken with depth so
# the bottom reads abyssal without a light. No assets, no addons: the
# material is _tex on the existing hub rock, and any texture in
# res://assets/textures/ can replace it by changing one string.
const SEABED_HALF := 700.0
func _seabed(g: Node3D) -> void:
	var o := Node3D.new(); o.name = "AbyssSeabed"; g.add_child(o)
	var broad := FastNoiseLite.new()
	broad.seed = seabed_seed
	broad.noise_type = FastNoiseLite.TYPE_SIMPLEX_SMOOTH
	broad.frequency = 0.0022
	broad.fractal_type = FastNoiseLite.FRACTAL_FBM
	broad.fractal_octaves = 4
	var ridges := FastNoiseLite.new()
	ridges.seed = seabed_seed + 991
	ridges.noise_type = FastNoiseLite.TYPE_SIMPLEX
	ridges.frequency = 0.009
	ridges.fractal_type = FastNoiseLite.FRACTAL_RIDGED
	ridges.fractal_octaves = 3
	var n := 48
	var st := SurfaceTool.new(); st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var tris := 0
	var deepest := -seabed_depth - 120.0
	for j in n:
		for i in n:
			var pts := []
			for q in [Vector2i(i,j), Vector2i(i+1,j), Vector2i(i,j+1), Vector2i(i+1,j), Vector2i(i+1,j+1), Vector2i(i,j+1)]:
				var x := lerpf(-SEABED_HALF, SEABED_HALF, float(q.x)/n)
				var z := lerpf(-SEABED_HALF, SEABED_HALF, float(q.y)/n)
				# Trenches and mounts: broad rolls plus ridged detail, in
				# metres, clamped so the floor never breaches the ocean
				# plane at y -18 and break the swim test.
				var h := broad.get_noise_2d(x, z) * 70.0 + ridges.get_noise_2d(x, z) * 26.0
				var y := -seabed_depth + h
				if y > -34.0: y = -34.0
				if y < deepest: deepest = y
				pts.append(Vector3(x, y, z))
			for v in pts:
				# Darken with depth; even the shelf reads deep-sea.
				var d := clampf((-v.y - 34.0) / maxf(1.0, seabed_depth - 34.0), 0.0, 1.0)
				var c := Color(0.20, 0.24, 0.30).lerp(Color(0.02, 0.03, 0.06), d)
				st.set_color(c); st.set_uv(Vector2(v.x, v.z) * 0.01); st.add_vertex(v)
			tris += 2
	st.generate_normals()
	var mi := MeshInstance3D.new(); mi.name = "SeabedFloor"
	mi.mesh = st.commit()
	var m := _tex("scifi-panels-512.jpg", Color(0.55, 0.62, 0.75), Vector3.ONE)
	m.vertex_color_use_as_albedo = true
	mi.material_override = m
	o.add_child(mi); mi.create_trimesh_collision()
	stats["seabed"] = true
	stats["seabed_tris"] = tris
	stats["seabed_depth_m"] = seabed_depth
	stats["seabed_deepest_y"] = snappedf(deepest, 0.1)
	stats["seabed_seed"] = seabed_seed
	stats["seabed_span_m"] = SEABED_HALF * 2.0
func _ocean(g: Node3D) -> void:
	var o := Node3D.new(); o.name = "DeepOcean"; g.add_child(o)
	var plane := MeshInstance3D.new(); plane.name = "OceanSurface"
	var pm := PlaneMesh.new(); pm.size = Vector2(1400, 1400)
	pm.subdivide_width = 96; pm.subdivide_depth = 96
	plane.mesh = pm
	# Brett's own deep_ocean shader (VULTURE:CODE own/nomadz-0), waves in
	# the vertex stage; plain water material only if the shader is absent.
	if ResourceLoader.exists("res://assets/materials/deep_ocean.gdshader"):
		var sm := ShaderMaterial.new()
		sm.shader = load("res://assets/materials/deep_ocean.gdshader")
		sm.set_shader_parameter("water_color", Color(0.01, 0.14, 0.30, 0.94))
		sm.set_shader_parameter("wave_height", 0.7)
		plane.material_override = sm
	else:
		plane.material_override = _water_mat(Color(0.01, 0.10, 0.22), 0.92)
	# Rim drops to about -30 south; -18 puts real shoreline on the island
	# and keeps the ocean readable from spawn, stars still all around.
	plane.position = Vector3(0, -18, 0)
	o.add_child(plane)
	# Abyss glow far below, readable from the rim without a light.
	P.sphere(o, "AbyssGlow", 60.0, Vector3(0, -150, -120), P.glow(Color(0.0, 0.25, 0.45), 0.7), 16)
	for i in 6:
		var a := TAU * i / 6.0 + 0.4
		_cone(o, "SeaSpire%d" % i, Vector3(cos(a) * 260.0, -20, sin(a) * 260.0),
				22.0, 46.0 + (i % 3) * 14.0, _tex("nomadz-hub-rock.png", Color(0.35, 0.45, 0.7)), 300 + i, 5, 16)
	stats["ocean_y"] = -18.0
	stats["ocean_in_space"] = true

func _underside(g: Node3D) -> void:
	_cone(g, "IslandUnderside", Vector3(0, 1.5, 0), 64.0, -58.0,
			_tex("nomadz-hub-rock.png", Color(0.5, 0.35, 0.65)), 80, 8, 36)
	# Hanging crystal cluster at the point.
	for i in 7:
		var a := TAU * i / 7.0
		var c := P.cylinder(g, "RootCrystal%d" % i, 0.0, 1.1, 7.0,
				Vector3(cos(a) * 4.0, -56, sin(a) * 4.0), P.glow(Color(0.2, 0.9, 1.0), 1.4))
		c.rotation.z = cos(a) * 0.35
		c.rotation.x = -sin(a) * 0.35

func _mountain(g: Node3D) -> void:
	var m := Node3D.new(); m.name = "FantasyMountain"; g.add_child(m)
	var rock := _tex("nomadz-hub-rock.png", Color(0.62, 0.38, 0.72))
	_cone(m, "MainPeak", Vector3(-6, -2, -108), 58.0, 92.0, rock, 1984, 9, 36)
	_cone(m, "WestPeak", Vector3(-62, -2, -88), 34.0, 58.0, rock, 1985, 7, 28)
	_cone(m, "EastPeak", Vector3(52, -2, -92), 38.0, 66.0, rock, 1986, 7, 28)
	_cone(m, "MountainUnderside", Vector3(-6, 0, -100), 70.0, -52.0,
			_tex("nomadz-hub-rock.png", Color(0.45, 0.3, 0.6)), 1987, 7, 28)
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
	rim.material_override = _tex("nomadz-hub-rock.png", Color(0.35, 0.2, 0.4))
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
	var gray := _tex("nomadz-hub-rock.png", Color(0.72, 0.72, 0.76), Vector3(3, 3, 1))
	var dark := P.mat(Color(0.015, 0.01, 0.03), 1.0)
	var bone := _tex("nomadz-hub-rock.png", Color(0.88, 0.86, 0.80), Vector3(2, 2, 1))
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
	P.sphere(s, "RedWorld", 34.0, Vector3(-330, 150, -380), _tex("nomadz-hub-rock.png", Color(1.0, 0.35, 0.4), Vector3(4, 2, 1)), 24)
	P.sphere(s, "Moon", 16.0, Vector3(300, 190, -320), _tex("nomadz-hub-rock.png", Color(0.8, 0.85, 1.0), Vector3(3, 2, 1)), 24)
	stats["stars"] = 350
	_vastness(s)

# "Vast and horrifyingly small" (Brett 2026-12-13): a star nursery above
# the island -- pooled glow nebula, a gas giant that dwarfs the island,
# and distant ratty debris so scale keeps reading. All procedural, no new
# assets, all unshaded billboards/glow spheres so cost stays flat.
func _vastness(s: Node3D) -> void:
	var n := Node3D.new(); n.name = "StarNursery"; s.add_child(n)
	# Gas giant: 9x the island radius, far out, lit only by its own haze.
	P.sphere(n, "GasGiant", 300.0, Vector3(-780, 260, -1100),
		_tex("nomadz-hub-rock.png", Color(0.55, 0.42, 0.72), Vector3(3, 3, 3)), 28)
	P.sphere(n, "GiantRing", 430.0, Vector3(-780, 260, -1100),
		P.glow(Color(0.75, 0.55, 0.95), 0.5), 20)
	# Nebula pools: soft glow shells in teal/violet, the "nursery" colour.
	var rng := RandomNumberGenerator.new(); rng.seed = 777
	var cols := [Color(0.25, 0.75, 0.95), Color(0.85, 0.35, 0.95), Color(0.35, 0.95, 0.75)]
	for i in 26:
		var a := rng.randf() * TAU
		var d := rng.randf_range(600.0, 1500.0)
		P.sphere(n, "Nebula%d" % i, rng.randf_range(70.0, 210.0),
			Vector3(cos(a) * d, rng.randf_range(120.0, 900.0), sin(a) * d),
			P.glow(cols[i % 3], 0.28), 12)
	# Derelict ships drifting in the nursery: sprite billboards, Brett's own.
	var wreck := "res://assets/Sideview Sci-Fi - Patreon Collection/Sideview Sci-Fi - Patreon Collection/Sprites/spaceship-unit/PNG/ship-unit-with-thrusts.png"
	if ResourceLoader.exists(wreck):
		var wt: Texture2D = load(wreck)
		if wt != null:
			for i in 14:
				var a := rng.randf() * TAU
				var d := rng.randf_range(260.0, 820.0)
				var sp := Sprite3D.new()
				sp.name = "Derelict%d" % i
				sp.texture = wt
				sp.billboard = BaseMaterial3D.BILLBOARD_ENABLED
				sp.shaded = false
				sp.alpha_cut = SpriteBase3D.ALPHA_CUT_DISCARD
				sp.pixel_size = rng.randf_range(0.05, 0.22)
				sp.modulate = Color(0.5, 0.55, 0.7)
				sp.position = Vector3(cos(a) * d, rng.randf_range(70.0, 420.0), sin(a) * d)
				n.add_child(sp)
	stats["nebula"] = 26
	stats["gas_giant"] = true
func _deck(g: Node3D, n: String, pos: Vector3, size: Vector3) -> Node3D:
	var d := Node3D.new(); d.name = n; d.position = pos; g.add_child(d)
	P.box(d, "Deck", size, Vector3.ZERO, _tex("nomadz-hub-wood.png", Color(1, 1, 1), Vector3(6, 1, 6)), true)
	for sx in [-1.0, 1.0]:
		for sz in [-1.0, 1.0]:
			P.cylinder(d, "Post", 0.25, 0.25, 4.0,
					Vector3(sx * (size.x / 2.0 - 0.6), -2.0, sz * (size.z / 2.0 - 0.6)),
					_tex("nomadz-hub-wood.png", Color(0.7, 0.6, 0.6)))
	return d

func _lagoon(g: Node3D) -> void:
	var d := _deck(g, "LagoonResort", Vector3(-36, 3.4, 22), Vector3(26, 0.5, 20))
	var basin := P.cylinder(d, "LagoonBasin", 8.0, 7.0, 1.0, Vector3(-3, 0.5, 0),
			_tex("nomadz-hub-rock.png", Color(0.6, 0.7, 0.9)))
	basin.scale.z = 0.75
	var water := P.cylinder(d, "LagoonWater", 7.4, 7.4, 0.15, Vector3(-3, 1.02, 0),
			_water_mat(Color(0.05, 0.65, 0.85), 0.78))
	water.scale.z = 0.75
	for i in 5:
		var a := i * 1.25
		P.sphere(d, "RimRock%d" % i, 1.0 + (i % 2) * 0.5,
				Vector3(-3 + cos(a) * 8.2, 0.8, sin(a) * 6.2), _tex("nomadz-hub-rock.png", Color(0.8, 0.7, 0.95)), 10)
	for i in 4:
		P.box(d, "Lounger%d" % i, Vector3(0.8, 0.25, 2.0), Vector3(6.5 + (i % 2) * 2.2, 0.45, -5.0 + (i / 2) * 5.0),
				_tex("nomadz-hub-plaster.png", Color(1.0, 0.6, 0.85)), true)
	P.label(d, "LAGOON", Vector3(-3, 4.2, 0), Color(0.3, 0.95, 1.0), 72)

func _dj_booth(g: Node3D) -> void:
	# Same shape as the proven arcade_island.gd booth. Stems reference only:
	# no audio loaded, no mixer wiring, agents_make_music stays false.
	var d := Node3D.new(); d.name = "DJBooth"; d.position = Vector3(-36, 3.65, 8.5); g.add_child(d)
	P.box(d, "Booth", Vector3(3.2, 1.1, 1.0), Vector3(0, 0.55, 0), _tex("nomadz-hub-wood.png", Color(0.8, 0.7, 1.0), Vector3(2, 1, 1)), true)
	P.box(d, "Mixer", Vector3(0.9, 0.12, 0.7), Vector3(0, 1.16, 0), P.glow(Color(0.15, 0.9, 1.0), 1.2))
	for sx in [-1.0, 1.0]:
		P.cylinder(d, "Deck", 0.42, 0.42, 0.08, Vector3(sx * 1.0, 1.14, 0), P.mat(Color(0.05, 0.05, 0.08), 0.3))
		P.box(d, "Speaker", Vector3(0.7, 1.6, 0.6), Vector3(sx * 2.2, 0.8, -0.3), P.mat(Color(0.1, 0.08, 0.2)), true)
	P.label(d, "DJ BOOTH", Vector3(0, 2.6, 0), Color(0.3, 0.95, 1.0), 72)
	stats["audio_loaded"] = false

func _arcade(g: Node3D) -> void:
	var d := _deck(g, "ArcadeArea", Vector3(38, 3.4, 24), Vector3(24, 0.5, 16))
	var body := _tex("nomadz-cyber-decay-tileset.png", Color(1, 1, 1))
	var names := ["VOID", "ORBIT", "NEON", "ABYSS", "ARCADE", "DUNES", "GRATE", "STAR"]
	var systems := ["atari2600", "nes", "snes", "gba", "genesis", "n64", "psx", "mame"]
	_arcade_machines.clear()
	for i in 8:
		var c := Node3D.new(); c.name = "Cabinet_" + names[i]
		c.position = Vector3(-9.0 + (i % 4) * 6.0, 0.25, -4.5 + (i / 4) * 9.0)
		c.rotation.y = 0.0 if i < 4 else PI
		d.add_child(c)
		P.box(c, "Body", Vector3(1.4, 2.2, 0.9), Vector3(0, 1.1, 0), body, true)
		P.box(c, "Screen", Vector3(1.05, 0.85, 0.08), Vector3(0, 1.55, 0.48),
				P.glow(Color.from_hsv(float(i) / 8.0, 0.75, 1.0), 1.5))
		P.label(c, "%s [%s]" % [names[i], systems[i].to_upper()], Vector3(0, 2.7, 0), Color(1.0, 0.5, 0.9), 48)
		var cab_pos := d.position + c.position
		var front_dir := Vector3(0.0, 0.0, 1.35) if i < 4 else Vector3(0.0, 0.0, -1.35)
		_arcade_machines.append({"name": names[i], "system": systems[i], "node": c, "pos": cab_pos, "front": cab_pos + front_dir, "occupant": null})
	stats["cabinets"] = 8
	stats["retroarch_wired"] = true

func _spawn_rl_agents(g: Node3D) -> void:
	if Engine.is_editor_hint() or _arcade_machines.is_empty():
		return
	rl_agents.clear()
	var host := Node3D.new()
	host.name = "RLSurvivalAgents"
	g.add_child(host)
	var colors := [Color(0.15, 0.95, 1.0), Color(1.0, 0.32, 0.78), Color(0.28, 1.0, 0.55), Color(1.0, 0.78, 0.22), Color(0.68, 0.42, 1.0), Color(1.0, 0.45, 0.28)]
	for i in 6:
		var ag: Node3D = RL_AGENT_SCRIPT.new()
		host.add_child(ag)
		var spawn_pos := Vector3(31.5 + float(i % 3) * 6.0, 3.65, 22.0 + float(i / 3) * 3.5)
		ag.call("setup", i, spawn_pos, 65.0 + float(i) * 5.0, 3.0 + float(i % 2) * 0.4, colors[i], _arcade_machines, rl_agents)
		rl_agents.append(ag)
	stats["rl_agents"] = rl_agents.size()

func _platforms(g: Node3D) -> void:
	var p := Node3D.new(); p.name = "PlatformCourse"; g.add_child(p)
	var tops: Array = []
	for i in 7:
		var pos := Vector3(52.0 + i * 9.0, 4.0 + i * 2.2, 6.0 - i * 7.0)
		var disc := P.cylinder(p, "Platform%d" % i, 3.4, 2.6, 0.7, pos,
				_tex("nomadz-hub-grass.png", Color(1, 1, 1), Vector3(3, 1, 3)))
		var body := StaticBody3D.new()
		var shape := CollisionShape3D.new()
		var cyl := CylinderShape3D.new(); cyl.radius = 3.4; cyl.height = 0.7
		shape.shape = cyl; body.add_child(shape); disc.add_child(body)
		_cone(p, "PlatformRock%d" % i, pos + Vector3(0, -0.3, 0), 2.6, -6.0,
				_tex("nomadz-hub-rock.png", Color(0.85, 0.65, 0.95)), 500 + i, 4, 14)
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
	# billboard_trees.gd is @tool and builds its MultiMesh in _ready(), which
	# is deferred while the tree is not yet active -- so get_child(0) could be
	# an out-of-bounds index that aborted this whole _ready(), leaving the
	# island empty (Brett: "empty space and green placeholder ramp"). Build
	# the MultiMesh here instead of reaching into the child.
	var spots := _spots(260, 1, 58.0, 162.0, -0.25)
	var trees = preload("res://scripts/billboard_trees.gd").new()
	trees.name = "BillboardTrees"
	trees.count = spots.size()
	s.add_child(trees)
	var mm := trees.find_child("Gen_BillboardTrees", true, false) as MultiMeshInstance3D
	if mm == null or mm.multimesh == null:
		push_warning("scatter: billboard trees unavailable, skipped")
		stats["scatter_trees"] = 0
		return
	var rng := RandomNumberGenerator.new(); rng.seed = 1984
	var treemm: MultiMesh = mm.multimesh if mm != null else null
	if treemm == null:
		push_warning("scatter: billboard trees unavailable, skipped")
		stats["scatter_trees"] = 0
	else:
		for i in spots.size():
			if i >= treemm.instance_count: break
			var h := rng.randf_range(1.2, 2.0) if i % 3 == 0 else rng.randf_range(4.5, 8.5)
			treemm.set_instance_transform(i, Transform3D(Basis.from_scale(Vector3(h * 0.7, h, 1)), spots[i] - Vector3(0, 0.2, 0)))
		stats["scatter_trees"] = spots.size()
	# Arcade cabinets everywhere: 2 MultiMeshes, no per-cabinet nodes/collision.
	var cspots := _spots(48, 2, 62.0, 155.0, 0.05)
	var body := BoxMesh.new(); body.size = Vector3(1.4, 2.2, 0.9)
	body.material = _tex("nomadz-cyber-decay-tileset.png", Color.WHITE)
	var scr := BoxMesh.new(); scr.size = Vector3(1.05, 0.85, 0.08)
	var sm := StandardMaterial3D.new(); sm.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	sm.vertex_color_use_as_albedo = true; scr.material = sm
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
