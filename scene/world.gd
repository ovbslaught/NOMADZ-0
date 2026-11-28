extends Node3D
# Root script for the SIMPLIFIED scene. Applies scene/world_config.tres
# (plain colors, no fancy sky) and runs the VM-side autotest when
# NOMADZ_AUTOTEST=1. No APK, no EXE, no video — text output only.
# Change colors: edit scene/world_config.tres — sky_color, ground_color,
# fog_color, fog_enabled — and rerun. That is the whole sky system.

const CivNPCSpawnerScript := preload("res://scene/civ_npc_spawner.gd")

var config: WorldConfig
var autotest := false
var _t := 0.0
var _teleported := false
var _destroyed := false
var _reported := false
var _destroy_info: Dictionary = {}
var _city: Dictionary = {}
# Nomad agents + tag-off swap (see scene/tag_off_swap.gd).
# The city is the established squad: all 16 spawn already met.
var _tag: TagOffSwap
var _nomad_start_pos: Dictionary = {}
var _nomad_moved := false
var _nomad_move_checked := false
var _nomad_tag_done := false
var _nomad_tag_ok := false
var _nomad_before := ""
var _nomad_after := ""
var _nomad_old_ai := false
var _tag_test_armed := false
var _tag_test_pressed := false
var _civ_expected := -1


func _ready() -> void:
	autotest = OS.get_environment("NOMADZ_AUTOTEST") == "1"
	config = load("res://scene/world_config.tres") as WorldConfig
	if config == null:
		config = WorldConfig.new()
	# Plain sky: WorldEnvironment with a background COLOR, nothing else.
	var wenv := get_node_or_null("WorldEnvironment") as WorldEnvironment
	if wenv == null:
		wenv = WorldEnvironment.new()
		wenv.name = "WorldEnvironment"
		add_child(wenv)
	var env := Environment.new()
	env.background_mode = Environment.BG_COLOR
	env.background_color = config.sky_color
	env.fog_enabled = config.fog_enabled
	env.fog_light_color = config.fog_color
	env.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	env.ambient_light_color = config.sky_color.lightened(0.25)
	env.ambient_light_energy = 0.6
	wenv.environment = env
	# Plain ground: flat color, no texture.
	var ground_mesh := get_node_or_null("Ground/GroundMesh") as MeshInstance3D
	if ground_mesh and ground_mesh.mesh is PlaneMesh:
		var mat := StandardMaterial3D.new()
		mat.albedo_color = config.ground_color
		mat.roughness = 0.95
		(ground_mesh.mesh as PlaneMesh).material = mat
	var terrain := get_node_or_null("OuterRim")
	if terrain:
		terrain.set("world_seed", config.world_seed)
		terrain.set("chunk_size", config.chunk_size)
		terrain.set("block_size", config.block_size)
	_tag = TagOffSwap.new()
	_tag.name = "TagOffSwap"
	add_child(_tag)
	_tag.set_player_body(get_node_or_null("Player"))
	# City: whole roster spawns, whole roster already in the squad.
	_tag.spawn_nomads(_city_positions(), [], [])
	_tag.set_controlled(get_node_or_null("Player"))
	# Civ NPCs (HQ hub NPC count, item 7 part A): the spawner reads
	# HQState.load_from_user() and spawns exactly that many citizens
	# on the open street grid (x -4..4, z -4..2 — clear of every house
	# / industrial collider, which start at |x| >= 8.4, and of the
	# trees at |x| = 7.5). Spawner _ready runs synchronously here.
	var _civ := CivNPCSpawnerScript.new()
	_civ.name = "CivNPCSpawner"
	add_child(_civ)
	_civ_expected = _civ.expected
	# Mission activation (BUILD IT run): same hook as SceneBase.
	# HQBus is an autoload singleton: a direct `HQBus.state` reference
	# fails --check-only (the checker loads this script standalone, no
	# autoloads). Resolve it through /root at runtime instead — same
	# object, same .state, check-clean. (2026-11-28: this was the only
	# check-only failure in the Nov 28 baseline.)
	var hq_bus := get_node_or_null("/root/HQBus")
	var hq_state: HQState = hq_bus.get("state") if hq_bus != null else null
	if hq_state == null:
		hq_state = HQState.new()
	var test_mission := OS.get_environment("NOMADZ_AUTOTEST_MISSION")
	if test_mission != "":
		hq_state.active_mission = test_mission
		hq_state.mission_step = 0
	MissionSystem.activate_for_scene(_tag, hq_state, "city")
	print("NOMADZ_WORLD sky=", config.sky_color, " ground=", config.ground_color,
		" fog=", config.fog_color, " seed=", config.world_seed)


