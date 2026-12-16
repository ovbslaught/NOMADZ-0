extends Node3D
## Real-asset scenes (2026-12-10). No greybox models: every visible model is
## an actual file already in the project (or the station GLB converted on the
## VM from Brett's Space Station OBJ, textures embedded). BlendKit .blend
## files are NOT used: all six .blend.import files are valid=false.
## WASD/arrows move Sol, Shift run, Space jump, Q/E turn camera, Esc menu.
## Gamepad (raw joy API, no InputMap/project.godot edit): left stick move
## (radial deadzone), right stick camera, A or B jump (both, because
## Switch Pro face buttons swap vs Xbox in SDL/Godot), RT/RB/L3 sprint,
## Start = menu. 2026-12-10 18:17 lane: NOMADZ avatar lineup in station +
## norfolk; cyberpunk 28 MB removed from station start only.
## 2026-12-10 norfolk lane: norfolk mode instantiates the EXISTING PC
## Bayview builders (scripts/norfolk_graybox.gd terrain + scripts/
## bayview_city.gd merged OSM buildings/streets) + ocean shader plane +
## fever-dream sky, offset so the real street spawn sits at Sol's spawn.
## No data rebuilt, no other scene/script touched; floor fallback if the
## builders or data are missing.
## 2026-12-10 slice 4: exact building collision from the builder mesh's
## own wall/roof faces (no AABB invisible walls), procedural facade/
## asphalt shader (shaders/bayview_city.gdshader - no provenanced photo
## texture was on disk), Sol's visual feet lifted onto the street ribbon
## while he is on a street. bayview_city.gd itself untouched.
## 2026-12-10 slice 8: hoverboard in BOTH real districts, from Brett's own
## board/board.gd (Documents NOMADZ-0, read 2026-12-10: thrust 14, reverse
## 6, vertical 10, yaw 1.8, accel 6, boost x1.8, bank 0.45, pitch 0.18,
## no gravity). Adapted, not copied whole: his kit is a standalone
## CharacterBody3D on InputMap actions this project does not define, so
## the same flight math drives Sol's existing capsule from the raw
## keyboard/joypad input already gathered here. Added what the kit README
## said was missing ("no hover spring yet"): a downward physics ray keeps
## the capsule at least 1.0 m over terrain/roofs, and move_and_slide on
## the unchanged capsule still collides with the exact building trimesh,
## so walls stop/slide the board - it does not clip through buildings.
## Board mesh is own procedural (kit deck 0.7 x 2.4 m + nose/rails/pads);
## the kit scene's SilverSurfer.fbx rider is NOT wired in (Marvel IP).
## Toggle H / pad top face button (Y). Districts only (street data loaded).
@export var mode := "station"
const SKY_EXR := "res://assets/bk_assets/hdrs/sci-fi-above-alien-planet-atmosphere/sci-fi-above-alien-planet-atmosphere_2K.exr"
const CYBER := "res://assets/bk_assets/models/cyberpunk-rigged-character/cyberpunk-rigged-character_gltf_godot.glb"
const BALL := "res://assets/bk_assets/models/ball-character-with-arms-and-legs-rig/ball-character-with-arms-and-legs-rig_gltf_godot.glb"
const NEB := "res://assets/bk_assets/scenes/simple-procedural-nebulae/textures/"
const STATION := "res://assets/station/space_station.glb"
const SHIP := "res://assets/vehicles/BattleSpaceship.obj"
const MEKA := "res://assets/vehicles/meka.glb"
const TANTALUS := "res://assets/characters/roster/tantalus-pilot-02.glb"
const SURVIVOR := "res://assets/characters/space_survivor.glb"
var player: CharacterBody3D
var skin: Node3D
var cam: Camera3D
var yaw := 0.0
var moving := false
var placed: Array[String] = []
var avatars: Array[Node3D] = []
var cam_h := 2.6
var _phase := 0.0
var _amt := 0.0
var _time := 0.0
var _rigs := {}
var _test := false
var _test_frame := 0
var _test_start := Vector3.ZERO
var _env: Environment
var _sun: DirectionalLight3D
var _cam_far := 900.0
var _hm: Image
var _hm_g0 := 0.0
var _street_segs: Array = [] # [ax, az, bx, bz, half_width] in scene space
var _lift := 0.0
var _lift_t := 0.0
var _bld_tris := 0
var _board: Node3D
var _board_on := false
var _board_yaw := 0.0
var _bank := 0.0
var _board_btn := false
var _hover_gap := -1.0
var _cam_dist := 6.0
var _btest := false
var _bt := {}
var _bt_min_gap := 999.0
# Tight player (Brett Dec 10 2026 evening: "the player sucks", tight
# controls, double jumping/double dashing, first/third person). What was
# wrong: velocity was set outright every frame (no accel, no air control
# feel, dash impossible), the analog magnitude sat inside a COMMENT on the
# speed line so a feathered stick ran full speed, jump was held-button
# 5.5 m/s against 14 m/s^2 (floaty, ~1.1 m, no coyote, no buffer, no double),
# and the board only existed in the districts -- H did nothing at the station
# start where Sol actually stands. Speeds stay Brett's 9/20 m/s.
const WALK_MS := 9.0
const RUN_MS := 20.0
const GROUND_ACCEL := 90.0   # m/s^2: full walk in ~0.10 s, sprint ~0.22 s
const GROUND_DECEL := 115.0  # stop from sprint in ~0.17 s, no ice rink
const TURN_ACCEL := 150.0    # pushing against your own momentum
const AIR_ACCEL := 38.0      # steer in the air, never fully committed
const JUMP_MS := 8.6
const DOUBLE_JUMP_MS := 8.2
const GRAV_UP := 22.0
const GRAV_DOWN := 35.0      # snappy fall, no moon float
const TERMINAL_MS := 30.0
const COYOTE_S := 0.12
const BUFFER_S := 0.15
const DASH_MS := 32.0
const DASH_S := 0.16         # ~5.1 m a dash
const DASH_GAP_S := 0.10     # between the two charges, not a lockout
const DASH_CHARGES := 2
var _coyote := 0.0
var _jump_buffer := 0.0
var _air_jumps := 1
var _dash_charges := DASH_CHARGES
var _dash_t := 0.0
var _dash_gap := 0.0
var _dash_regen := 0.0
var _dash_dir := Vector3.ZERO
var _jump_btn := false
var _dash_btn := false
var _view_btn := false
var _was_floor := false
var _first_person := false
var _pitch := 0.0
var _cam_y := -9999.0
var _input_override := {} # autotest harness only; empty in play
# Real Bayview street intersection in bayview-city.json metres (UTM bbox
# centre origin, north = -Z): E Ocean View Ave, probed 2026-12-10 -
# nearest building 23.7 m, x5 terrain ground there 10.15 m, crew row and
# the first 10 m forward all on/near street ribbons.
const BV_SPAWN := Vector2(390.76, -207.97)
# [file, label, card_width_m, scale] - widths/scales from avatars_test.gd.
# Stinky Cheeks left out of the start lineup (radio fly, not featured).
const LINEUP := [
	["node", "NODE", 0.55, 1.0], ["fritz", "FRITZ", 0.56, 1.0],
	["nora", "NORA", 0.42, 1.0], ["spiff", "SPIFF", 0.62, 1.0],
	["ash", "ASH", 0.70, 0.88], ["nova", "NOVA", 0.60, 0.90],
	["widget", "WIDGET", 0.52, 0.85],
]

func _ready() -> void:
	_sky_and_light()
	match mode:
		"station": _station()
		"garden": _garden()
		"ship": _ship()
		_: _norfolk()
	_make_sol(Vector3(0, 0.3, 10) if mode == "station" else Vector3(0, 0.3, 8))
	# Slice 7: one game. Station aisle ring -> Norfolk; Bayview street
	# ring -> Ocean View (Ocean View already rings back). Scene swaps,
	# separate DEM tiles; no project.godot edit.
	if mode == "station":
		_portal_ring("Portal_Norfolk", "NORFOLK", Vector3(0, 2.2, -12), Color(0.2, 0.9, 1.0), "res://norfolk_real_dressing.tscn")
	elif mode not in ["garden", "ship"] and _hm != null:
		var p := _street_portal_point()
		_portal_ring("Portal_OceanView", "OCEAN VIEW", Vector3(p.x, _norfolk_y(p.x, p.y) + 2.2, p.y), Color(1.0, 0.4, 0.7), "res://ocean_view_real.tscn")
	cam = Camera3D.new(); cam.far = _cam_far; add_child(cam); cam.current = true
	var layer := CanvasLayer.new(); add_child(layer)
	var hud := Label.new(); hud.position = Vector2(16, 12)
	hud.text = "SOL  WASD/stick  Shift/RT run  Space/A jump x2  F/X dash x2  V/R3 first-third  BOARD H/Y: W thrust A/D steer Space up C down  Esc menu"
	hud.add_theme_color_override("font_color", Color(0.55, 0.95, 1.0))
	hud.add_theme_color_override("font_shadow_color", Color.BLACK)
	layer.add_child(hud)
	# SOL god-mode dev gadget (Dec 10): F9/pad-Back, dev gate inside script.
	if ResourceLoader.exists("res://scripts/godmode_gadget.gd"):
		add_child(load("res://scripts/godmode_gadget.gd").new())
	_init_tests()

func _init_tests() -> void:
	var args := OS.get_cmdline_user_args()
	_btest = "--board-autotest" in args
	_test = _btest or "--real-autotest" in args # _test also blocks portal travel
	if _test: _test_start = player.global_position

