# duplicate global class disabled 2026-12-10 (canonical file keeps it): class_name PlayerController3D
extends CharacterBody3D
## SolOS CANON controller — merged 2026-10-08 by Brett's order.
## Lineage: SOL-TWIN's PlayerController3D (camera-relative, mouse look, health)
##        + PLAYER-1's PlayerController (movement states, double jump, dash, flip).
## One controller. No forks. Graft, don't duplicate.

enum MovementState { IDLE, WALKING, RUNNING, CROUCHING, SWIMMING, FLYING, DRIVING, JUMPING, DASHING }

signal state_changed(new_state: StringName)
signal health_changed(current: float, maximum: float)
signal mode_changed(old_mode: int, new_mode: int)
signal player_died

@export_group("Locomotion")
@export var walk_speed: float = 4.5
@export var run_speed: float = 9.0
@export var crawl_speed: float = 2.5
@export var swim_speed: float = 8.0
@export var fly_speed: float = 15.0
@export var drive_speed: float = 25.0
@export var jump_velocity: float = 6.0
@export var acceleration: float = 12.0
@export var friction: float = 14.0
@export var rotation_speed: float = 10.0

@export_group("Double Jump / Dash")
@export var double_jump_velocity: float = 6.0
@export var dash_velocity: float = 25.0
@export var dash_duration: float = 0.2
@export var dash_cooldown: float = 1.0

@export_group("Retro Mechanics")
@export var can_flip: bool = true
@export var flip_input_window: float = 0.15
@export var flip_impulse_strength: float = 1.2

@export_group("Combat & Stats")
@export var max_health: float = 100.0
var current_health: float = 100.0

@export_group("Mouse Look")
@export var mouse_sensitivity: float = 0.003
@export var min_pitch: float = -75.0
@export var max_pitch: float = 55.0

var state: int = MovementState.IDLE
var jumps_remaining: int = 2
var dashes_remaining: int = 2
var dash_timer: float = 0.0
var dash_cooldown_timer: float = 0.0
var is_in_water: bool = false
var _pitch: float = 0.0
var _camera_pivot: Node3D
var _model: Node3D
var _last_input_dir: Vector3 = Vector3.ZERO
var _last_input_time: float = 0.0

func _ready() -> void:
	_camera_pivot = get_node_or_null("CameraPivot")
	_model = get_node_or_null("Model")
	floor_snap_length = 0.2
	Input.mouse_mode = Input.MOUSE_MODE_CAPTURED

func _unhandled_input(event: InputEvent) -> void:
	if event is InputEventMouseMotion and Input.mouse_mode == Input.MOUSE_MODE_CAPTURED:
		rotate_y(-event.relative.x * mouse_sensitivity)
		_pitch = clampf(_pitch - event.relative.y * mouse_sensitivity,
			deg_to_rad(min_pitch), deg_to_rad(max_pitch))
		if _camera_pivot:
			_camera_pivot.rotation.x = _pitch
	if event.is_action_pressed("ui_cancel"):
		Input.mouse_mode = Input.MOUSE_MODE_CAPTURED if Input.mouse_mode != Input.MOUSE_MODE_CAPTURED else Input.MOUSE_MODE_VISIBLE
	if event.is_action_pressed("togglefly"):
		_set_state(MovementState.FLYING if state != MovementState.FLYING else MovementState.WALKING)

func _set_state(s: int) -> void:
	if state == s:
		return
	var old := state
	state = s
	mode_changed.emit(old, s)
	state_changed.emit(MovementState.keys()[s] as StringName)

