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
const COMBAT_SCRIPT := preload("res://scripts/combat_system.gd")
const POWER_SCRIPT := preload("res://scripts/power_system.gd")
const HUD_SCRIPT := preload("res://scripts/action_hud.gd")
# Merged-scene waterline is y=0 (norfolk Ocean plane; docs/scene_set_traversal).
# Lower bound allows deep-ocean diving while keeping underground hub (y=-70) dry.
const WATER_LEVEL_Y := 0.0
const WATER_FLOOR_Y := -420.0
const SWIM_FLOAT_Y := 0.15
const SWIM_VERTICAL_SPEED := 5.0
const SWIM_DIVE_SPEED := 10.5
const SWIM_ASCEND_SPEED := 9.5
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
@export var swim_speed: float = 9.5
@export var swim_boost_speed: float = 18.5
@export var fly_speed: float = 18.0
@export var drive_speed: float = 25.0
@export var jump_velocity: float = 8.2
@export var acceleration: float = 12.0
@export var friction: float = 14.0
@export var rotation_speed: float = 10.0

@export_group("Double Jump / Dash")
@export var double_jump_velocity: float = 8.6
@export var dash_velocity: float = 29.0
@export var double_dash_velocity: float = 35.0
@export var dash_duration: float = 0.20
@export var dash_cooldown: float = 0.16 # snappy double-dash chain window
@export var dash_regen_seconds: float = 1.15
@export var coyote_time: float = 0.14
@export var jump_buffer_time: float = 0.16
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
var dash_chain: int = 0
var dash_timer: float = 0.0
var dash_cooldown_timer: float = 0.0
var _dash_regen_t: float = 0.0
var _dash_dir3: Vector3 = Vector3.FORWARD
var _bubble_t: float = 0.0
var _dive_light: SpotLight3D = null
var shield_active: bool = false
var is_in_water: bool = false
var is_diving: bool = false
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
var _combat: Node3D
var _power: Node3D
var _hud: CanvasLayer
var _gear: Node3D
var _piloted_ship: Node3D = null
var _joy_prev: Dictionary = {}
var _joy_now: Dictionary = {}
var _lt_prev: bool = false
var _step_audio: AudioStreamPlayer3D
var _step_timer: float = 0.0
var _step_streams: Dictionary = {}
var force_25d_mode: int = -1 # -1: auto (Arcade Island = 2.5D, Norfolk = 3D), 0: 3D, 1: 2.5D
var _arcade_25d_blend: float = 0.0
var _pixel_halo: OmniLight3D = null
const ARCADE_ISLAND_WORLD_POS := Vector3(600.0, 0.0, -4200.0)

func _poll_raw_joypads() -> void:
	_joy_prev = _joy_now.duplicate()
	_joy_now.clear()
	for dev in Input.get_connected_joypads():
		for b in [JOY_BUTTON_A, JOY_BUTTON_B, JOY_BUTTON_X, JOY_BUTTON_Y, JOY_BUTTON_BACK, JOY_BUTTON_START, JOY_BUTTON_LEFT_STICK, JOY_BUTTON_RIGHT_STICK, JOY_BUTTON_LEFT_SHOULDER, JOY_BUTTON_RIGHT_SHOULDER, JOY_BUTTON_DPAD_UP, JOY_BUTTON_DPAD_DOWN, JOY_BUTTON_DPAD_LEFT, JOY_BUTTON_DPAD_RIGHT]:
			if Input.is_joy_button_pressed(dev, b):
				_joy_now[b] = true

func _joy_pressed(btn: int) -> bool:
	return bool(_joy_now.get(btn, false))

func _joy_just_pressed(btn: int) -> bool:
	return bool(_joy_now.get(btn, false)) and not bool(_joy_prev.get(btn, false))

func _joy_axis_dead(axis: int, deadzone: float = 0.16) -> float:
	var best := 0.0
	for dev in Input.get_connected_joypads():
		var v := Input.get_joy_axis(dev, axis)
		if absf(v) > absf(best):
			best = v
	return best if absf(best) >= deadzone else 0.0

