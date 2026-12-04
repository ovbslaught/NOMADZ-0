extends SceneBase
# ANCIENT CIVILIZATION (2026-11-22, build-queue item 4b) — design §5b:
# a chunked ancient-history civilization playing itself out —
# founded, grown, stressed, changed — while Brett observes,
# interacts, or changes things dynamically. No win condition by
# design; a run is good if it produces a trajectory worth keeping.
# Encounter: Merlin (roster-verified, not Sol — the old bearded
# crew lifer fits an ancient world). Third operative: Kaela.
#
# SCALE HONESTY (read this before quoting any number):
# "Hundreds" of fully simulated agents will not run on this
# 1.5-shared-CPU VM cell. The split is:
#   - SIMULATED: 24 villagers with real roles (10 farmer, 6 builder,
#     4 trader, 4 guard), real needs (energy/rest) and real work
#     states, each walking to a station and working there.
#   - AGGREGATE: the wider civilization population (starts 240),
#     food stock, territory tiles, tech level and trade count.
# The aggregate numbers are NOT invented: every sim tick (0.5 s)
# they are computed from the simulated villagers' ACTUAL states —
# food production counts only farmers currently in "work", tech
# only traders/builders currently working, territory only builders
# currently working, births/deaths from the real food-per-capita
# the tick just produced. A dead sim prints a flat line and FAILS.
# A drought fires at t=3 s: farmer output collapses, food falls,
# births stop and drought deaths begin — the trajectory visibly
# bends inside the 6 s autotest window.

const SIM_AGENTS := 24
const SIM_TICK := 0.5
const DROUGHT_T := 3.0
const FARMER_YIELD := 6.0
const FARMER_YIELD_DROUGHT := 1.0
const EAT_PER_VILLAGER := 1.0
const EAT_PER_AGGREGATE := 0.05
const TECH_PER_TRADE_TICK := 1.0
const TECH_PER_BUILD_TICK := 0.5
const TECH_POINTS_PER_LEVEL := 40.0
const BUILD_POINTS_PER_TICK := 4.0
const BUILD_POINTS_PER_TILE := 100.0

const VILLAGES: Array = [
	Vector3(-14, 0, -8),
	Vector3(13, 0, -11),
	Vector3(-2, 0, 12),
]

var _villagers: Array = []
var _fire: MeshInstance3D = null
var _sim_accum: float = 0.0
var _sim_ticks: int = 0

# Aggregate state — all driven by the sim ticks below, never set
# from a literal after init.
var _agg_pop: int = 240
var _food_stock: float = 480.0
var _territory_tiles: int = 16
var _tech_points: float = 0.0
var _build_points: float = 0.0
var _births_total: int = 0
var _deaths_total: int = 0
var _drought: bool = false
var _drought_fired: bool = false
var _event_name: String = "none"
var _food_at_drought: float = -1.0

# Snapshots for the "numbers must move" gate.
var _food_initial: float = -1.0
var _pop_initial: int = -1
var _tiles_initial: int = -1
var _civ_ok: bool = false


func _scene_tag() -> String:
	return "ANCIENT_CIVILIZATION"


func _scene_id() -> String:
	return "ancient_civilization"


func _default_encounter() -> String:
	return "Merlin"


func _default_third() -> String:
	return "Kaela"


func _sky_color() -> Color:
	return Color(0.85, 0.7, 0.5)


func _sun_energy() -> float:
	return 1.0


func _spawn_positions() -> Array:
	return [Vector3(0, 0.05, 2), Vector3(4, 0.05, 8), Vector3(-4, 0.05, 8)]


func _build_world() -> void:
	_floor(Vector2(80, 80), Color(0.55, 0.45, 0.28), "AncientGround")
	_build_river()
	_build_villages()
	_build_fire_circle()
	_build_trees()
	_build_villagers()


