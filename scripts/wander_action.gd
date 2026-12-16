extends ActionLeaf
## Beehave leaf: only moves the actor while Synapse says Wander.
## Home-relative (captured on first tick), so the same leaf works in
## ai_test.tscn at the origin and for every NPC in Norfolk. Gravity is
## applied here because this leaf is the body's only mover.
@export var radius: float = 6.0
@export var speed: float = 1.6
@export var gravity: float = 22.0

var _home := Vector3.ZERO
var _target := Vector3.ZERO
var _has_home := false
var _rng := RandomNumberGenerator.new()

func tick(actor: Node, _blackboard: BeehaveBlackboard) -> int:
	var body := actor as CharacterBody3D
	if body == null:
		return FAILURE
	if not _has_home:
		_has_home = true
		_home = body.global_position
		_rng.seed = hash(body.name)
		_pick_target()
	var delta := get_physics_process_delta_time()
	var vy := body.velocity.y
	if body.is_on_floor():
		vy = -0.5
	else:
		vy -= gravity * delta
	# Catchable (Brett Dec 10): stop and face the player up close instead
	# of drifting away forever. No flee logic exists; wander is 1.6 m/s.
	var player := body.get_node_or_null("../../Player") as Node3D
	if player:
		var to_p := player.global_position - body.global_position
		to_p.y = 0.0
		if to_p.length() < 5.0:
			body.velocity = Vector3(0.0, vy, 0.0)
			if to_p.length() > 0.1:
				body.rotation.y = lerp_angle(body.rotation.y, atan2(-to_p.x, -to_p.z), minf(1.0, 6.0 * delta))
			body.move_and_slide()
			return SUCCESS
	if body.current_state() != &"Wander":
		body.velocity = Vector3(0.0, vy, 0.0)
		body.move_and_slide()
		return SUCCESS
	var to := _target - body.global_position
	to.y = 0.0
	if to.length() < 0.6:
		_pick_target()
		body.velocity = Vector3(0.0, vy, 0.0)
		body.move_and_slide()
		return SUCCESS
	var dir := to.normalized()
	body.velocity = Vector3(dir.x * speed, vy, dir.z * speed)
	body.rotation.y = lerp_angle(body.rotation.y, atan2(-dir.x, -dir.z), minf(1.0, 6.0 * delta))
	body.move_and_slide()
	return RUNNING

func _pick_target() -> void:
	var a := _rng.randf_range(0.0, TAU)
	var d := _rng.randf_range(2.0, radius)
	_target = _home + Vector3(cos(a) * d, 0.0, sin(a) * d)