func _physics_process(delta: float) -> void:
	dash_timer -= delta
	dash_cooldown_timer -= delta
	_detect_environment()

	var input_dir := Vector2.ZERO
	input_dir.x = Input.get_action_strength("move_right") - Input.get_action_strength("move_left")
	input_dir.y = Input.get_action_strength("move_back") - Input.get_action_strength("move_forward")
	var basis_y := Basis(Vector3.UP, rotation.y)
	var dir3 := Vector3.ZERO
	if input_dir.length() > 0.01:
		dir3 = (basis_y * Vector3(input_dir.x, 0, input_dir.y)).normalized()

	_handle_flip(dir3)
	if Input.is_action_just_pressed("jump"):
		_handle_jump()
	if Input.is_action_just_pressed("dash") and dashes_remaining > 0 and dash_cooldown_timer <= 0.0:
		_handle_dash(dir3)

	var speed := _current_speed()
	var target_v := dir3 * speed
	velocity.x = move_toward(velocity.x, target_v.x, acceleration * speed * delta)
	velocity.z = move_toward(velocity.z, target_v.z, acceleration * speed * delta)
	if dir3.length() < 0.01 and is_on_floor():
		velocity.x = move_toward(velocity.x, 0.0, friction * speed * delta)
		velocity.z = move_toward(velocity.z, 0.0, friction * speed * delta)

	match state:
		MovementState.SWIMMING:
			velocity.y *= 0.95
		MovementState.FLYING:
			velocity.y = Input.get_axis("flydown", "flyup") * fly_speed
		MovementState.DASHING:
			if dash_timer <= 0.0:
				_set_state(MovementState.WALKING)
		_:
			if not is_on_floor():
				velocity.y -= ProjectSettings.get_setting("physics/3d/default_gravity") * delta
			elif state == MovementState.JUMPING:
				jumps_remaining = 2
				dashes_remaining = 2
				_set_state(MovementState.WALKING if dir3.length() > 0.01 else MovementState.IDLE)

	move_and_slide()

	if dir3.length() > 0.01 and _model:
		_model.rotation.y = lerp_angle(_model.rotation.y, atan2(-dir3.x, -dir3.z), rotation_speed * delta)

func _detect_environment() -> void:
	# Water detection is a stub until a WaterArea3D registers the body.
	# Toggle states by input; swimming auto-engages when is_in_water is set externally.
	var old := state
	if is_in_water:
		state = MovementState.SWIMMING
	elif Input.is_action_pressed("crouch") and is_on_floor():
		state = MovementState.CROUCHING
	elif Input.is_action_pressed("sprint") and is_on_floor():
		state = MovementState.RUNNING
	elif state == MovementState.IDLE and not is_on_floor():
		state = MovementState.JUMPING
	if old != state:
		mode_changed.emit(old, state)
		state_changed.emit(MovementState.keys()[state] as StringName)

func _current_speed() -> float:
	match state:
		MovementState.WALKING:
			return walk_speed
		MovementState.RUNNING:
			return run_speed
		MovementState.CROUCHING:
			return crawl_speed
		MovementState.SWIMMING:
			return swim_speed
		MovementState.FLYING:
			return fly_speed
		MovementState.DRIVING:
			return drive_speed
		_:
			return walk_speed

func _handle_jump() -> void:
	if state == MovementState.FLYING:
		velocity.y = jump_velocity
	elif state == MovementState.SWIMMING:
		velocity.y = jump_velocity * 0.5
	elif is_on_floor():
		velocity.y = jump_velocity
		jumps_remaining = 1
		_set_state(MovementState.JUMPING)
	elif jumps_remaining > 0:
		velocity.y = double_jump_velocity
		jumps_remaining -= 1
		_set_state(MovementState.JUMPING)

func _handle_dash(direction: Vector3) -> void:
	velocity.x = direction.x * dash_velocity
	velocity.z = direction.z * dash_velocity
	dashes_remaining -= 1
	dash_timer = dash_duration
	dash_cooldown_timer = dash_cooldown
	_set_state(MovementState.DASHING)

func _handle_flip(direction: Vector3) -> void:
	if not can_flip or direction.length() < 0.1:
		return
	var now: float = Time.get_ticks_msec() / 1000.0
	if _last_input_dir.length() > 0.1:
		if _last_input_dir.dot(direction) < -0.8 and now - _last_input_time < flip_input_window:
			velocity *= -flip_impulse_strength
			return
	_last_input_dir = direction
	_last_input_time = now

func take_damage(amount: float) -> void:
	current_health = maxf(0.0, current_health - amount)
	health_changed.emit(current_health, max_health)
	if current_health <= 0.0:
		player_died.emit()
		state_changed.emit(&"Death")
