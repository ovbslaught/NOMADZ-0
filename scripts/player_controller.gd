class_name SolPlayerController3D
extends CharacterBody3D
## SolOS CANON controller — merged 2026-10-08 by Brett's order.
## Lineage: SOL-TWIN's PlayerController3D (camera-relative, mouse look, health)
##        + PLAYER-1's PlayerController (movement states, double jump, dash, flip).
## One controller. No forks. Graft, don't duplicate.
## 2026-12-10 skeleton graft: right-stick camera, analog magnitude, no forced mouse capture.
## 2026-12-10 Norfolk speed pass (Brett: run faster): walk 4.5 -> 7.0,
## run/sprint 9.0 -> 16.0 m/s for the 2.7 km Bayview map, and a sprint-jump
## keeps run speed in the air instead of dropping back to walk. Input actions
## untouched: left stick/D-pad move, right stick look, sprint = L3 or RT.
## 2026-12-16 offline graft, Brett's own scripts only: swim drive from
## scripts/player_3d.gd (_swim_drive), crouch capsule from root
## CharacterCrouch3D.gd, wall-run from scripts/playercontroller.gd,
## Vulture proton blade + arm cannon, and scripts/grapple_beam.gd.
## No blink/climb/transform faked: no blink script, no ladder triggers
## in the merged scene, no transform shapes/models on this body.

enum MovementState { IDLE, WALKING, RUNNING, CROUCHING, SWIMMING, FLYING, DRIVING, JUMPING, DASHING }

const PROTON_BLADE_SCRIPT := preload("res://scripts/vulture_logic/proton_blade.gd")
const ARM_CANNON_SCRIPT := preload("res://scripts/vulture_logic/arm_cannon.gd")
const GRAPPLE_SCRIPT := preload("res://scripts/grapple_beam.gd")
# Merged-scene waterline is y=0 (norfolk Ocean plane; docs/scene_set_traversal).
# Lower bound keeps the underground hub (y=-70) out of swim.
const WATER_LEVEL_Y := 0.0
const WATER_FLOOR_Y := -12.0
const SWIM_FLOAT_Y := 0.15 # player_3d.gd swim_float_y
const SWIM_VERTICAL_SPEED := 3.0 # player_3d.gd swim_vertical_speed
const CROUCH_HEIGHT := 1.0 # CharacterCrouch3D.gd crouch_height
const WALL_RUN_MAX_TIME := 1.2 # playercontroller.gd wall_run_max_time
const WALL_RUN_GRAVITY_SCALE := 0.25 # playercontroller.gd

signal state_changed(new_state: StringName)
signal health_changed(current: float, maximum: float)
signal mode_changed(old_mode: int, new_mode: int)
signal player_died
signal action_triggered(action_name: StringName)

@export_group("Locomotion")
@export var walk_speed: float = 9.0
@export var run_speed: float = 20.0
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
@export var dash_cooldown: float = 0.26 # was 1.0: two charges you could never spend twice
@export var coyote_time: float = 0.12
@export var jump_buffer_time: float = 0.15
@export var fall_gravity_scale: float = 1.6
@export var terminal_fall_speed: float = 60.0

@export_group("Retro Mechanics")
@export var can_flip: bool = true
@export var flip_input_window: float = 0.15
@export var flip_impulse_strength: float = 1.2

@export_group("Combat & Stats")
@export var max_health: float = 100.0
var current_health: float = 100.0

@export_group("Mouse Look")
@export var mouse_sensitivity: float = 0.003
@export var stick_look_speed: float = 2.6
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
var _coyote: float = 0.0
var _jump_buffer: float = 0.0
var _was_floor: bool = false
var _gravity: float = 9.8
var _wall_run_timer: float = 0.0
var _wall_run_spent: bool = false
var _collision: CollisionShape3D
var _capsule: CapsuleShape3D
var _stand_height: float = 1.8
var _collision_y: float = 0.0
var _crouched: bool = false
var _blade: Node3D
var _cannon: Node3D

