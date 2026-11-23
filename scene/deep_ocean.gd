extends SceneBase
# DEEP OCEAN (2026-11-22, build-queue item 5d) — dive down into the
# Chesapeake Bay impact crater, portal loops to the deep trenches,
# secret deep-ocean travel, one secret boss on the trench floor.
#
# REAL SCIENCE (report ~/workspace/research_notes/chesapeake-bay-impact-crater-lidar-20261122-0435/report.md):
# the Chesapeake Bay impact crater is real — 85-90 km across,
# 35.5 +/- 0.3 Ma (late Eocene), buried 300-500 m under sediment,
# with an annular trough, a peak ring and a central basin. The scene
# shows the crater ring / trough / basin as its real features.
# FICTION, labelled so in the marker text and in-scene labels:
# TRENCHES (no trenches are documented for this crater), the portal
# loops, and the secret boss. Do not present any of those as real.
#
# DEPTH COMPRESSION (Brett, Nov 20 voice: entertainment time, not
# real hours — GTA-style compression): 1 scene-metre = 100 real
# metres. The submerged structure sits at scene y = -0.9 (90 m
# real); the trench floor at scene y = -110 (11,000 m real). The
# whole descent is a short dive, never a real-time one.
# "Project Neptune" is a loose name, not locked — not used here.
# NOT called Emerald Weapon (that was a Final Fantasy reference only).
#
# MISSIONS WAITING ON THIS SCENE (scene/missions_data.json, all three
# resolve to scene id "deep_ocean"):
# - cosmic-team-node "Team Node — Planet Storm Descent" (assign
#   Kaela): descend to the submerged structure at 90 m; "the
#   structure is a sentence mid-word"; surface with what it carries.
# - core-oceanic-vector "Oceanic Rift Vector" (assign Node): vector
#   assignment only, no mission detail in the index — stated, not
#   invented.
# - core-subterranean-vector "Subterranean Gate — Trench Descent
#   ~11,000 m" (assign Kaela): descend the trench ~11,000 m; first
#   tapped reply to the signal; mark the dead patch of quiet water;
#   debrief + stand-down order.
#
# SWIMMING: reuses the ocean proof (build-queue 5a) — Nomad3D swim
# mode (sol_jump up / sol_crouch down, buoyancy). The scene owns
# is_in_water() and hands the controlled body its swim flag + a
# neutral-buoyancy float level (float level = current depth, so the
# body holds depth instead of drifting back to the surface).
# player_3d.gd and tag_off_swap.gd are NOT touched.
#
# BOSS DAMAGE: Nomad3D has no shoot ray (the arm-cannon ray lives in
# player_3d.gd, which this scene must not touch), so the boss takes
# damage from proximity + the shoot action press (sol_shoot / E):
# within 14 m of the boss, each fresh E press deals 25 damage to its
# real health value. The autotest reads the health number before
# and after — no faked numbers.
#
# Encounter: Kaela (deep-penetration division leader, deep-sea
# expert; she assigns two of the three waiting chains). Third
# operative: Node (assigns the Oceanic Rift Vector chain).

const DEPTH_SCALE := 100.0
const STRUCTURE_Y := -0.9
const FLOOR_Y := -110.0
const PORTAL_A := Vector3(10, -2, 0)
const PORTAL_B := Vector3(10, -108, 0)
const BOSS_POS := Vector3(0, -106.5, 10)
const BOSS_MAX_HEALTH := 100.0
const BOSS_HIT := 25.0
const BOSS_RANGE := 14.0
const PORTAL_RANGE := 3.0
const DEAD_PATCH_POS := Vector3(-6, -109.9, -6)

const ZONE_NAMES: Array = ["SUNLIT", "TWILIGHT", "MIDNIGHT", "TRENCH"]
const ZONE_DEPTHS: Array = ["0-200 m", "200-2000 m", "2000-6000 m", "6000-11000 m"]
const ZONE_FOG: Array = [0.008, 0.03, 0.06, 0.10]
const ZONE_BG: Array = [
	Color(0.05, 0.25, 0.45),
	Color(0.02, 0.10, 0.25),
	Color(0.01, 0.03, 0.10),
	Color(0.005, 0.01, 0.03),
]
const ZONE_AMBIENT: Array = [0.6, 0.35, 0.15, 0.05]

