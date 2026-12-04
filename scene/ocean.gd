extends Node3D
# OCEAN — SHORELINE (2026-11-07). First built scene after the city.
# A navigable ocean environment: animated shader water, sand beach,
# shoreline, a wooden dock, a beached sailboat landmark, Kenney palms.
# The sand floor runs UNDER the water, so the player walks the shore
# and wades at the water's edge (ankle-deep at the shoreline; the
# water plane sits 0.3 m above the sand). SWIMMING (build-queue 5a,
# 2026-11-22): the controlled body swims in the water (z > SHORE_Z)
# — no gravity, jump swims up, crouch swims down, ~60% horizontal
# speed, floats at the surface — and walks again on the shore/dock.
# Water detection lives here (is_in_water); swim movement lives in
# the body. PLAYERCHARACTER (build-queue 5c, 2026-11-22): the
# controlled body is now the full PlayerCharacter (scene/player_3d.gd,
# same setup as the city scene) named Sol — the swim/board seams are
# re-implemented on that body (swimming flag + set_swimming() +
# swim_float_y, boarded flag, deck_offset), and the autotest swaps
# back to it after the first tag-off so the swim + boat phases run
# on the Player body.
# BOAT (build-queue 5b, 2026-11-22): the sailboat is boardable — deck
# + hull colliders, R (sol_interact) boards/disembarks within 2.5 m,
# forward sails it (~2.5 m/s), left/right turns it, clamped to the
# water (z > SHORE_Z) and the 120x120 scene bounds; the rider is
# carried on the deck and swim mode is off while aboard.
#
# FIRST ENCOUNTER (Brett 2026-11-07, squad progression): the squad
# starts with 1 operative — whoever HQ picked (default Sol). Zerah
# stands on the shore as an unmet operative (deep ocean is her lane).
# Walk up to her and she joins the taggable squad; then tag off to
# her. A third operative (Kaela) stands by the dock, also unmet.
# Per-operative styles / moves / loadouts / techs / hovercraft are
# roster data on the body today; codex loadout sets come later.
#
# Built in code (same pattern as hq_stub.gd): no new asset downloads,
# water is a shader, dock/boat are primitives, palms reuse the Kenney
# tree-small already in the project.
# Return to HQ via the button or the hq_return action (H / button 9).
# Autotest (NOMADZ_AUTOTEST=1): structure checks, then the encounter,
# then the tag-off, then OCEAN_RESULT.

const WATER_Y := 0.3
const SHORE_Z := 15.0

var _tag: TagOffSwap
var _autotest := false
var _t := 0.0
var _boat: Node3D = null
var _state: HQState = null
var _operative_name := "Sol"
var _encounter_name := "Zerah"
var _checked := false
var _structure_ok := false
var _start_pos := Vector3.ZERO
var _encounter_started := false
var _encounter_ok := false
var _swap_started := false
var _swap_ok := false
var _swap_pos := Vector3.ZERO
var _before := ""
var _after := ""
var _old_ai := false
var _reported := false
# PlayerCharacter body (build-queue 5c): the full PlayerCharacter
# node built by _build_player(), IS the HQ operative (Sol) — the
# "Player" node name is the body's kind, not the operative, so the
# autotest labels it via _operative_label(), never by faking the name.
var _player_body: Node3D = null
var _player_ok := false
# Swap-back (build-queue 5c): after the first tag-off (Player -> the
# encounter target), control returns to the Player body so the swim +
# boat phases run on it. _swapback_at records when the first swap
# landed, so the tag_off action is seen released for a few frames
# before the swap-back press (TagOffSwap edge-triggers on the press).
var _swapback_started := false
var _swapback_ok := false
var _swapback_at := 0.0
# Swim autotest state (build-queue 5a; baselines re-based for the
# PlayerCharacter in 5c — see the swim phase: _swim_engage_y is the
# body's real y when the flag first reads true, because the Player's
# capsule rests on the sand at y 0.5 while the teleport y is 0.05).
var _swim_started := false
var _swim_t0 := 0.0
var _swim_engaged := false
var _swim_engage_y := 0.0
var _swim_start_pos := Vector3.ZERO
var _swim_max_y := 0.0
var _swim_min_y := 0.0
var _swim_moved := 0.0
var _swim_exited := false
var _swim_done := false
var _swim_ok := false
# Boat autotest state (build-queue 5b).
const BOAT_SAIL_SPEED := 2.5
const BOAT_TURN_SPEED := 1.2
const BOARD_RANGE := 2.5
var can_board := false
var boat_boarded := false
var _boarded_body: Node3D = null
var _prev_interact := false
# Regression (2026-11-30): the old board key E (sol_shoot) must NOT
# board anymore — it fires the arm cannon. Set in boat stage 0.
var _shoot_no_board_ok := false
var _boat_started := false
var _boat_t0 := 0.0
var _boat_stage := 0
var _boat_boarded_ok := false
var _boat_ride_ok := false
var _boat_start := Vector3.ZERO
var _body_ride_start := Vector3.ZERO
var _boat_yaw_start := 0.0
var _boat_moved := 0.0
var _boat_parked := Vector3.ZERO
var _boat_disembark_t := 0.0
var _boat_done := false
var _boat_ok := false