static func water_state(y: float, was_in_water: bool, on_floor: bool) -> bool:
	if y <= WATER_FLOOR_Y:
		return false
	if was_in_water: # hysteresis: buoyancy rests at +0.15, exit above +0.8 or on shore
		return y <= WATER_LEVEL_Y + 0.8 and not (on_floor and y > 0.25)
	return y < WATER_LEVEL_Y

static func swim_target_y(y: float, up: bool, down: bool, on_floor: bool) -> float:
	# player_3d.gd _swim_drive vertical, verbatim values.
	var target_y := 0.0
	if up and not down:
		target_y = SWIM_VERTICAL_SPEED if y < SWIM_FLOAT_Y + 0.8 else 0.0
	elif down and not up:
		target_y = -SWIM_VERTICAL_SPEED
	else:
		target_y = clampf((SWIM_FLOAT_Y - y) * 2.0, -1.0, 1.0)
	if on_floor and target_y < 0.0:
		target_y = 0.0
	return target_y

func _ready() -> void:
	_camera_pivot = get_node_or_null("CameraPivot")
	_model = get_node_or_null("Model")
	floor_snap_length = 0.2
	safe_margin = 0.04
	_gravity = float(ProjectSettings.get_setting("physics/3d/default_gravity", 9.8))
	if _camera_pivot:
		_pitch = _camera_pivot.rotation.x
	# Controller first: do not trap the mouse on launch.
	_collision = get_node_or_null("Collision") as CollisionShape3D
	if _collision and _collision.shape is CapsuleShape3D:
		_capsule = _collision.shape.duplicate() as CapsuleShape3D # never mutate scene resource
		_collision.shape = _capsule
		_stand_height = _capsule.height
		_collision_y = _collision.position.y
	# Brett's ability nodes at runtime; merged scene file untouched.
	_blade = PROTON_BLADE_SCRIPT.new()
	_blade.name = "ProtonBlade"
	_blade.position = Vector3(0.35, 0.1, 0.0)
	add_child(_blade)
	_cannon = ARM_CANNON_SCRIPT.new()
	_cannon.name = "ArmCannon"
	_cannon.position = Vector3(0.38, 0.25, -0.35) # digitizing_gear cannon spot
	add_child(_cannon)
	var grapple: Node3D = GRAPPLE_SCRIPT.new()
	grapple.name = "GrappleBeam"
	grapple.position = Vector3(0.0, 0.3, 0.0)
	add_child(grapple)

func _apply_crouch(want: bool) -> void:
	if _capsule == null or want == _crouched:
		return
	if not want and test_move(global_transform, Vector3.UP * (_stand_height - CROUCH_HEIGHT)):
		return # ceiling overhead: stay crouched
	_crouched = want
	_capsule.height = CROUCH_HEIGHT if want else _stand_height
	_collision.position.y = _collision_y - (_stand_height - CROUCH_HEIGHT) * 0.5 if want else _collision_y