func _build_river() -> void:
	var river := MeshInstance3D.new()
	river.name = "River"
	var plane := PlaneMesh.new()
	plane.size = Vector2(8, 80)
	plane.material = _mat(Color(0.15, 0.4, 0.65), 0.35)
	river.mesh = plane
	river.position = Vector3(-24, -0.05, 0)
	add_child(river)


func _build_villages() -> void:
	var group := Node3D.new()
	group.name = "Villages"
	add_child(group)
	var hut_mat := _mat(Color(0.6, 0.45, 0.3), 0.95)
	var roof_mat := _mat(Color(0.75, 0.55, 0.25), 0.95)
	var field_mat := _mat(Color(0.65, 0.7, 0.25), 0.95)
	for vi in VILLAGES.size():
		var center: Vector3 = VILLAGES[vi]
		var village := Node3D.new()
		village.name = "Village%d" % vi
		village.position = center
		group.add_child(village)
		# 5 huts: box walls + cone roof, ringed around the center.
		for hi in 5:
			var ang := TAU * float(hi) / 5.0
			var hut := Node3D.new()
			hut.name = "Hut%d" % hi
			hut.position = Vector3(cos(ang) * 5.0, 0, sin(ang) * 5.0)
			village.add_child(hut)
			_box(hut, "Walls", Vector3(2.2, 1.6, 2.2), Vector3(0, 0.8, 0), hut_mat)
			_cylinder(hut, "Roof", 0.05, 1.9, 1.3, Vector3(0, 2.25, 0), roof_mat)
		# One tended field per village, just outside the hut ring.
		_box(village, "Field", Vector3(8, 0.2, 6), Vector3(8.5, 0.1, 0), field_mat)


func _build_fire_circle() -> void:
	var circle := Node3D.new()
	circle.name = "FireCircle"
	circle.position = Vector3(0, 0, 2)
	add_child(circle)
	var stone_mat := _mat(Color(0.45, 0.45, 0.48), 0.95)
	for i in 6:
		var ang := TAU * float(i) / 6.0
		_sphere(circle, "Stone%d" % i, 0.35,
			Vector3(cos(ang) * 1.6, 0.2, sin(ang) * 1.6), stone_mat)
	_fire = _cylinder(circle, "Fire", 0.3, 0.5, 1.4, Vector3(0, 0.7, 0),
		_glow_mat(Color(1.0, 0.55, 0.1)))


func _build_trees() -> void:
	var trees := Node3D.new()
	trees.name = "Trees"
	add_child(trees)
	var trunk_mat := _mat(Color(0.4, 0.28, 0.14), 0.95)
	var leaf_mat := _mat(Color(0.3, 0.5, 0.2), 0.9)
	var spots: Array = [
		Vector3(-8, 0, -18), Vector3(6, 0, -20), Vector3(20, 0, 2),
		Vector3(-18, 0, 6), Vector3(8, 0, 18), Vector3(-10, 0, 20),
		Vector3(22, 0, -16), Vector3(2, 0, -4),
	]
	for i in spots.size():
		var tree := Node3D.new()
		tree.name = "Tree%d" % i
		tree.position = spots[i]
		trees.add_child(tree)
		_cylinder(tree, "Trunk", 0.2, 0.3, 3.0, Vector3(0, 1.5, 0), trunk_mat)
		_sphere(tree, "Crown", 1.4, Vector3(0, 3.6, 0), leaf_mat)


func _role_for(index: int) -> String:
	if index < 10:
		return "farmer"
	if index < 16:
		return "builder"
	if index < 20:
		return "trader"
	return "guard"


func _station_for(index: int, role: String) -> Vector3:
	var village: Vector3 = VILLAGES[index % VILLAGES.size()]
	var jitter := Vector3(float(index % 3) - 1.0, 0, float((index / 3) % 2) * 1.5 - 0.75)
	match role:
		"farmer":
			# At the village field.
			return village + Vector3(8.5, 0, 0) + jitter
		"builder":
			# At the hut ring edge, raising the next hut.
			return village + Vector3(5.0, 0, 3.0) + jitter
		"trader":
			# At the central fire / meeting circle (the market).
			return Vector3(0, 0, 2) + jitter * 0.5
		"guard":
			# On the village perimeter, facing outward.
			return village + Vector3(-6.0, 0, -4.0) + jitter
	return village + jitter