static func water_state(y: float, was_in_water: bool, on_floor: bool, pos_x: float = 0.0, pos_z: float = -600.0) -> bool:
	if y <= WATER_FLOOR_Y:
		return false
	# Keep Norfolk underground hub (under land near x=0, z=-290, y=-70) dry while allowing deep dives offshore & around Arcade Island!
	if y < -62.0 and absf(pos_x) < 260.0 and pos_z > -440.0 and pos_z < -100.0:
		return false
	if was_in_water: # hysteresis: buoyancy rests at +0.15, exit above +0.8 or on shore
		return y <= WATER_LEVEL_Y + 0.8 and not (on_floor and y > 0.25)
	return y < WATER_LEVEL_Y

static func swim_target_y(y: float, up: bool, down: bool, on_floor: bool, aim_pitch_y: float = 0.0, move_mag: float = 0.0) -> float:
	var target_y := 0.0
	if up and not down:
		target_y = SWIM_ASCEND_SPEED if y < SWIM_FLOAT_Y + 1.2 else 0.0
	elif down and not up:
		target_y = -SWIM_DIVE_SPEED
	elif move_mag > 0.15 and absf(aim_pitch_y) > 0.15:
		# Pitch-steered 3D free swimming toward camera look angle
		target_y = clampf(aim_pitch_y * SWIM_DIVE_SPEED * move_mag, -SWIM_DIVE_SPEED, SWIM_ASCEND_SPEED)
		if y > SWIM_FLOAT_Y and target_y > 0.0:
			target_y = 0.0
	else:
		# Gentle buoyancy near surface; neutral buoyancy when deep diving!
		target_y = clampf((SWIM_FLOAT_Y - y) * 2.0, -1.0, 1.0) if y > -1.2 else 0.0
	if on_floor and target_y < 0.0:
		target_y = 0.0
	return target_y

func _ensure_input(action_name: String, keys: Array, mouse_btn: int = -1, joy_btn: int = -1) -> void:
	if not InputMap.has_action(action_name):
		InputMap.add_action(action_name)
	for k in keys:
		var ev := InputEventKey.new()
		ev.physical_keycode = int(k)
		if not InputMap.action_has_event(action_name, ev):
			InputMap.action_add_event(action_name, ev)
	if mouse_btn >= 0:
		var mev := InputEventMouseButton.new()
		mev.button_index = mouse_btn
		if not InputMap.action_has_event(action_name, mev):
			InputMap.action_add_event(action_name, mev)
	if joy_btn >= 0:
		var jev := InputEventJoypadButton.new()
		jev.button_index = joy_btn
		if not InputMap.action_has_event(action_name, jev):
			InputMap.action_add_event(action_name, jev)

func _ensure_axis(action_name: String, axis: int, val: float) -> void:
	if not InputMap.has_action(action_name):
		InputMap.add_action(action_name)
	var jev := InputEventJoypadMotion.new()
	jev.axis = axis
	jev.axis_value = val
	if not InputMap.action_has_event(action_name, jev):
		InputMap.action_add_event(action_name, jev)