func _ready() -> void:
	_autotest = OS.get_environment("NOMADZ_AUTOTEST") == "1"
	_state = HQBus.state
	if _state == null:
		_state = HQState.new()
	_operative_name = _state.operative_name
	_encounter_name = "Zerah" if _operative_name != "Zerah" else "Kaela"
	_build_environment()
	_build_shore()
	_build_water()
	_build_dock()
	_build_boat()
	_build_palms()
	_build_marker()
	_spawn_operatives()
	# Mission activation (BUILD IT run): same hook as SceneBase.
	var test_mission := OS.get_environment("NOMADZ_AUTOTEST_MISSION")
	if test_mission != "":
		_state.active_mission = test_mission
		_state.mission_step = 0
	MissionSystem.activate_for_scene(_tag, _state, "ocean")
	print("OCEAN ready operative=", _operative_name, " encounter=", _encounter_name,
		" seed=", _state.world_seed)


func _build_environment() -> void:
	# Reuse the scene file's WorldEnvironment/Sun when present
	# (hq_stub pattern); create them only if missing.
	var wenv := get_node_or_null("WorldEnvironment") as WorldEnvironment
	if wenv == null:
		wenv = WorldEnvironment.new()
		wenv.name = "WorldEnvironment"
		add_child(wenv)
	var env := Environment.new()
	env.background_mode = Environment.BG_COLOR
	env.background_color = _state.sky_color
	env.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	env.ambient_light_color = _state.sky_color.lightened(0.25)
	env.ambient_light_energy = 0.6
	wenv.environment = env
	var sun := get_node_or_null("Sun") as DirectionalLight3D
	if sun == null:
		sun = DirectionalLight3D.new()
		sun.name = "Sun"
		add_child(sun)
	sun.rotation = Vector3(deg_to_rad(-(_state.time_of_day * 15.0) + 90.0), 0.0, 0.0)
	sun.light_energy = 1.0
	sun.shadow_enabled = false


func _mat(color: Color, roughness: float = 0.9) -> StandardMaterial3D:
	var m := StandardMaterial3D.new()
	m.albedo_color = color
	m.roughness = roughness
	return m


func _build_shore() -> void:
	# Sand floor: 120x120, runs under the water so wading works.
	var shore := StaticBody3D.new()
	shore.name = "Shore"
	add_child(shore)
	var mesh_inst := MeshInstance3D.new()
	mesh_inst.name = "SandMesh"
	var plane := PlaneMesh.new()
	plane.size = Vector2(120, 120)
	plane.material = _mat(Color(0.85, 0.76, 0.55), 0.95)
	mesh_inst.mesh = plane
	shore.add_child(mesh_inst)
	var col := CollisionShape3D.new()
	col.name = "SandShape"
	var box := BoxShape3D.new()
	box.size = Vector3(120, 1, 120)
	col.shape = box
	col.position.y = -0.5
	shore.add_child(col)
	# Wet sand strip at the shoreline.
	var wet := MeshInstance3D.new()
	wet.name = "WetSand"
	var wplane := PlaneMesh.new()
	wplane.size = Vector2(120, 3)
	wplane.material = _mat(Color(0.72, 0.62, 0.45), 0.95)
	wet.mesh = wplane
	wet.position = Vector3(0, 0.02, SHORE_Z - 1.5)
	add_child(wet)


func _build_water() -> void:
	var water := MeshInstance3D.new()
	water.name = "Water"
	var plane := PlaneMesh.new()
	plane.size = Vector2(120, 64)
	plane.subdivide_width = 48
	plane.subdivide_depth = 24
	var shader := load("res://scene/ocean_water.gdshader") as Shader
	var smat := ShaderMaterial.new()
	smat.shader = shader
	plane.material = smat
	water.mesh = plane
	water.position = Vector3(0, WATER_Y, SHORE_Z + 32.0)
	add_child(water)


func _build_dock() -> void:
	var dock := Node3D.new()
	dock.name = "Dock"
	add_child(dock)
	var wood := _mat(Color(0.55, 0.38, 0.22), 0.85)
	# Walkable collider: one long thin box, top at y 0.7.
	var body := StaticBody3D.new()
	body.name = "DockBody"
	dock.add_child(body)
	var col := CollisionShape3D.new()
	col.name = "DockShape"
	var box := BoxShape3D.new()
	box.size = Vector3(2.6, 0.12, 19.0)
	col.shape = box
	col.position = Vector3(0, 0.64, 22.0)
	body.add_child(col)
	# Planks: 10 boards from the sand (z 13.5) out over the water (z 30.6).
	for i in 10:
		var plank := MeshInstance3D.new()
		plank.name = "Plank" + str(i)
		var bm := BoxMesh.new()
		bm.size = Vector3(2.6, 0.12, 1.7)
		bm.material = wood
		plank.mesh = bm
		plank.position = Vector3(0, 0.64, 13.5 + float(i) * 1.9)
		dock.add_child(plank)
	# Posts: 6 cylinders down into the water.
	for px in [-1.15, 1.15]:
		for pz in [14.0, 22.0, 30.0]:
			var post := MeshInstance3D.new()
			post.name = "Post"
			var cm := CylinderMesh.new()
			cm.top_radius = 0.12
			cm.bottom_radius = 0.12
			cm.height = 1.4
			cm.material = _mat(Color(0.4, 0.28, 0.16), 0.85)
			post.mesh = cm
			post.position = Vector3(px, 0.0, pz)
			dock.add_child(post)