func _street_portal_point() -> Vector2:
	# On a real street centreline 16-34 m from spawn (0,8), near 24 m,
	# east preferred, so the ring is never inside a solid building.
	var best := Vector2(24, 8); var bs := 1e9
	for s in _street_segs:
		for t in [0.25, 0.5, 0.75]:
			var p := Vector2(lerpf(s[0], s[2], t), lerpf(s[1], s[3], t))
			var d := p.distance_to(Vector2(0, 8))
			if d < 16.0 or d > 34.0: continue
			var sc := absf(d - 24.0) - p.x * 0.2
			if sc < bs: bs = sc; best = p
	return best

func _portal_ring(nm: String, text: String, pos: Vector3, col: Color, target: String) -> void:
	if not ResourceLoader.exists(target): return
	var area := Area3D.new(); area.name = nm; area.position = pos
	var cs := CollisionShape3D.new(); var sph := SphereShape3D.new()
	sph.radius = 3.5; cs.shape = sph; area.add_child(cs)
	var mi := MeshInstance3D.new(); var torus := TorusMesh.new()
	torus.inner_radius = 2.82; torus.outer_radius = 3.0
	torus.rings = 32; torus.ring_segments = 8; mi.mesh = torus
	var m := StandardMaterial3D.new(); m.albedo_color = col
	m.emission_enabled = true; m.emission = col
	m.emission_energy_multiplier = 2.0
	m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	mi.material_override = m; mi.rotation.x = PI / 2.0 # upright ring
	area.add_child(mi)
	var l := Label3D.new(); l.text = text; l.position = Vector3(0, 4.2, 0)
	l.billboard = BaseMaterial3D.BILLBOARD_ENABLED; l.font_size = 128
	l.pixel_size = 0.01; l.modulate = col; l.outline_size = 16
	area.add_child(l)
	area.body_entered.connect(func(body: Node3D) -> void:
		if body == player and not _test:
			get_tree().change_scene_to_file.call_deferred(target))
	add_child(area); placed.append(nm.to_lower())

func _sky_and_light() -> void:
	var we := WorldEnvironment.new(); var env := Environment.new()
	if ResourceLoader.exists(SKY_EXR):
		var sky := Sky.new(); var pan := PanoramaSkyMaterial.new()
		pan.panorama = load(SKY_EXR); sky.sky_material = pan
		env.background_mode = Environment.BG_SKY; env.sky = sky
		env.ambient_light_source = Environment.AMBIENT_SOURCE_SKY; env.ambient_light_energy = 0.7
		placed.append("blendkit_exr_sky")
	else:
		env.background_mode = Environment.BG_COLOR; env.background_color = Color(0.02, 0.02, 0.07)
		env.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR; env.ambient_light_color = Color(0.45, 0.5, 0.7); env.ambient_light_energy = 0.8
	we.environment = env; add_child(we); _env = env
	var sun := DirectionalLight3D.new(); sun.rotation_degrees = Vector3(-48, -35, 0)
	sun.light_energy = 1.2; sun.shadow_enabled = true; add_child(sun); _sun = sun

func _model(path: String, pos: Vector3, scl := 1.0, ry := 0.0, anim := "") -> Node3D:
	if not ResourceLoader.exists(path): push_warning("missing " + path); return null
	var r: Resource = load(path); var n: Node3D
	if r is PackedScene: n = (r as PackedScene).instantiate() as Node3D
	elif r is Mesh:
		var mi := MeshInstance3D.new(); mi.mesh = r as Mesh; n = mi
	if n == null: return null
	n.position = pos; n.scale = Vector3.ONE * scl; n.rotation.y = ry; add_child(n)
	placed.append(path.get_file())
	if anim != "": _play(n, anim)
	return n

func _play(root: Node, needle: String) -> void:
	for c in root.find_children("*", "AnimationPlayer", true, false):
		var ap := c as AnimationPlayer
		for a in ap.get_animation_list():
			if needle.to_lower() in String(a).to_lower():
				ap.get_animation(a).loop_mode = Animation.LOOP_LINEAR; ap.play(a); return

func _station_glb(pos: Vector3, scl: float) -> void:
	# Runtime GLTF: works on F6 even if the editor has not imported it yet.
	var doc := GLTFDocument.new(); var st := GLTFState.new()
	if doc.append_from_file(ProjectSettings.globalize_path(STATION), st) != OK:
		push_warning("station GLB load failed"); return
	var n := doc.generate_scene(st) as Node3D
	n.position = pos; n.scale = Vector3.ONE * scl; add_child(n); placed.append("space_station.glb")

func _floor(pos: Vector3, size: Vector2, tex := "", normal := "") -> void:
	var body := StaticBody3D.new(); body.position = pos; add_child(body)
	var cs := CollisionShape3D.new(); var box := BoxShape3D.new()
	box.size = Vector3(size.x, 0.2, size.y); cs.shape = box; cs.position.y = -0.1; body.add_child(cs)
	if tex == "": return
	var mi := MeshInstance3D.new(); var pm := PlaneMesh.new(); pm.size = size
	var m := StandardMaterial3D.new()
	m.albedo_color = Color(0.08, 0.08, 0.13)
	if ResourceLoader.exists(tex): m.albedo_color = Color.WHITE; m.albedo_texture = load(tex); placed.append(tex.get_file())
	if normal != "" and ResourceLoader.exists(normal):
		m.normal_enabled = true; m.normal_texture = load(normal)
	m.uv1_scale = Vector3(14, 14, 1); m.set("texture_repeat", 1)
	m.roughness = 0.95; pm.material = m; mi.mesh = pm; body.add_child(mi)

func _station() -> void:
	# Station GLB (2,751,132 B, AABB 386.3 x 148.8 x 527.4 source units,
	# probed in Godot 2026-12-10) at 0.2 = 77 x 30 x 105 m, centred behind
	# the ship so its near edge sits ~42 m past spawn, clear of the deck.
	if FileAccess.file_exists(STATION): _station_glb(Vector3(0, 12, -95), 0.2)
	_floor(Vector3.ZERO, Vector2(70, 70), NEB + "diffuse.jpg", NEB + "normal.jpg")
	_model(SHIP, Vector3(0, 2.0, -22), 1.8, PI / 2.0)
	# CYBER (28,357,000 B) deliberately NOT in the start scene: first-F6 hitch.
	# Dropped from norfolk too in the Bayview lane.
	_lineup(5.5)
	_model(TANTALUS, Vector3(9.5, 0, 2), 1.0, -0.5, "walk")
	_model(SURVIVOR, Vector3(-9.5, 0, 2), 1.0, 0.5, "idle")
	_model(BALL, Vector3(7, 0, -2), 0.8, 2.6)
	_model(MEKA, Vector3(-7, 0, -2), 2.2, 0.7)
	_label("SOL SPACEMAN START — station + ship + rigged crew", Vector3(0, 6, -6))

func _garden() -> void:
	_floor(Vector3.ZERO, Vector2(90, 90), NEB + "diffuse.jpg", NEB + "normal.jpg")
	var rng := RandomNumberGenerator.new(); rng.seed = 1313
	for i in 70: # actual BlendKit nebulae-set Grass/Sakura textures, alpha billboards
		var sakura := i % 4 == 0
		_billboard(NEB + ("Sakura.png" if sakura else "Grass.png"),
			Vector3(rng.randf_range(-38, 38), 2.2 if sakura else 0.8, rng.randf_range(-38, 30)),
			Vector2(4.5, 4.5) if sakura else Vector2(1.8, 1.6))
	_model(BALL, Vector3(5, 0, 2), 0.9, 2.8)
	_model(MEKA, Vector3(-6, 0, 0), 2.4, 0.6)
	_model(SHIP, Vector3(18, 16, -42), 1.4, 0.8)
	_label("ALIEN GARDEN — BlendKit sky + sakura/grass", Vector3(0, 6, -8))

func _ship() -> void:
	_floor(Vector3(0, 0, 10), Vector2(50, 30), NEB + "diffuse.jpg", NEB + "normal.jpg")
	_model(SHIP, Vector3(0, 1.0, -16), 1.6, PI / 2.0) # 19,281-vert BattleSpaceship, untextured OBJ
	_model(TANTALUS, Vector3(4, 0, 6), 1.0, -0.4, "walk")
	_model(MEKA, Vector3(-5, 0, 5), 2.2, 0.5)
	_label("SHIP DECK — BattleSpaceship (OBJ has no textures)", Vector3(0, 7, -4))

func _hm_v(i: int, j: int) -> float:
	# Same math as bayview_city.gd _v/_ground: STEP-3 terrain mesh vertices,
	# -3..14 m DEM, TRUE 1:1 metres. Keep in sync with that script.
	return lerpf(-3.0, 14.0, _hm.get_pixel(clampi(i, 0, 225) * 3, clampi(j, 0, 198) * 3).r)

func _hm_ground(x: float, z: float) -> float:
	var fx := clampf((x + 1355.0) / 2710.0 * 226.0, 0.0, 224.99)
	var fz := clampf((z + 1198.0) / 2396.0 * 199.0, 0.0, 197.99)
	var i := int(fx); var j := int(fz)
	return lerpf(lerpf(_hm_v(i, j), _hm_v(i + 1, j), fx - i), lerpf(_hm_v(i, j + 1), _hm_v(i + 1, j + 1), fx - i), fz - j)

func _norfolk_y(x: float, z: float) -> float:
	# Scene x/z -> terrain height in scene space (world offset in _norfolk
	# puts BV_SPAWN at (0, 0, 8), Sol's spawn). +0.25 = street ribbon lift
	# in bayview_city.gd, so the crew stand on the road, not in it.
	return _hm_ground(x + BV_SPAWN.x, z - 8.0 + BV_SPAWN.y) - _hm_g0 + 0.25

func _norfolk_ground_y(x: float, z: float) -> float:
	return _norfolk_y(x, z) - 0.25 # bare terrain, no street ribbon lift