var boss_health := BOSS_MAX_HEALTH
var _boss: Node3D = null
var _boss_eyes: Array = []
var _portals: Array = []
var _zone_idx := -1
var _zones_seen: Array = []
var _fog_by_zone: Dictionary = {}
var _portal_cooldown := 0.0
var _last_portal := ""
var _prev_shoot := false
var _portal_ok := false
var _portal_jump_from := Vector3.ZERO
var _portal_jump_to := Vector3.ZERO
var _portal_from_name := ""
# Dive autotest state (driven from _scene_tick after tag-off).
var _dive_started := false
var _dive_t0 := 0.0
var _dive_stage := -1
var _dive_done := false
var _dive_ok := false
var _boss_ok := false
var _boss_before := -1.0
var _boss_after := -1.0
var _depth_reached := 0.0
var _swim_seen := false
var _dead_patch_ok := false


func _scene_tag() -> String:
	return "DEEP_OCEAN"


func _scene_id() -> String:
	return "deep_ocean"


func _default_encounter() -> String:
	return "Kaela"


func _default_third() -> String:
	return "Node"


func _spawn_positions() -> Array:
	return [Vector3(0, 0.05, 2), Vector3(4, 0.05, 10), Vector3(-4, 0.05, 10)]


func _sky_color() -> Color:
	return Color(0.02, 0.12, 0.25)


func _sun_energy() -> float:
	return 0.4


func _marker_text() -> String:
	return "DEEP OCEAN — CHESAPEAKE BAY IMPACT CRATER\n" \
		+ "REAL: 85-90 km crater, 35.5 Ma, buried 300-500 m (annular trough, peak ring, central basin).\n" \
		+ "FICTION: trenches, portal loops, secret boss — no trenches documented.\n" \
		+ "First encounter: " + _encounter_name \
		+ "\nSwim: Space up / C down. Portals: surface <-> trench floor. Depth: 1 m = 100 m."


func _build_world() -> void:
	_build_deck()
	_build_water_surface()
	_build_zone_rings()
	_build_structure()
	_build_portals()
	_build_trench_floor()
	_build_dead_patch()
	_build_crater_ring()
	_build_boss()


func _floor_at(size: Vector2, color: Color, floor_name: String, y: float) -> StaticBody3D:
	var body := _floor(size, color, floor_name)
	body.position.y = y
	return body


func _label(parent: Node, label_name: String, text: String, pos: Vector3) -> Label3D:
	var label := Label3D.new()
	label.name = label_name
	label.text = text
	label.position = pos
	label.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	label.font_size = 48
	parent.add_child(label)
	return label


func _ring(parent: Node, ring_name: String, radius: float, pos: Vector3,
		mat: Material, tube: float = 0.35) -> MeshInstance3D:
	var mesh_inst := MeshInstance3D.new()
	mesh_inst.name = ring_name
	var tm := TorusMesh.new()
	tm.inner_radius = radius - tube
	tm.outer_radius = radius + tube
	tm.rings = 48
	tm.ring_segments = 12
	tm.material = mat
	mesh_inst.mesh = tm
	mesh_inst.position = pos
	parent.add_child(mesh_inst)
	return mesh_inst


func _build_deck() -> void:
	# Surface dive deck the operatives spawn on (top y = 0).
	var deck := _floor(Vector2(30, 30), Color(0.35, 0.32, 0.28), "SurfaceDeck")
	deck.position = Vector3(0, 0, 8)
	# Deck edge glow so the platform reads at the surface.
	var rim := Node3D.new()
	rim.name = "DeckRim"
	add_child(rim)
	_box(rim, "RimN", Vector3(30, 0.15, 0.4), Vector3(0, 0.1, -7), _glow_mat(Color(0.1, 0.8, 1.0)))
	_box(rim, "RimS", Vector3(30, 0.15, 0.4), Vector3(0, 0.1, 23), _glow_mat(Color(0.1, 0.8, 1.0)))
	_box(rim, "RimW", Vector3(0.4, 0.15, 30), Vector3(-15, 0.1, 8), _glow_mat(Color(0.1, 0.8, 1.0)))
	_box(rim, "RimE", Vector3(0.4, 0.15, 30), Vector3(15, 0.1, 8), _glow_mat(Color(0.1, 0.8, 1.0)))