func _build_villagers() -> void:
	var group := Node3D.new()
	group.name = "Villagers"
	add_child(group)
	for i in SIM_AGENTS:
		var role := _role_for(i)
		var station := _station_for(i, role)
		var spawn := station + Vector3(0.8 if i % 2 == 0 else -0.8, 0, 0.6)
		var agent := CivVillager.new()
		group.add_child(agent)
		var shirt := Color.from_hsv(float(i) / float(SIM_AGENTS), 0.55, 0.85)
		var start_energy := 95.0 - float(i) * 2.0
		var move_speed := 1.8 + float(i % 4) * 0.2
		agent.setup(i, spawn, role, station, start_energy, move_speed, shirt)
		_villagers.append(agent)


func _tech_level() -> int:
	return int(_tech_points / TECH_POINTS_PER_LEVEL)


func _trade_count() -> int:
	var total := 0
	for v in _villagers:
		var ag := v as CivVillager
		if ag != null:
			total += ag.trades_completed
	return total


func _working_counts() -> Dictionary:
	var farmers := 0
	var builders := 0
	var traders := 0
	var guards := 0
	var working := 0
	var resting := 0
	for v in _villagers:
		var ag := v as CivVillager
		if ag == null:
			continue
		if ag.state == "work":
			working += 1
			match ag.role:
				"farmer":
					farmers += 1
				"builder":
					builders += 1
				"trader":
					traders += 1
				"guard":
					guards += 1
		elif ag.state == "rest":
			resting += 1
	return {"farmers": farmers, "builders": builders, "traders": traders,
		"guards": guards, "working": working, "resting": resting}


func _scene_tick(delta: float) -> void:
	if _fire != null:
		var phase := sin(_t * 3.0)
		_fire.scale = Vector3(1.0 + phase * 0.08, 1.0 + phase * 0.15, 1.0 + phase * 0.08)
	_sim_accum += delta
	while _sim_accum >= SIM_TICK:
		_sim_accum -= SIM_TICK
		_sim_tick()


func _sim_tick() -> void:
	_sim_ticks += 1
	if not _drought and _t >= DROUGHT_T:
		_drought = true
		_drought_fired = true
		_event_name = "drought"
		_food_at_drought = _food_stock
		print(_scene_tag(), "_CHECK event=drought sim_t=", snapped(_t, 0.1),
			" food=", snapped(_food_stock, 0.1), " pop=", _agg_pop,
			" food_per_capita=", snapped(_food_stock / float(maxi(_agg_pop, 1)), 0.01))
	var counts := _working_counts()
	var farmers_working: int = counts["farmers"]
	var builders_working: int = counts["builders"]
	var traders_working: int = counts["traders"]
	var yield_per_farmer := FARMER_YIELD_DROUGHT if _drought else FARMER_YIELD
	var production := float(farmers_working) * yield_per_farmer
	var consumption := float(SIM_AGENTS) * EAT_PER_VILLAGER \
		+ float(_agg_pop) * EAT_PER_AGGREGATE
	_food_stock = maxf(0.0, _food_stock + production - consumption)
	var per_capita := _food_stock / float(maxi(_agg_pop, 1))
	if _drought:
		# Drought kills: births stop, the dry season takes people.
		var deaths := 1
		if per_capita < 2.0:
			deaths += 1
		_agg_pop = maxi(0, _agg_pop - deaths)
		_deaths_total += deaths
	elif per_capita >= 2.2:
		var births := int(float(_agg_pop) * 0.005)
		_agg_pop += births
		_births_total += births
	_tech_points += float(traders_working) * TECH_PER_TRADE_TICK \
		+ float(builders_working) * TECH_PER_BUILD_TICK
	_build_points += float(builders_working) * BUILD_POINTS_PER_TICK
	while _build_points >= BUILD_POINTS_PER_TILE:
		_build_points -= BUILD_POINTS_PER_TILE
		_territory_tiles += 1