func _norfolk() -> void:
	var need := ["res://scripts/norfolk_graybox.gd", "res://scripts/bayview_city.gd",
		"res://assets/norfolk/bayview-city.json", "res://assets/norfolk/bayview-heightmap.png"]
	for n in need:
		if not _exists(n):
			push_warning("Bayview builder/data missing, floor fallback: " + n)
			_floor(Vector3.ZERO, Vector2(80, 80), NEB + "diffuse.jpg", NEB + "normal.jpg")
			_lineup(2.5)
			_label("NORFOLK - city data missing, fallback floor", Vector3(0, 6, -10))
			return
	_hm = (load("res://assets/norfolk/bayview-heightmap.png") as Texture2D).get_image()
	_hm_g0 = _hm_ground(BV_SPAWN.x, BV_SPAWN.y)
	# One offset parent: builders keep their own real-metre coordinates,
	# the street spawn lands at (0, 0, 8). Terrain trimesh collision is
	# built runtime-only inside norfolk_graybox.gd; buildings/streets are
	# one merged vertex-colour mesh, NO building collision (builder limit).
	var world := Node3D.new(); world.name = "Bayview"
	world.position = Vector3(-BV_SPAWN.x, -_hm_g0, 8.0 - BV_SPAWN.y)
	add_child(world)
	var city: MeshInstance3D
	for pair in [["BayviewTerrain", need[0]], ["BayviewCity", need[1]]]:
		var n: Node3D = (load(pair[1]) as GDScript).new()
		n.name = pair[0]; world.add_child(n)
		if pair[0] == "BayviewCity": city = n as MeshInstance3D
	# Ocean: same plane/shader as norfolk_graybox.tscn (y = 0 in data space,
	# subdivided for the vertex waves); flat material if the shader is gone.
	var ocean := MeshInstance3D.new(); ocean.name = "Ocean"
	var pm := PlaneMesh.new(); pm.size = Vector2(2710, 2396)
	pm.subdivide_width = 128; pm.subdivide_depth = 128
	if _exists("res://shaders/ocean_water.gdshader"):
		var sm := ShaderMaterial.new(); sm.shader = load("res://shaders/ocean_water.gdshader")
		pm.material = sm
	else:
		var m := StandardMaterial3D.new(); m.albedo_color = Color(0.02, 0.25, 0.45)
		m.roughness = 0.15; pm.material = m
	ocean.mesh = pm; world.add_child(ocean)
	var data: Dictionary = JSON.parse_string(FileAccess.get_file_as_string(need[2]))
	placed.append("bayview_buildings_%d_streets_%d" % [data.buildings.size(), data.streets.size()])
	_dress_city(city, data)
	_street_life(data, BV_SPAWN, 13131, _norfolk_ground_y) # slice 9
	_lift = 0.25 # spawn is on a street; _physics_process keeps it honest
	# Fever-dream sky + pink depth fog, values from norfolk_graybox.tscn.
	if _exists("res://shaders/fever_dream_sky.gdshader"):
		var sky := Sky.new(); var sm2 := ShaderMaterial.new()
		sm2.shader = load("res://shaders/fever_dream_sky.gdshader")
		sky.sky_material = sm2
		_env.background_mode = Environment.BG_SKY; _env.sky = sky
		_env.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
		_env.ambient_light_color = Color(0.705882, 0.501961, 0.607843); _env.ambient_light_energy = 0.35
		placed.append("fever_dream_sky")
	_env.fog_enabled = true; _env.fog_mode = Environment.FOG_MODE_DEPTH
	_env.fog_light_color = Color(0.901961, 0.415686, 0.478431); _env.fog_sky_affect = 0.0
	_env.fog_depth_begin = 350.0; _env.fog_depth_end = 1800.0
	_sun.light_color = Color(1, 0.76, 0.58); _sun.directional_shadow_max_distance = 250.0
	_cam_far = 2000.0
	_lineup(2.5, _norfolk_y)
	# CYBER (28,357,000 B) dropped here too: first-F6 hitch. Rest of the
	# cast pushed to the flanks, feet sampled onto the real terrain.
	_model(TANTALUS, Vector3(-12, _norfolk_y(-12, 4), 4), 1.0, 0.4, "walk")
	_model(BALL, Vector3(12, _norfolk_y(12, -4), -4), 0.8, 2.4)
	_model(MEKA, Vector3(-12, _norfolk_y(-12, -6), -6), 2.4, 0.7)
	_model(SURVIVOR, Vector3(11, _norfolk_y(11, 6), 6), 1.0, 0.0, "idle")
	_model(SHIP, Vector3(-16, 20, -55), 1.5, 0.9)
	_label("NORFOLK - BAYVIEW, real buildings + streets + terrain", Vector3(0, 8, -18))


func _dress_city(city: MeshInstance3D, data: Dictionary) -> void:
	# Post-process the builder's merged mesh IN THIS SCENE ONLY (the
	# graybox scene keeps the plain builder). Builder vertex colours
	# separate the parts exactly: walls r >= 0.58, roofs 0.30, streets
	# 0.16 (bayview_city.gd). Any mismatch degrades to the plain mesh.
	if city == null or city.mesh == null or city.mesh.get_surface_count() == 0: return
	var arrays := city.mesh.surface_get_arrays(0)
	var verts: PackedVector3Array = arrays[Mesh.ARRAY_VERTEX]
	var cols: PackedColorArray = arrays[Mesh.ARRAY_COLOR]
	if verts.is_empty() or cols.size() != verts.size(): return
	# 1) Exact collision: the actual wall+roof triangles, streets left
	# out (terrain trimesh already carries the player; floating ribbon
	# edges would snag the capsule). Backface on: OSM winding varies and
	# the builder renders cull-disabled for the same reason.
	var faces := PackedVector3Array()
	for i in range(0, verts.size() - 2, 3):
		if cols[i].r > 0.23:
			faces.append(verts[i]); faces.append(verts[i + 1]); faces.append(verts[i + 2])
	if faces.size() > 0:
		var body := StaticBody3D.new(); body.name = "BayviewBuildingCollision"
		var cs := CollisionShape3D.new()
		var shape := ConcavePolygonShape3D.new()
		shape.set_faces(faces); shape.backface_collision = true
		cs.shape = shape; body.add_child(cs); city.add_child(body)
		_bld_tris = faces.size() / 3
		placed.append("building_collision_tris_%d" % _bld_tris)
	# 2) UVs the builder never wrote, rebuilt by replaying its exact
	# vertex order over the same JSON (buildings walls+roof, then
	# streets; SurfaceTool unindexed). Count must match or we skip the
	# shader rather than dress the wrong triangles.
	var uv := PackedVector2Array()
	var bi := 0
	for b in data.buildings:
		bi += 1
		var poly := PackedVector2Array()
		for q in b[1]: poly.append(Vector2(q[0], q[1]))
		var top := float(b[0]); var per := float(bi) * 7.31 # vary window bays
		for k in poly.size():
			var a2 := poly[k]; var b2 := poly[(k + 1) % poly.size()]
			var u1 := per + a2.distance_to(b2)
			# builder order: a, bb, bt / a, bt, at; base is ground - 1.2
			for t in [Vector2(per, -1.2), Vector2(u1, -1.2), Vector2(u1, top),
					Vector2(per, -1.2), Vector2(u1, top), Vector2(per, top)]:
				uv.append(t)
			per = u1
		var idx := Geometry2D.triangulate_polygon(poly)
		for k in range(0, idx.size(), 3):
			for j in 3: uv.append(poly[idx[k + j]])
	for st in data.streets:
		var hw := float(st[0]) / 2.0; var pts: Array = st[1]; var along := 0.0
		for k in pts.size() - 1:
			var a2 := Vector2(pts[k][0], pts[k][1])
			var b2 := Vector2(pts[k + 1][0], pts[k + 1][1])
			if a2.distance_to(b2) < 0.1: continue
			var v1 := along + a2.distance_to(b2)
			for t in [Vector2(-1, along), Vector2(1, along), Vector2(1, v1),
					Vector2(-1, along), Vector2(1, v1), Vector2(-1, v1)]:
				uv.append(t)
			along = v1
			_street_segs.append([a2.x - BV_SPAWN.x, a2.y - BV_SPAWN.y + 8.0,
				b2.x - BV_SPAWN.x, b2.y - BV_SPAWN.y + 8.0, hw])
	if uv.size() != verts.size():
		push_warning("Bayview UV replay %d != mesh %d, plain colours kept" % [uv.size(), verts.size()])
		return
	arrays[Mesh.ARRAY_TEX_UV] = uv
	var m := ArrayMesh.new()
	m.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays)
	city.mesh = m
	if _exists("res://shaders/bayview_city.gdshader"):
		var sm := ShaderMaterial.new()
		sm.shader = load("res://shaders/bayview_city.gdshader")
		city.material_override = sm
		placed.append("bayview_city_shader")

## 2026-12-10 slice 9: street life in both real districts. PC asset check
## first: no tree/streetlight GLB in the project (only indoor Kenney
## furniture lamps under addons/cogito), so this is own procedural
## geometry, said plainly. MultiMesh only (5 draw calls per district,
## zero dynamic lights - lamp heads are emissive), fixed seed, placed
## from the SAME OSM street centrelines + building footprints the
## builders use: trees/bushes offset into the verges/yards and rejected
## if on any street ribbon, inside/near any building, underwater, or
## too close to spawn/portal/each other; lamps at the kerb edge,
## alternating sides, arm over the real street. Terrain-sampled Y.
## No collision bodies (hundreds of shapes for decoration would cost
## more than they are worth; buildings/terrain stay solid).
func _life_cells(g: Dictionary, a: Vector2, b: Vector2, pad: float, idx: int) -> void:
	var lo := Vector2(minf(a.x, b.x) - pad, minf(a.y, b.y) - pad)
	var hi := Vector2(maxf(a.x, b.x) + pad, maxf(a.y, b.y) + pad)
	for cx in range(floori(lo.x / 40.0), floori(hi.x / 40.0) + 1):
		for cz in range(floori(lo.y / 40.0), floori(hi.y / 40.0) + 1):
			var k := Vector2i(cx, cz)
			if not g.has(k): g[k] = []
			g[k].append(idx)