func _build_water_surface() -> void:
	var water := MeshInstance3D.new()
	water.name = "WaterSurface"
	var plane := PlaneMesh.new()
	plane.size = Vector2(120, 120)
	var wm := StandardMaterial3D.new()
	wm.albedo_color = Color(0.05, 0.3, 0.5, 0.35)
	wm.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	wm.roughness = 0.3
	plane.material = wm
	water.mesh = plane
	water.position = Vector3(0, -0.05, 0)
	add_child(water)


func _build_zone_rings() -> void:
	var rings := Node3D.new()
	rings.name = "ZoneRings"
	add_child(rings)
	var bounds: Array = [-2.0, -20.0, -60.0]
	var cols: Array = [Color(0.4, 0.9, 1.0), Color(0.2, 0.5, 1.0), Color(0.6, 0.3, 1.0)]
	for i in bounds.size():
		var y: float = bounds[i]
		_ring(rings, "ZoneRing" + str(i), 12.0, Vector3(0, y, 0),
			_glow_mat(cols[i]), 0.25)
		_label(rings, "ZoneLabel" + str(i),
			ZONE_NAMES[i + 1] + " below — " + ZONE_DEPTHS[i + 1],
			Vector3(13.5, y, 0))
	_label(rings, "ZoneLabelSunlit", "SUNLIT — 0-200 m", Vector3(13.5, -0.5, 0))


func _build_structure() -> void:
	# The submerged structure at 90 m real (scene y = -0.9).
	var st := Node3D.new()
	st.name = "SubmergedStructure"
	st.position = Vector3(0, STRUCTURE_Y, -8)
	add_child(st)
	var stone := _mat(Color(0.45, 0.45, 0.5), 0.9)
	var glow := _glow_mat(Color(0.2, 1.0, 0.8))
	_box(st, "Base", Vector3(6, 1.2, 6), Vector3(0, 0.6, 0), stone)
	_box(st, "Tower", Vector3(2.5, 4.0, 2.5), Vector3(0, 3.2, 0), stone)
	_box(st, "Cap", Vector3(3.5, 0.6, 3.5), Vector3(0, 5.5, 0), stone)
	_sphere(st, "Core", 0.9, Vector3(0, 6.4, 0), glow)
	_ring(st, "Halo", 3.2, Vector3(0, 1.4, 0), glow, 0.15)
	_label(st, "StructureLabel",
		"SUBMERGED STRUCTURE — 90 m — 'a sentence mid-word'",
		Vector3(0, 8.5, 0))


func _build_portals() -> void:
	var group := Node3D.new()
	group.name = "Portals"
	add_child(group)
	var defs: Array = [
		{"name": "PortalSurface", "pos": PORTAL_A,
			"col": Color(0.1, 0.9, 1.0), "label": "PORTAL — SURFACE (fast travel to trench floor)"},
		{"name": "PortalTrench", "pos": PORTAL_B,
			"col": Color(1.0, 0.3, 0.9), "label": "PORTAL — TRENCH FLOOR (fast travel to surface)"},
	]
	for d in defs:
		var p := Node3D.new()
		p.name = str(d["name"])
		p.position = d["pos"]
		group.add_child(p)
		_ring(p, "Ring", 2.5, Vector3.ZERO, _glow_mat(d["col"]), 0.3)
		_sphere(p, "Core", 0.5, Vector3.ZERO, _glow_mat(d["col"]))
		_label(p, "PortalLabel", str(d["label"]), Vector3(0, 3.5, 0))
		_portals.append(p)


func _build_trench_floor() -> void:
	_floor_at(Vector2(60, 60), Color(0.08, 0.07, 0.12), "TrenchFloor", FLOOR_Y)
	# Scattered trench rocks.
	var rocks := Node3D.new()
	rocks.name = "TrenchRocks"
	add_child(rocks)
	var rng := RandomNumberGenerator.new()
	rng.seed = 11000
	var rock_mat := _mat(Color(0.15, 0.14, 0.2), 0.95)
	for i in 8:
		var a := rng.randf_range(0.0, TAU)
		var r := rng.randf_range(16.0, 26.0)
		_sphere(rocks, "Rock" + str(i), rng.randf_range(0.8, 2.0),
			Vector3(cos(a) * r, FLOOR_Y + 0.5, sin(a) * r), rock_mat)