func _marker_text() -> String:
	return "ANCIENT CIVILIZATION — 24 VILLAGERS, 3 VILLAGES\nNo win condition. Watch the trajectory bend. First encounter: " \
		+ _encounter_name + "\nWalk up to meet them, then tag off (G / right-stick click)"


func _structure_checks() -> bool:
	var ground_ok := get_node_or_null("AncientGround") != null
	var river_ok := get_node_or_null("River") != null
	var villages := get_node_or_null("Villages")
	var villages_ok := villages != null and villages.get_child_count() == 3
	var huts := 0
	var fields := 0
	if villages != null:
		for v in villages.get_children():
			for c in v.get_children():
				if str(c.name).begins_with("Hut"):
					huts += 1
				elif str(c.name) == "Field":
					fields += 1
	var huts_ok := huts == 15
	var fields_ok := fields == 3
	var fire_ok := get_node_or_null("FireCircle") != null and _fire != null
	var trees := get_node_or_null("Trees")
	var trees_ok := trees != null and trees.get_child_count() == 8
	var group := get_node_or_null("Villagers")
	var agents_ok := group != null and group.get_child_count() == SIM_AGENTS \
		and _villagers.size() == SIM_AGENTS
	print(_scene_tag(), "_CHECK ground=", ground_ok, " river=", river_ok,
		" villages=", villages_ok, " huts=", huts, " fields=", fields,
		" fire=", fire_ok, " trees=", trees_ok, " villagers=", agents_ok)
	# Initial sim snapshot — the report must differ from this.
	_food_initial = _food_stock
	_pop_initial = _agg_pop
	_tiles_initial = _territory_tiles
	print(_scene_tag(), "_CHECK sim_initial pop=", _agg_pop,
		" food=", snapped(_food_stock, 0.1),
		" territory_tiles=", _territory_tiles,
		" tech_level=", _tech_level(), " event=", _event_name)
	return ground_ok and river_ok and villages_ok and huts_ok and fields_ok \
		and fire_ok and trees_ok and agents_ok and _common_checks()


func _report() -> void:
	var counts := _working_counts()
	print(_scene_tag(), "_CHECK sim_t=", snapped(_t, 0.1),
		" sim_ticks=", _sim_ticks,
		" pop=", _agg_pop, " (initial=", _pop_initial,
		" births=", _births_total, " deaths=", _deaths_total, ")",
		" food=", snapped(_food_stock, 0.1),
		" (initial=", snapped(_food_initial, 0.1),
		" at_drought=", snapped(_food_at_drought, 0.1), ")",
		" territory_tiles=", _territory_tiles,
		" (initial=", _tiles_initial, ")",
		" tech_level=", _tech_level(),
		" tech_points=", snapped(_tech_points, 0.1),
		" trades=", _trade_count(), " event=", _event_name)
	print(_scene_tag(), "_CHECK working=", counts["working"],
		" farmers=", counts["farmers"], " builders=", counts["builders"],
		" traders=", counts["traders"], " guards=", counts["guards"],
		" resting=", counts["resting"], " simulated_villagers=", _villagers.size())
	_civ_ok = _villagers.size() == SIM_AGENTS and _drought_fired \
		and _food_at_drought > 0.0 and _food_stock < _food_at_drought \
		and _births_total > 0 and _deaths_total > 0 \
		and _tech_level() >= 1 and _territory_tiles > _tiles_initial \
		and _agg_pop != _pop_initial and _food_stock != _food_initial
	if _civ_ok:
		super._report()
	else:
		print(_scene_tag(), "_RESULT FAIL civ_ok=", _civ_ok,
			" drought=", _drought_fired, " births=", _births_total,
			" deaths=", _deaths_total, " tech=", _tech_level(),
			" tiles=", _territory_tiles, " tiles_initial=", _tiles_initial)
		get_tree().quit()
