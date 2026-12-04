extends SceneBase
# ARCADE ISLAND (2026-11-22, build-queue item 4a) — design §5a:
# 10 autonomous civilization NPCs on an island whose only content is
# arcade machines. They figure out what a machine is, how to run it,
# how to play, how to learn, how to survive — observation, learning,
# survival, all emergent. No win condition by design; a run is good
# if it produces a surprising, recordable behavior.
# Encounter: Chem (field scientist — the observer fits the experiment).
# Cabinets are primitives + glow screens built in-scene. No pirated
# ROMs, no BIOS, no downloads, no emulator/RetroArch core wired in.

var _machines: Array = []
var _agents: Array = []
var _screens: Array = []
var _first_approach_printed := false
var _arcade_ok := false

const AGENT_ENERGIES: Array = [95.0, 88.0, 80.0, 72.0, 65.0, 58.0, 52.0, 48.0, 44.0, 40.0]
const MACHINE_SPOTS: Array = [
	Vector3(-10, 0, -4), Vector3(0, 0, -4), Vector3(10, 0, -4),
	Vector3(-10, 0, -12), Vector3(0, 0, -12), Vector3(10, 0, -12),
]


func _scene_tag() -> String:
	return "ARCADE_ISLAND"


func _scene_id() -> String:
	return "arcade_island"


func _default_encounter() -> String:
	return "Chem"


func _default_third() -> String:
	return "Fritz"


func _sky_color() -> Color:
	return Color(0.55, 0.8, 0.95)


func _sun_energy() -> float:
	return 1.1


func _spawn_positions() -> Array:
	return [Vector3(0, 0.05, 16), Vector3(4, 0.05, 20), Vector3(-4, 0.05, 20)]


func _build_world() -> void:
	_floor(Vector2(64, 64), Color(0.85, 0.75, 0.5), "IslandSand")
	_build_water()
	_build_machines()
	_build_palms_and_rocks()
	_build_agents()


func _build_water() -> void:
	var water := MeshInstance3D.new()
	water.name = "Water"
	var plane := PlaneMesh.new()
	plane.size = Vector2(160, 160)
	plane.material = _mat(Color(0.1, 0.45, 0.7), 0.4)
	water.mesh = plane
	water.position = Vector3(0, -0.25, 0)
	add_child(water)


func _build_machines() -> void:
	var row := Node3D.new()
	row.name = "Cabinets"
	add_child(row)
	for i in MACHINE_SPOTS.size():
		var spot: Vector3 = MACHINE_SPOTS[i]
		var neon := i % 2 == 0
		var cab := Node3D.new()
		cab.name = "Cabinet%d" % i
		cab.position = spot
		row.add_child(cab)
		var body_col := Color(0.15, 0.1, 0.35) if neon else Color(0.35, 0.12, 0.05)
		var screen_col := Color(0.1, 0.9, 1.0) if neon else Color(1.0, 0.55, 0.1)
		var marquee_col := Color(0.95, 0.2, 0.85) if neon else Color(0.3, 1.0, 0.3)
		_box(cab, "Body", Vector3(1.2, 2.0, 0.8), Vector3(0, 1.0, 0), _mat(body_col, 0.7))
		var screen := _box(cab, "Screen", Vector3(1.0, 0.7, 0.06),
			Vector3(0, 1.45, 0.42), _glow_mat(screen_col))
		_screens.append(screen)
		_box(cab, "Marquee", Vector3(1.2, 0.3, 0.5), Vector3(0, 2.1, 0.05), _glow_mat(marquee_col))
		_box(cab, "Stick", Vector3(0.08, 0.35, 0.08), Vector3(-0.2, 1.15, 0.45), _mat(Color(0.9, 0.9, 0.9), 0.5))
		_sphere(cab, "StickTop", 0.09, Vector3(-0.2, 1.35, 0.45), _glow_mat(Color(1.0, 0.1, 0.1)))
		var front := spot + Vector3(0, 0, 1.3)
		_machines.append({
			"index": i, "type": "NEON" if neon else "RETRO",
			"pos": spot, "front": front, "occupant": null, "node": cab,
		})


func _build_palms_and_rocks() -> void:
	var palms := Node3D.new()
	palms.name = "Palms"
	add_child(palms)
	var palm_spots: Array = [Vector3(-22, 0, 6), Vector3(22, 0, -2), Vector3(-18, 0, -20), Vector3(20, 0, 14)]
	var trunk_mat := _mat(Color(0.45, 0.3, 0.15), 0.95)
	var leaf_mat := _mat(Color(0.15, 0.55, 0.2), 0.9)
	for i in palm_spots.size():
		var palm := Node3D.new()
		palm.name = "Palm%d" % i
		palm.position = palm_spots[i]
		palms.add_child(palm)
		_cylinder(palm, "Trunk", 0.22, 0.35, 5.0, Vector3(0, 2.5, 0), trunk_mat)
		_sphere(palm, "Leaves", 1.6, Vector3(0, 5.4, 0), leaf_mat)
	var rocks := Node3D.new()
	rocks.name = "Rocks"
	add_child(rocks)
	var rock_spots: Array = [Vector3(-14, 0, 18), Vector3(14, 0, 20), Vector3(24, 0, 8), Vector3(-24, 0, -10)]
	var rock_mat := _mat(Color(0.5, 0.5, 0.52), 0.95)
	for i in rock_spots.size():
		var rock := Node3D.new()
		rock.name = "Rock%d" % i
		rock.position = rock_spots[i]
		rocks.add_child(rock)
		_sphere(rock, "Stone", 0.9 + float(i % 2) * 0.4, Vector3(0, 0.4, 0), rock_mat)


