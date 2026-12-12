extends CharacterBody3D

const SPEED = 5.0
const JUMP_VELOCITY = 4.5
const DASH_SPEED = 12.0
const DASH_DURATION = 0.25

var gravity: float = ProjectSettings.get_setting("physics/3d/default_gravity")
var dash_timer: float = 0.0

func _ready() -> void:
	add_to_group("player")

func _physics_process(delta: float) -> void:
	if not is_on_floor():
		velocity.y -= gravity * delta

	if Input.is_action_just_pressed("jump") and is_on_floor():
		velocity.y = JUMP_VELOCITY

	var input_dir := Input.get_vector("move_left", "move_right", "move_forward", "move_backward")
	var direction := (transform.basis * Vector3(input_dir.x, 0, input_dir.y)).normalized()

	if Input.is_action_just_pressed("dash") and direction.length() > 0.1 and dash_timer <= 0.0:
		dash_timer = DASH_DURATION

	var current_speed := SPEED
	if dash_timer > 0.0:
		current_speed = DASH_SPEED
		dash_timer -= delta
		if dash_timer < 0.0:
			dash_timer = 0.0

	if direction:
		velocity.x = direction.x * current_speed
		velocity.z = direction.z * current_speed
	else:
		velocity.x = move_toward(velocity.x, 0, SPEED)
		velocity.z = move_toward(velocity.z, 0, SPEED)

	move_and_slide()

	if Input.is_action_just_pressed("ui_accept"):
		perform_uridium_flip()

func perform_uridium_flip() -> void:
	print("Executing Uridium Flip!")
	var payload = {
		"action": "uridium_flip",
		"mana_cost": 15,
		"position": {"x": position.x, "y": position.y, "z": position.z}
	}
	if GameCoordinator:
		GameCoordinator.emit_civ_event("player_action", payload)
