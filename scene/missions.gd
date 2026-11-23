extends RefCounted
class_name MissionSystem
# MISSION SYSTEM (2026-11-07, BUILD IT run) — Avengers-style: the HQ
# hub is where missions / chapters / parables get chosen. Single-
# serving instances, fragmented, ongoing. Data lives in
# missions_data.json (27 chains from the deep dive, §2 — nothing
# invented; [UNKNOWN] objectives stay marked). The runtime owns the
# active mission + step and wires the existing TagOffSwap
# assign_mission_with hook: being assigned a mission with an operative
# meets them the same way as walking up to them.
# Persistence: HQState.active_mission / mission_step travel with the
# HQ state (user://hq_state.tres) — choose in HQ, play in the scene.

const DATA_PATH := "res://scene/missions_data.json"

static var _chains: Array = []
static var _loaded := false


static func load_chains() -> Array:
	if _loaded:
		return _chains
	_loaded = true
	var file := FileAccess.open(DATA_PATH, FileAccess.READ)
	if file == null:
		print("MISSION_CHECK data_missing path=", DATA_PATH)
		return _chains
	var data: Dictionary = JSON.parse_string(
		file.get_buffer(file.get_length()).get_string_from_utf8())
	file.close()
	_chains = data.get("chains", [])
	print("MISSION_CHECK chains_loaded=", _chains.size())
	return _chains


static func chain_by_id(chain_id: String) -> Dictionary:
	for c in load_chains():
		if str(c.get("id", "")) == chain_id:
			return c
	return {}


static func chains_for_scene(scene_id: String) -> Array:
	var out: Array = []
	for c in load_chains():
		if str(c.get("scene", "")) == scene_id:
			out.append(c)
	return out


static func chain_titles() -> Array:
	var out: Array = []
	for c in load_chains():
		out.append(str(c.get("title", c.get("id", ""))))
	return out


# Scene-side activation (called by a scene's _ready after operatives
# spawn). Returns a result dict; prints MISSION_CHECK lines.
# - no active mission -> {ok=false, reason="none"}
# - mission belongs to another scene -> {ok=false, reason="other_scene"}
# - mission has no roster operative -> {ok=true, reason="no_roster_npc"}
#   (the mission is still active; it is a witness/parables mission)
# - operative found -> assign_mission_with -> {ok=true, reason="assigned"}
static func activate_for_scene(tag: TagOffSwap, state: HQState,
		scene_id: String) -> Dictionary:
	var mid := ""
	if state != null:
		mid = str(state.active_mission)
	if mid == "":
		return {"ok": false, "reason": "none"}
	var chain := chain_by_id(mid)
	if chain.is_empty():
		print("MISSION_CHECK unknown id=", mid)
		return {"ok": false, "reason": "unknown"}
	if str(chain.get("scene", "")) != scene_id:
		print("MISSION_CHECK waiting id=", mid, " mission_scene=",
			chain.get("scene", ""), " this_scene=", scene_id)
		return {"ok": false, "reason": "other_scene"}
	var npc := str(chain.get("assign_npc", ""))
	if npc == "":
		print("MISSION_CHECK active id=", mid, " no_roster_npc")
		return {"ok": true, "reason": "no_roster_npc"}
	var body := tag.nomad_by_name(npc)
	if body == null:
		print("MISSION_CHECK active id=", mid, " npc_not_spawned=", npc)
		return {"ok": true, "reason": "npc_not_spawned"}
	var met := tag.assign_mission_with(body)
	print("MISSION_CHECK active id=", mid, " assigned_with=", npc,
		" met=", met, " squad=", tag.squad.size())
	return {"ok": true, "reason": "assigned", "npc": npc, "met": met}