func _build_boat() -> void:
	var boat := Node3D.new()
	boat.name = "Boat"
	boat.position = Vector3(7, 0.35, 26)
	add_child(boat)
	_boat = boat
	var hull := MeshInstance3D.new()
	hull.name = "Hull"
	var hm := BoxMesh.new()
	hm.size = Vector3(3.6, 0.7, 1.7)
	hm.material = _mat(Color(0.35, 0.22, 0.12), 0.8)
	hull.mesh = hm
	boat.add_child(hull)
	var cabin := MeshInstance3D.new()
	cabin.name = "Cabin"
	var cb := BoxMesh.new()
	cb.size = Vector3(1.0, 0.5, 0.9)
	cb.material = _mat(Color(0.5, 0.35, 0.2), 0.8)
	cabin.mesh = cb
	cabin.position = Vector3(0.6, 0.6, 0)
	boat.add_child(cabin)
	var mast := MeshInstance3D.new()
	mast.name = "Mast"
	var mm := CylinderMesh.new()
	mm.top_radius = 0.06
	mm.bottom_radius = 0.06
	mm.height = 3.0
	mm.material = _mat(Color(0.3, 0.2, 0.1), 0.8)
	mast.mesh = mm
	mast.position = Vector3(-0.6, 1.8, 0)
	boat.add_child(mast)
	var sail := MeshInstance3D.new()
	sail.name = "Sail"
	var sm := PlaneMesh.new()
	sm.size = Vector2(1.6, 2.2)
	var smat := _mat(Color(0.95, 0.93, 0.85), 0.7)
	smat.cull_mode = BaseMaterial3D.CULL_DISABLED
	sm.material = smat
	sail.mesh = sm
	sail.rotation.x = PI / 2.0
	sail.position = Vector3(-0.6, 2.2, 0)
	boat.add_child(sail)
	# Boardable colliders (build-queue 5b): a walkable deck on top of
	# the hull (top at local y 0.47) and a hull-side box so a swimming
	# body bumps into the boat instead of passing through it.
	var body := StaticBody3D.new()
	body.name = "BoatBody"
	boat.add_child(body)
	var deck_col := CollisionShape3D.new()
	deck_col.name = "DeckShape"
	var deck_box := BoxShape3D.new()
	deck_box.size = Vector3(3.6, 0.12, 1.7)
	deck_col.shape = deck_box
	deck_col.position = Vector3(0, 0.41, 0)
	body.add_child(deck_col)
	var hull_col := CollisionShape3D.new()
	hull_col.name = "HullShape"
	var hull_box := BoxShape3D.new()
	hull_box.size = Vector3(3.6, 0.7, 1.7)
	hull_col.shape = hull_box
	hull_col.position = Vector3(0, 0, 0)
	body.add_child(hull_col)


func _build_palms() -> void:
	var tree_ps := load("res://assets/kenney/suburban/tree-small.glb") as PackedScene
	if tree_ps == null:
		print("OCEAN_CHECK palms_missing")
		return
	for pos in [Vector3(-14, 0, -6), Vector3(-8, 0, -10), Vector3(12, 0, -8), Vector3(18, 0, -4)]:
		var tree := tree_ps.instantiate() as Node3D
		tree.name = "Palm"
		tree.position = pos
		tree.scale = Vector3(5, 5, 5)
		add_child(tree)


func _build_marker() -> void:
	var label := Label3D.new()
	label.name = "OceanMarker"
	label.text = "OCEAN — SHORELINE\nFirst encounter: " + _encounter_name + "\nWalk up to meet them, then tag off (G / right-stick click)\nBoat: swim close and press E to board, E again to get off"
	label.position = Vector3(0, 4, -6)
	add_child(label)
	var layer := CanvasLayer.new()
	layer.name = "OceanUI"
	add_child(layer)
	var btn := Button.new()
	btn.name = "ReturnToHQ"
	btn.text = "RETURN TO HQ"
	btn.position = Vector2(16, 16)
	btn.pressed.connect(_on_return)
	layer.add_child(btn)


func _operative_label(body: Node) -> String:
	# The controlled body is the "Player" node by name but IS Sol, the
	# HQ operative — the node name is the body's kind, not the
	# operative. Label it by what it embodies, never by faking the
	# node name.
	if body != null and body == _player_body:
		return _operative_name
	return _tag.body_name(body)