func _build_dead_patch() -> void:
	var dp := Node3D.new()
	dp.name = "DeadPatch"
	dp.position = DEAD_PATCH_POS
	add_child(dp)
	var disc := MeshInstance3D.new()
	disc.name = "PatchDisc"
	var cm := CylinderMesh.new()
	cm.top_radius = 4.0
	cm.bottom_radius = 4.0
	cm.height = 0.1
	cm.material = _mat(Color(0.02, 0.02, 0.04), 1.0)
	disc.mesh = cm
	dp.add_child(disc)
	_ring(dp, "PatchRing", 4.0, Vector3(0, 0.15, 0), _glow_mat(Color(0.9, 0.9, 0.9)), 0.15)
	_label(dp, "DeadPatchLabel",
		"DEAD PATCH — quiet water — mark site (FICTION)",
		Vector3(0, 2.0, 0))


func _build_crater_ring() -> void:
	# REAL science made visible: the peak ring of the buried crater.
	var cr := Node3D.new()
	cr.name = "CraterRing"
	cr.position = Vector3(0, FLOOR_Y + 0.6, 0)
	add_child(cr)
	_ring(cr, "PeakRing", 20.0, Vector3.ZERO, _glow_mat(Color(0.9, 0.7, 0.2)), 0.4)
	_label(cr, "CraterLabel",
		"CHESAPEAKE BAY IMPACT CRATER — REAL: 85-90 km, 35.5 Ma, buried 300-500 m — peak ring / annular trough (trenches below are FICTION)",
		Vector3(0, 3.0, 0))


func _build_boss() -> void:
	var boss := Node3D.new()
	boss.name = "Boss"
	boss.position = BOSS_POS
	add_child(boss)
	_boss = boss
	var hide := _mat(Color(0.12, 0.05, 0.25), 0.85)
	var glow := _glow_mat(Color(1.0, 0.2, 0.4))
	_sphere(boss, "Body", 3.0, Vector3(0, 0, 0), hide)
	_sphere(boss, "Head", 1.6, Vector3(0, 3.2, 0), hide)
	var eye_mat := _glow_mat(Color(1.0, 0.1, 0.1))
	var e1 := _sphere(boss, "EyeL", 0.35, Vector3(-0.6, 3.5, 1.4), eye_mat)
	var e2 := _sphere(boss, "EyeR", 0.35, Vector3(0.6, 3.5, 1.4), eye_mat)
	_boss_eyes = [e1, e2]
	for i in 5:
		var a := float(i) * TAU / 5.0
		_cylinder(boss, "Tentacle" + str(i), 0.25, 0.45, 3.5,
			Vector3(cos(a) * 2.6, -1.2, sin(a) * 2.6), hide)
	_label(boss, "BossLabel",
		"SECRET BOSS — THE TRENCH KEEPER (FICTION) — health 100 — E to fire arm cannon",
		Vector3(0, 6.0, 0))


# --- Water / swimming seam (same split as ocean.gd: the test lives
# here, the movement lives in Nomad3D). The whole descent column is
# water: y below the surface deck rest level (-0.6) down to the
# trench floor, inside the 60x60 column footprint. Float level is
# neutral buoyancy: the body's CURRENT depth, so it holds depth
# instead of drifting back to the surface like the ocean swimmer.
func is_in_water(pos: Vector3) -> bool:
	return pos.y < -0.6 and pos.y > FLOOR_Y - 1.0 \
		and absf(pos.x) < 30.0 and absf(pos.z) < 30.0


func real_depth_m(y: float) -> float:
	return -y * DEPTH_SCALE


func _zone_for_y(y: float) -> int:
	if y > -2.0:
		return 0
	if y > -20.0:
		return 1
	if y > -60.0:
		return 2
	return 3


