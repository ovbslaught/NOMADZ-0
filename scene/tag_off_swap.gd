extends Node
class_name TagOffSwap
# TAG-OFF SWAP (Brett 2026-11-07): no more instant character swap.
# To take control of another operative you must travel to wherever
# that operative currently is and tag off with them: get within
# TAG_RANGE and press the tag_off action (joypad button 11 /
# right-stick click / G key).
# The old instant swap (joypad button 8 / Tab) is GONE — no code path
# in the canon project registers or reads that action anymore.
#
# SQUAD (Brett 2026-11-07, Xenoblade Chronicles X reference): the
# squad starts at 1 operative (maybe 2) and builds over time.
# Operatives are ENCOUNTERED in the world as you progress; once you
# meet one — walk up to them — or get an assigned mission with them,
# they join the taggable squad. Tag-off only works on squad members.
# Operatives NOT yet met are still in the world as AI wanderers, but
# they are not taggable until the encounter happens.
# Each operative keeps their own styles, moves, loadout, techs and
# hovercraft — that data lives on the body (name / role / hue from the
# roster) today; wiring per-operative loadout/tech sets from the
# codex is a later step, not built here.
#
# SHARED by the city scene (world.gd) and the ocean scene (ocean.gd):
# one implementation, so the rule cannot drift between scenes. Next
# scenes (low orbit, deep space, cyber jungle, history timelines, ...)
# reuse this node the same way: add it as a child, spawn operatives,
# set the controlled body, done. The city passes its whole roster as
# already-met (established squad); the ocean starts with 1 and the
# first encounter happens there (Zerah's lane).

const TAG_RANGE := 2.5
const ENCOUNTER_RANGE := 3.0

var nomads: Array = []
var squad: Array = []
var controlled_body: Node3D = null
var player_body: Node3D = null
var last_swap_from := ""
var last_swap_to := ""
var last_swap_ok := false
var last_encounter := ""
var _tag_down := false


func _ready() -> void:
	_register_tag_off_action()
	_ensure_movement_actions()


# The sol_* movement actions are registered by player_3d.gd in the
# city scene (the Player node owns them there). Scenes without a
# Player node — the ocean, and any later scene that uses Nomad3D
# bodies for the player — need the same actions, or the nomads'
# scripted/real input hits "action doesn't exist" every frame.
# Register the identical set here, but ONLY if missing, so the city
# (where the Player registers them first) never gets duplicate events.
func _ensure_movement_actions() -> void:
	_add_action("sol_left", _joy_axis(0, -1.0), _key(KEY_A))
	_add_action("sol_right", _joy_axis(0, 1.0), _key(KEY_D))
	_add_action("sol_forward", _joy_axis(1, -1.0), _key(KEY_W))
	_add_action("sol_back", _joy_axis(1, 1.0), _key(KEY_S))
	_add_action("sol_jump", _joy_button(0), _key(KEY_SPACE))
	_add_action("sol_run", _joy_button(5), _key(KEY_SHIFT))
	_add_action("sol_crouch", _joy_button(1), _key(KEY_C))
	_add_action("sol_slide", _joy_button(1), _key(KEY_C))
	_add_action("sol_dash", _joy_button(2), _key(KEY_X))
	_add_action("sol_fly", _joy_button(3), _key(KEY_F))
	_add_action("sol_shoot", _joy_button(7), _key(KEY_E))
	# Dedicated interact (build-queue 5b hole 2, 2026-11-30): see
	# player_3d.gd — E (sol_shoot) boarded the boat AND fired the
	# arm cannon. Interact is R / left-stick click (button 10).
	_add_action("sol_interact", _joy_button(10), _key(KEY_R))


func _joy_axis(axis: int, v: float) -> InputEventJoypadMotion:
	var e := InputEventJoypadMotion.new()
	e.axis = axis
	e.axis_value = v
	return e


func _joy_button(i: int) -> InputEventJoypadButton:
	var e := InputEventJoypadButton.new()
	e.button_index = i
	return e


func _key(code: Key) -> InputEventKey:
	var e := InputEventKey.new()
	e.keycode = code
	return e