func _process(delta: float) -> void:
	# Tag-off is handled by the TagOffSwap node itself (proximity +
	# tag_off press). There is no instant swap anymore.
	if not autotest or _reported:
		return
	_t += delta
	var player := get_node_or_null("Player")
	var terrain := get_node_or_null("OuterRim")
	if player == null or terrain == null:
		return
	# Nomad autotest phases (recorded before the 8 s teleport moves the
	# player away from the city, so nomad movement is measured in-city).
	if _nomad_start_pos.is_empty():
		for n in _tag.nomads:
			_nomad_start_pos[n] = (n as Node3D).global_position
	if _t >= 4.0 and not _nomad_move_checked:
		_nomad_move_checked = true
		for n in _tag.nomads:
			var p0: Vector3 = _nomad_start_pos[n]
			var p1 := (n as Node3D).global_position
			# Horizontal distance only: a body settling to the floor
			# must not count as AI movement.
			if Vector2(p1.x - p0.x, p1.z - p0.z).length() > 0.5:
				_nomad_moved = true
		print("NOMADZ_NOMAD_CHECK moved_any=", _nomad_moved)
	if not _nomad_tag_done and _t >= 12.5:
		_nomad_tag_done = true
		_nomad_before = _tag.body_name(_tag.controlled_body)
		# Test-only proximity: bring the nearest taggable nomad beside
		# the player body, then run the REAL tag-off path — press the
		# tag_off action and let the TagOffSwap node do the swap.
		var nearest := _tag.nearest_taggable_to(player, 1e9)
		if nearest != null:
			(nearest as Node3D).global_position = (player as Node3D).global_position + Vector3(2.0, 0.0, 0.0)
			_tag_test_armed = true
			_tag_test_pressed = false
	if _tag_test_armed and not _tag_test_pressed:
		Input.action_press("tag_off")
		_tag_test_pressed = true
	if _tag_test_armed and _tag.last_swap_ok:
		_nomad_after = _tag.body_name(_tag.controlled_body)
		_nomad_tag_ok = true
		_nomad_old_ai = bool(player.get("ai_controlled"))
		Input.action_release("tag_off")
		_tag_test_armed = false
		print("NOMADZ_NOMAD_CHECK swap before=", _nomad_before, " after=", _nomad_after,
			" swap_ok=", _nomad_tag_ok, " old_body_ai=", _nomad_old_ai)
	# Phase 1 (0-8 s): city street run, measured from the spawn point.
	# Phase 2 (8-16 s): teleported to the rim, stats reset so the rim
	# phase is measured honestly, not inflated by the teleport jump.
	if not _teleported and _t >= 8.0:
		_teleported = true
		_city = {
			"moved": player.get("_moved"),
			"was_air": player.get("_was_air"),
			"jump_gain": player.get("_max_height") - player.get("_start_pos").y,
			"state": str(player.get_node_or_null("StateMachine").get("curr_state_name")) if player.get_node_or_null("StateMachine") else "?",
		}
		print("NOMADZ_AUTOTEST city_phase=", _city)
		var gx := 90.0
		var gz := -30.0
		var gy: float = terrain.call("ground_height_at", gx, gz) + 1.05
		var new_pos := Vector3(gx, gy, gz)
		(player as Node3D).global_position = new_pos
		player.set("velocity", Vector3.ZERO)
		player.set("_start_pos", new_pos)
		player.set("_max_height", gy)
		player.set("_moved", 0.0)
		player.set("_was_air", false)
		print("NOMADZ_AUTOTEST teleported_to_rim pos=", new_pos)
	if not _destroyed and _t >= 11.0:
		_destroyed = true
		_destroy_info = terrain.call("destroy_block_near", (player as Node3D).global_position)
		print("NOMADZ_AUTOTEST voxel_destroy=", _destroy_info)
	if _t >= 16.0:
		_reported = true
		_report(player, terrain)


func _city_positions() -> Array:
	# Spread along the street corridor, clear of house colliders.
	# y 0.05: rigged model feet and stocky capsule bottom sit on the
	# floor (capsule centre local y 1.0, half-height 1.0).
	var out: Array = []
	for i in 16:
		var x := -5.0 + float(i % 5) * 2.5
		var z := -4.0 - float(i / 5) * 12.0
		out.append(Vector3(x, 0.05, z))
	return out


