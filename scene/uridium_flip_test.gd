extends Node3D
# Uridium Flip LIVE proof driver (2026-11-23) — additive test scene only.
# Real Sol Copebuster rig on the canon player_3d.gd adapter, in a room
# with a floor AND a ceiling, driven by scripted real Input actions.
# Phases: settle -> walk floor -> flip -> land on ceiling -> walk on
# ceiling -> flip back -> land on floor -> walk floor again.
# Prints URIDIUM_FLIP_PROOF markers; quits 0 on PASS, 1 on FAIL.

@onready var player: CharacterBody3D = $Player

var _phase := 0
var _phase_t := 0.0
var _phase_start_pos := Vector3.ZERO
var _walk_floor_dist := 0.0
var _walk_ceil_dist := 0.0
var _walk_back_dist := 0.0
var _flip_signals: Array = []
var _flip_press_frames := 0
var _aabb_printed := false
var _done := false


func _ready() -> void:
	player.uridium_flipped.connect(func(f, c): _flip_signals.append([f, c]))
	# Rig fit is declared on the Player node in the scene
	# (model_base_scale 0.6) — the adapter applies it in _ready and the
	# state tweens now scale relative to it, so nothing overrides it here.
	var m := player.get_node_or_null("Model") as Node3D
	print("URIDIUM_FLIP_PROOF driver_ready model_scale=", m.scale if m else "none",
		" flip_signals=", _flip_signals.size())
	_phase_start_pos = player.global_position


func _print_model_aabb() -> void:
	var m := player.get_node_or_null("Model") as Node3D
	if m == null:
		return
	var mn := Vector3(INF, INF, INF)
	var mx := Vector3(-INF, -INF, -INF)
	var found := false
	for mi in _mesh_instances(m):
		var aabb: AABB = mi.global_transform * mi.get_aabb()
		mn = mn.min(aabb.position)
		mx = mx.max(aabb.position + aabb.size)
		found = true
	if found:
		print("URIDIUM_FLIP_PROOF model_aabb min=", mn.snapped(Vector3.ONE * 0.01),
			" max=", mx.snapped(Vector3.ONE * 0.01),
			" height=", snapped(mx.y - mn.y, 0.01),
			" feet_y=", snapped(mn.y, 0.01))


func _mesh_instances(n: Node) -> Array:
	var out: Array = []
	if n is MeshInstance3D:
		out.append(n)
	for c in n.get_children():
		out.append_array(_mesh_instances(c))
	return out


func _horiz_dist(a: Vector3, b: Vector3) -> float:
	return Vector2(a.x - b.x, a.z - b.z).length()


func _state() -> String:
	var sm: Node = player.get("state_machine") as Node
	return str(sm.get("curr_state_name")) if sm else "none"


func _log(tag: String) -> void:
	var m := player.get_node_or_null("Model") as Node3D
	print("URIDIUM_FLIP_PROOF ", tag,
		" phase=", _phase,
		" y=", snapped(player.global_position.y, 0.01),
		" inverted=", player.uridium_inverted,
		" up=", player.up_direction,
		" on_floor=", player.is_on_floor(),
		" state=", _state(),
		" mscale=", m.scale if m else "none",
		" vel=", player.velocity.snapped(Vector3.ONE * 0.1))


func _next_phase(n: int) -> void:
	_phase = n
	_phase_t = 0.0
	_flip_press_frames = 0
	_phase_start_pos = player.global_position
	_log("phase_enter")


func _fail(reason: String) -> void:
	if _done:
		return
	_done = true
	_log("FAIL " + reason)
	print("URIDIUM_FLIP_PROOF RESULT FAIL ", reason)
	get_tree().quit(1)


func _pass() -> void:
	if _done:
		return
	_done = true
	_log("PASS")
	print("URIDIUM_FLIP_PROOF RESULT PASS walk_floor=", snapped(_walk_floor_dist, 0.01),
		" walk_ceiling=", snapped(_walk_ceil_dist, 0.01),
		" walk_back=", snapped(_walk_back_dist, 0.01),
		" flip_signals=", _flip_signals)
	get_tree().quit(0)


func _physics_process(delta: float) -> void:
	if _done:
		return
	_phase_t += delta
	if not _aabb_printed and _phase_t > 0.5:
		_aabb_printed = true
		_print_model_aabb()
	match _phase:
		0: # Settle on the floor for 1 s.
			if _phase_t >= 1.0:
				if not player.is_on_floor():
					_fail("settle: not on floor after 1s y=" + str(player.global_position.y))
					return
				_log("settled_on_floor")
				_next_phase(1)
		1: # Walk forward on the floor for 2 s.
			Input.action_press("sol_forward", 1.0)
			if _phase_t >= 2.0:
				Input.action_release("sol_forward")
				_walk_floor_dist = _horiz_dist(player.global_position, _phase_start_pos)
				if _walk_floor_dist < 0.5:
					_fail("walk floor: moved only " + str(_walk_floor_dist) + " m")
					return
				_log("walked_floor dist=" + str(snapped(_walk_floor_dist, 0.01)))
				_next_phase(2)
		2: # Flip: hold sol_flip 3 frames, then wait to land on the ceiling.
			if _flip_press_frames < 3:
				Input.action_press("sol_flip")
				_flip_press_frames += 1
			else:
				Input.action_release("sol_flip")
			if player.uridium_inverted and player.is_on_floor() and player.global_position.y > 3.0:
				_log("landed_on_ceiling")
				_next_phase(3)
			elif _phase_t > 4.0:
				_fail("flip up: never landed on ceiling inverted=" + str(player.uridium_inverted)
					+ " on_floor=" + str(player.is_on_floor())
					+ " y=" + str(player.global_position.y))
		3: # Walk forward on the ceiling for 2 s.
			Input.action_press("sol_forward", 1.0)
			if _phase_t >= 2.0:
				Input.action_release("sol_forward")
				_walk_ceil_dist = _horiz_dist(player.global_position, _phase_start_pos)
				if not player.is_on_floor():
					_fail("walk ceiling: left the ceiling y=" + str(player.global_position.y))
					return
				if _walk_ceil_dist < 0.5:
					_fail("walk ceiling: moved only " + str(_walk_ceil_dist) + " m")
					return
				_log("walked_ceiling dist=" + str(snapped(_walk_ceil_dist, 0.01)))
				_next_phase(4)
		4: # Flip back: hold sol_flip 3 frames, then wait to land on the floor.
			if _flip_press_frames < 3:
				Input.action_press("sol_flip")
				_flip_press_frames += 1
			else:
				Input.action_release("sol_flip")
			if not player.uridium_inverted and player.is_on_floor() and player.global_position.y < 1.0:
				_log("landed_on_floor")
				_next_phase(5)
			elif _phase_t > 4.0:
				_fail("flip back: never landed on floor inverted=" + str(player.uridium_inverted)
					+ " on_floor=" + str(player.is_on_floor())
					+ " y=" + str(player.global_position.y))
		5: # Walk forward on the floor again for 1.5 s — control retained.
			Input.action_press("sol_forward", 1.0)
			if _phase_t >= 1.5:
				Input.action_release("sol_forward")
				_walk_back_dist = _horiz_dist(player.global_position, _phase_start_pos)
				if not player.is_on_floor():
					_fail("walk back: not on floor y=" + str(player.global_position.y))
					return
				if _walk_back_dist < 0.3:
					_fail("walk back: moved only " + str(_walk_back_dist) + " m")
					return
				_log("walked_back dist=" + str(snapped(_walk_back_dist, 0.01)))
				_pass()