func _aim_dir() -> Vector3:
	var cam := get_node_or_null("CameraPivot/SpringArm3D/Camera3D") as Camera3D
	return -cam.global_basis.z if cam else -global_basis.z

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
	var look := Input.get_vector("look_left", "look_right", "look_up", "look_down")
	if look.length() > 0.01:
		rotate_y(-look.x * stick_look_speed * delta)
		_pitch = clampf(_pitch - look.y * stick_look_speed * delta, deg_to_rad(min_pitch), deg_to_rad(max_pitch))
		if _camera_pivot:
			_camera_pivot.rotation.x = _pitch
	dash_timer -= delta
	dash_cooldown_timer -= delta
	_detect_environment()
	_apply_crouch(state == MovementState.CROUCHING)
	if _crouched and is_on_floor() and state in [MovementState.IDLE, MovementState.WALKING, MovementState.RUNNING]:
		_set_state(MovementState.CROUCHING)
	_wall_run_timer = maxf(_wall_run_timer - delta, 0.0)
	if is_on_floor():
		_wall_run_spent = false
		_wall_run_timer = 0.0
	if InputMap.has_action("gear_blade") and Input.is_action_just_pressed("gear_blade") and _blade:
		_blade.swing()
		action_triggered.emit(&"attack")
	if InputMap.has_action("gear_cannon") and _cannon:
		if Input.is_action_just_pressed("gear_cannon"):
			_cannon.begin_charge()
			action_triggered.emit(&"shoot")
		elif Input.is_action_just_released("gear_cannon"):
			_cannon.release(_aim_dir())
			action_triggered.emit(&"shoot")

	var input_dir := Vector2.ZERO
	input_dir.x = Input.get_action_strength("move_right") - Input.get_action_strength("move_left")
	input_dir.y = Input.get_action_strength("move_back") - Input.get_action_strength("move_forward")
	var basis_y := Basis(Vector3.UP, rotation.y)
	var dir3 := Vector3.ZERO
	if input_dir.length() > 0.01:
		dir3 = basis_y * Vector3(input_dir.x, 0, input_dir.y)
		if dir3.length() > 1.0:
			dir3 = dir3.normalized()

	_handle_flip(dir3)
	# Coyote + buffer + landing refill (Dec 10 tight pass). Refill used to
	# need state == JUMPING on the floor, so a dash or a ledge walk-off could
	# leave Sol with no jumps at all.
	if is_on_floor() and not _was_floor:
		jumps_remaining = 2; dashes_remaining = 2
	_was_floor = is_on_floor()
	_coyote = coyote_time if is_on_floor() else maxf(_coyote - delta, 0.0)
	_jump_buffer = maxf(_jump_buffer - delta, 0.0)
	if Input.is_action_just_pressed("jump"):
		_jump_buffer = jump_buffer_time
	if _jump_buffer > 0.0 and _handle_jump():
		_jump_buffer = 0.0
	if Input.is_action_just_pressed("dash") and dashes_remaining > 0 and dash_cooldown_timer <= 0.0:
		_handle_dash(dir3)
	# playercontroller.gd wall-run: air + moving into a wall, 1.2 s, 0.25 gravity.
	# Spent until landing, so expiry cannot retrigger the same wall forever.
	if state not in [MovementState.FLYING, MovementState.SWIMMING, MovementState.DASHING, MovementState.DRIVING] and not is_on_floor() and is_on_wall() and dir3.length() > 0.01 and _wall_run_timer <= 0.0 and not _wall_run_spent:
		_wall_run_timer = WALL_RUN_MAX_TIME
		_wall_run_spent = true
		velocity.y = maxf(velocity.y, 0.0)

	var speed := _current_speed()
	var target_v := dir3 * speed
	# A dash is a dash: locomotion accel used to eat it the same frame it fired.
	if state != MovementState.DASHING:
		var rate := acceleration * speed if is_on_floor() else 38.0
		if dir3.length() > 0.01 or is_on_floor():
			velocity.x = move_toward(velocity.x, target_v.x, rate * delta)
			velocity.z = move_toward(velocity.z, target_v.z, rate * delta)
	if dir3.length() < 0.01 and is_on_floor():
		velocity.x = move_toward(velocity.x, 0.0, friction * speed * delta)
		velocity.z = move_toward(velocity.z, 0.0, friction * speed * delta)

	match state:
		MovementState.SWIMMING:
			var target_y := swim_target_y(global_position.y, Input.is_action_pressed("jump"), Input.is_action_pressed("crouch"), is_on_floor())
			velocity.y = lerpf(velocity.y, target_y, 1.0 - exp(-8.0 * delta))
		MovementState.FLYING:
			var vertical := Input.get_axis("flydown", "flyup")
			if Input.is_action_pressed("crouch") and not Input.is_action_pressed("flyup"):
				vertical = -1.0 # player_3d.gd: crouch sinks while flying
			velocity.y = vertical * fly_speed
		MovementState.DASHING:
			velocity.y = 0.0 # level air dash
			if dash_timer <= 0.0:
				_set_state(MovementState.WALKING)
		_:
			if not is_on_floor():
				velocity.y -= _gravity * (1.0 if velocity.y > 0.0 else fall_gravity_scale) * (WALL_RUN_GRAVITY_SCALE if _wall_run_timer > 0.0 else 1.0) * delta
				velocity.y = maxf(velocity.y, -terminal_fall_speed)
			elif state == MovementState.JUMPING:
				jumps_remaining = 2
				dashes_remaining = 2
				_set_state(MovementState.WALKING if dir3.length() > 0.01 else MovementState.IDLE)

	move_and_slide()

	if dir3.length() > 0.01 and _model:
		# 2026-12-16 backwards-run fix: movement is Godot -Z forward
		# (move_forward gives input_dir.y=-1, dir3=-Z) and atan2 alone
		# yaws the model to -Z, but the real character models face +Z
		# (coat-guy GLB: no root rotation, eye/forehead bones at +Z;
		# astronaut same, Brett tested him running backwards). +PI
		# turns the +Z model onto the movement direction. Input signs
		# and analog sticks untouched.
		_model.rotation.y = lerp_angle(_model.rotation.y, atan2(-input_dir.x, -input_dir.y) + PI, rotation_speed * delta)