func _life_clear(p: Vector2, street_extra: float, bld_margin: float,
		sgrid: Dictionary, bgrid: Dictionary, polys: Array) -> bool:
	var k := Vector2i(floori(p.x / 40.0), floori(p.y / 40.0))
	for i in sgrid.get(k, []):
		var s: Array = _street_segs[i]
		if p.distance_to(Geometry2D.get_closest_point_to_segment(p,
				Vector2(s[0], s[1]), Vector2(s[2], s[3]))) <= float(s[4]) + street_extra:
			return false
	for i in bgrid.get(k, []):
		var poly: PackedVector2Array = polys[i]
		if Geometry2D.is_point_in_polygon(p, poly): return false
		for j in poly.size():
			if p.distance_to(Geometry2D.get_closest_point_to_segment(p,
					poly[j], poly[(j + 1) % poly.size()])) < bld_margin:
				return false
	return true

func _life_mm(nm: String, mesh: Mesh, xf: Array, cols: Array = []) -> int:
	if xf.is_empty(): return 0
	var mm := MultiMesh.new()
	mm.transform_format = MultiMesh.TRANSFORM_3D
	mm.use_colors = not cols.is_empty()
	mm.mesh = mesh
	mm.instance_count = xf.size()
	for i in xf.size():
		mm.set_instance_transform(i, xf[i])
		if not cols.is_empty(): mm.set_instance_color(i, cols[i])
	var big := AABB(Vector3(-2500, -200, -2500), Vector3(5000, 500, 5000))
	mm.custom_aabb = big
	var mi := MultiMeshInstance3D.new(); mi.name = nm
	mi.multimesh = mm; mi.custom_aabb = big; add_child(mi)
	var arr := mesh.surface_get_arrays(0)
	var idx: PackedInt32Array = arr[Mesh.ARRAY_INDEX] if arr[Mesh.ARRAY_INDEX] != null else PackedInt32Array()
	var tris := (idx.size() if not idx.is_empty() else (arr[Mesh.ARRAY_VERTEX] as PackedVector3Array).size()) / 3
	return tris * xf.size()

func _life_mat(col: Color, rough := 1.0) -> StandardMaterial3D:
	var m := StandardMaterial3D.new(); m.albedo_color = col; m.roughness = rough
	return m

func _street_life(data: Dictionary, spawn: Vector2, seed_v: int, y_fn: Callable) -> void:
	if _street_segs.is_empty(): return
	var t0 := Time.get_ticks_msec()
	var rng := RandomNumberGenerator.new(); rng.seed = seed_v
	var polys: Array = []; var bgrid := {}; var sgrid := {}
	for b in data.buildings:
		var poly := PackedVector2Array()
		for q in b[1]:
			poly.append(Vector2(float(q[0]) - spawn.x, float(q[1]) - spawn.y + 8.0))
		if poly.size() < 3: continue
		var lo := poly[0]; var hi := poly[0]
		for q in poly: lo = lo.min(q); hi = hi.max(q)
		_life_cells(bgrid, lo, hi, 4.0, polys.size()); polys.append(poly)
	for i in _street_segs.size():
		var s: Array = _street_segs[i]
		_life_cells(sgrid, Vector2(s[0], s[1]), Vector2(s[2], s[3]), 10.0, i)
	var portal := _street_portal_point()
	var sea_y := -_hm_g0 # scene Y of data-space 0 (the ocean plane)
	var trees: Array = []; var lamps: Array = []; var bushes: Array = []
	var tgrid := {}
	var lamp_side := 1.0
	for st in data.streets:
		var hw := float(st[0]) / 2.0; var pts: Array = st[1]
		var next_t := rng.randf_range(2.0, 12.0)
		var next_l := rng.randf_range(10.0, 34.0)
		var next_b := rng.randf_range(4.0, 20.0)
		var done := 0.0
		for k in pts.size() - 1:
			var a := Vector2(float(pts[k][0]) - spawn.x, float(pts[k][1]) - spawn.y + 8.0)
			var b := Vector2(float(pts[k + 1][0]) - spawn.x, float(pts[k + 1][1]) - spawn.y + 8.0)
			var seg := a.distance_to(b)
			if seg < 0.1: continue
			var dir := (b - a) / seg; var nrm := Vector2(-dir.y, dir.x)
			while next_t < done + seg or next_l < done + seg or next_b < done + seg:
				var which := 0
				var at := next_t
				if next_l < at: which = 1; at = next_l
				if next_b < at: which = 2; at = next_b
				var c := a + dir * (at - done)
				if which == 0:
					next_t += rng.randf_range(13.0, 21.0)
					var side := 1.0 if rng.randf() < 0.5 else -1.0
					for try_i in 2: # preferred side, then the other
						var p := c + nrm * side * (hw + rng.randf_range(4.5, 13.0))
						side = -side
						if p.distance_to(Vector2(0, 8)) < 17.0 or p.distance_to(portal) < 10.0: continue
						if not _life_clear(p, 2.0, 2.5, sgrid, bgrid, polys): continue
						var kk := Vector2i(floori(p.x / 8.0), floori(p.y / 8.0)); var crowded := false
						for dx in [-1, 0, 1]:
							for dz in [-1, 0, 1]:
								for q in tgrid.get(kk + Vector2i(dx, dz), []):
									if p.distance_to(q) < 7.5: crowded = true
						if crowded: continue
						var y := float(y_fn.call(p.x, p.y))
						if y < sea_y + 1.0: continue
						if not tgrid.has(kk): tgrid[kk] = []
						tgrid[kk].append(p)
						trees.append([p, y, rng.randf_range(0.85, 1.4), rng.randf() * TAU, rng.randf()])
						break
				elif which == 1:
					next_l += 44.0; lamp_side = -lamp_side
					var side2 := lamp_side
					for try_i in 2:
						var p := c + nrm * side2 * (hw + 1.3)
						var toward := -nrm * side2; side2 = -side2
						if p.distance_to(Vector2(0, 8)) < 9.0 or p.distance_to(portal) < 7.0: continue
						if not _life_clear(p, 0.3, 0.8, sgrid, bgrid, polys): continue
						var y := float(y_fn.call(p.x, p.y))
						if y < sea_y + 0.5: continue
						lamps.append([p, y, toward]); break
				else:
					next_b += rng.randf_range(20.0, 34.0)
					var side3 := 1.0 if rng.randf() < 0.5 else -1.0
					var p := c + nrm * side3 * (hw + rng.randf_range(2.5, 7.0))
					if p.distance_to(Vector2(0, 8)) >= 14.0 and p.distance_to(portal) >= 8.0 \
							and _life_clear(p, 1.0, 1.2, sgrid, bgrid, polys):
						var y := float(y_fn.call(p.x, p.y))
						if y >= sea_y + 1.0:
							bushes.append([p, y, rng.randf_range(0.7, 1.3), rng.randf() * TAU, rng.randf()])
			done += seg
	# Meshes: low-segment primitives, fever-dream palette (teal canopy
	# majority, purple/pink/orange accents, cyan lamp heads).
	var trunk := CylinderMesh.new(); trunk.top_radius = 0.11; trunk.bottom_radius = 0.19
	trunk.height = 3.4; trunk.radial_segments = 6; trunk.rings = 1
	trunk.cap_top = false; trunk.cap_bottom = false
	trunk.material = _life_mat(Color(0.16, 0.09, 0.13))
	var canopy := SphereMesh.new(); canopy.radius = 1.9; canopy.height = 3.8
	canopy.radial_segments = 8; canopy.rings = 3
	var cm := _life_mat(Color.WHITE); cm.vertex_color_use_as_albedo = true
	canopy.material = cm
	var pole := CylinderMesh.new(); pole.top_radius = 0.06; pole.bottom_radius = 0.09
	pole.height = 6.0; pole.radial_segments = 6; pole.rings = 1
	pole.cap_top = false; pole.cap_bottom = false
	pole.material = _life_mat(Color(0.10, 0.10, 0.16), 0.5)
	var arm := BoxMesh.new(); arm.size = Vector3(1.7, 0.08, 0.08)
	arm.material = pole.material
	var head := SphereMesh.new(); head.radius = 0.22; head.height = 0.44
	head.radial_segments = 6; head.rings = 2
	var hm2 := StandardMaterial3D.new(); hm2.albedo_color = Color(0.35, 0.95, 1.0)
	hm2.emission_enabled = true; hm2.emission = Color(0.35, 0.95, 1.0)
	hm2.emission_energy_multiplier = 2.5
	hm2.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	head.material = hm2
	var palette := [Color(0.05, 0.32, 0.26), Color(0.07, 0.42, 0.30), Color(0.10, 0.38, 0.20),
		Color(0.05, 0.32, 0.26), Color(0.07, 0.42, 0.30), Color(0.28, 0.12, 0.42),
		Color(0.62, 0.20, 0.42), Color(0.85, 0.38, 0.30), Color(0.10, 0.38, 0.20),
		Color(0.45, 0.16, 0.50)]
	var xf_t: Array = []; var xf_c: Array = []; var col_c: Array = []
	for t in trees:
		var p: Vector2 = t[0]; var y: float = t[1]; var s: float = t[2]; var yaw: float = t[3]
		var bas := Basis(Vector3.UP, yaw).scaled(Vector3.ONE * s)
		xf_t.append(Transform3D(bas, Vector3(p.x, y + 1.7 * s - 0.15, p.y)))
		var col: Color = palette[mini(int(float(t[4]) * 10.0), 9)]
		xf_c.append(Transform3D(bas, Vector3(p.x, y + 5.0 * s, p.y))); col_c.append(col)
		var off := Basis(Vector3.UP, yaw) * Vector3(1.15, 0, 0.45) * s
		xf_c.append(Transform3D(Basis(Vector3.UP, yaw).scaled(Vector3.ONE * s * 0.62),
			Vector3(p.x, y + 6.3 * s, p.y) + off)); col_c.append(col.lightened(0.12))
	for t in bushes: # same canopy mesh, ground blobs
		var p: Vector2 = t[0]; var y: float = t[1]; var s: float = t[2] * 0.34
		xf_c.append(Transform3D(Basis(Vector3.UP, float(t[3])).scaled(Vector3(s, s * 0.75, s)),
			Vector3(p.x, y + 1.1 * s, p.y)))
		col_c.append(palette[mini(int(float(t[4]) * 10.0), 9)].darkened(0.1))
	var xf_p: Array = []; var xf_a: Array = []; var xf_h: Array = []
	for l in lamps:
		var p: Vector2 = l[0]; var y: float = l[1]; var toward: Vector2 = l[2]
		var yaw := atan2(-toward.y, toward.x) # local +X toward the street
		xf_p.append(Transform3D(Basis.IDENTITY, Vector3(p.x, y + 3.0 - 0.1, p.y)))
		xf_a.append(Transform3D(Basis(Vector3.UP, yaw),
			Vector3(p.x + toward.x * 0.8, y + 5.85, p.y + toward.y * 0.8)))
		xf_h.append(Transform3D(Basis.IDENTITY,
			Vector3(p.x + toward.x * 1.6, y + 5.75, p.y + toward.y * 1.6)))
	var tris := _life_mm("TreeTrunks", trunk, xf_t) + _life_mm("TreeCanopies", canopy, xf_c, col_c) \
		+ _life_mm("LampPoles", pole, xf_p) + _life_mm("LampArms", arm, xf_a) \
		+ _life_mm("LampHeads", head, xf_h)
	placed.append("trees_%d_lamps_%d_bushes_%d" % [trees.size(), lamps.size(), bushes.size()])
	print("STREETLIFE seed=", seed_v, " trees=", trees.size(), " lamps=", lamps.size(),
		" bushes=", bushes.size(), " canopy_instances=", xf_c.size(),
		" total_tris=", tris, " draw_calls=5 dynamic_lights=0 build_ms=", Time.get_ticks_msec() - t0)
	_parked_cars(data, spawn, seed_v, y_fn, sgrid, bgrid, polys, portal, sea_y)

