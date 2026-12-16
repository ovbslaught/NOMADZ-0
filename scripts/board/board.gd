extends CharacterBody3D
## BOARD — arcade hoverboard flight. Surf from ground to sky.
## W/S thrust, A/D steer (banks into turns), Space = up, C = down, Shift = boost.
## Mouse orbits the camera. No gravity — it's a board, not a walk.

@export var thrust_speed := 14.0
@export var reverse_speed := 6.0
@export var vertical_speed := 10.0
@export var yaw_speed := 1.8
@export var accel := 6.0
@export var boost_mult := 1.8

@onready var board_mesh: Node3D = $BoardMesh
@onready var rider: Node3D = $Rider

var _bank := 0.0


func _physics_process(delta: float) -> void:
	var throttle := Input.get_axis("move_back", "move_forward") # W = +1
	var steer := Input.get_axis("move_right", "move_left") # A = +1 (left)
	var lift := 0.0
	if Input.is_action_pressed("jump"): # Space
		lift += 1.0
	if Input.is_key_pressed(KEY_C):
		lift -= 1.0
	var boosting := Input.is_key_pressed(KEY_SHIFT)

	# Yaw steering.
	rotation.y += steer * yaw_speed * delta

	# Bank into turns + pitch with throttle (visual juice).
	_bank = lerpf(_bank, steer * 0.45, 8.0 * delta)
	board_mesh.rotation.z = _bank
	rider.rotation.z = _bank * 0.7
	var target_pitch := -throttle * 0.18
	board_mesh.rotation.x = lerpf(board_mesh.rotation.x, target_pitch, 8.0 * delta)
	rider.rotation.x = lerpf(rider.rotation.x, target_pitch * 0.8, 8.0 * delta)

	# Velocity: forward thrust + vertical, smoothed.
	var speed := thrust_speed * (boost_mult if boosting else 1.0)
	var forward := -global_transform.basis.z
	var target_vel := Vector3.ZERO
	if throttle >= 0.0:
		target_vel += forward * throttle * speed
	else:
		target_vel += forward * throttle * reverse_speed
	target_vel.y = lift * vertical_speed * (boost_mult if boosting else 1.0)

	velocity = velocity.lerp(target_vel, clampf(accel * delta, 0.0, 1.0))
	move_and_slide()