func _ready() -> void:
	_ensure_input("move_forward", [KEY_W, KEY_UP], -1, JOY_BUTTON_DPAD_UP)
	_ensure_axis("move_forward", JOY_AXIS_LEFT_Y, -1.0)
	_ensure_input("move_back", [KEY_S, KEY_DOWN], -1, JOY_BUTTON_DPAD_DOWN)
	_ensure_axis("move_back", JOY_AXIS_LEFT_Y, 1.0)
	_ensure_input("move_left", [KEY_A, KEY_LEFT], -1, JOY_BUTTON_DPAD_LEFT)
	_ensure_axis("move_left", JOY_AXIS_LEFT_X, -1.0)
	_ensure_input("move_right", [KEY_D, KEY_RIGHT], -1, JOY_BUTTON_DPAD_RIGHT)
	_ensure_axis("move_right", JOY_AXIS_LEFT_X, 1.0)
	_ensure_input("jump", [KEY_SPACE], -1, JOY_BUTTON_A)
	_ensure_input("sprint", [KEY_SHIFT], -1, JOY_BUTTON_LEFT_STICK)
	_ensure_axis("sprint", JOY_AXIS_TRIGGER_RIGHT, 1.0)
	_ensure_input("crouch", [KEY_CTRL, KEY_C], -1, JOY_BUTTON_X)
	_ensure_input("dash", [KEY_E], -1, JOY_BUTTON_B)
	_ensure_input("togglefly", [KEY_F], -1, -1)
	_ensure_input("flydown", [KEY_CTRL, KEY_C], -1, JOY_BUTTON_X)
	_ensure_axis("look_left", JOY_AXIS_RIGHT_X, -1.0)
	_ensure_axis("look_right", JOY_AXIS_RIGHT_X, 1.0)
	_ensure_axis("look_up", JOY_AXIS_RIGHT_Y, -1.0)
	_ensure_axis("look_down", JOY_AXIS_RIGHT_Y, 1.0)
	_ensure_input("melee_light", [KEY_J], MOUSE_BUTTON_LEFT, JOY_BUTTON_RIGHT_STICK)
	_ensure_input("melee_heavy", [KEY_K], MOUSE_BUTTON_RIGHT, -1)
	_ensure_input("weapon_cycle", [KEY_TAB], -1, -1)
	_ensure_input("spell_cast", [KEY_Z], -1, -1)
	_ensure_input("spell_cycle", [KEY_X], -1, -1)
	_ensure_input("interact", [KEY_T, KEY_E], -1, JOY_BUTTON_LEFT_SHOULDER)

	_camera_pivot = get_node_or_null("CameraPivot")
	_model = get_node_or_null("Model")
	_gear = get_node_or_null("Model/DigitizingGear")
	floor_snap_length = 0.2
	safe_margin = 0.04
	_gravity = float(ProjectSettings.get_setting("physics/3d/default_gravity", 9.8))
	if _camera_pivot:
		_pitch = _camera_pivot.rotation.x
	_collision = get_node_or_null("Collision") as CollisionShape3D
	if _collision and _collision.shape is CapsuleShape3D:
		_capsule = _collision.shape.duplicate() as CapsuleShape3D
		_collision.shape = _capsule
		_stand_height = _capsule.height
		_collision_y = _collision.position.y
	# Brett's ability + combat + power nodes at runtime; merged scene file untouched.
	_blade = PROTON_BLADE_SCRIPT.new()
	_blade.name = "ProtonBlade"
	_blade.position = Vector3(0.35, 0.1, 0.0)
	add_child(_blade)
	_cannon = ARM_CANNON_SCRIPT.new()
	_cannon.name = "ArmCannon"
	_cannon.position = Vector3(0.38, 0.25, -0.35)
	add_child(_cannon)
	var grapple: Node3D = GRAPPLE_SCRIPT.new()
	grapple.name = "GrappleBeam"
	grapple.position = Vector3(0.0, 0.3, 0.0)
	add_child(grapple)
	_combat = COMBAT_SCRIPT.new()
	_combat.name = "CombatSystem"
	add_child(_combat)
	_power = POWER_SCRIPT.new()
	_power.name = "PowerSystem"
	add_child(_power)
	_hud = HUD_SCRIPT.new()
	_hud.name = "ActionHUD"
	add_child(_hud)
	_init_dive_light()
	_init_footstep_audio()
	_init_arcade_25d_halo()

func _init_arcade_25d_halo() -> void:
	_pixel_halo = OmniLight3D.new()
	_pixel_halo.name = "Arcade25DHalo"
	_pixel_halo.light_color = Color(0.22, 0.98, 0.88)
	_pixel_halo.light_energy = 0.0
	_pixel_halo.omni_range = 6.5
	_pixel_halo.position = Vector3(0.0, 1.15, 0.0)
	_pixel_halo.visible = false
	add_child(_pixel_halo)

func is_in_arcade_25d() -> bool:
	if force_25d_mode == 1:
		return true
	if force_25d_mode == 0:
		return false
	var sc := get_tree().current_scene if get_tree() != null else null
	if sc != null and ("arcade" in sc.scene_file_path.to_lower() or "arcade" in sc.name.to_lower()):
		return true
	return global_position.distance_to(ARCADE_ISLAND_WORLD_POS) < 1200.0

func set_25d_override(mode: int) -> void:
	force_25d_mode = clampi(mode, -1, 1)

func _update_arcade_25d_extrusion(delta: float) -> void:
	var want := 1.0 if is_in_arcade_25d() else 0.0
	_arcade_25d_blend = lerpf(_arcade_25d_blend, want, minf(1.0, delta * 5.0))
	if _model != null:
		_model.scale = Vector3(
			lerpf(1.0, 1.08, _arcade_25d_blend),
			lerpf(1.0, 1.04, _arcade_25d_blend),
			lerpf(1.0, 0.28, _arcade_25d_blend)
		)
	if _pixel_halo != null:
		_pixel_halo.visible = _arcade_25d_blend > 0.08
		_pixel_halo.light_energy = 0.72 * _arcade_25d_blend