## 2026-12-11: parked cars in both real districts, the slice-9 street-life
## pattern continued. Separate fixed seed, called AFTER the trees/lamps/
## bushes are placed, so their RNG stream and positions are untouched.
## Candidates walk the SAME OSM centrelines: centre 1.1 m inside the kerb
## edge (body edge 0.2 m off the kerb), facing with right-hand traffic for
## that side, Y on the street ribbon (bare terrain + 0.25, the builders'
## lift), pitched to the ribbon slope. Rejected at intersections and sharp
## bends (any non-parallel street within its half-width + 2.8 m), if any
## footprint corner is inside/within 0.3 m of a building, underwater, on a
## slope over 1.6 m end to end, within 18 m of spawn / 12 m of the portal,
## or within 7 m of another car. Own low-poly procedural boxes + wheels
## (assets/vehicles is absent on the PC, checked 2026-12-11), MultiMesh only:
## 3 draw calls per district, zero dynamic lights, no collision bodies
## (same decoration call as the trees; buildings/terrain stay solid).
## Deterministic dressing, not surveyed real cars.
func _parked_cars(data: Dictionary, spawn: Vector2, seed_v: int, y_fn: Callable,
		sgrid: Dictionary, bgrid: Dictionary, polys: Array, portal: Vector2,
		sea_y: float) -> void:
	var t0 := Time.get_ticks_msec()
	var rng := RandomNumberGenerator.new(); rng.seed = seed_v * 10 + 7
	var cars: Array = []; var cgrid := {}
	for st in data.streets:
		var hw := float(st[0]) / 2.0; var pts: Array = st[1]
		if hw < 2.6: continue # no room to park and still pass
		var next_c := rng.randf_range(6.0, 18.0)
		var done := 0.0
		for k in pts.size() - 1:
			var a := Vector2(float(pts[k][0]) - spawn.x, float(pts[k][1]) - spawn.y + 8.0)
			var b := Vector2(float(pts[k + 1][0]) - spawn.x, float(pts[k + 1][1]) - spawn.y + 8.0)
			var seg := a.distance_to(b)
			if seg < 0.1: continue
			var dir := (b - a) / seg; var nrm := Vector2(-dir.y, dir.x)
			while next_c < done + seg:
				var at := next_c - done
				next_c += rng.randf_range(20.0, 34.0)
				if rng.randf() > 0.82: continue # gaps, not a solid wall of cars
				if at < 2.5 or at > seg - 2.5: continue # keep the body on this segment
				var side := 1.0 if rng.randf() < 0.5 else -1.0
				var p := a + dir * at + nrm * side * (hw - 1.1)
				if p.distance_to(Vector2(0, 8)) < 18.0 or p.distance_to(portal) < 12.0: continue
				var cell := Vector2i(floori(p.x / 40.0), floori(p.y / 40.0))
				var bad := false
				for i in sgrid.get(cell, []): # intersections / sharp bends stay open
					var s: Array = _street_segs[i]
					var sa := Vector2(s[0], s[1]); var sb := Vector2(s[2], s[3])
					if sa.distance_to(sb) < 0.1: continue
					if absf((sb - sa).normalized().dot(dir)) >= 0.906: continue
					if p.distance_to(Geometry2D.get_closest_point_to_segment(p, sa, sb)) <= float(s[4]) + 2.8:
						bad = true; break
				if bad: continue
				for q in [p, p + dir * 2.2 + nrm * 0.9, p + dir * 2.2 - nrm * 0.9,
						p - dir * 2.2 + nrm * 0.9, p - dir * 2.2 - nrm * 0.9]:
					for i in bgrid.get(cell, []):
						var poly: PackedVector2Array = polys[i]
						if Geometry2D.is_point_in_polygon(q, poly): bad = true; break
						for j in poly.size():
							if q.distance_to(Geometry2D.get_closest_point_to_segment(q,
									poly[j], poly[(j + 1) % poly.size()])) < 0.3:
								bad = true; break
						if bad: break
					if bad: break
				if bad: continue
				var kk := Vector2i(floori(p.x / 8.0), floori(p.y / 8.0))
				for dx in [-1, 0, 1]:
					for dz in [-1, 0, 1]:
						for q in cgrid.get(kk + Vector2i(dx, dz), []):
							if p.distance_to(q) < 7.0: bad = true
				if bad: continue
				var face := dir * side # right-hand traffic: kerb side sets the nose
				var y := float(y_fn.call(p.x, p.y)) + 0.25
				var yf := float(y_fn.call(p.x + face.x * 2.2, p.y + face.y * 2.2)) + 0.25
				var yb := float(y_fn.call(p.x - face.x * 2.2, p.y - face.y * 2.2)) + 0.25
				if y < sea_y + 0.5 or absf(yf - yb) > 1.6: continue
				if not cgrid.has(kk): cgrid[kk] = []
				cgrid[kk].append(p)
				cars.append([p, y, face, atan2(yf - yb, 4.4), rng.randf(), rng.randf()])
			done += seg
	var body := BoxMesh.new(); body.size = Vector3(4.4, 0.58, 1.78)
	var bm := _life_mat(Color.WHITE, 0.38)
	bm.vertex_color_use_as_albedo = true; bm.metallic = 0.25
	body.material = bm
	var cabin := BoxMesh.new(); cabin.size = Vector3(2.2, 0.5, 1.6)
	cabin.material = _life_mat(Color(0.02, 0.04, 0.07), 0.55)
	var wheel := CylinderMesh.new(); wheel.top_radius = 0.33; wheel.bottom_radius = 0.33
	wheel.height = 0.22; wheel.radial_segments = 8; wheel.rings = 1
	wheel.material = _life_mat(Color(0.03, 0.03, 0.04), 0.9)
	var palette := [Color(0.62, 0.64, 0.68), Color(0.16, 0.17, 0.22), Color(0.75, 0.74, 0.72),
		Color(0.10, 0.22, 0.45), Color(0.55, 0.10, 0.12), Color(0.30, 0.33, 0.38),
		Color(0.08, 0.35, 0.38), Color(0.72, 0.42, 0.12), Color(0.28, 0.12, 0.42),
		Color(0.62, 0.20, 0.42)]
	var xf_body: Array = []; var col_body: Array = []
	var xf_cabin: Array = []; var xf_wheel: Array = []
	for c in cars:
		var p: Vector2 = c[0]; var y: float = c[1]; var face: Vector2 = c[2]
		var yaw := atan2(-face.y, face.x) # local +X is the nose, as the lamp arms
		var base := Transform3D(Basis(Vector3.UP, yaw) * Basis(Vector3.BACK, float(c[3])),
			Vector3(p.x, y, p.y))
		var roll := float(c[5]) # sedan majority, some taller/longer, some small
		var len_s := 1.12 if roll < 0.22 else (0.90 if roll > 0.85 else 1.0)
		var h_s := 1.28 if roll < 0.22 else 1.0
		var cab_s := 1.18 if roll < 0.22 else 1.0
		xf_body.append(base * Transform3D(Basis.IDENTITY.scaled(Vector3(len_s, h_s, 1.0)),
			Vector3(0, 0.29 + 0.29 * h_s, 0)))
		col_body.append(palette[mini(int(float(c[4]) * 10.0), 9)])
		xf_cabin.append(base * Transform3D(
			Basis.IDENTITY.scaled(Vector3(len_s * cab_s, h_s, 1.0)),
			Vector3(-0.15 * len_s, 0.27 + 0.83 * h_s, 0)))
		for wx in [-1.45, 1.45]:
			for wz in [-0.82, 0.82]:
				xf_wheel.append(base * Transform3D(Basis(Vector3.RIGHT, PI / 2.0),
					Vector3(wx * len_s, 0.33, wz)))
	var tris := _life_mm("ParkedCarBodies", body, xf_body, col_body) \
		+ _life_mm("ParkedCarCabins", cabin, xf_cabin) \
		+ _life_mm("ParkedCarWheels", wheel, xf_wheel)
	placed.append("parked_cars_%d" % cars.size())
	print("PARKEDCARS seed=", seed_v * 10 + 7, " cars=", cars.size(),
		" wheels=", xf_wheel.size(), " total_tris=", tris,
		" draw_calls=3 dynamic_lights=0 build_ms=", Time.get_ticks_msec() - t0)

