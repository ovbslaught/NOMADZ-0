extends CharacterBody3D
class_name HoverboardController

@export var hover_height: float = 1.15
@export var hover_stiffness: float = 28.0
@export var hover_damping: float = 6.5
@export var move_speed: float = 16.0
@export var boost_multiplier: float = 1.65
@export var turn_speed: float = 2.8
@export var gravity: float = 18.0

var _is_boosting: bool = false


func _physics_process(delta: float) -> void:
	var steer: float = Input.get_axis(&"move_right", &"move_left")
	var throttle: float = Input.get_axis(&"move_backward", &"move_forward")
	_is_boosting = Input.is_action_pressed(&"sprint")

	rotate_y(steer * turn_speed * delta)

	var forward_dir: Vector3 = -global_transform.basis.z
	var target_speed: float = move_speed * (boost_multiplier if _is_boosting else 1.0)
	var horiz_vel: Vector3 = forward_dir * throttle * target_speed

	velocity.x = lerpf(velocity.x, horiz_vel.x, 8.0 * delta)
	velocity.z = lerpf(velocity.z, horiz_vel.z, 8.0 * delta)

	if is_on_floor():
		velocity.y = maxf(velocity.y, 0.0)
	else:
		velocity.y -= gravity * delta

	move_and_slide()