func _init_dive_light() -> void:
	var host: Node3D = _camera_pivot if _camera_pivot != null else self
	_dive_light = SpotLight3D.new()
	_dive_light.name = "DiveHeadlamp"
	_dive_light.light_color = Color(0.42, 0.92, 1.0)
	_dive_light.light_energy = 0.0
	_dive_light.spot_range = 95.0
	_dive_light.spot_angle = 44.0
	_dive_light.position = Vector3(0.0, 0.25, -0.35)
	_dive_light.visible = false
	host.add_child(_dive_light)

func _init_footstep_audio() -> void:
	_step_audio = AudioStreamPlayer3D.new()
	_step_audio.name = "FootstepAudio"
	_step_audio.volume_db = -8.0
	add_child(_step_audio)
	var samples := {
		"grass": "res://audio/movement_system/sound_effects/grass/grass_footstep_1.wav",
		"sand": "res://audio/movement_system/sound_effects/sand/sand_1.wav",
		"water": "res://audio/movement_system/sound_effects/water/shallow_water_footstep_1.wav",
		"concrete": "res://audio/movement_system/sound_effects/concrete/concrete_footstep1.wav",
	}
	for k in samples.keys():
		if ResourceLoader.exists(samples[k]):
			_step_streams[k] = ResourceLoader.load(samples[k])

func _tick_footsteps(delta: float) -> void:
	if _step_audio == null or _step_streams.is_empty():
		return
	var hspd := Vector2(velocity.x, velocity.z).length()
	if (not is_on_floor() and not is_in_water) or hspd < 1.2 or state == MovementState.FLYING:
		_step_timer = 0.0
		return
	_step_timer -= delta
	if _step_timer > 0.0:
		return
	_step_timer = clampf(2.4 / maxf(hspd, 2.0), 0.22, 0.55)
	var kind := "water" if is_in_water else ("sand" if global_position.y < 1.8 else "grass")
	if _step_streams.has(kind):
		_step_audio.stream = _step_streams[kind]
		_step_audio.pitch_scale = randf_range(0.92, 1.12)
		_step_audio.play()

func set_piloting_ship(active: bool, ship: Node3D = null) -> void:
	_piloted_ship = ship if active else null
	var cam := get_node_or_null("CameraPivot/SpringArm3D/Camera3D") as Camera3D
	if active:
		_set_state(MovementState.DRIVING)
		visible = false
		if _collision:
			_collision.disabled = true
		set_physics_process(false)
		if cam:
			cam.current = false
	else:
		if ship != null:
			var dock := ship.get_node_or_null("DockPoint") as Node3D
			global_position = dock.global_position + Vector3(0, 1.0, 0) if dock else (ship.global_position + ship.global_basis.x * 5.0 + Vector3(0, 1.2, 0))
		velocity = Vector3.ZERO
		visible = true
		if _collision:
			_collision.disabled = false
		set_physics_process(true)
		_set_state(MovementState.IDLE)
		if cam:
			cam.current = true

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
	if InputMap.has_action("togglefly") and event.is_action_pressed("togglefly"):
		_set_state(MovementState.FLYING if state != MovementState.FLYING else MovementState.WALKING)

func _set_state(s: int) -> void:
	if state == s:
		return
	var old := state
	state = s
	mode_changed.emit(old, s)
	state_changed.emit(MovementState.keys()[s] as StringName)