func _on_street(x: float, z: float) -> bool:
	for sg in _street_segs:
		var a := Vector2(sg[0], sg[1]); var b := Vector2(sg[2], sg[3])
		if Vector2(x, z).distance_to(Geometry2D.get_closest_point_to_segment(Vector2(x, z), a, b)) <= float(sg[4]):
			return true
	return false

func _billboard(path: String, pos: Vector3, size: Vector2) -> void:
	if not ResourceLoader.exists(path): return
	var mi := MeshInstance3D.new(); var q := QuadMesh.new(); q.size = size
	var m := StandardMaterial3D.new(); m.albedo_texture = load(path)
	m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA_SCISSOR; m.alpha_scissor_threshold = 0.35
	m.billboard_mode = BaseMaterial3D.BILLBOARD_ENABLED; m.cull_mode = BaseMaterial3D.CULL_DISABLED
	q.material = m; mi.mesh = q; mi.position = pos; add_child(mi)
	if path.get_file() not in placed: placed.append(path.get_file())

func _label(text: String, pos: Vector3) -> void:
	var l := Label3D.new(); l.text = text; l.position = pos; l.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	l.font_size = 64; l.pixel_size = 0.008; l.modulate = Color(1, 0.72, 0.8); l.outline_size = 10; add_child(l)

func _exists(path: String) -> bool:
	return ResourceLoader.exists(path) or FileAccess.file_exists(path)

func _avatar(file: String, card_w: float, scl: float) -> Node3D:
	var glb := "res://assets/avatars/%s.glb" % file
	var card := "res://assets/avatars/%s_card.png" % file
	if not _exists(glb) or not _exists("res://scripts/avatar_skin.gd"):
		push_warning("avatar missing " + glb); return null
	var s: Node3D = (load("res://scripts/avatar_skin.gd") as GDScript).new()
	s.set("model_path", glb)
	s.set("card_path", card if _exists(card) else "")
	s.set("character_height_m", 1.75)
	s.set("card_width_m", card_w)
	s.scale = Vector3.ONE * scl
	return s

func _lineup(z: float, y_fn: Callable = Callable()) -> void:
	# Rigged GLB + likeness card, idle (avatar_skin plays idle in its _ready).
	# PI yaw: skins are built facing -Z, the camera starts at +Z of Sol.
	for i in LINEUP.size():
		var r: Array = LINEUP[i]
		var s := _avatar(String(r[0]), float(r[2]), float(r[3]))
		if s == null: continue
		s.name = "Avatar_" + String(r[1])
		var x := (float(i) - 3.0) * 2.2
		s.position = Vector3(x, float(y_fn.call(x, z)) if y_fn.is_valid() else 0.0, z)
		s.rotation.y = PI
		add_child(s); avatars.append(s); placed.append(String(r[0]) + ".glb")
		if String(r[0]) == "fritz": _float_fritz(s) # blue, floating, NO board
		# nameplate removed 2026-12-12 (Brett)

func _float_fritz(s: Node3D) -> void:
	# scripts/fritz_float.gd: 0.38 m hover, slow drift/recline, 10 stardust
	# specks. Guarded so a missing file degrades to standing, never a crash.
	if not ResourceLoader.exists("res://scripts/fritz_float.gd"): return
	var fl: Node3D = load("res://scripts/fritz_float.gd").new()
	fl.name = "FritzFloat"; s.add_child(fl); fl.call("setup", s)

func _make_sol(pos: Vector3) -> void:
	player = CharacterBody3D.new(); player.position = pos; add_child(player)
	var cs := CollisionShape3D.new(); var cap := CapsuleShape3D.new()
	cap.radius = 0.32; cap.height = 1.75; cs.shape = cap; cs.position.y = 0.9; player.add_child(cs)
	player.floor_snap_length = 0.4 # stay glued running downhill/stairs at 20 m/s
	player.floor_max_angle = deg_to_rad(55.0)
	# Sol: rigged Forge7 (106 joints, idle/run_fwd) vertex-painted from his
	# avatar + likeness card. Honest: painted suit palette, not a detailed
	# sculpted spacesuit and not the coat guy.
	skin = _avatar("sol_x", 0.40, 1.0)
	if skin == null: skin = Node3D.new() # degrade, never crash the scene
	else: placed.append("sol_x.glb")
	skin.position.y = _lift # Norfolk only: feet on the 0.25 m ribbon
	player.add_child(skin)

# The GLBs' idle/run_fwd clips are prop-only in the source file: every body
# bone channel is STEP with 2 keys, Godot imports 26/37 tracks and no limb
# track at all (probed 2026-12-10), so play_clip alone = T-pose. This puts
# arms down and swings limbs procedurally on the real skeleton instead.
func _rig(s: Node3D) -> Array:
	if _rigs.has(s.get_instance_id()): return _rigs[s.get_instance_id()]
	var out: Array = []
	var sks := s.find_children("*", "Skeleton3D", true, false)
	if sks.size() > 0:
		var sk := sks[0] as Skeleton3D
		var b := {}
		for key in ["DEF-upper_arm_L_001", "DEF-upper_arm_R_001", "DEF-thigh_L_090", "DEF-thigh_R_097"]:
			for i in sk.get_bone_count():
				if sk.get_bone_name(i).begins_with(key): b[key] = i; break
		out = [sk, b]
	_rigs[s.get_instance_id()] = out
	return out

func _rot_bone(sk: Skeleton3D, b: Dictionary, key: String, rot: Basis) -> void:
	if not b.has(key): return
	var i: int = b[key]
	sk.set_bone_pose_rotation(i, Quaternion(rot * sk.get_bone_rest(i).basis.orthonormalized()))

func _pose(s: Node3D, phase: float, amt: float) -> void:
	if s == null: return
	var r := _rig(s)
	if r.is_empty(): return
	var sk: Skeleton3D = r[0]; var b: Dictionary = r[1]
	var sw := sin(phase) * amt
	_rot_bone(sk, b, "DEF-upper_arm_L_001", Basis(Vector3.RIGHT, -sw * 0.7) * Basis(Vector3.BACK, 1.18))
	_rot_bone(sk, b, "DEF-upper_arm_R_001", Basis(Vector3.RIGHT, sw * 0.7) * Basis(Vector3.BACK, -1.18))
	_rot_bone(sk, b, "DEF-thigh_L_090", Basis(Vector3.RIGHT, sw * 0.6))
	_rot_bone(sk, b, "DEF-thigh_R_097", Basis(Vector3.RIGHT, -sw * 0.6))

func _pose_fritz(s: Node3D, t: float) -> void:
	# Hanging relaxed, not at attention: arms loose and uneven, one knee up,
	# everything drifting on slow uneven periods. Same real skeleton bones
	# _pose uses; no clip for this exists in the GLB.
	if s == null: return
	var r := _rig(s)
	if r.is_empty(): return
	var sk: Skeleton3D = r[0]; var b: Dictionary = r[1]
	_rot_bone(sk, b, "DEF-upper_arm_L_001", Basis(Vector3.RIGHT, 0.22 + sin(t * 0.7) * 0.08) * Basis(Vector3.BACK, 0.82))
	_rot_bone(sk, b, "DEF-upper_arm_R_001", Basis(Vector3.RIGHT, -0.10 + sin(t * 0.57 + 1.3) * 0.08) * Basis(Vector3.BACK, -1.02))
	_rot_bone(sk, b, "DEF-thigh_L_090", Basis(Vector3.RIGHT, 0.38 + sin(t * 0.49) * 0.06))
	_rot_bone(sk, b, "DEF-thigh_R_097", Basis(Vector3.RIGHT, 0.08 + sin(t * 0.63 + 2.0) * 0.05))

func _pad() -> int:
	var pads := Input.get_connected_joypads()
	return pads[0] if pads.size() > 0 else -1