func _build_player() -> Node3D:
	# Full PlayerCharacter body (build-queue 5c): the same setup the
	# city scene carries in scene/nomadz_3d.tscn — same scripts, same
	# verbatim addon state machine, same Model/Hitbox/CameraHolder
	# tree — built in code because this scene builds everything in
	# code. The whole subtree is assembled BEFORE add_child, so the
	# state machine's _ready sees initial_state and the adapter's
	# _ready sees every @onready node.
	var player := CharacterBody3D.new()
	player.name = "Player"
	player.set_script(load("res://scene/player_3d.gd") as GDScript)
	player.position = Vector3(0, 1.05, 2)
	# Model: the same predone Mixamo astronaut the city uses. The
	# adapter merges the Idle/Walk/Run clips onto it at _ready.
	var model_ps := load("res://assets/character/astronaut/astronaut.fbx") as PackedScene
	var model := model_ps.instantiate() as Node3D
	model.name = "Model"
	model.scale = Vector3(0.01, 0.01, 0.01)
	player.add_child(model)
	# AnimationPlayer: the base astronaut FBX ships NO clips of its
	# own and no AnimationPlayer — the city scene adds this empty one
	# by hand under Model, and the adapter merges the Idle/Walk/Run
	# clips into it at _ready. Without it the adapter finds no player
	# and the body stays on the Idle clip (or none).
	var model_ap := AnimationPlayer.new()
	model_ap.name = "AnimationPlayer"
	model.add_child(model_ap)
	# Hitbox: stocky capsule, centred on the body origin (city
	# geometry — NOT the nomad's +1.0 centre; the deck offset and the
	# swim rest level follow from this, see player_3d.gd).
	var hitbox := CollisionShape3D.new()
	hitbox.name = "Hitbox"
	var cap := CapsuleShape3D.new()
	cap.radius = 0.5
	cap.height = 1.0
	hitbox.shape = cap
	player.add_child(hitbox)
	# Follow camera.
	var holder := Node3D.new()
	holder.name = "CameraHolder"
	holder.position = Vector3(0, 1.6, 0)
	player.add_child(holder)
	var cam := Camera3D.new()
	cam.name = "Camera3D"
	cam.position = Vector3(0, 0.4, 4.0)
	cam.fov = 60.0
	cam.current = true
	holder.add_child(cam)
	# Verbatim addon state machine + states (no addon file is edited).
	var sm := Node.new()
	sm.name = "StateMachine"
	sm.set_script(load("res://addons/PlayerCharacter/StateMachine/state_machine_script.gd") as GDScript)
	player.add_child(sm)
	var state_scripts := {
		"IdleState": "res://addons/PlayerCharacter/StateMachine/idle_state_script.gd",
		"WalkState": "res://addons/PlayerCharacter/StateMachine/walk_state_script.gd",
		"RunState": "res://addons/PlayerCharacter/StateMachine/run_state_script.gd",
		"JumpState": "res://addons/PlayerCharacter/StateMachine/jump_state_script.gd",
		"InairState": "res://addons/PlayerCharacter/StateMachine/inair_state_script.gd",
	}
	var idle_state: Node = null
	for state_name in state_scripts.keys():
		var st := Node.new()
		st.name = state_name
		st.set_script(load(state_scripts[state_name]) as GDScript)
		sm.add_child(st)
		if state_name == "IdleState":
			idle_state = st
	sm.set("initial_state", idle_state)
	# Raycasts the adapter expects (same transforms as the city).
	for ray in [
		["FloorCheck", Vector3(0, 0, 0), Vector3(0, -1.5, 0)],
		["WallrunFloorCheck", Vector3(0, 0, 0), Vector3(0, -1.5, 0)],
		["SlideFloorCheck", Vector3(0, 0, 0), Vector3(0, -1.5, 0)],
		["LeftWallCheck", Vector3(0, 0, 0.5), Vector3(-1.2, 0, 0)],
		["RightWallCheck", Vector3(0, 0, 0.5), Vector3(1.2, 0, 0)],
		["CeilingCheck", Vector3(0, 0, 0.5), Vector3(0, 1.5, 0)],
	]:
		var r := RayCast3D.new()
		r.name = ray[0]
		r.position = ray[1]
		r.target_position = ray[2]
		r.enabled = true
		player.add_child(r)
	# Debug HUD (city parity; the adapter reads it via get_node_or_null).
	var hud := CanvasLayer.new()
	hud.name = "DebugHUD"
	player.add_child(hud)
	var label := Label.new()
	label.name = "DebugLabel"
	label.position = Vector2(16, 16)
	label.size = Vector2(624, 32)
	label.text = "PC: --"
	hud.add_child(label)
	return player


func _spawn_operatives() -> void:
	# The PlayerCharacter body FIRST: its _ready registers the sol_*
	# input actions, so TagOffSwap (created next) sees them already
	# registered and does not add duplicate events.
	_player_body = _build_player()
	add_child(_player_body)
	_tag = TagOffSwap.new()
	_tag.name = "TagOffSwap"
	add_child(_tag)
	# Sol IS the Player body (the HQ operative). Only the other two
	# operatives spawn as Nomad3D bodies: Zerah (the encounter) and
	# Kaela (the third, by the dock). The squad starts at 1 — the
	# Player body, added by set_controlled() below. squad_names is
	# [Sol] so no spawned nomad starts in the squad (Sol is not a
	# spawned nomad anymore); the encounter adds Zerah, as before.
	# Positions are in ROSTER spawn order (spawn_nomads iterates the
	# roster: Kaela comes before Zerah), so Kaela takes the first
	# position and Zerah the second — the old three-body call had
	# them backwards against its own comment for the same reason.
	var third := "Kaela" if _encounter_name == "Zerah" else "Zerah"
	_tag.spawn_nomads(
		[Vector3(-4, 0.05, 8), Vector3(4, 0.05, 12)],
		[_encounter_name, third], [_operative_name])
	# Same two calls world.gd makes for the city Player body.
	_tag.set_player_body(_player_body)
	_tag.set_controlled(_player_body)


func _on_return() -> void:
	HQBus.return_to_hq()


# SWIM SEAM (build-queue 5a): the water test lives here, swim movement
# lives in Nomad3D. A later body swap (queue 5c) keeps this function
# and re-implements the body's side (swimming flag + set_swimming() +
# swim_float_y). The +0.5 y band covers a body floating at the surface;
# a body standing on the dock (top y 0.7) is excluded by _update_swimming.
func is_in_water(pos: Vector3) -> bool:
	return pos.z > SHORE_Z and pos.y < WATER_Y + 0.5


func _physics_process(delta: float) -> void:
	# Disembark-on-swap (build-queue 5c): if control was tagged off
	# to another operative while the old body was aboard, the boat
	# must not keep a frozen rider on its deck. The old body steps
	# off beside the boat and the new controlled body starts in the
	# water / on the shore, free to board again. (TagOffSwap itself
	# is untouched — this is the scene that owns the boat noticing
	# the controlled body changed.)
	if boat_boarded and _boarded_body != null and _tag != null \
			and _tag.controlled_body != null \
			and _tag.controlled_body != _boarded_body:
		try_disembark()
	_update_can_board()
	_update_boat(delta)
	_update_swimming()