func _physics_process(delta: float) -> void:
	_poll_raw_joypads()
	var rx := _joy_axis_dead(JOY_AXIS_RIGHT_X)
	var ry := _joy_axis_dead(JOY_AXIS_RIGHT_Y)
	var look := Input.get_vector("look_left", "look_right", "look_up", "look_down")
	if Vector2(rx, ry).length() > look.length():
		look = Vector2(rx, ry)
	if look.length() > 0.01:
		rotate_y(-look.x * stick_look_speed * delta)
		_pitch = clampf(_pitch - look.y * stick_look_speed * delta, deg_to_rad(min_pitch), deg_to_rad(max_pitch))
		if _camera_pivot:
			_camera_pivot.rotation.x = _pitch
	if (_joy_pressed(JOY_BUTTON_LEFT_SHOULDER) and _joy_just_pressed(JOY_BUTTON_Y)) or _joy_just_pressed(JOY_BUTTON_BACK):
		_set_state(MovementState.FLYING if state != MovementState.FLYING else MovementState.WALKING)
	dash_timer -= delta
	dash_cooldown_timer -= delta
	# Regenerate dash charges smoothly while airborne or deep-ocean swimming
	if dashes_remaining < 2 and state != MovementState.DASHING:
		var regen_rate := 1.45 if is_in_water else 1.0
		_dash_regen_t += delta * regen_rate
		if _dash_regen_t >= dash_regen_seconds:
			_dash_regen_t = 0.0
			dashes_remaining = mini(2, dashes_remaining + 1)
	else:
		_dash_regen_t = 0.0
	_detect_environment()
	_update_underwater_fx(delta)
	_apply_crouch(state == MovementState.CROUCHING)
	if _crouched and is_on_floor() and state in [MovementState.IDLE, MovementState.WALKING, MovementState.RUNNING]:
		_set_state(MovementState.CROUCHING)
	_wall_run_timer = maxf(_wall_run_timer - delta, 0.0)
	if is_on_floor():
		_wall_run_spent = false
		_wall_run_timer = 0.0
	if ((InputMap.has_action("gear_blade") and Input.is_action_just_pressed("gear_blade")) or _joy_just_pressed(JOY_BUTTON_RIGHT_STICK)) and _blade:
		if _combat:
			_combat.call("set_weapon_mode", 1)
			_combat.call("trigger_light_attack")
		else:
			_blade.swing()
			action_triggered.emit(&"attack")
	if _combat:
		var lb_held := _joy_pressed(JOY_BUTTON_LEFT_SHOULDER)
		if Input.is_action_just_pressed("melee_light") or (not lb_held and _joy_just_pressed(JOY_BUTTON_Y)):
			_combat.call("trigger_light_attack")
		if Input.is_action_just_pressed("melee_heavy") or _joy_just_pressed(JOY_BUTTON_RIGHT_SHOULDER):
			_combat.call("trigger_heavy_attack")
		if Input.is_action_just_pressed("weapon_cycle") or _joy_just_pressed(JOY_BUTTON_DPAD_RIGHT):
			_combat.call("cycle_weapon", 1)
		elif _joy_just_pressed(JOY_BUTTON_DPAD_LEFT):
			_combat.call("cycle_weapon", -1)
		for k_idx in 5:
			if Input.is_physical_key_pressed(KEY_1 + k_idx):
				_combat.call("set_weapon_mode", k_idx)
	if _power:
		if Input.is_action_just_pressed("spell_cycle") or _joy_just_pressed(JOY_BUTTON_DPAD_DOWN):
			_power.call("cycle_spell", 1)
		if Input.is_action_just_pressed("spell_cast") or _joy_just_pressed(JOY_BUTTON_DPAD_UP):
			_power.call("cast_spell", -1)
	var lt_now := _joy_axis_dead(JOY_AXIS_TRIGGER_LEFT, 0.35) > 0.35
	var lt_just := lt_now and not _lt_prev
	var lt_rel := (not lt_now) and _lt_prev
	_lt_prev = lt_now
	if _cannon:
		var kc_press := InputMap.has_action("gear_cannon") and Input.is_action_just_pressed("gear_cannon")
		var kc_rel := InputMap.has_action("gear_cannon") and Input.is_action_just_released("gear_cannon")
		if kc_press or lt_just:
			if _combat:
				_combat.call("begin_ranged_charge")
			else:
				_cannon.begin_charge()
			action_triggered.emit(&"shoot")
		elif kc_rel or lt_rel:
			if _combat:
				_combat.call("release_ranged_charge", _aim_dir())
			else:
				_cannon.release(_aim_dir())
			action_triggered.emit(&"shoot")

	var input_dir := Vector2.ZERO
	input_dir.x = Input.get_action_strength("move_right") - Input.get_action_strength("move_left")
	input_dir.y = Input.get_action_strength("move_back") - Input.get_action_strength("move_forward")
	var lx := _joy_axis_dead(JOY_AXIS_LEFT_X)
	var ly := _joy_axis_dead(JOY_AXIS_LEFT_Y)
	if Vector2(lx, ly).length() > input_dir.length():
		input_dir = Vector2(lx, ly)
	var basis_y := Basis(Vector3.UP, rotation.y)
	var dir3 := Vector3.ZERO
	if input_dir.length() > 0.01:
		dir3 = basis_y * Vector3(input_dir.x, 0, input_dir.y)
		if dir3.length() > 1.0:
			dir3 = dir3.normalized()

	_handle_flip(dir3)
	if is_on_floor() and not _was_floor:
		jumps_remaining = 2; dashes_remaining = 2; dash_chain = 0
	_was_floor = is_on_floor()
	_coyote = coyote_time if is_on_floor() else maxf(_coyote - delta, 0.0)
	_jump_buffer = maxf(_jump_buffer - delta, 0.0)
	if Input.is_action_just_pressed("jump") or _joy_just_pressed(JOY_BUTTON_A):
		_jump_buffer = jump_buffer_time
	if _jump_buffer > 0.0 and _handle_jump():
		_jump_buffer = 0.0
	if (Input.is_action_just_pressed("dash") or _joy_just_pressed(JOY_BUTTON_B)) and dashes_remaining > 0 and dash_cooldown_timer <= 0.0:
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
			var want_up := Input.is_action_pressed("jump") or _joy_pressed(JOY_BUTTON_A)
			var want_down := Input.is_action_pressed("crouch") or Input.is_action_pressed("flydown") or _joy_pressed(JOY_BUTTON_X)
			is_diving = want_down or global_position.y < -0.6
			var aim_y := _aim_dir().y if input_dir.y < -0.15 else 0.0
			var target_y := swim_target_y(global_position.y, want_up, want_down, is_on_floor(), aim_y, input_dir.length())
			velocity.y = lerpf(velocity.y, target_y, 1.0 - exp(-9.0 * delta))
			# Breach/dolphin-leap out of the waves if ascending fast right at surface!
			if want_up and global_position.y > -0.55 and velocity.y > 4.0:
				velocity.y = jump_velocity * 1.05
				jumps_remaining = 1
				_spawn_mobility_ring(Color(0.25, 0.92, 1.0), 1.4)
		MovementState.FLYING:
			is_diving = false
			var vertical := Input.get_axis("flydown", "flyup") if (InputMap.has_action("flydown") and InputMap.has_action("flyup")) else 0.0
			if _joy_pressed(JOY_BUTTON_A) or Input.is_action_pressed("jump"):
				vertical = 1.0
			if Input.is_action_pressed("crouch") or _joy_pressed(JOY_BUTTON_X):
				if not (_joy_pressed(JOY_BUTTON_A) or Input.is_action_pressed("jump")):
					vertical = -1.0
			velocity.y = vertical * fly_speed
		MovementState.DASHING:
			if is_in_water:
				velocity = _dash_dir3 * (double_dash_velocity * 0.85 if dash_chain >= 2 else dash_velocity * 0.85)
			else:
				velocity.y = 0.0 # level air dash
			if dash_timer <= 0.0:
				_set_state(MovementState.SWIMMING if is_in_water else MovementState.WALKING)
		_:
			is_diving = false
			if not is_on_floor():
				velocity.y -= _gravity * (1.0 if velocity.y > 0.0 else fall_gravity_scale) * (WALL_RUN_GRAVITY_SCALE if _wall_run_timer > 0.0 else 1.0) * delta
				velocity.y = maxf(velocity.y, -terminal_fall_speed)
			elif state == MovementState.JUMPING:
				jumps_remaining = 2
				dashes_remaining = 2
				_set_state(MovementState.WALKING if dir3.length() > 0.01 else MovementState.IDLE)

	move_and_slide()
	_tick_footsteps(delta)
	if _gear and _gear.call("is_board_active") and global_position.y < 0.25 and state != MovementState.DRIVING:
		# Hoverboard skims smoothly over Norfolk ocean surface
		global_position.y = 0.25
		velocity.y = maxf(velocity.y, 0.0)

	if _model:
		if dir3.length() > 0.01:
			_model.rotation.y = lerp_angle(_model.rotation.y, atan2(-input_dir.x, -input_dir.y) + PI, rotation_speed * delta)
		var want_dive_pitch := 0.35 if (state == MovementState.SWIMMING and Input.is_action_pressed("crouch")) else 0.0
		_model.rotation.x = lerpf(_model.rotation.x, want_dive_pitch, minf(1.0, delta * 8.0))
	_update_arcade_25d_extrusion(delta)

