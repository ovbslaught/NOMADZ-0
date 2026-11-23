class_name SimMissions
extends Node
# NOMADZ-0 sim-game missions (2026-11-23). Loads the real 27 mission
# chains (res://scene/missions_data.json). Only the 3 chains whose
# scene is "city" are playable on this Norfolk map; the other 24 are
# listed as locked with the scene they wait on — no chain invented,
# no [UNKNOWN] objective hidden. A mission runs 180 sim-minutes with
# one operative (3 sim-hours), costs 10 supplies to launch, and pays
# its reward table on completion. Reward NUMBERS are sim tuning, not
# lore — the sources name no quantities ("Not named in sources").

const MISSIONS_PATH := "res://scene/missions_data.json"
const MISSION_MINUTES := 180.0
const LAUNCH_COST_SUPPLIES := 10.0

# mission id -> {signal, salvage, morale} paid on completion.
const REWARDS := {
	"prime-signal-hunts": {"signal": 30.0, "salvage": 10.0, "morale": 2.0},
	"echo-chamber": {"signal": 20.0, "salvage": 5.0, "morale": 10.0},
	"cope-files-anomaly-hunts": {"signal": 10.0, "salvage": 20.0, "morale": 2.0},
}

var missions: Array = [] # playable runtime dicts
var locked: Array = [] # {id, title, scene} waiting on another scene


func _ready() -> void:
	var data: Dictionary = JSON.parse_string(
		FileAccess.get_file_as_string(MISSIONS_PATH))
	var list: Array = data.get("chains", [])
	for c in list:
		var entry := {
			"id": str(c.get("id", "?")),
			"title": str(c.get("title", "?")),
			"branch": str(c.get("branch", "")),
			"scene": str(c.get("scene", "")),
			"assign_npc": str(c.get("assign_npc", "")),
			"steps": (c.get("steps", []) as Array).size(),
			"state": "available",
			"progress": 0.0,
			"operative": "",
		}
		if entry["scene"] == "city":
			missions.append(entry)
		else:
			locked.append({"id": entry["id"], "title": entry["title"],
				"scene": entry["scene"]})
	print("SIM_MISSIONS playable=", missions.size(),
		" locked_other_scenes=", locked.size())


func get_mission(mission_id: String) -> Dictionary:
	for m in missions:
		if m["id"] == mission_id:
			return m
	return {}


func available_ids() -> Array:
	var out: Array = []
	for m in missions:
		if m["state"] == "available":
			out.append(m["id"])
	return out


func start(mission_id: String, op_name: String, crew: SimCrew,
		res: SimResources) -> bool:
	var m := get_mission(mission_id)
	if m.is_empty() or m["state"] != "available":
		return false
	if not res.spend("supplies", LAUNCH_COST_SUPPLIES):
		return false
	if not crew.assign(op_name, mission_id):
		res.add("supplies", LAUNCH_COST_SUPPLIES)
		return false
	m["state"] = "active"
	m["operative"] = op_name
	return true


func abort(mission_id: String, crew: SimCrew) -> void:
	var m := get_mission(mission_id)
	if m.is_empty() or m["state"] != "active":
		return
	m["state"] = "available"
	crew.recall(m["operative"])
	m["operative"] = ""


func tick(sim_minutes: float, crew: SimCrew, res: SimResources) -> Array:
	# Returns ids of missions completed this tick.
	var done: Array = []
	for m in missions:
		if m["state"] != "active":
			continue
		m["progress"] = minf(1.0, m["progress"] + sim_minutes / MISSION_MINUTES)
		if m["progress"] >= 1.0:
			m["state"] = "done"
			var rw: Dictionary = REWARDS.get(m["id"], {})
			for k in rw.keys():
				res.add(k, float(rw[k]))
			crew.recall(m["operative"])
			m["operative"] = ""
			done.append(m["id"])
	return done


func summary() -> Dictionary:
	var counts := {"available": 0, "active": 0, "done": 0}
	for m in missions:
		counts[m["state"]] = int(counts[m["state"]]) + 1
	return {"playable": missions.size(), "locked": locked.size(),
		"available": counts["available"], "active": counts["active"],
		"done": counts["done"]}