func _apply_zone(idx: int) -> void:
	var wenv := get_node_or_null("WorldEnvironment") as WorldEnvironment
	if wenv == null or wenv.environment == null:
		return
	var env := wenv.environment
	env.background_color = ZONE_BG[idx]
	env.ambient_light_energy = ZONE_AMBIENT[idx]
	env.fog_enabled = true
	env.fog_light_color = ZONE_BG[idx]
	env.fog_density = ZONE_FOG[idx]
	if idx != _zone_idx:
		_zone_idx = idx
		if not _zones_seen.has(idx):
			_zones_seen.append(idx)
		_fog_by_zone[idx] = ZONE_FOG[idx]
		var c := _tag.controlled_body if _tag != null else null
		var d := real_depth_m(c.global_position.y) if c != null else 0.0
		print(_scene_tag(), "_CHECK zone=", ZONE_NAMES[idx],
			" depth_m=", snapped(d, 1.0), " fog_density=", ZONE_FOG[idx],
			" ambient=", ZONE_AMBIENT[idx])


func _physics_process(_delta: float) -> void:
	if _tag == null:
		return
	for n in _tag.nomads:
		var body := n as Node3D
		if body == null or not body.has_method("set_swimming"):
			continue
		var want := false
		if body == _tag.controlled_body and is_in_water(body.global_position):
			want = true
		body.call("set_swimming", want)
		if want:
			body.set("swim_float_y", body.global_position.y)


func _do_portal_jump(from_name: String, from_pos: Vector3, to_pos: Vector3) -> void:
	var c := _tag.controlled_body
	if c == null:
		return
	_portal_jump_from = from_pos
	_portal_jump_to = to_pos
	_portal_from_name = from_name
	c.global_position = to_pos
	c.set("velocity", Vector3.ZERO)
	_portal_cooldown = 2.0
	_last_portal = "B" if from_name == "A" else "A"
	_portal_ok = true
	print(_scene_tag(), "_CHECK portal jump from=", from_name, " ", from_pos,
		" to=", _last_portal, " ", to_pos, " body_pos=", c.global_position)


func _check_portals() -> void:
	if _tag == null or _portal_cooldown > 0.0:
		return
	var c := _tag.controlled_body
	if c == null:
		return
	var da := c.global_position.distance_to(PORTAL_A)
	var db := c.global_position.distance_to(PORTAL_B)
	if da < PORTAL_RANGE and _last_portal != "A":
		_do_portal_jump("A", PORTAL_A, PORTAL_B)
	elif db < PORTAL_RANGE and _last_portal != "B":
		_do_portal_jump("B", PORTAL_B, PORTAL_A)


func damage_boss(amount: float) -> float:
	if boss_health <= 0.0:
		return boss_health
	var before := boss_health
	boss_health = maxf(0.0, boss_health - amount)
	print(_scene_tag(), "_CHECK boss hit damage=", amount,
		" health_before=", before, " health_after=", boss_health)
	return boss_health


func _try_boss_hit() -> void:
	if _tag == null or boss_health <= 0.0:
		return
	var c := _tag.controlled_body
	if c == null:
		return
	var d := c.global_position.distance_to(BOSS_POS)
	if d <= BOSS_RANGE:
		damage_boss(BOSS_HIT)
	else:
		print(_scene_tag(), "_CHECK boss shot missed dist=", snapped(d, 0.1),
			" range=", BOSS_RANGE)


func _scene_tick(delta: float) -> void:
	_portal_cooldown = maxf(0.0, _portal_cooldown - delta)
	# Portal rings pulse; boss eyes pulse.
	for i in _portals.size():
		var p := _portals[i] as Node3D
		if p != null:
			var s := 1.0 + sin(_t * 2.0 + float(i) * 2.0) * 0.08
			p.scale = Vector3(s, s, s)
	if _boss != null:
		var pulse := 1.0 + sin(_t * 3.0) * 0.15
		for e in _boss_eyes:
			(e as MeshInstance3D).scale = Vector3(pulse, pulse, pulse)
	if _tag != null and _tag.controlled_body != null:
		var c := _tag.controlled_body
		_apply_zone(_zone_for_y(c.global_position.y))
		_depth_reached = maxf(_depth_reached, real_depth_m(c.global_position.y))
	_check_portals()
	# Boss damage: edge-detect sol_shoot (E), same pattern ocean.gd
	# uses for boarding — a real key press and Input.action_press
	# (autotest) both land here.
	var down := Input.is_action_pressed("sol_shoot")
	if down and not _prev_shoot:
		_try_boss_hit()
	_prev_shoot = down
	_dive_tick()