# BOAT (build-queue 5b). can_board is a real flag the autotest reads:
# the controlled body, not aboard, within BOARD_RANGE (XZ) of the boat.
func _update_can_board() -> void:
	if _tag == null or _boat == null:
		can_board = false
		return
	var c := _tag.controlled_body
	var want := false
	if c != null and not boat_boarded:
		var d := Vector2(c.global_position.x - _boat.global_position.x,
			c.global_position.z - _boat.global_position.z).length()
		want = d <= BOARD_RANGE
	if want != can_board:
		can_board = want
		if want:
			print("OCEAN_CHECK can_board=true — press R (sol_interact) to board")


func _handle_board_input() -> void:
	# Edge-detect R (sol_interact), same press pattern TagOffSwap uses
	# for tag_off: a real key/button and Input.action_press (autotest)
	# both land here. Runs in _process so it works in real play too.
	# (2026-11-30: was sol_shoot — boarding fired the arm cannon.)
	var down := Input.is_action_pressed("sol_interact")
	if down and not _prev_interact:
		if boat_boarded:
			try_disembark()
		elif can_board:
			try_board()
	_prev_interact = down


func _deck_origin_y(body: Node) -> float:
	# Rest origin of `body` standing on the deck (deck top is boat.y
	# + 0.47). A body carries its own offset: the PlayerCharacter's
	# capsule is 1.2 tall once tweened (half-height 0.6), so its
	# offset is +1.07; a nomad's capsule centre sits at +1.0 with
	# half-height 0.5 (offset -0.03, the old hard-coded value, kept
	# as the default for bodies without the property).
	var off := -0.03
	if body != null:
		var v = body.get("deck_offset")
		if v != null:
			off = float(v)
	return _boat.global_position.y + off


func try_board() -> bool:
	if boat_boarded or not can_board or _tag == null or _boat == null:
		return false
	var c := _tag.controlled_body
	if c == null:
		return false
	boat_boarded = true
	_boarded_body = c
	c.set("boarded", true)
	c.set("velocity", Vector3.ZERO)
	c.call("set_swimming", false)
	# Deck centre: standing on the deck puts the body origin at
	# deck-top plus the body's own capsule rest offset (see
	# _deck_origin_y: -0.03 for a nomad, +1.07 for the Player body).
	c.global_position = Vector3(_boat.global_position.x,
		_deck_origin_y(c), _boat.global_position.z)
	print("OCEAN_CHECK board ok body=", _operative_label(c),
		" deck_pos=", c.global_position)
	return true


func try_disembark() -> bool:
	if not boat_boarded or _tag == null or _boat == null:
		return false
	var c := _boarded_body
	if c == null:
		c = _tag.controlled_body
	if c == null:
		return false
	boat_boarded = false
	_boarded_body = null
	c.set("boarded", false)
	c.set("velocity", Vector3.ZERO)
	# Back in the water beside the boat (2.0 m out from the hull side:
	# hull half-beam 0.85 + capsule radius 0.5 = 1.35 clearance).
	var side := _boat.global_transform.basis.z.normalized()
	c.global_position = _boat.global_position + side * 2.0
	c.global_position.y = 0.05
	print("OCEAN_CHECK disembark ok body=", _operative_label(c),
		" pos=", c.global_position)
	return true


func _update_boat(delta: float) -> void:
	if _boat == null or not boat_boarded:
		return
	# Sail: forward input drives the boat along its long axis
	# (local +X), left/right turns it. Clamped to the water
	# (z > SHORE_Z) and the 120x120 scene bounds; y keeps the bob
	# from _process. The rider is carried on the deck centre.
	var fwd := Input.get_action_strength("sol_forward") \
		- Input.get_action_strength("sol_back")
	var turn := Input.get_action_strength("sol_right") \
		- Input.get_action_strength("sol_left")
	if absf(turn) > 0.01:
		_boat.rotation.y -= turn * BOAT_TURN_SPEED * delta
	if absf(fwd) > 0.01:
		var dir3 := _boat.global_transform.basis.x
		var dir := Vector3(dir3.x, 0.0, dir3.z).normalized()
		_boat.position += dir * fwd * BOAT_SAIL_SPEED * delta
		_boat.position.x = clampf(_boat.position.x, -58.0, 58.0)
		_boat.position.z = clampf(_boat.position.z, SHORE_Z + 1.0, 58.0)
	var c := _boarded_body
	if c != null:
		c.global_position = Vector3(_boat.global_position.x,
			_deck_origin_y(c), _boat.global_position.z)


func _update_swimming() -> void:
	if _tag == null:
		return
	# The Player body is not in _tag.nomads, so it is updated
	# explicitly first; the nomads follow exactly as before. Only the
	# controlled body ever swims; every other body is forced out of
	# swim mode (which also clears a stale flag on a Player body that
	# was just swapped away from).
	var bodies: Array = []
	if _player_body != null:
		bodies.append(_player_body)
	for n in _tag.nomads:
		bodies.append(n)
	for body in bodies:
		var b := body as Node3D
		if b == null or not b.has_method("set_swimming"):
			continue
		var want := false
		# Aboard the boat is not swimming, even though the deck sits
		# over the water test's y band.
		if b == _tag.controlled_body and not boat_boarded \
				and is_in_water(b.global_position):
			# Standing on the dock (top y 0.7) is not swimming, even
			# though the dock crosses the water test's y band. The
			# threshold is 0.95: the Player body's capsule is tweened to
			# 1.2 tall by the addon states, so it rests on the sand at
			# y 0.60 and on the dock at y 1.30 — 0.95 sits between them
			# with 0.35 margin each way. (A nomad rests at -0.5 on sand
			# / 0.2 on the dock, so this threshold does not exclude a
			# nomad on the dock — pre-existing 5a behaviour, unchanged;
			# the autotest never stands a body on the dock.)
			var on_dock: bool = b.is_on_floor() and b.global_position.y > 0.95
			want = not on_dock
		b.call("set_swimming", want)
		if b.get("swim_float_y") != null:
			b.set("swim_float_y", WATER_Y - 0.15)


