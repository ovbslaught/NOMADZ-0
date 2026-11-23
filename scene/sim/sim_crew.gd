class_name SimCrew
extends Node
# NOMADZ-0 sim-game crew (2026-11-23). Loads the real 16-operative
# roster (res://scene/nomads_roster.json) — names, roles, factions,
# hues are all from the file, nothing invented. Sim state per
# operative: state (hq / patrol / mission / rest), energy 0..100,
# district, mission_id. Energy is the sim's human cost: missions drain
# it, HQ rest restores it, below 15 the operative is forced to rest
# and any mission they were on aborts with progress kept.

const ROSTER_PATH := "res://scene/nomads_roster.json"
const MISSION_DRAIN_PER_MIN := 0.05 # -9 over a 3-hour mission
const PATROL_DRAIN_PER_MIN := 0.02
const REST_REGEN_PER_MIN := 0.15 # +18 over 2 sim-hours at HQ
const MIN_ENERGY_TO_DEPLOY := 30.0
const FORCED_REST_BELOW := 15.0

var operatives: Array = [] # Array[Dictionary]


func _ready() -> void:
	var data: Dictionary = JSON.parse_string(
		FileAccess.get_file_as_string(ROSTER_PATH))
	var list: Array = data.get("agents", [])
	for a in list:
		operatives.append({
			"name": str(a.get("name", "?")),
			"role": str(a.get("role", "")),
			"faction": str(a.get("faction", "")),
			"hue": float(a.get("color_hue", 0.5)),
			"state": "hq",
			"energy": 100.0,
			"district": "Ocean View",
			"mission_id": "",
		})
	print("SIM_CREW loaded operatives=", operatives.size())


func get_operative(op_name: String) -> Dictionary:
	for op in operatives:
		if op["name"] == op_name:
			return op
	return {}


func available() -> Array:
	var out: Array = []
	for op in operatives:
		if op["state"] == "hq" and op["energy"] >= MIN_ENERGY_TO_DEPLOY:
			out.append(op["name"])
	return out


func assign(op_name: String, mission_id: String) -> bool:
	var op := get_operative(op_name)
	if op.is_empty():
		return false
	if op["state"] != "hq" or op["energy"] < MIN_ENERGY_TO_DEPLOY:
		return false
	op["state"] = "mission"
	op["mission_id"] = mission_id
	return true


func recall(op_name: String) -> void:
	var op := get_operative(op_name)
	if op.is_empty():
		return
	op["state"] = "hq"
	op["mission_id"] = ""


func set_patrol(op_name: String, district: String) -> bool:
	var op := get_operative(op_name)
	if op.is_empty() or op["state"] != "hq":
		return false
	op["state"] = "patrol"
	op["district"] = district
	return true


func tick(sim_minutes: float) -> Array:
	# Returns names of operatives forced to rest this tick.
	var forced: Array = []
	for op in operatives:
		match op["state"]:
			"mission":
				op["energy"] = maxf(0.0, op["energy"] - MISSION_DRAIN_PER_MIN * sim_minutes)
			"patrol":
				op["energy"] = maxf(0.0, op["energy"] - PATROL_DRAIN_PER_MIN * sim_minutes)
			"hq", "rest":
				op["energy"] = minf(100.0, op["energy"] + REST_REGEN_PER_MIN * sim_minutes)
				if op["state"] == "rest" and op["energy"] >= 60.0:
					op["state"] = "hq"
		if op["energy"] < FORCED_REST_BELOW and op["state"] == "mission":
			forced.append(op["name"])
			op["state"] = "rest"
			# mission_id is left set so the missions system can see
			# the abort and keep progress; the director clears it.
	return forced


func count_in_state(state: String) -> int:
	var n := 0
	for op in operatives:
		if op["state"] == state:
			n += 1
	return n


func summary() -> Dictionary:
	return {"total": operatives.size(),
		"hq": count_in_state("hq"), "patrol": count_in_state("patrol"),
		"mission": count_in_state("mission"), "rest": count_in_state("rest")}