func _dive_tick() -> void:
	if not _autotest or not _swap_ok or _dive_done:
		return
	if not _dive_started:
		_dive_started = true
		_dive_t0 = _t
		_dive_stage = -1
		print(_scene_tag(), "_CHECK dive start controlled=",
			_tag.body_name(_tag.controlled_body))
	# Swim detection is continuous, not tied to one stage: a slow
	# frame (scene-load hitch) can jump the stage counter past a
	# stage, and the dive must not fail for a skipped tick.
	var c0 := _tag.controlled_body
	if c0 != null and bool(c0.get("swimming")):
		_swim_seen = true
	var el := _t - _dive_t0
	var stage := int(el / 0.25)
	if stage > 6:
		# Guarantee stage 6 runs even if a big delta jumped past it:
		# it records the boss result and the dead-patch check.
		if _dive_stage < 6:
			_dive_stage = 6
			_run_dive_stage(6)
		_finish_dive()
		return
	if stage == _dive_stage:
		return
	_dive_stage = stage
	_run_dive_stage(stage)


func _run_dive_stage(stage: int) -> void:
	var c := _tag.controlled_body
	if c == null:
		return
	match stage:
		0:
			c.global_position = Vector3(4, STRUCTURE_Y, -8)
			print(_scene_tag(), "_CHECK dive structure depth_m=90 zone=",
				ZONE_NAMES[_zone_for_y(c.global_position.y)], " pos=", c.global_position)
		1:
			c.global_position = Vector3(0, -10, 0)
			if bool(c.get("swimming")):
				_swim_seen = true
			print(_scene_tag(), "_CHECK dive twilight depth_m=1000 swimming=", c.get("swimming"))
		2:
			c.global_position = Vector3(0, -40, 0)
			print(_scene_tag(), "_CHECK dive midnight depth_m=4000 zone=",
				ZONE_NAMES[_zone_for_y(c.global_position.y)])
		3:
			c.global_position = Vector3(0, -80, 0)
			print(_scene_tag(), "_CHECK dive trench depth_m=8000 zone=",
				ZONE_NAMES[_zone_for_y(c.global_position.y)])
		4:
			c.global_position = PORTAL_A
			print(_scene_tag(), "_CHECK dive portal_entry pos=", c.global_position)
		5:
			c.global_position = Vector3(0, -106, 14)
			_boss_before = boss_health
			Input.action_press("sol_shoot")
			print(_scene_tag(), "_CHECK dive boss_approach dist=",
				snapped(c.global_position.distance_to(BOSS_POS), 0.1),
				" health_before=", _boss_before)
		6:
			Input.action_release("sol_shoot")
			_boss_after = boss_health
			_boss_ok = _boss_before > 0.0 and _boss_after < _boss_before
			c.global_position = Vector3(-6, FLOOR_Y - 0.4, -6)
			var dp := Vector2(c.global_position.x - DEAD_PATCH_POS.x,
				c.global_position.z - DEAD_PATCH_POS.z).length()
			_dead_patch_ok = dp < 5.0
			print(_scene_tag(), "_CHECK dive dead_patch dist=", snapped(dp, 0.1),
				" depth_m=", snapped(real_depth_m(c.global_position.y), 1.0),
				" boss_before=", _boss_before, " boss_after=", _boss_after,
				" boss_ok=", _boss_ok)


func _finish_dive() -> void:
	_dive_done = true
	_dive_ok = _zones_seen.size() >= 4 and _depth_reached >= 11000.0 \
		and _swim_seen and _portal_ok and _boss_ok and _dead_patch_ok
	print(_scene_tag(), "_CHECK dive done zones_seen=", _zones_seen,
		" depth_reached_m=", snapped(_depth_reached, 1.0),
		" swim=", _swim_seen, " portal_ok=", _portal_ok,
		" portal_from=", _portal_from_name, " jump_from=", _portal_jump_from,
		" jump_to=", _portal_jump_to, " boss_ok=", _boss_ok,
		" dead_patch_ok=", _dead_patch_ok, " dive_ok=", _dive_ok)