func _process(delta: float) -> void:
	_t += delta
	if _boat != null:
		_boat.position.y = 0.35 + sin(_t * 0.9) * 0.08
		_boat.rotation.z = sin(_t * 0.7) * 0.02
	_handle_board_input()
	if not _autotest or _reported:
		return
	if not _checked and _t >= 0.5:
		_checked = true
		_structure_checks()
	if _checked and not _encounter_started and _t >= 1.5:
		_encounter_started = true
		# Test-only travel: bring the controlled operative beside the
		# encounter target. The encounter itself is the real proximity
		# path in TagOffSwap (no direct squad write from this test).
		var target := _tag.nomad_by_name(_encounter_name) as Node3D
		var ctrl := _tag.controlled_body
		if target != null and ctrl != null:
			ctrl.global_position = target.global_position + Vector3(2.0, 0.0, 0.0)
	if _encounter_started and not _encounter_ok:
		var target := _tag.nomad_by_name(_encounter_name)
		if target != null and _tag.is_taggable(target):
			_encounter_ok = true
			print("OCEAN_CHECK encounter met=", _encounter_name,
				" squad=", _tag.squad.size())
	if _encounter_ok and not _swap_started and _t >= 3.0:
		_swap_started = true
		_before = _operative_label(_tag.controlled_body)
		var target := _tag.nomad_by_name(_encounter_name) as Node3D
		var ctrl := _tag.controlled_body
		if target != null and ctrl != null:
			target.global_position = ctrl.global_position + Vector3(2.0, 0.0, 0.0)
			Input.action_press("tag_off")
	if _swap_started and not _swap_ok and _tag.last_swap_ok:
		_swap_ok = true
		_after = _operative_label(_tag.controlled_body)
		_swap_pos = _tag.controlled_body.global_position
		# The old body is the Player body (Sol): it becomes AI via
		# ai_controlled, not via the nomad's player_controlled flag.
		_old_ai = _player_body != null and bool(_player_body.get("ai_controlled"))
		_swapback_at = _t
		Input.action_release("tag_off")
		print("OCEAN_CHECK tag_off before=", _before, " after=", _after,
			" swap_ok=", _swap_ok, " old_body_ai=", _old_ai)
	# Swap back (build-queue 5c): the swim + boat phases below run on
	# the Player body, so control returns to it before they start.
	# Same real path as the first tag-off — teleport the controlled
	# body beside the Player body, press tag_off, wait for the
	# controlled body to BE the Player body again. The 0.3 s delay
	# after the first swap guarantees TagOffSwap saw the action
	# released (it edge-triggers on the press).
	if _swap_ok and not _swapback_started and _t >= _swapback_at + 0.3:
		_swapback_started = true
		var ctrl2 := _tag.controlled_body
		if ctrl2 != null and _player_body != null:
			ctrl2.global_position = _player_body.global_position + Vector3(2.0, 0.0, 0.0)
			Input.action_press("tag_off")
	if _swapback_started and not _swapback_ok and _tag.controlled_body == _player_body:
		_swapback_ok = true
		_swap_pos = _tag.controlled_body.global_position
		Input.action_release("tag_off")
		print("OCEAN_CHECK tag_off_back to=", _operative_label(_tag.controlled_body),
			" swapback_ok=", _swapback_ok)
	# Swim phase (build-queue 5a; Player body since 5c): after the
	# swap-back, drive the controlled body (the Player body) into the
	# water (teleport, same pattern as the encounter test), verify
	# swim mode engages, swim up then down, verify horizontal
	# movement in the water, then exit to the shore and verify walk
	# mode returns. Timeline is relative to _swim_t0:
	# 0.0 teleport in, 0.5-1.5 hold sol_jump, 1.5-2.5 hold sol_crouch,
	# 3.0 teleport out to the shore, 3.5 check walk mode. The rise /
	# sink baselines are taken at engagement, not at teleport: the
	# Player body's capsule rests on the sand at y 0.5 while the
	# teleport y is 0.05, so the teleport y would make the rise check
	# trivially true and the sink check meaningless.
	if _swapback_ok and not _swim_started:
		_swim_started = true
		_swim_t0 = _t
		var c := _tag.controlled_body
		if c != null:
			# x=4, z=26: clear of the dock (x +-1.3) and the boat
			# (no collider, but kept clear anyway); deep enough that
			# the autotest's scripted forward drift stays in water.
			c.global_position = Vector3(4, 0.05, 26)
			_swim_start_pos = c.global_position
			print("OCEAN_CHECK swim teleport_to_water pos=", c.global_position)
	if _swim_started and not _swim_done:
		var c2 := _tag.controlled_body
		var el := _t - _swim_t0
		if c2 != null:
			if not _swim_engaged and el >= 0.2:
				if bool(c2.get("swimming")):
					_swim_engaged = true
					# Baselines at engagement: the body has settled
					# on the sand by now (Player rest y 0.5).
					_swim_engage_y = c2.global_position.y
					_swim_max_y = c2.global_position.y
					_swim_min_y = c2.global_position.y
					print("OCEAN_CHECK swim engaged=true pos=", c2.global_position)
			if el >= 0.5 and el < 1.5:
				Input.action_press("sol_jump")
				Input.action_release("sol_crouch")
				_swim_max_y = maxf(_swim_max_y, c2.global_position.y)
			elif el >= 1.5 and el < 2.5:
				Input.action_release("sol_jump")
				Input.action_press("sol_crouch")
				_swim_min_y = minf(_swim_min_y, c2.global_position.y)
			elif el >= 2.5 and el < 3.0:
				Input.action_release("sol_jump")
				Input.action_release("sol_crouch")
				_swim_moved = Vector2(c2.global_position.x - _swim_start_pos.x,
					c2.global_position.z - _swim_start_pos.z).length()
			elif el >= 3.0 and el < 3.5:
				Input.action_release("sol_jump")
				Input.action_release("sol_crouch")
				if c2.global_position.z > SHORE_Z:
					c2.global_position = Vector3(0, 0.05, 10)
			elif el >= 3.5:
				Input.action_release("sol_jump")
				Input.action_release("sol_crouch")
				_swim_exited = not bool(c2.get("swimming"))
				_swim_done = true
				# Thresholds are re-based for the Player body (5c):
				# it rests on the sand at y 0.60 (capsule tweened to
				# 1.2 tall) and the water test caps powered rise at
				# y 0.8, so the whole stroke spans ~0.27 m — the
				# nomad's +0.3 / -0.2 (from a -0.5 rest) is
				# geometrically unreachable here. +0.2 rise on jump
				# and a return to the sand on crouch are still real,
				# measured signals, not trivial ones.
				_swim_ok = _swim_engaged and _swim_max_y > _swim_engage_y + 0.2 \
					and _swim_min_y < _swim_max_y - 0.15 and _swim_moved > 0.5 \
					and _swim_exited
				print("OCEAN_CHECK swim engaged=", _swim_engaged,
					" engage_y=", snapped(_swim_engage_y, 0.01),
					" max_y=", snapped(_swim_max_y, 0.01),
					" min_y=", snapped(_swim_min_y, 0.01),
					" moved=", snapped(_swim_moved, 0.1),
					" exited_walk=", _swim_exited, " swim_ok=", _swim_ok)
	# Boat phase (build-queue 5b; Player body since 5c): after the swim phase, teleport the
	# controlled body (the Player body, after the swap-back) into the water beside the boat, verify can_board,
	# board with R (sol_interact), sail forward + turn, verify the body
	# rode along with the boat, disembark with R again, verify swim
	# mode beside the boat and the boat stayed put. Stages (el3 is
	# seconds since the boat phase started):
	# 0: hold the body in boarding range (scripted swim drift would
	#    otherwise carry it away before the R press lands) while
	#    holding the OLD board key E (sol_shoot): if boarding still
	#    listened to it, the boat would board here and the run FAILS;
	# 1: press R until boarded (fail out at 2.0 s);
	# 2: sail forward, then forward + right, then measure the ride;
	# 3: press R to disembark (fail out at 5.0 s);
	# 4: 0.5 s later, verify swim mode + beside the boat + boat parked.
	if _swim_done and not _boat_started:
		_boat_started = true
		_boat_t0 = _t
		print("OCEAN_CHECK boat phase start boat_pos=", _boat.global_position)
	if _boat_started and not _boat_done:
		var c3 := _tag.controlled_body
		var el3 := _t - _boat_t0
		if c3 != null:
			if _boat_stage == 0:
				Input.action_press("sol_shoot")
				c3.global_position = Vector3(_boat.global_position.x, 0.05,
					_boat.global_position.z - 2.0)
				if el3 >= 0.6:
					# Old board key held the whole stage: boarding
					# must NOT have happened on it.
					_shoot_no_board_ok = not boat_boarded
					Input.action_release("sol_shoot")
					print("OCEAN_CHECK shoot_no_board=", _shoot_no_board_ok,
						" boarded=", boat_boarded)
					_boat_stage = 1
					print("OCEAN_CHECK boat can_board=", can_board,
						" body_pos=", c3.global_position)
			elif _boat_stage == 1:
				Input.action_press("sol_interact")
				if boat_boarded:
					Input.action_release("sol_interact")
					_boat_boarded_ok = true
					_boat_start = _boat.global_position
					_body_ride_start = c3.global_position
					_boat_yaw_start = _boat.rotation.y
					_boat_stage = 2
					print("OCEAN_CHECK boat boarded=true body_pos=",
						c3.global_position, " boat_pos=", _boat.global_position)
				elif el3 >= 2.0:
					print("OCEAN_CHECK boat board FAILED can_board=", can_board,
						" body_pos=", c3.global_position)
					_boat_done = true
					_boat_ok = false
			elif _boat_stage == 2:
				Input.action_release("sol_interact")
				Input.action_press("sol_forward", 1.0)
				if el3 >= 2.6:
					Input.action_press("sol_right", 1.0)
				if el3 >= 3.6:
					Input.action_release("sol_forward")
					Input.action_release("sol_right")
					_boat_moved = Vector2(_boat.global_position.x - _boat_start.x,
						_boat.global_position.z - _boat_start.z).length()
					var body_moved := Vector2(c3.global_position.x - _body_ride_start.x,
						c3.global_position.z - _body_ride_start.z).length()
					var yaw_delta := absf(_boat.rotation.y - _boat_yaw_start)
					_boat_ride_ok = _boat_moved > 1.0 \
						and absf(body_moved - _boat_moved) < 0.6 \
						and yaw_delta > 0.05
					print("OCEAN_CHECK boat ride boat_moved=", snapped(_boat_moved, 0.1),
						" body_moved=", snapped(body_moved, 0.1),
						" yaw_delta=", snapped(yaw_delta, 0.01),
						" ride_ok=", _boat_ride_ok,
						" boat_pos=", _boat.global_position,
						" body_pos=", c3.global_position)
					_boat_stage = 3
			elif _boat_stage == 3:
				Input.action_release("sol_forward")
				Input.action_release("sol_right")
				if el3 >= 4.0:
					Input.action_press("sol_interact")
				if not boat_boarded and el3 >= 4.0:
					Input.action_release("sol_interact")
					_boat_parked = _boat.global_position
					_boat_disembark_t = _t
					_boat_stage = 4
					print("OCEAN_CHECK boat disembarked body_pos=",
						c3.global_position, " boat_pos=", _boat.global_position)
				elif el3 >= 5.0:
					print("OCEAN_CHECK boat disembark FAILED still_boarded")
					_boat_done = true
					_boat_ok = false
			elif _boat_stage == 4:
				Input.action_release("sol_interact")
				if _t - _boat_disembark_t >= 0.5:
					var swimming_again := bool(c3.get("swimming"))
					var beside := Vector2(c3.global_position.x - _boat.global_position.x,
						c3.global_position.z - _boat.global_position.z).length()
					var boat_stayed := Vector2(_boat.global_position.x - _boat_parked.x,
						_boat.global_position.z - _boat_parked.z).length() < 0.1
					_boat_ok = _boat_boarded_ok and _boat_ride_ok and swimming_again \
						and beside > 0.5 and beside < 4.5 and boat_stayed \
						and _shoot_no_board_ok
					print("OCEAN_CHECK boat disembark swim=", swimming_again,
						" beside_dist=", snapped(beside, 0.1),
						" boat_stayed=", boat_stayed, " boat_ok=", _boat_ok)
					_boat_done = true
	if _boat_done and _t >= 10.0:
		_reported = true
		_report()
	elif _t >= 20.0:
		# Boat phase never completed: report FAIL rather than hang.
		_reported = true
		_report()