func _report(player: Node, terrain: Node) -> void:
	var rim_moved: float = player.get("_moved")
	var rim_air: bool = player.get("_was_air")
	var rim_gain: float = player.get("_max_height") - player.get("_start_pos").y
	var on_floor: bool = player.call("is_on_floor")
	var chunks: Dictionary = terrain.get("chunks")
	var blocks_n: int = (terrain.get("blocks") as Dictionary).size()
	var sig_ok := false
	var first_sig := -1
	if chunks.size() > 0:
		var first_key = chunks.keys()[0]
		var stored: int = chunks[first_key]["signature"]
		first_sig = stored
		sig_ok = terrain.call("chunk_signature", first_key.x, first_key.y) == stored
	var anim_clips: Array = player.get("anim_clips")
	var anim_playing: String = player.get("anim_playing")
	var seen_walk: bool = player.get("anim_seen_walk")
	var seen_run: bool = player.get("anim_seen_run")
	var d_ok: bool = _destroy_info.get("ok", false) and _destroy_info.get("after", -1) == _destroy_info.get("before", -1) - 1
	var city_ok: bool = _city.get("moved", 0.0) > 2.0 and _city.get("was_air", false) and _city.get("jump_gain", 0.0) > 1.0
	var ok := city_ok and chunks.size() >= 2 and d_ok and sig_ok and anim_clips.size() >= 3 and anim_playing != "" and seen_walk
	print("NOMADZ_3D_CHECK city moved=", snapped(_city.get("moved", 0.0), 0.1),
		" jump_gain=", snapped(_city.get("jump_gain", 0.0), 0.1),
		" was_air=", _city.get("was_air", false), " state=", _city.get("state", "?"))
	print("NOMADZ_3D_CHECK rim moved=", snapped(rim_moved, 0.1),
		" jump_gain=", snapped(rim_gain, 0.1), " was_air=", rim_air, " on_floor=", on_floor)
	print("NOMADZ_3D_CHECK chunks=", chunks.size(), " blocks=", blocks_n,
		" first_signature=", first_sig, " signature_match=", sig_ok)
	# City civ-NPC check (HQ hub count reaching the city): counted
	# again at report time, 16 s after the spawner's own _ready print.
	# Informational only — it does not gate NOMADZ_3D_RESULT.
	var civ_n := 0
	var civ_node := get_node_or_null("CivNPCSpawner/CivNPCs")
	if civ_node != null:
		civ_n = civ_node.get_child_count()
	print("CITY_NPC_CHECK spawned=", civ_n, " expected=", _civ_expected,
		" match=", civ_n == _civ_expected)
	print("NOMADZ_3D_CHECK voxel_destroy_ok=", d_ok, " info=", _destroy_info)
	print("NOMADZ_3D_CHECK anim_clips=", anim_clips, " playing=", anim_playing,
		" seen_walk=", seen_walk, " seen_run=", seen_run)
	print("NOMADZ_3D_RESULT ", "PASS" if ok else "FAIL")
	# Nomad result: distinct names, AI movement, scripted tag-off, old AI.
	var nomad_names: Array = []
	for n in _tag.nomads:
		var nm := str(n.get("agent_name"))
		if not nomad_names.has(nm):
			nomad_names.append(nm)
	var rigged := 0
	for n in _tag.nomads:
		if n.get_node_or_null("Model") != null:
			rigged += 1
	var nomad_ok := _tag.nomads.size() >= 5 and nomad_names.size() >= 5 and _nomad_moved \
		and _nomad_tag_ok and _nomad_old_ai and _nomad_before != "" and _nomad_before != _nomad_after
	print("NOMADZ_NOMAD_CHECK spawned=", _tag.nomads.size(), " distinct_names=", nomad_names.size(),
		" names=", nomad_names)
	print("NOMADZ_NOMAD_CHECK rigged_bodies=", rigged, " moved_any=", _nomad_moved,
		" swap_before=", _nomad_before, " swap_after=", _nomad_after,
		" swap_ok=", _nomad_tag_ok, " old_body_ai=", _nomad_old_ai,
		" controlled_now=", _tag.body_name(_tag.controlled_body))
	print("NOMADZ_NOMAD_RESULT ", "PASS" if nomad_ok else "FAIL")
	get_tree().quit()