func _detect_environment() -> void:
	# Real waterline test (see WATER_LEVEL_Y); deep ocean offshore + Arcade Island abyss, Norfolk underground stays dry.
	is_in_water = water_state(global_position.y, is_in_water, is_on_floor(), global_position.x, global_position.z)
	floor_snap_length = 0.0 if is_in_water else 0.2
	# Preserve explicit flight, dash, and driving states from ambient locomotion rules.
	if state in [MovementState.FLYING, MovementState.DASHING, MovementState.DRIVING]:
		return
	if state == MovementState.SWIMMING and not is_in_water:
		_set_state(MovementState.WALKING if is_on_floor() else MovementState.JUMPING)
	if is_in_water:
		_set_state(MovementState.SWIMMING)
	elif (Input.is_action_pressed("crouch") or _joy_pressed(JOY_BUTTON_X)) and is_on_floor():
		_set_state(MovementState.CROUCHING)
	elif (Input.is_action_pressed("sprint") or _joy_pressed(JOY_BUTTON_LEFT_STICK) or _joy_axis_dead(JOY_AXIS_TRIGGER_RIGHT, 0.35) > 0.35) and is_on_floor():
		_set_state(MovementState.RUNNING)
	elif is_on_floor():
		var h_speed := Vector2(velocity.x, velocity.z).length()
		_set_state(MovementState.IDLE if h_speed < 0.35 else MovementState.WALKING)
	elif state == MovementState.IDLE and not is_on_floor():
		_set_state(MovementState.JUMPING)