func _make_board() -> void:
	# Own procedural board, kit deck size (0.7 x 0.12 x 2.4 m, silver),
	# dark deck top, upturned nose, cyan rails + hover pads so it reads
	# at speed. Child of the capsule; forward is -Z like the skins.
	_board = Node3D.new(); _board.name = "Hoverboard"; _board.visible = false
	player.add_child(_board)
	var silver := StandardMaterial3D.new(); silver.albedo_color = Color(0.86, 0.89, 0.96) # metallic 0.9 read black with no reflection probe
	silver.metallic = 0.55; silver.roughness = 0.28
	var dark := StandardMaterial3D.new(); dark.albedo_color = Color(0.07, 0.07, 0.10); dark.roughness = 0.6
	var glow := StandardMaterial3D.new(); glow.albedo_color = Color(0.1, 0.9, 1.0)
	glow.emission_enabled = true; glow.emission = Color(0.1, 0.9, 1.0)
	glow.emission_energy_multiplier = 2.5; glow.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	var orange := StandardMaterial3D.new(); orange.albedo_color = Color(1.0, 0.45, 0.08)
	orange.emission_enabled = true; orange.emission = Color(1.0, 0.4, 0.05); orange.emission_energy_multiplier = 1.2
	var parts := [
		[Vector3(0.7, 0.12, 2.4), Vector3(0, 0.12, 0), silver, 0.0],
		[Vector3(0.6, 0.05, 2.2), Vector3(0, 0.20, 0), silver, 0.0], # silver top too: Sol's silver board, that's it
		[Vector3(0.14, 0.02, 0.5), Vector3(-0.16, 0.235, 0.35), dark, 0.0],
		[Vector3(0.14, 0.02, 0.5), Vector3(0.16, 0.235, -0.25), dark, 0.0],
		[Vector3(0.06, 0.06, 2.2), Vector3(0, 0.22, 0), orange, 0.0],
		[Vector3(0.7, 0.10, 0.55), Vector3(0, 0.24, -1.38), silver, -0.5],
		[Vector3(0.07, 0.07, 2.4), Vector3(-0.38, 0.12, 0), glow, 0.0],
		[Vector3(0.07, 0.07, 2.4), Vector3(0.38, 0.12, 0), glow, 0.0],
	]
	for r in parts:
		var mi := MeshInstance3D.new(); var bm := BoxMesh.new()
		bm.size = r[0]; bm.material = r[2]; mi.mesh = bm
		mi.position = r[1]; mi.rotation.x = float(r[3]); _board.add_child(mi)
	for z in [-0.85, 0.85]: # hover pads
		var mi := MeshInstance3D.new(); var cm := CylinderMesh.new()
		cm.top_radius = 0.26; cm.bottom_radius = 0.32; cm.height = 0.10
		cm.material = glow; mi.mesh = cm; mi.position = Vector3(0, 0.02, z)
		_board.add_child(mi)

func _toggle_board() -> void:
	# Anywhere Sol stands (was districts-only: H did nothing at the station start).
	if _board == null: _make_board()
	_board_on = not _board_on
	_board.visible = _board_on
	if _board_on:
		_board_yaw = yaw # face where the camera faces
		_bank = 0.0; _board.rotation = Vector3(0, _board_yaw, 0)
		skin.rotation = Vector3(0, _board_yaw, 0)
		skin.position.y = 0.24 # feet on the deck
		if skin.has_method("play_clip"): skin.call("play_clip", "idle")
		moving = false
	else:
		skin.rotation.x = 0.0; skin.rotation.z = 0.0
		skin.position.y = _lift
		player.velocity.x *= 0.3; player.velocity.z *= 0.3
		player.velocity.y = minf(player.velocity.y, 0.0) # gravity takes it from here
		_air_jumps = 1; _dash_charges = DASH_CHARGES # step off, double jump/dash out of it

func _surface_y() -> float:
	# Terrain/building trimesh under the capsule (areas excluded by
	# default, so portal rings never count as ground).
	var q := PhysicsRayQueryParameters3D.create(
		player.global_position + Vector3(0, 2.0, 0),
		player.global_position + Vector3(0, -80.0, 0))
	q.exclude = [player.get_rid()]
	var hit := get_world_3d().direct_space_state.intersect_ray(q)
	return float((hit.position as Vector3).y) if not hit.is_empty() else -9999.0

func _board_physics(delta: float, iv: Vector2, up: bool, down: bool, boost: bool) -> void:
	# Brett's board.gd math, same numbers. iv is the shared raw input:
	# W/stick-up = iv.y -1 (throttle +1), A/stick-left = iv.x -1 (steer +1).
	var throttle := clampf(-iv.y, -1.0, 1.0)
	var steer := clampf(-iv.x, -1.0, 1.0)
	var lift := (1.0 if up else 0.0) - (1.0 if down else 0.0)
	_board_yaw += steer * 1.8 * delta
	yaw += steer * 1.8 * delta # camera swings with the board, orbit offset kept
	_bank = lerpf(_bank, steer * 0.45, 8.0 * delta)
	var pitch := lerpf(_board.rotation.x, -throttle * 0.18, 8.0 * delta)
	_board.rotation = Vector3(pitch, _board_yaw, _bank)
	skin.rotation = Vector3(pitch * 0.8, _board_yaw, _bank * 0.7) # rider banks with it
	var mult := 1.8 if boost else 1.0
	var forward := Basis(Vector3.UP, _board_yaw) * Vector3(0, 0, -1)
	var target := forward * throttle * (14.0 * mult if throttle >= 0.0 else 6.0)
	target.y = lift * 10.0 * mult
	player.velocity = player.velocity.lerp(target, 1.0 - exp(-9.0 * delta)) # tight, same kit top speeds (was frame-rate-ish 6*delta)
	# Hover spring (kit had none): never sink under 1.0 m over the real
	# surface below, roofs included. Walls are move_and_slide's job.
	var sy := _surface_y()
	_hover_gap = player.global_position.y - sy if sy > -9000.0 else -1.0
	if sy > -9000.0 and player.global_position.y < sy + 1.0:
		player.velocity.y = maxf(player.velocity.y, (sy + 1.0 - player.global_position.y) * 8.0)
	player.move_and_slide()

func _board_test_step() -> Array:
	# --board-autotest: scripted inputs through the real physics above.
	# Mount, climb over the roofs, cruise 2 s, boost 2 s, banked turn,
	# descend to the hover floor, dismount, land. [] = done.
	_test_frame += 1
	var f := _test_frame
	if _board_on and _hover_gap >= 0.0: _bt_min_gap = minf(_bt_min_gap, _hover_gap)
	var pos := player.global_position
	var hvel := Vector2(player.velocity.x, player.velocity.z).length()
	if f == 11: _toggle_board(); _bt["mounted"] = _board_on and _board.visible
	if f == 76: _bt["c0"] = pos; _bt["alt"] = snappedf(_hover_gap, 0.01)
	if f == 196:
		_bt["cruise_m"] = snappedf(Vector2(pos.x - _bt.c0.x, pos.z - _bt.c0.z).length(), 0.01)
		_bt["cruise_ms"] = snappedf(hvel, 0.01); _bt["b0"] = pos
	if f == 316:
		_bt["boost_m"] = snappedf(Vector2(pos.x - _bt.b0.x, pos.z - _bt.b0.z).length(), 0.01)
		_bt["boost_ms"] = snappedf(hvel, 0.01); _bt["yaw0"] = _board_yaw
	if f == 356:
		_bt["bank"] = snappedf(_bank, 0.001)
		_bt["turn_deg"] = snappedf(absf(rad_to_deg(_board_yaw - float(_bt.yaw0))), 0.1)
	if f == 446:
		_bt["hover_gap"] = snappedf(_hover_gap, 0.01); _toggle_board()
		_bt["dismounted"] = not _board_on and not _board.visible
	if f >= 520:
		print("BOARDTEST mode=", mode, " mounted=", _bt.get("mounted"),
			" alt_over_surface_m=", _bt.get("alt"),
			" cruise_m_2s=", _bt.get("cruise_m"), " cruise_ms=", _bt.get("cruise_ms"),
			" boost_m_2s=", _bt.get("boost_m"), " boost_ms=", _bt.get("boost_ms"),
			" sprint_ms=8.0 bank=", _bt.get("bank"), " turn_deg=", _bt.get("turn_deg"),
			" hover_gap_m=", _bt.get("hover_gap"), " min_gap_m=", snappedf(_bt_min_gap, 0.01),
			" dismounted=", _bt.get("dismounted"), " landed_on_floor=", player.is_on_floor(),
			" start=", _test_start, " end=", pos, " placed=", placed)
		get_tree().quit(0); return []
	if f >= 11 and f < 76: return [Vector2.ZERO, true, false, false] # climb
	if f >= 76 and f < 196: return [Vector2(0, -1), false, false, false] # cruise
	if f >= 196 and f < 316: return [Vector2(0, -1), false, false, true] # boost
	if f >= 316 and f < 356: return [Vector2(1, -1), false, false, false] # banked right turn
	if f >= 356 and f < 446: return [Vector2.ZERO, false, true, false] # descend
	return [Vector2.ZERO, false, false, false]

func _on_foot(delta: float, iv: Vector2, jump: bool, sprint: bool, dash_btn: bool) -> Vector3:
	# One tight controller for station/Bayview/Ocean View (OV inherits this
	# script). Returns the wanted facing dir. Collision is unchanged:
	# same capsule, same move_and_slide, same exact building trimesh.
	var on_floor := player.is_on_floor()
	if on_floor and not _was_floor: # landing is the refill, not standing
		_air_jumps = 1; _dash_charges = DASH_CHARGES; _dash_regen = 0.0
	_was_floor = on_floor
	_coyote = COYOTE_S if on_floor else maxf(_coyote - delta, 0.0)
	_jump_buffer = maxf(_jump_buffer - delta, 0.0)
	if jump and not _jump_btn: _jump_buffer = BUFFER_S # pressed early still counts
	if not jump and _jump_btn and player.velocity.y > 0.0 and _dash_t <= 0.0:
		player.velocity.y *= 0.45 # tap = short hop, hold = full jump
	_jump_btn = jump
	var mag := clampf(iv.length(), 0.0, 1.0)
	var dir := Basis(Vector3.UP, yaw) * Vector3(iv.x, 0, iv.y)
	dir = dir.normalized() if dir.length() > 0.01 else Vector3.ZERO
	# Dash: two charges, ground or air, input dir or where Sol faces.
	_dash_gap = maxf(_dash_gap - delta, 0.0)
	if on_floor and _dash_charges < DASH_CHARGES and _dash_t <= 0.0:
		_dash_regen += delta
		if _dash_regen >= 0.7: _dash_charges += 1; _dash_regen = 0.0
	if dash_btn and not _dash_btn and _dash_charges > 0 and _dash_gap <= 0.0:
		_dash_charges -= 1; _dash_t = DASH_S; _dash_gap = DASH_S + DASH_GAP_S
		_dash_dir = dir if dir != Vector3.ZERO else Basis(Vector3.UP, skin.rotation.y) * Vector3(0, 0, -1)
		player.velocity.y = 0.0 # air dash hangs level, it does not drop out
	_dash_btn = dash_btn
	if _dash_t > 0.0:
		_dash_t -= delta
		player.velocity.x = _dash_dir.x * DASH_MS
		player.velocity.z = _dash_dir.z * DASH_MS
		player.velocity.y = 0.0
		player.move_and_slide()
		return _dash_dir
	# Jump / coyote / buffered / double.
	var jumped := false
	if _jump_buffer > 0.0:
		if on_floor or _coyote > 0.0:
			player.velocity.y = JUMP_MS; _coyote = 0.0; jumped = true
		elif _air_jumps > 0:
			player.velocity.y = DOUBLE_JUMP_MS; _air_jumps -= 1; jumped = true
		if jumped: _jump_buffer = 0.0
	var flat := Vector3(player.velocity.x, 0, player.velocity.z)
	var target := dir * (RUN_MS if sprint else WALK_MS) * mag
	var rate := AIR_ACCEL
	if on_floor:
		rate = GROUND_DECEL if dir == Vector3.ZERO else (TURN_ACCEL if flat.length() > 1.0 and flat.normalized().dot(dir) < -0.2 else GROUND_ACCEL)
	elif dir == Vector3.ZERO:
		rate = 0.0 # keep your air momentum; letting go is not a brake
	flat = flat.move_toward(target, rate * delta)
	player.velocity.x = flat.x; player.velocity.z = flat.z
	if not on_floor or jumped:
		var g := GRAV_UP if player.velocity.y > 0.0 else GRAV_DOWN
		player.velocity.y = maxf(player.velocity.y - g * delta, -TERMINAL_MS)
	else:
		player.velocity.y = -2.0 # planted, not accumulating fall speed
	player.move_and_slide()
	return dir