func _add_action(action_name: String, primary: InputEvent, fallback: InputEvent) -> void:
	if InputMap.has_action(action_name):
		return
	InputMap.add_action(action_name)
	InputMap.action_add_event(action_name, primary)
	InputMap.action_add_event(action_name, fallback)


func _process(_delta: float) -> void:
	# Edge-triggered on the held action, so a scripted
	# Input.action_press (autotest) and a real key/button press both
	# fire exactly once per press.
	var down := Input.is_action_pressed("tag_off")
	if down and not _tag_down:
		try_tag_off()
	_tag_down = down
	_scan_encounters()


func _register_tag_off_action() -> void:
	# Tag-off interact: joypad button 11 (right-stick click), keyboard
	# G. FIX 2026-12-04 (build-queue 5b NEW HOLE, 2026-11-30): button 4
	# was double-bound — sol_flip (player_3d.gd / project.godot) AND
	# tag_off both read it, so one press flipped gravity AND tried a
	# tag-off. Flip keeps button 4; tag-off moves to 11, the one
	# stick-click still free (10 = sol_interact, 9 = return-to-HQ,
	# 0/1/2/3/5/6/7/8 = jump/crouch/dash/fly/run/hoverboard/shoot/bike).
	if not InputMap.has_action("tag_off"):
		InputMap.add_action("tag_off")
	var btn := InputEventJoypadButton.new()
	btn.button_index = 11
	InputMap.action_add_event("tag_off", btn)
	var key := InputEventKey.new()
	key.keycode = KEY_G
	InputMap.action_add_event("tag_off", key)


func _scan_encounters() -> void:
	if controlled_body == null:
		return
	for n in nomads:
		if squad.has(n):
			continue
		var d := (n as Node3D).global_position.distance_to(controlled_body.global_position)
		if d <= ENCOUNTER_RANGE:
			meet_operative(n)


# Spawn operatives from nomads_roster.json at the given positions
# (one position per spawned agent, cycled if short).
# spawn_names: which agents to spawn; empty = the whole roster.
# squad_names: who starts in the taggable squad; empty = everyone
# spawned starts in the squad (city behaviour — established squad).
func spawn_nomads(positions: Array, spawn_names: Array = [], squad_names: Array = []) -> void:
	var file := FileAccess.open("res://scene/nomads_roster.json", FileAccess.READ)
	if file == null:
		print("TAGOFF_CHECK roster_missing")
		return
	var data: Dictionary = JSON.parse_string(file.get_buffer(file.get_length()).get_string_from_utf8())
	file.close()
	var agents: Array = data.get("agents", [])
	var nomad_script := load("res://scene/nomad_3d.gd") as GDScript
	var parent := get_parent()
	var i := 0
	for agent in agents:
		var agent_name := str(agent.get("name", "Nomad"))
		if not spawn_names.is_empty() and not spawn_names.has(agent_name):
			continue
		var n := nomad_script.new() as CharacterBody3D
		n.set("agent_name", agent_name)
		n.set("agent_role", str(agent.get("role", "nomad")))
		n.set("agent_faction", str(agent.get("faction", "missing")))
		n.set("agent_world", str(agent.get("world", "missing")))
		n.set("agent_source", str(agent.get("source", "")))
		n.set("agent_hue", float(agent.get("color_hue", 0.5)))
		n.name = "Nomad_" + agent_name.replace(" ", "_").replace("'", "")
		var pos: Vector3 = positions[i % positions.size()]
		# Local position, not global_position: the nomad is not inside
		# the tree yet (same rule as the old world.gd spawn).
		n.position = pos
		parent.add_child(n)
		nomads.append(n)
		if squad_names.is_empty() or squad_names.has(agent_name):
			squad.append(n)
		i += 1
	print("TAGOFF_CHECK spawned=", nomads.size(), " squad=", squad.size())


func set_player_body(body: Node3D) -> void:
	player_body = body


func set_controlled(body: Node3D) -> void:
	if body == null:
		return
	controlled_body = body
	if not squad.has(body):
		squad.append(body)
	if body.is_in_group("nomads"):
		body.set("player_controlled", true)
		body.set("ai_enabled", false)
	else:
		body.set("ai_controlled", false)
	_set_body_camera(body, true)