func _update_underwater_fx(delta: float) -> void:
	var depth := maxf(0.0, -global_position.y) if is_in_water else 0.0
	if _dive_light != null:
		var want_lamp := is_in_water and depth > 4.5
		_dive_light.visible = want_lamp
		if want_lamp:
			_dive_light.light_energy = clampf((depth - 4.0) * 0.14, 1.0, 4.8)
	if is_in_water and velocity.length() > 1.5:
		_bubble_t -= delta
		if _bubble_t <= 0.0:
			_bubble_t = 0.07 if state == MovementState.DASHING else 0.18
			_spawn_bubble()

static var _bubble_mesh: SphereMesh = null
static var _ring_mesh: TorusMesh = null

func _spawn_bubble() -> void:
	if get_tree() == null or get_tree().current_scene == null:
		return
	if _bubble_mesh == null:
		_bubble_mesh = SphereMesh.new()
		_bubble_mesh.radius = 0.10; _bubble_mesh.height = 0.20; _bubble_mesh.radial_segments = 8; _bubble_mesh.rings = 4
	var mi := MeshInstance3D.new()
	var mat := StandardMaterial3D.new()
	mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	mat.albedo_color = Color(0.55, 0.96, 1.0, 0.65)
	mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	mi.mesh = _bubble_mesh
	mi.material_override = mat
	mi.scale = Vector3.ONE * randf_range(0.55, 1.35)
	get_tree().current_scene.add_child(mi)
	mi.global_position = global_position + Vector3(randf_range(-0.35, 0.35), randf_range(-0.2, 0.4), randf_range(-0.35, 0.35))
	var tw := mi.create_tween()
	tw.tween_property(mi, "global_position:y", mi.global_position.y + randf_range(2.2, 4.8), 0.9)
	tw.parallel().tween_property(mat, "albedo_color:a", 0.0, 0.9)
	tw.tween_callback(mi.queue_free)

func _spawn_mobility_ring(col: Color, radius: float = 1.2) -> void:
	if get_tree() == null or get_tree().current_scene == null:
		return
	if _ring_mesh == null:
		_ring_mesh = TorusMesh.new()
		_ring_mesh.inner_radius = 0.55; _ring_mesh.outer_radius = 0.72
		_ring_mesh.rings = 16; _ring_mesh.ring_segments = 6
	var mi := MeshInstance3D.new()
	var m := StandardMaterial3D.new()
	m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	m.albedo_color = Color(col, 0.85)
	m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	mi.mesh = _ring_mesh
	mi.material_override = m
	mi.scale = Vector3.ONE * radius
	get_tree().current_scene.add_child(mi)
	mi.global_position = global_position - Vector3(0, 0.5, 0)
	var tw := mi.create_tween()
	tw.tween_property(mi, "scale", Vector3.ONE * (radius * 1.9), 0.22)
	tw.parallel().tween_property(m, "albedo_color:a", 0.0, 0.22)
	tw.tween_callback(mi.queue_free)

func is_wall_running() -> bool:
	return _wall_run_timer > 0.0