func _structure_checks() -> void:
	var water := get_node_or_null("Water") as MeshInstance3D
	var water_ok := water != null and water.mesh is PlaneMesh \
		and (water.mesh as PlaneMesh).subdivide_width >= 16
	# The shader lives on the mesh material, not an override.
	var shader_ok := false
	if water != null and water.mesh is PlaneMesh:
		var pm := water.mesh as PlaneMesh
		shader_ok = pm.material is ShaderMaterial \
			and (pm.material as ShaderMaterial).shader != null
	var shore_ok := get_node_or_null("Shore") != null
	var dock_ok := get_node_or_null("Dock") != null
	var boat_ok := get_node_or_null("Boat") != null
	var deck_ok := get_node_or_null("Boat/BoatBody/DeckShape") != null
	var hull_ok := get_node_or_null("Boat/BoatBody/HullShape") != null
	var ctrl := _tag.controlled_body
	# The controlled body is the Player body (Sol): assert it IS that
	# node running player_3d.gd — not a Nomad3D, and not merely a node
	# named "Player". Its operative identity is Sol by construction
	# (see _operative_label); the node name is never faked.
	var player_ok := ctrl != null and ctrl == _player_body \
		and ctrl.get_script() != null \
		and str(ctrl.get_script().resource_path) == "res://scene/player_3d.gd"
	_player_ok = player_ok
	var ctrl_ok := player_ok and bool(ctrl.call("is_on_floor"))
	var zerah := _tag.nomad_by_name(_encounter_name)
	var zerah_present := zerah != null
	var zerah_untaggable := zerah != null and not _tag.is_taggable(zerah)
	_structure_ok = water_ok and shader_ok and shore_ok and dock_ok and boat_ok \
		and deck_ok and hull_ok \
		and ctrl_ok and _tag.nomads.size() == 2 and zerah_present and zerah_untaggable
	if ctrl != null:
		_start_pos = ctrl.global_position
	print("OCEAN_CHECK water=", water_ok, " shader=", shader_ok, " shore=", shore_ok,
		" dock=", dock_ok, " boat=", boat_ok, " deck=", deck_ok, " hull=", hull_ok)
	print("OCEAN_CHECK controlled=", _operative_label(ctrl), " player_body=", player_ok,
		" on_floor=", ctrl_ok,
		" nomads=", _tag.nomads.size(), " encounter_target=", _encounter_name,
		" present=", zerah_present, " untaggable_yet=", zerah_untaggable)
	print("OCEAN_CHECK structure_ok=", _structure_ok)


func _report() -> void:
	var ctrl := _tag.controlled_body
	var moved := 0.0
	if ctrl != null:
		moved = Vector2(ctrl.global_position.x - _swap_pos.x,
			ctrl.global_position.z - _swap_pos.z).length()
	# The controlled body at report time must still be the Player body
	# (the swim + boat phases ran on it after the swap-back).
	var player_now := ctrl != null and ctrl == _player_body
	var ok := _structure_ok and _encounter_ok and _swap_ok and _swapback_ok \
		and _before == _operative_name and _after == _encounter_name \
		and _old_ai and moved > 0.5 and _swim_ok and _boat_ok \
		and _player_ok and player_now
	print("OCEAN_CHECK moved_after_tagoff=", snapped(moved, 0.1),
		" controlled_now=", _operative_label(ctrl), " player_ok=", _player_ok,
		" player_now=", player_now, " swim_ok=", _swim_ok,
		" boat_ok=", _boat_ok)
	print("OCEAN_RESULT ", "PASS" if ok else "FAIL")
	get_tree().quit()