func set_controlled_name(agent_name: String) -> void:
	for n in nomads:
		if str(n.get("agent_name")) == agent_name:
			set_controlled(n)
			return
	print("TAGOFF_CHECK set_controlled_name not_found=", agent_name)


func nomad_by_name(agent_name: String) -> Node:
	for n in nomads:
		if str(n.get("agent_name")) == agent_name:
			return n
	return null


func is_taggable(body: Node) -> bool:
	return body != null and squad.has(body)


# Encounter: an operative joins the taggable squad. Called
# automatically on proximity, or by a mission assignment.
func meet_operative(body: Node) -> bool:
	if body == null or squad.has(body):
		return false
	squad.append(body)
	last_encounter = body_name(body)
	print("TAGOFF_CHECK encounter met=", last_encounter, " squad=", squad.size())
	return true


# Mission hook (later): being assigned a mission with an operative
# meets them the same way as walking up to them.
func assign_mission_with(body: Node) -> bool:
	var met := meet_operative(body)
	if met:
		print("TAGOFF_CHECK mission_assigned with=", body_name(body))
	return met


func nearest_taggable_to(body: Node3D, max_d: float) -> Node:
	var best: Node = null
	var best_d := max_d
	for c in _tag_candidates():
		if c == body:
			continue
		var d := (c as Node3D).global_position.distance_to(body.global_position)
		if d < best_d:
			best_d = d
			best = c
	return best


func _tag_candidates() -> Array:
	var out: Array = []
	out.append_array(squad)
	if player_body != null and not squad.has(player_body):
		out.append(player_body)
	return out


func try_tag_off() -> bool:
	if controlled_body == null:
		return false
	var best := nearest_taggable_to(controlled_body, TAG_RANGE)
	if best == null:
		print("TAGOFF_CHECK tag_off no_candidate_in_range")
		return false
	return swap_to(best)


func swap_to(body: Node) -> bool:
	if body == null or body == controlled_body:
		return false
	var old := controlled_body
	# Smooth swap, no snap or slide: zero both bodies' velocities, and
	# carry the view direction across so the camera does not whip
	# around to a default yaw on the new body.
	if old != null:
		(old as CharacterBody3D).velocity = Vector3.ZERO
	(body as CharacterBody3D).velocity = Vector3.ZERO
	var old_holder := old.get_node_or_null("CameraHolder") as Node3D if old != null else null
	var new_holder := body.get_node_or_null("CameraHolder") as Node3D
	if old_holder != null and new_holder != null:
		new_holder.rotation.y = old_holder.rotation.y
	# Old body becomes AI: the astronaut body via ai_controlled, a
	# nomad body via player_controlled=false / ai_enabled=true.
	if old != null and not old.is_in_group("nomads"):
		old.set("ai_controlled", true)
		old.set("_ai_target", Vector3(randf_range(-5.0, 5.0), 0.0, randf_range(-56.0, 4.0)))
	if old != null and old.is_in_group("nomads"):
		old.set("player_controlled", false)
		old.set("ai_enabled", true)
	_set_body_camera(old, false)
	# New body takes player control.
	if body.is_in_group("nomads"):
		body.set("player_controlled", true)
		body.set("ai_enabled", false)
	else:
		body.set("ai_controlled", false)
	for a in ["sol_left", "sol_right", "sol_forward", "sol_back"]:
		Input.action_release(a)
	_set_body_camera(body, true)
	controlled_body = body
	last_swap_from = body_name(old)
	last_swap_to = body_name(body)
	last_swap_ok = true
	print("TAGOFF_CHECK swapped from=", last_swap_from, " to=", last_swap_to)
	return true


func body_name(body: Node) -> String:
	if body == null:
		return "none"
	if body.is_in_group("nomads"):
		return str(body.get("agent_name"))
	return body.name


func _set_body_camera(body: Node, current: bool) -> void:
	if body == null:
		return
	var cam := body.get_node_or_null("CameraHolder/Camera3D") as Camera3D
	if cam:
		cam.current = current
	if body.has_method("set_camera_current"):
		body.call("set_camera_current", current)