func _current_speed() -> float:
	var board_mult: float = 1.65 if (_gear and _gear.call("is_board_active")) else 1.0
	match state:
		MovementState.WALKING:
			return walk_speed * board_mult
		MovementState.RUNNING:
			return run_speed * board_mult
		MovementState.CROUCHING:
			return crawl_speed
		MovementState.SWIMMING:
			var want_boost := Input.is_action_pressed("sprint") or _joy_pressed(JOY_BUTTON_LEFT_STICK) or _joy_axis_dead(JOY_AXIS_TRIGGER_RIGHT, 0.35) > 0.35
			return (swim_boost_speed if want_boost else swim_speed) * board_mult
		MovementState.FLYING:
			return fly_speed * board_mult
		MovementState.DRIVING:
			return drive_speed
		MovementState.JUMPING:
			var want_sprint := Input.is_action_pressed("sprint") or _joy_pressed(JOY_BUTTON_LEFT_STICK) or _joy_axis_dead(JOY_AXIS_TRIGGER_RIGHT, 0.35) > 0.35
			return (run_speed if want_sprint else walk_speed) * board_mult
		_:
			return walk_speed * board_mult

func _handle_jump() -> bool:
	if state == MovementState.FLYING:
		velocity.y = jump_velocity
	elif state == MovementState.SWIMMING:
		velocity.y = SWIM_ASCEND_SPEED
	elif is_on_floor() or _coyote > 0.0:
		velocity.y = jump_velocity
		jumps_remaining = 1; _coyote = 0.0
		_set_state(MovementState.JUMPING)
	elif jumps_remaining > 0 and jumps_remaining < 2:
		velocity.y = double_jump_velocity
		jumps_remaining -= 1
		_set_state(MovementState.JUMPING)
		_spawn_mobility_ring(Color(0.2, 0.95, 1.0), 1.35)
		action_triggered.emit(&"double_jump")
		return true
	elif jumps_remaining >= 2:
		# Walked off a ledge past coyote: still owe him the air jump.
		velocity.y = double_jump_velocity
		jumps_remaining = 0
		_set_state(MovementState.JUMPING)
		_spawn_mobility_ring(Color(0.2, 0.95, 1.0), 1.35)
		action_triggered.emit(&"double_jump")
		return true
	else:
		return false # keep the buffer alive for the landing
	action_triggered.emit(&"jump")
	return true

func _handle_dash(direction: Vector3) -> void:
	var is_second_dash := (dashes_remaining <= 1)
	dash_chain = 2 if is_second_dash else 1
	if is_in_water:
		_dash_dir3 = _aim_dir().normalized()
		if _dash_dir3.length() < 0.01:
			_dash_dir3 = -global_basis.z
		var w_spd := double_dash_velocity * 0.85 if is_second_dash else dash_velocity * 0.85
		velocity = _dash_dir3 * w_spd
		for _b in (6 if is_second_dash else 3):
			_spawn_bubble()
	else:
		if direction.length() < 0.01:
			direction = -global_basis.z
		else:
			direction = direction.normalized()
		_dash_dir3 = direction
		var spd := double_dash_velocity if is_second_dash else dash_velocity
		velocity.x = direction.x * spd
		velocity.z = direction.z * spd
	dashes_remaining = maxi(0, dashes_remaining - 1)
	dash_timer = dash_duration * (1.2 if is_second_dash else 1.0)
	dash_cooldown_timer = dash_cooldown
	_set_state(MovementState.DASHING)
	_spawn_mobility_ring(Color(1.0, 0.3, 0.88) if is_second_dash else Color(0.2, 0.95, 1.0), 1.8 if is_second_dash else 1.25)
	if is_second_dash:
		# Sonic double-dash kicks nearby destructible voxels!
		for vw in get_tree().get_nodes_in_group(&"voxel_world"):
			if vw.has_method("explode_at"):
				vw.call("explode_at", global_position + _dash_dir3 * 1.6, 2.8, 12.0, Color(1.0, 0.3, 0.88))
	action_triggered.emit(&"double_dash" if is_second_dash else &"dash")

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
	var eff := amount * 0.45 if shield_active else amount
	var dealt := clampf(eff, 0.0, current_health)
	current_health -= dealt
	health_changed.emit(current_health, max_health)
	if current_health <= 0.0:
		player_died.emit()
		state_changed.emit(&"Death")
	return dealt
