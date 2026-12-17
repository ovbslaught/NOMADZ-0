extends ActionLeaf
## Beehave movement leaf:
## - Friendly NPCs chill/wander smoothly and turn to greet the player up close.
## - Hostile rigged enemies patrol their zone, aggro/chase within 24 m, and strike!

@export var radius: float = 8.0
@export var speed: float = 2.0
@export var chase_speed: float = 4.8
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

	var hostile := bool(body.get("is_hostile"))
	var player := body.get_node_or_null("../../Player") as Node3D
	if player != null and player.visible:
		var to_p := player.global_position - body.global_position
		var dist := Vector2(to_p.x, to_p.z).length()
		if hostile and dist < float(body.get("aggro_range")):
			if dist > 0.1:
				body.rotation.y = lerp_angle(body.rotation.y, atan2(-to_p.x, -to_p.z), minf(1.0, 8.0 * delta))
			if dist <= float(body.get("attack_range")):
				body.velocity = Vector3(0.0, vy, 0.0)
				if body.has_method("try_melee_player"):
					body.call("try_melee_player", player)
			else:
				var pdir := Vector3(to_p.x, 0.0, to_p.z).normalized()
				body.velocity = Vector3(pdir.x * chase_speed, vy, pdir.z * chase_speed)
			body.move_and_slide()
			return RUNNING
		elif not hostile and dist < 5.0:
			body.velocity = Vector3(0.0, vy, 0.0)
			if dist > 0.1:
				body.rotation.y = lerp_angle(body.rotation.y, atan2(-to_p.x, -to_p.z), minf(1.0, 6.0 * delta))
			body.move_and_slide()
			return SUCCESS

	if body.current_state() != &"Wander":
		body.velocity = Vector3(0.0, vy, 0.0)
		body.move_and_slide()
		return SUCCESS
	var to := _target - body.global_position
	to.y = 0.0
	if to.length() < 0.7:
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
	var d := _rng.randf_range(2.5, radius)
	_target = _home + Vector3(cos(a) * d, 0.0, sin(a) * d)
