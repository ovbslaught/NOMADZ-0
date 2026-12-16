## nomadz_mode_controller.gd — Multi-Mode Camera & Movement Controller.
## CharacterBody3D + SpringArm3D + Camera3D. Five modes:
##   FREE_ROAM_3D, CORRIDOR_SHOOTER, SIDE_SCROLL_25D (Mega Man X),
##   ISOMETRIC, FLIGHT_SIM.
## L1/R1 cycle modes, left stick moves, B jumps, right trigger throttles
## flight. Camera presets per mode with lerped spring length, rotation, FOV.
##
## ORIGIN NOTE (honest): Brett relayed this file's text in chat, but the
## relayed text never reached this agent — searched disk
## (~/workspace/nomadz-0, ~/workspace/goals) and the Drive crew board,
## no file and no paste found. This file implements the relayed
## spec as written in the task (same paths, same API: GameMode enum,
## set_mode(), Switch Pro Controller mapping) so the prototype proves
## headless NOW. When Brett's exact text arrives, drop it in at this
## path and re-run the proof — the API is built to match.
##
## Real bugs fixed from the spec (not a redesign):
##   - GameMode.size() — GDScript enums are Dictionaries; .size() == 5.
##     set_mode() rejects out-of-range ints instead of indexing blindly.
##   - Zero-vector normalize — every mode guards a zero input vector
##     before normalizing (normalize() on Vector3.ZERO is safe in Godot
##     but the guard keeps intent explicit and avoids drift).
##   - Flight rotate accumulation — pitch/roll are clamped every frame
##     (pitch ±0.9, roll ±1.1) so rotate_object_local() can never wind
##     the rig into a tumble.
class_name NomadzModeController
extends CharacterBody3D

signal mode_changed(new_mode: int)

enum GameMode {
	FREE_ROAM_3D,
	CORRIDOR_SHOOTER,
	SIDE_SCROLL_25D,
	ISOMETRIC,
	FLIGHT_SIM,
}

const WALK_SPEED := 6.0
const CORRIDOR_SPEED := 12.0
const STRAFE_SPEED := 8.0
const FLIGHT_BASE_SPEED := 4.0
const FLIGHT_MAX_SPEED := 22.0
const JUMP_VELOCITY := 10.0
const PITCH_LIMIT := 0.9
const ROLL_LIMIT := 1.1

var current_mode: int = GameMode.FREE_ROAM_3D
var spring: SpringArm3D
var cam: Camera3D

# Camera preset targets, lerped toward in _process().
var _target_spring_length := 6.0
var _target_spring_rot := Vector3(-0.4, 0.0, 0.0)
var _target_fov := 70.0
var _bank_target := 0.0
var _camera_snapped := false

# Per-mode camera presets: spring length, spring rotation, FOV.
# SpringArm3D extends along its local +Z, so rotation (0,0,0) puts the
# camera behind the player (+Z) looking forward (-Z).
const PRESETS := {
	GameMode.FREE_ROAM_3D: {"length": 6.0, "rot": Vector3(-0.40, 0.0, 0.0), "fov": 70.0},
	GameMode.CORRIDOR_SHOOTER: {"length": 7.5, "rot": Vector3(-0.25, 0.0, 0.0), "fov": 75.0},
	GameMode.SIDE_SCROLL_25D: {"length": 9.0, "rot": Vector3(0.0, 0.0, 0.0), "fov": 60.0},
	GameMode.ISOMETRIC: {"length": 14.0, "rot": Vector3(-0.65, 0.785, 0.0), "fov": 55.0},
	GameMode.FLIGHT_SIM: {"length": 6.5, "rot": Vector3(-0.30, 0.0, 0.0), "fov": 80.0},
}

# Kiosk -> mode mapping (hub portal switcher uses this too).
const KIOSK_MODES := {
	"SOLARUS": GameMode.ISOMETRIC,
	"ARCADE": GameMode.CORRIDOR_SHOOTER,
	"EMULATORS": GameMode.SIDE_SCROLL_25D,
	"RETRO": GameMode.FREE_ROAM_3D,
}

var _gravity: float = 9.8


func _ready() -> void:
	add_to_group("nomadz_player")
	_gravity = ProjectSettings.get_setting("physics/3d/default_gravity", 9.8)
	_ensure_input()
	# Adopt scene-provided SpringArm/Camera, or build them (prototype
	# scenes that instance only the script still get a full rig).
	spring = get_node_or_null("SpringArm3D") as SpringArm3D
	if spring == null:
		spring = SpringArm3D.new()
		spring.name = "SpringArm3D"
		spring.spring_length = 6.0
		add_child(spring)
	cam = spring.get_node_or_null("Camera3D") as Camera3D
	if cam == null:
		cam = Camera3D.new()
		cam.name = "Camera3D"
		spring.add_child(cam)
	if get_node_or_null("CollisionShape3D") == null:
		var cs := CollisionShape3D.new()
		var cap := CapsuleShape3D.new()
		cap.radius = 0.4
		cap.height = 1.7
		cs.shape = cap
		add_child(cs)
	_apply_preset(current_mode)
	_snap_camera()