func _structure_checks() -> bool:
	var deck_ok := get_node_or_null("SurfaceDeck") != null
	var water_ok := get_node_or_null("WaterSurface") != null
	var rings := get_node_or_null("ZoneRings")
	var rings_ok := rings != null and rings.get_child_count() == 7
	var struct_ok := get_node_or_null("SubmergedStructure") != null
	var portals := get_node_or_null("Portals")
	var portals_ok := portals != null and portals.get_child_count() == 2
	var floor_ok := get_node_or_null("TrenchFloor") != null
	var dead_ok := get_node_or_null("DeadPatch") != null
	var crater_ok := get_node_or_null("CraterRing") != null
	var boss_ok := get_node_or_null("Boss") != null and boss_health == BOSS_MAX_HEALTH
	print(_scene_tag(), "_CHECK deck=", deck_ok, " water=", water_ok,
		" zone_rings=", rings_ok, " structure90m=", struct_ok,
		" portals=", portals_ok, " trench_floor=", floor_ok,
		" dead_patch=", dead_ok, " crater_ring=", crater_ok, " boss=", boss_ok)
	# Common checks, mission-aware: MissionSystem's own docs say a
	# mission assignment meets the operative the same way walking up
	# does. When the active mission assigned Kaela at _ready (e.g.
	# cosmic-team-node via the HQ flow), she is already in the squad
	# and taggable at t=0.5, so base _common_checks()' "untaggable
	# yet" gate would fail a run that is actually correct. Accept
	# "already met via mission" as the encounter-met path and print
	# it, instead of failing on it. The walk-up path (no mission)
	# still goes through the untaggable gate unchanged.
	var ctrl := _tag.controlled_body
	var ctrl_ok := ctrl != null and _tag.body_name(ctrl) == _operative_name \
		and bool(ctrl.call("is_on_floor"))
	var target := _tag.nomad_by_name(_encounter_name)
	var target_present := target != null
	var target_untaggable := target != null and not _tag.is_taggable(target)
	var met_via_mission := target != null and _tag.squad.has(target)
	var common_ok := ctrl_ok and _tag.nomads.size() == 3 and target_present \
		and (target_untaggable or met_via_mission)
	print(_scene_tag(), "_CHECK controlled=", _tag.body_name(ctrl),
		" on_floor=", ctrl_ok, " nomads=", _tag.nomads.size(),
		" encounter_target=", _encounter_name, " present=", target_present,
		" untaggable_yet=", target_untaggable,
		" met_via_mission=", met_via_mission)
	return deck_ok and water_ok and rings_ok and struct_ok and portals_ok \
		and floor_ok and dead_ok and crater_ok and boss_ok and common_ok


func _report() -> void:
	var ctrl := _tag.controlled_body
	var moved := 0.0
	if ctrl != null:
		moved = Vector2(ctrl.global_position.x - _swap_pos.x,
			ctrl.global_position.z - _swap_pos.z).length()
	print(_scene_tag(), "_CHECK dive_ok=", _dive_ok, " portal_ok=", _portal_ok,
		" boss_ok=", _boss_ok, " boss_health=", boss_health,
		" depth_reached_m=", snapped(_depth_reached, 1.0),
		" zones_seen=", _zones_seen)
	print(_scene_tag(), "_CHECK gates dive_done=", _dive_done,
		" structure_ok=", _structure_ok, " encounter_ok=", _encounter_ok,
		" swap_ok=", _swap_ok, " before=", _before, " after=", _after,
		" old_ai=", _old_ai, " moved=", snapped(moved, 0.1))
	if _dive_done and _dive_ok and _portal_ok and _boss_ok:
		super._report()
	else:
		print(_scene_tag(), "_RESULT FAIL dive_done=", _dive_done,
			" dive_ok=", _dive_ok, " portal_ok=", _portal_ok, " boss_ok=", _boss_ok)
		get_tree().quit()