func _build_agents() -> void:
	var group := Node3D.new()
	group.name = "CivAgents"
	add_child(group)
	for i in 10:
		var machine: Dictionary = _machines[i % _machines.size()]
		var mpos: Vector3 = machine["pos"]
		var lateral := -0.9 if i % 2 == 0 else 0.9
		var spawn := mpos + Vector3(lateral, 0, 4.0 + float(i % 3) * 1.5)
		var agent := ArcadeAgent.new()
		group.add_child(agent)
		var shirt := Color.from_hsv(float(i) / 10.0, 0.6, 0.9)
		var move_speed := 2.2 + float(i % 4) * 0.3
		agent.setup(i, spawn, AGENT_ENERGIES[i], move_speed, shirt, _machines, _agents)
		_agents.append(agent)


func _scene_tick(_delta: float) -> void:
	for i in _screens.size():
		var scr := _screens[i] as MeshInstance3D
		var phase := sin(_t * 2.5 - float(i) * 0.9)
		scr.scale = Vector3(1.0, 1.0 + phase * 0.12, 1.0)
	if not _first_approach_printed:
		var first := _first_approach_time()
		if first >= 0.0:
			_first_approach_printed = true
			print(_scene_tag(), "_CHECK first_approach_t=", snapped(first, 0.1),
				" agents=", _agents.size(), " machines=", _machines.size())


func _first_approach_time() -> float:
	var best := -1.0
	for a in _agents:
		var ag := a as ArcadeAgent
		if ag != null and ag.first_play_time >= 0.0:
			if best < 0.0 or ag.first_play_time < best:
				best = ag.first_play_time
	return best


func _marker_text() -> String:
	return "ARCADE ISLAND — 10 CIV AGENTS, 6 CABINETS\nNo win condition. Watch what they learn. First encounter: " \
		+ _encounter_name + "\nWalk up to meet them, then tag off (G / right-stick click)"


func _structure_checks() -> bool:
	var floor_ok := get_node_or_null("IslandSand") != null
	var water_ok := get_node_or_null("Water") != null
	var row := get_node_or_null("Cabinets")
	var cabs_ok := row != null and row.get_child_count() == 6
	var neon := 0
	var retro := 0
	for m in _machines:
		if str(m.get("type", "")) == "NEON":
			neon += 1
		elif str(m.get("type", "")) == "RETRO":
			retro += 1
	var types_ok := neon == 3 and retro == 3
	var group := get_node_or_null("CivAgents")
	var agents_ok := group != null and group.get_child_count() == 10 and _agents.size() == 10
	var palms := get_node_or_null("Palms")
	var palms_ok := palms != null and palms.get_child_count() == 4
	var rocks := get_node_or_null("Rocks")
	var rocks_ok := rocks != null and rocks.get_child_count() == 4
	print(_scene_tag(), "_CHECK floor=", floor_ok, " water=", water_ok,
		" cabinets=", cabs_ok, " neon=", neon, " retro=", retro,
		" agents=", agents_ok, " palms=", palms_ok, " rocks=", rocks_ok)
	return floor_ok and water_ok and cabs_ok and types_ok and agents_ok \
		and palms_ok and rocks_ok and _common_checks()


func _report() -> void:
	var interactions := 0
	var learned := 0
	var taught := 0
	var teach_events := 0
	var total_score := 0
	var e_min := 100.0
	var e_max := 0.0
	var playing := 0
	var resting := 0
	var teaching := 0
	for a in _agents:
		var ag := a as ArcadeAgent
		if ag == null:
			continue
		interactions += ag.interactions
		if ag.learned:
			learned += 1
		if ag.taught:
			taught += 1
		teach_events += ag.teach_events
		total_score += ag.score
		e_min = minf(e_min, ag.energy)
		e_max = maxf(e_max, ag.energy)
		if ag.state == "play":
			playing += 1
		elif ag.state == "rest":
			resting += 1
		elif ag.state == "teach":
			teaching += 1
	var first := _first_approach_time()
	print(_scene_tag(), "_CHECK sim_t=", snapped(_t, 0.1),
		" first_approach_t=", snapped(first, 0.1),
		" interactions=", interactions, " play_learned=", learned,
		" taught_by_other=", taught, " teach_events=", teach_events,
		" total_score=", total_score)
	print(_scene_tag(), "_CHECK energy_min=", snapped(e_min, 0.1),
		" energy_max=", snapped(e_max, 0.1),
		" playing=", playing, " resting=", resting, " teaching=", teaching)
	_arcade_ok = _agents.size() == 10 and first >= 0.0 \
		and interactions >= 5 and learned >= 3
	if _arcade_ok:
		super._report()
	else:
		print(_scene_tag(), "_RESULT FAIL arcade_ok=", _arcade_ok)
		get_tree().quit()