func _physics_process(delta: float) -> void:
	if player == null or cam == null: return
	var pad := _pad()
	var menu := Input.is_key_pressed(KEY_ESCAPE)
	var jump := Input.is_key_pressed(KEY_SPACE)
	var sprint := Input.is_key_pressed(KEY_SHIFT)
	var down := Input.is_key_pressed(KEY_C)
	var board_btn := Input.is_key_pressed(KEY_H)
	var dash_btn := Input.is_key_pressed(KEY_F)
	var view_btn := Input.is_key_pressed(KEY_V)
	var iv := Vector2(float(Input.is_key_pressed(KEY_D) or Input.is_key_pressed(KEY_RIGHT)) - float(Input.is_key_pressed(KEY_A) or Input.is_key_pressed(KEY_LEFT)),
		float(Input.is_key_pressed(KEY_S) or Input.is_key_pressed(KEY_DOWN)) - float(Input.is_key_pressed(KEY_W) or Input.is_key_pressed(KEY_UP)))
	if pad >= 0:
		var stick := Vector2(Input.get_joy_axis(pad, JOY_AXIS_LEFT_X), Input.get_joy_axis(pad, JOY_AXIS_LEFT_Y))
		if stick.length() < 0.15: stick = Vector2.ZERO
		else: stick = stick.normalized() * clampf((stick.length() - 0.15) / 0.85, 0.0, 1.0) # rescaled: full range, no jump at the deadzone
		if iv == Vector2.ZERO: iv = stick
		var rx := Input.get_joy_axis(pad, JOY_AXIS_RIGHT_X)
		var ry := Input.get_joy_axis(pad, JOY_AXIS_RIGHT_Y)
		if absf(rx) > 0.18: yaw -= rx * delta * 2.2
		if absf(ry) > 0.15:
			if _first_person: _pitch = clampf(_pitch - ry * delta * 2.0, -1.2, 1.2)
			else: cam_h = clampf(cam_h + ry * delta * 2.5, 1.4, 6.0)
		# A or B both jump: Switch Pro / Shield face labels do not match Xbox.
		jump = jump or Input.is_joy_button_pressed(pad, JOY_BUTTON_A) or Input.is_joy_button_pressed(pad, JOY_BUTTON_B)
		sprint = sprint or Input.get_joy_axis(pad, JOY_AXIS_TRIGGER_RIGHT) > 0.35 or Input.is_joy_button_pressed(pad, JOY_BUTTON_RIGHT_SHOULDER) or Input.is_joy_button_pressed(pad, JOY_BUTTON_LEFT_STICK)
		menu = menu or Input.is_joy_button_pressed(pad, JOY_BUTTON_START)
		down = down or Input.get_joy_axis(pad, JOY_AXIS_TRIGGER_LEFT) > 0.35 or Input.is_joy_button_pressed(pad, JOY_BUTTON_LEFT_SHOULDER)
		board_btn = board_btn or Input.is_joy_button_pressed(pad, JOY_BUTTON_Y)
		dash_btn = dash_btn or Input.is_joy_button_pressed(pad, JOY_BUTTON_X) # X was free; RB/B in the InputMap clash with sprint/jump
		view_btn = view_btn or Input.is_joy_button_pressed(pad, JOY_BUTTON_RIGHT_STICK)
	if _test and not _btest:
		_test_frame += 1
		menu = false
		if _test_frame >= 5 and _test_frame <= 65: iv = Vector2(0, -1) # walk forward
		if _test_frame == 30:
			for c in skin.find_children("*", "AnimationPlayer", true, false):
				print("AUTOTEST-MID moving_anim=", (c as AnimationPlayer).current_animation, " pos=", player.global_position)
		if _test_frame == 90:
			var anims: Array[String] = []
			for c in skin.find_children("*", "AnimationPlayer", true, false):
				anims.append(str((c as AnimationPlayer).get_animation_list()) + " cur=" + String((c as AnimationPlayer).current_animation))
			print("AUTOTEST mode=", mode, " placed=", placed, " avatars=", avatars.size(),
				" nodes=", find_children("*", "", true, false).size(),
				" sol_start=", _test_start, " sol_end=", player.global_position,
				" moved_m=", snappedf(Vector2(player.global_position.x - _test_start.x, player.global_position.z - _test_start.z).length(), 0.01),
				" sol_anims=", anims)
			get_tree().quit(0); return
	elif _btest:
		menu = false; board_btn = false
		var t := _board_test_step()
		if t.is_empty(): return
		iv = t[0]; jump = t[1]; down = t[2]; sprint = t[3]
	if not _input_override.is_empty(): # VM autotest harness only
		iv = _input_override.get("iv", Vector2.ZERO); jump = bool(_input_override.get("jump", false))
		sprint = bool(_input_override.get("sprint", false)); dash_btn = bool(_input_override.get("dash", false))
		board_btn = bool(_input_override.get("board", false)); view_btn = bool(_input_override.get("view", false))
		down = bool(_input_override.get("down", false)); menu = false
	if view_btn and not _view_btn:
		_first_person = not _first_person; _cam_y = -9999.0
		skin.visible = not _first_person # board stays visible under you in FP
	_view_btn = view_btn
	if board_btn and not _board_btn: _toggle_board() # H / Y, edge only
	_board_btn = board_btn
	if menu and ResourceLoader.exists("res://entry.tscn"): get_tree().change_scene_to_file("res://entry.tscn"); return
	if Input.is_key_pressed(KEY_Q): yaw += delta * 1.6
	if Input.is_key_pressed(KEY_E): yaw -= delta * 1.6
	var now := false
	var dir := Vector3.ZERO
	if _board_on:
		_board_physics(delta, iv, jump, down, sprint); _jump_btn = jump; _dash_btn = dash_btn
	else:
		dir = _on_foot(delta, iv, jump, sprint, dash_btn)
		if not _street_segs.is_empty():
			# Visual only (capsule stays on terrain): ribbon lift on streets,
			# plain ground off them, rechecked 10x/s, eased so it never pops.
			_lift_t -= delta
			if _lift_t <= 0.0:
				_lift_t = 0.1
				_lift = 0.25 if _on_street(player.global_position.x, player.global_position.z) else 0.0
			skin.position.y = lerpf(skin.position.y, _lift, delta * 8.0)
		now = dir != Vector3.ZERO
	if now:
		# Skins face -Z, so aim -Z along dir (was atan2(dir.x, dir.z): backwards).
		skin.rotation.y = lerp_angle(skin.rotation.y, atan2(-dir.x, -dir.z), 1.0 - exp(-16.0 * delta))
	if now != moving:
		moving = now
		if skin.has_method("play_clip"): skin.call("play_clip", "run_fwd" if moving else "idle")
	_time += delta
	_amt = lerpf(_amt, 1.0 if now and not _board_on else 0.0, delta * 8.0)
	if now: _phase += delta * (11.0 if sprint else 8.0)
	_pose(skin, _phase, _amt)
	for i in avatars.size():
		if avatars[i].name == "Avatar_FRITZ": _pose_fritz(avatars[i], _time)
		else: _pose(avatars[i], _time * 1.4 + float(i) * 1.7, 0.06)
	_cam_dist = lerpf(_cam_dist, 8.5 if _board_on else 6.0, delta * 4.0)
	if _first_person:
		cam.global_position = player.global_position + Vector3(0, 1.62 + (0.24 if _board_on else 0.0), 0)
		cam.rotation = Vector3(_pitch, yaw, 0)
	else:
		# No auto-rotate behind Sol, ever -- yaw is Brett's alone (board steer
		# swings it with the board, as before). XZ tracks exact so controls
		# never lag; only height eases, so terrain bumps stop kicking the view.
		var want := player.global_position + Basis(Vector3.UP, yaw) * Vector3(0, cam_h + (_cam_dist - 6.0) * 0.3, _cam_dist)
		_cam_y = want.y if _cam_y < -9000.0 else lerpf(_cam_y, want.y, 1.0 - exp(-10.0 * delta))
		cam.global_position = Vector3(want.x, _cam_y, want.z)
		cam.look_at(player.global_position + Vector3(0, 1.6, 0))