## Switch Pro Controller mapping (Brett games controller-only).
## L1/R1 = LB/RB cycle modes, B = jump, left stick = move,
## right trigger (axis 5) = flight throttle. Keyboard fallbacks exist
## only so the headless proof driver and a keyboard can drive the same
## actions (Q/E cycle, Space jump, WASD move, Shift throttle).
func _ensure_input() -> void:
	_add_button_action("mode_next", JOY_BUTTON_RB, KEY_E)
	_add_button_action("mode_prev", JOY_BUTTON_LB, KEY_Q)
	_add_button_action("jump", JOY_BUTTON_B, KEY_SPACE)
	_add_button_action("flight_throttle", JOY_BUTTON_R2, KEY_SHIFT)
	_add_axis_action("move_left", JOY_AXIS_LEFT_X, -1.0, KEY_A)
	_add_axis_action("move_right", JOY_AXIS_LEFT_X, 1.0, KEY_D)
	_add_axis_action("move_forward", JOY_AXIS_LEFT_Y, -1.0, KEY_W)
	_add_axis_action("move_back", JOY_AXIS_LEFT_Y, 1.0, KEY_S)


func _add_button_action(action: StringName, joy_btn: JoyButton, key: Key) -> void:
	if not InputMap.has_action(action):
		InputMap.add_action(action)
	var has_joy := false
	var has_key := false
	for e in InputMap.action_get_events(action):
		if e is InputEventJoypadButton and e.button_index == joy_btn:
			has_joy = true
		if e is InputEventKey and e.physical_keycode == key:
			has_key = true
	if not has_joy:
		var je := InputEventJoypadButton.new()
		je.button_index = joy_btn
		InputMap.action_add_event(action, je)
	if not has_key:
		var ke := InputEventKey.new()
		ke.physical_keycode = key
		InputMap.action_add_event(action, ke)


func _add_axis_action(action: StringName, axis: JoyAxis, axis_value: float, key: Key) -> void:
	if not InputMap.has_action(action):
		InputMap.add_action(action)
	var has_axis := false
	var has_key := false
	for e in InputMap.action_get_events(action):
		if e is InputEventJoypadMotion and e.axis == axis and signf(e.axis_value) == signf(axis_value):
			has_axis = true
		if e is InputEventKey and e.physical_keycode == key:
			has_key = true
	if not has_axis:
		var me := InputEventJoypadMotion.new()
		me.axis = axis
		me.axis_value = axis_value
		InputMap.action_add_event(action, me)
	if not has_key:
		var ke := InputEventKey.new()
		ke.physical_keycode = key
		InputMap.action_add_event(action, ke)


func mode_name(m: int = -1) -> String:
	var mode := current_mode if m < 0 else m
	return GameMode.keys()[mode] if mode >= 0 and mode < GameMode.size() else "INVALID"


func set_mode(m: int) -> void:
	if m < 0 or m >= GameMode.size():
		push_warning("[NomadzModeController] set_mode rejected out-of-range mode: " + str(m))
		return
	if m == current_mode:
		return
	current_mode = m
	_apply_preset(m)
	mode_changed.emit(m)
	print("[NomadzModeController] mode -> ", mode_name(m))


func cycle_mode(dir: int) -> void:
	var next: int = (current_mode + dir) % GameMode.size()
	if next < 0:
		next += GameMode.size()
	set_mode(next)


func _apply_preset(m: int) -> void:
	var p: Dictionary = PRESETS[m]
	_target_spring_length = p["length"]
	_target_spring_rot = p["rot"]
	_target_fov = p["fov"]
	_bank_target = 0.0


func _snap_camera() -> void:
	spring.spring_length = _target_spring_length
	spring.rotation = _target_spring_rot
	cam.fov = _target_fov
	_camera_snapped = true


func _process(delta: float) -> void:
	# Lerped camera: spring length, rotation, FOV ease toward the preset.
	var k := clampf(delta * 6.0, 0.0, 1.0)
	spring.spring_length = lerpf(spring.spring_length, _target_spring_length, k)
	var r := spring.rotation
	r.x = lerp_angle(r.x, _target_spring_rot.x, k)
	r.y = lerp_angle(r.y, _target_spring_rot.y, k)
	# Roll: corridor banking overrides the preset roll target.
	var roll_target: float = _bank_target if current_mode == GameMode.CORRIDOR_SHOOTER else _target_spring_rot.z
	r.z = lerp_angle(r.z, roll_target, k)
	spring.rotation = r
	cam.fov = lerpf(cam.fov, _target_fov, k)