func _detect_environment() -> void:
	# Real waterline test (see WATER_LEVEL_Y); no WaterArea3D exists in scene.
	is_in_water = water_state(global_position.y, is_in_water, is_on_floor())
	floor_snap_length = 0.0 if is_in_water else 0.2
	# Preserve explicit flight, dash, and driving states from ambient locomotion rules.
	if state in [MovementState.FLYING, MovementState.DASHING, MovementState.DRIVING]:
		return
	if state == MovementState.SWIMMING and not is_in_water:
		_set_state(MovementState.WALKING if is_on_floor() else MovementState.JUMPING)
	if is_in_water:
		_set_state(MovementState.SWIMMING)
	elif Input.is_action_pressed("crouch") and is_on_floor():
		_set_state(MovementState.CROUCHING)
	elif Input.is_action_pressed("sprint") and is_on_floor():
		_set_state(MovementState.RUNNING)
	elif is_on_floor():
		var h_speed := Vector2(velocity.x, velocity.z).length()
		_set_state(MovementState.IDLE if h_speed < 0.35 else MovementState.WALKING)
	elif state == MovementState.IDLE and not is_on_floor():
		_set_state(MovementState.JUMPING)

func is_wall_running() -> bool:
	return _wall_run_timer > 0.0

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
		MovementState.JUMPING:
			return run_speed if Input.is_action_pressed("sprint") else walk_speed
		_:
			return walk_speed

func _handle_jump() -> bool:
	if state == MovementState.FLYING:
		velocity.y = jump_velocity
	elif state == MovementState.SWIMMING:
		velocity.y = jump_velocity * 0.5
	elif is_on_floor() or _coyote > 0.0:
		velocity.y = jump_velocity
		jumps_remaining = 1; _coyote = 0.0
		_set_state(MovementState.JUMPING)
	elif jumps_remaining > 0 and jumps_remaining < 2:
		velocity.y = double_jump_velocity
		jumps_remaining -= 1
		_set_state(MovementState.JUMPING)
	elif jumps_remaining >= 2:
		# Walked off a ledge past coyote: still owe him the air jump.
		velocity.y = double_jump_velocity
		jumps_remaining = 0
		_set_state(MovementState.JUMPING)
	else:
		return false # keep the buffer alive for the landing
	action_triggered.emit(&"jump")
	return true

func _handle_dash(direction: Vector3) -> void:
	if direction.length() < 0.01:
		direction = -global_basis.z
	else:
		direction = direction.normalized()
	velocity.x = direction.x * dash_velocity
	velocity.z = direction.z * dash_velocity
	dashes_remaining -= 1
	dash_timer = dash_duration
	dash_cooldown_timer = dash_cooldown
	_set_state(MovementState.DASHING)
	action_triggered.emit(&"dash")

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

func take_damage(amount: float, _source: Node = null) -> float:
	# VultureDamage.apply calls take_damage(amount, source) and reads the result.
	var dealt := clampf(amount, 0.0, current_health)
	current_health -= dealt
	health_changed.emit(current_health, max_health)
	if current_health <= 0.0:
		player_died.emit()
		state_changed.emit(&"Death")
	return dealt
