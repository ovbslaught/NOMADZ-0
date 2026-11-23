class_name SimDirector
extends Node3D
# NOMADZ-0 sim-game director (2026-11-23). Owns the sim systems and
# ties them to the living 3D map: the clock drives the sun and sky,
# the crew and missions tick in sim-minutes, HQ upkeep lands on day
# rollover, and the districts are registered from the real Norfolk
# data files (only Ocean View geometry is loaded in this build —
# Naval Station and Bayview are mapped, not loaded; the proof says so).
# The director never invents state: every number comes from the clock,
# the resources, the crew roster, or the missions file.

const HQ_DAILY_INCOME_SUPPLIES := 20.0
const UPKEEP_PER_HQ_OPERATIVE_PER_DAY := 1.0

var clock: SimClock
var res: SimResources
var crew: SimCrew
var missions: SimMissions
var districts: Array = [] # {name, data_dir, loaded}
var _last_day := 1
var _sun: DirectionalLight3D = null
var _env: WorldEnvironment = null


func _ready() -> void:
	clock = SimClock.new()
	clock.name = "SimClock"
	add_child(clock)
	res = SimResources.new()
	res.name = "SimResources"
	add_child(res)
	crew = SimCrew.new()
	crew.name = "SimCrew"
	add_child(crew)
	missions = SimMissions.new()
	missions.name = "SimMissions"
	add_child(missions)
	clock.day_changed.connect(_on_day_changed)
	_register_districts()
	_sun = get_parent().get_node_or_null("Sun") as DirectionalLight3D
	_env = get_parent().get_node_or_null("WorldEnvironment") as WorldEnvironment
	# The two NPC operatives on the map patrol Ocean View.
	crew.set_patrol("Rook", "Ocean View")
	crew.set_patrol("Kaela", "Ocean View")
	_last_day = clock.day
	print("SIM_DIRECTOR ready ", snapshot())


func _register_districts() -> void:
	districts = [
		{"name": "Ocean View", "data_dir": "res://assets/norfolk/ocean-view/",
			"loaded": true},
		{"name": "Naval Station", "data_dir": "res://assets/norfolk/naval_station/",
			"loaded": false},
		{"name": "Bayview", "data_dir": "res://assets/norfolk/bayview/",
			"loaded": false},
	]
	for d in districts:
		print("SIM_DISTRICT ", d["name"], " loaded=", d["loaded"],
			" data=", d["data_dir"])


func _on_day_changed(new_day: int) -> void:
	# HQ upkeep: each operative at HQ eats 1 supply/day; HQ supply
	# runs bring in 20. Net is small and visible in the snapshot.
	var hq_n := crew.count_in_state("hq")
	res.add("supplies", HQ_DAILY_INCOME_SUPPLIES)
	res.add("supplies", -float(hq_n) * UPKEEP_PER_HQ_OPERATIVE_PER_DAY)
	print("SIM_DAY ", new_day, " upkeep hq_ops=", hq_n,
		" supplies=", snapped(res.supplies, 0.1))
	_last_day = new_day


func _tick_systems(sim_minutes: float) -> void:
	var forced: Array = crew.tick(sim_minutes)
	for op_name in forced:
		var op := crew.get_operative(op_name)
		if op.get("mission_id", "") != "":
			missions.abort(op["mission_id"], crew)
			print("SIM_CREW forced_rest op=", op_name,
				" mission_aborted=", op["mission_id"])
			res.add("morale", -1.0)
	var done: Array = missions.tick(sim_minutes, crew, res)
	for mid in done:
		print("SIM_MISSION done id=", mid, " resources=", res.summary())
		res.add("morale", 2.0)


func _process(delta: float) -> void:
	var sim_minutes := delta * clock.time_scale
	clock.tick(delta)
	_tick_systems(sim_minutes)
	_update_sun()


func _update_sun() -> void:
	var f := clock.sun_factor()
	if _sun:
		_sun.light_energy = 0.15 + 0.85 * f
		_sun.rotation.x = -deg_to_rad(lerpf(5.0, 65.0, f))
	if _env and _env.environment:
		_env.environment.ambient_light_energy = 0.3 + 0.4 * f


func fast_forward(sim_minutes: float) -> int:
	# The sim's FF button: advance in 10-minute chunks so day
	# rollovers, upkeep, and mission completions all fire.
	var days := 0
	var left := sim_minutes
	while left > 0.0:
		var step := minf(left, 10.0)
		var d0 := clock.day
		clock.advance(step)
		_tick_systems(step)
		if clock.day != d0:
			days += 1
		left -= step
	_update_sun()
	return days


func snapshot() -> Dictionary:
	var asset_report := {}
	var al := get_parent().get_node_or_null("AssetLink")
	if al and al.has_method("report"):
		asset_report = al.report()
	return {"clock": clock.clock_text(), "sun": snapped(clock.sun_factor(), 0.01),
		"resources": res.summary(), "crew": crew.summary(),
		"missions": missions.summary(), "assets": asset_report,
		"districts_loaded": districts.filter(func(d): return d["loaded"]).size(),
		"districts_total": districts.size()}