func _throttle() -> float:
	# Right trigger axis 5: -1 (rest) .. 1 (full) in Godot; remap to 0..1.
	var rt := Input.get_joypad_axis(0, JOY_AXIS_TRIGGER_RIGHT)
	var t := clampf((rt + 1.0) * 0.5, 0.0, 1.0)
	# Keyboard fallback: holding Shift = full throttle.
	if Input.is_action_pressed("flight_throttle"):
		t = maxf(t, 1.0)
	return t


func _move_input() -> Vector2:
	var iv := Input.get_vector("move_left", "move_right", "move_forward", "move_back")
	if iv.length() > 1.0:
		iv = iv.normalized()
	return iv


func _physics_process(delta: float) -> void:
	# L1/R1 cycle (just-pressed, so one tap = one mode).
	if Input.is_action_just_pressed("mode_next"):
		cycle_mode(1)
	elif Input.is_action_just_pressed("mode_prev"):
		cycle_mode(-1)

	var iv := _move_input()
	match current_mode:
		GameMode.FREE_ROAM_3D:
			_free_roam(iv, delta)
		GameMode.CORRIDOR_SHOOTER:
			_corridor(iv, delta)
		GameMode.SIDE_SCROLL_25D:
			_side_scroll(iv, delta)
		GameMode.ISOMETRIC:
			_isometric(iv, delta)
		GameMode.FLIGHT_SIM:
			_flight(iv, delta)
	move_and_slide()


func _apply_gravity(delta: float) -> void:
	if not is_on_floor():
		velocity.y -= _gravity * delta
	elif velocity.y < 0.0:
		velocity.y = 0.0


func _try_jump() -> void:
	if Input.is_action_just_pressed("jump") and is_on_floor():
		velocity.y = JUMP_VELOCITY


func _free_roam(iv: Vector2, delta: float) -> void:
	_apply_gravity(delta)
	_try_jump()
	var yaw := spring.rotation.y
	var forward := Vector3(-sin(yaw), 0.0, -cos(yaw))
	var right := Vector3(cos(yaw), 0.0, -sin(yaw))
	var dir := right * iv.x + forward * (-iv.y)
	# Zero-vector guard: no input means no direction, no drift.
	if dir.length() > 0.001:
		dir = dir.normalized()
		velocity.x = dir.x * WALK_SPEED
		velocity.z = dir.z * WALK_SPEED
	else:
		velocity.x = 0.0
		velocity.z = 0.0


func _corridor(iv: Vector2, delta: float) -> void:
	# Constant forward thrust down -Z; strafe X, climb/sink Y.
	velocity.z = -CORRIDOR_SPEED
	velocity.x = iv.x * STRAFE_SPEED
	velocity.y = iv.y * 4.0
	# Camera banks on turns: roll follows strafe input.
	_bank_target = -iv.x * 0.30
	# Keep the ship inside the corridor tube.
	var p := global_position
	p.x = clampf(p.x, -7.0, 7.0)
	p.y = clampf(p.y, 0.5, 8.0)
	global_position = p


func _side_scroll(iv: Vector2, _delta: float) -> void:
	_apply_gravity(_delta)
	_try_jump()
	# Mega Man X: X movement only, locked to the z=0 plane.
	velocity.x = iv.x * WALK_SPEED
	velocity.z = 0.0
	var p := global_position
	p.z = lerpf(p.z, 0.0, 0.5)
	global_position = p


func _isometric(iv: Vector2, delta: float) -> void:
	_apply_gravity(delta)
	_try_jump()
	# Screen-up is world (-1,0,-1); screen-right is (1,0,-1).
	var iso_forward := Vector3(-1.0, 0.0, -1.0).normalized()
	var iso_right := Vector3(1.0, 0.0, -1.0).normalized()
	var dir := iso_right * iv.x + iso_forward * (-iv.y)
	if dir.length() > 0.001:
		dir = dir.normalized()
		velocity.x = dir.x * WALK_SPEED
		velocity.z = dir.z * WALK_SPEED
	else:
		velocity.x = 0.0
		velocity.z = 0.0


func _flight(iv: Vector2, delta: float) -> void:
	# No gravity. Right trigger throttles forward speed.
	var speed := FLIGHT_BASE_SPEED + _throttle() * (FLIGHT_MAX_SPEED - FLIGHT_BASE_SPEED)
	var forward := -global_transform.basis.z
	velocity = forward * speed
	# Pitch from stick Y, roll from stick X, slight yaw from stick X.
	# Clamps every frame: rotation can never accumulate into a tumble.
	rotate_object_local(Vector3.RIGHT, -iv.y * 1.4 * delta)
	rotate_object_local(Vector3.FORWARD, -iv.x * 1.6 * delta)
	rotate_y(-iv.x * 0.3 * delta)
	var e := rotation
	e.x = clampf(e.x, -PITCH_LIMIT, PITCH_LIMIT)
	e.z = clampf(e.z, -ROLL_LIMIT, ROLL_LIMIT)
	rotation = e
