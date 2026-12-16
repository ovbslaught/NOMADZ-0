# ==============================================================================
# NOMADZ: This is the way, this is the COSMIC-KEY
# player_controller.gd — NOMADZ-0 Master Player Controller
# Full implementation: ground, air, wall, swim, climb, drive, fly, dive
# Attach to: CharacterBody3D
# ==============================================================================
extends CharacterBody3D

# ─── EXPORT GROUPS ────────────────────────────────────────────────────────────
@export_group("Ground Movement")
@export var walk_speed: float = 5.0
@export var sprint_speed: float = 10.0
@export var crouch_speed: float = 2.5
@export var acceleration: float = 12.0
@export var friction: float = 18.0
@export var rotate_speed: float = 12.0

@export_group("Jump & Air")
@export var jump_force: float = 8.5
@export var double_jump_force: float = 7.5
@export var max_jumps: int = 2
@export var air_acceleration: float = 5.0
@export var air_friction: float = 2.0
@export var coyote_time: float = 0.12
@export var jump_buffer_time: float = 0.1
@export var fall_gravity_multiplier: float = 2.2
@export var jump_cut_multiplier: float = 0.4
@export var max_fall_speed: float = -30.0
@export var terminal_velocity: float = 30.0

@export_group("Dash")
@export var dash_speed: float = 22.0
@export var dash_duration: float = 0.18
@export var dash_cooldown: float = 0.6
@export var air_dash_enabled: bool = true
@export var dash_invincible: bool = true

@export_group("Wall Movement")
@export var wall_slide_speed: float = 2.5
@export var wall_jump_force: Vector3 = Vector3(6.0, 8.0, 0.0)
@export var wall_jump_push: float = 6.5
@export var wall_grab_enabled: bool = true
@export var wall_climb_speed: float = 3.5
@export var wall_grab_stamina: float = 3.0

@export_group("Swim & Dive")
@export var swim_speed: float = 4.5
@export var swim_acceleration: float = 6.0
@export var surface_bob_speed: float = 1.5
@export var dive_speed: float = 8.0
@export var dive_acceleration: float = 10.0
@export var buoyancy_force: float = 9.8
@export var water_drag: float = 4.0
@export var breath_max: float = 15.0
@export var breath_warning: float = 3.0

@export_group("Climb (Ledge/Ladder/Terrain)")
@export var climb_speed: float = 3.0
@export var ledge_grab_reach: float = 0.6
@export var ledge_pull_duration: float = 0.35
@export var ladder_speed: float = 4.0

@export_group("Fly / Glide")
@export var fly_speed: float = 12.0
@export var fly_acceleration: float = 8.0
@export var glide_fall_speed: float = -1.8
@export var glide_horizontal_boost: float = 1.3
@export var fly_stamina: float = 8.0
@export var hover_enabled: bool = true

@export_group("Vehicle / Drive")
@export var vehicle_enter_radius: float = 3.0

@export_group("Physics")
@export var gravity: float = 20.0
@export var slope_limit: float = 50.0
@export var step_height: float = 0.4

@export_group("Nodes")
@export var camera_pivot: Node3D
@export var mesh_root: Node3D
@export var animation_tree: AnimationTree
@export var water_detector: Area3D
@export var wall_detector: RayCast3D
@export var ledge_detector: RayCast3D
@export var ladder_detector: Area3D
@export var vehicle_detector: Area3D
@export var breath_bar: ProgressBar
@export var stamina_bar: ProgressBar

# ─── STATE MACHINE ────────────────────────────────────────────────────────────
enum State {
	IDLE, WALK, SPRINT, CROUCH, CROUCH_WALK,
	JUMP, DOUBLE_JUMP, FALL,
	DASH, WALL_SLIDE, WALL_GRAB, WALL_CLIMB, WALL_JUMP,
	SWIM_SURFACE, SWIM_UNDERWATER, DIVE,
	LEDGE_GRAB, LEDGE_CLIMB,
	LADDER,
	GLIDE, FLY,
	DRIVE,
	DEAD
}

var state: State = State.IDLE
var prev_state: State = State.IDLE

# ─── RUNTIME STATE ────────────────────────────────────────────────────────────
var jumps_remaining: int = 0
var coyote_timer: float = 0.0
var jump_buffer_timer: float = 0.0
var is_coyote_active: bool = false

var dash_timer: float = 0.0
var dash_cooldown_timer: float = 0.0
var dash_direction: Vector3 = Vector3.ZERO
var is_dashing: bool = false
var air_dash_used: bool = false

var wall_grab_stamina_current: float = 0.0
var wall_normal: Vector3 = Vector3.ZERO
var wall_jump_dir: Vector3 = Vector3.ZERO

var breath_current: float = 0.0
var is_underwater: bool = false
var is_at_surface: bool = false
var water_surface_y: float = 0.0

var fly_stamina_current: float = 0.0
var is_flying: bool = false
var glide_active: bool = false

var is_on_ladder: bool = false
var ledge_grab_active: bool = false
var ledge_pull_timer: float = 0.0
var ledge_target_pos: Vector3 = Vector3.ZERO

var current_vehicle: Node3D = null
var in_vehicle: bool = false

var move_dir: Vector3 = Vector3.ZERO
var look_dir: Vector3 = Vector3.ZERO
var input_vec: Vector2 = Vector2.ZERO

# Abilities unlocked (Metroid-style progression)
var abilities: Dictionary = {
	"double_jump": true,
	"dash": true,
	"wall_grab": true,
	"wall_climb": false,
	"swim": true,
	"dive": true,
	"climb": true,
	"glide": false,
	"fly": false,
	"drive": true,
	"morph_ball": false,
}

# ─── SIGNALS ──────────────────────────────────────────────────────────────────
signal state_changed(from: State, to: State)
signal ability_used(ability: String)
signal breath_depleted()
signal landed(impact_velocity: float)
signal entered_vehicle(vehicle: Node3D)
signal exited_vehicle(vehicle: Node3D)

# ─── READY ────────────────────────────────────────────────────────────────────
func _ready() -> void:
	breath_current = breath_max
	fly_stamina_current = fly_stamina
	wall_grab_stamina_current = wall_grab_stamina
	jumps_remaining = max_jumps
	_connect_water_detector()
	_connect_ladder_detector()

func _connect_water_detector() -> void:
	if water_detector:
		water_detector.body_entered.connect(_on_enter_water)
		water_detector.body_exited.connect(_on_exit_water)

func _connect_ladder_detector() -> void:
	if ladder_detector:
		ladder_detector.body_entered.connect(_on_enter_ladder)
		ladder_detector.body_exited.connect(_on_exit_ladder)

# ─── PHYSICS PROCESS ──────────────────────────────────────────────────────────
func _physics_process(delta: float) -> void:
	if state == State.DEAD: return
	if in_vehicle: return

	_read_input()
	_update_timers(delta)
	_update_state(delta)
	_apply_movement(delta)
	_update_animation()
	move_and_slide()
	_post_move_checks()

# ─── INPUT ────────────────────────────────────────────────────────────────────
func _read_input() -> void:
	input_vec = Input.get_vector("move_left", "move_right", "move_forward", "move_back")

	var cam_basis: Basis = Basis.IDENTITY
	if camera_pivot:
		cam_basis = camera_pivot.global_transform.basis
	var forward = -cam_basis.z
	var right = cam_basis.x
	forward.y = 0.0
	right.y = 0.0
	forward = forward.normalized()
	right = right.normalized()
	move_dir = (forward * -input_vec.y + right * input_vec.x)
	if move_dir.length() > 1.0:
		move_dir = move_dir.normalized()

func _unhandled_input(event: InputEvent) -> void:
	if event.is_action_pressed("jump"):
		_handle_jump_input()
	if event.is_action_pressed("dash") and dash_cooldown_timer <= 0.0:
		_handle_dash_input()
	if event.is_action_released("jump"):
		_handle_jump_release()
	if event.is_action_pressed("interact"):
		_try_enter_vehicle()
	if event.is_action_pressed("fly_toggle") and abilities["fly"]:
		_toggle_fly()
	if event.is_action_pressed("glide") and abilities["glide"] and not is_on_floor():
		_start_glide()
	if event.is_action_released("glide"):
		glide_active = false

# ─── TIMERS ───────────────────────────────────────────────────────────────────
func _update_timers(delta: float) -> void:
	if coyote_timer > 0.0: coyote_timer -= delta
	if jump_buffer_timer > 0.0: jump_buffer_timer -= delta
	if dash_cooldown_timer > 0.0: dash_cooldown_timer -= delta
	if dash_timer > 0.0:
		dash_timer -= delta
		if dash_timer <= 0.0:
			is_dashing = false
	if ledge_pull_timer > 0.0:
		ledge_pull_timer -= delta
	if is_underwater:
		breath_current -= delta
		if breath_current <= 0.0:
			breath_current = 0.0
			emit_signal("breath_depleted")
	else:
		breath_current = min(breath_current + delta * 3.0, breath_max)
	_update_ui()

func _update_ui() -> void:
	if breath_bar:
		breath_bar.value = (breath_current / breath_max) * 100.0
		breath_bar.visible = is_underwater or breath_current < breath_max
	if stamina_bar:
		var s = fly_stamina_current if is_flying else wall_grab_stamina_current
		var m = fly_stamina if is_flying else wall_grab_stamina
		stamina_bar.value = (s / m) * 100.0
		stamina_bar.visible = is_flying or state == State.WALL_GRAB

# ─── STATE MACHINE UPDATE ─────────────────────────────────────────────────────
func _update_state(delta: float) -> void:
	prev_state = state

	if is_dashing:
		_change_state(State.DASH)
		return
	if ledge_grab_active:
		_handle_ledge_state(delta)
		return
	if is_on_ladder:
		_change_state(State.LADDER)
		return
	if is_flying:
		_change_state(State.FLY)
		return

	if is_underwater:
		_change_state(State.SWIM_UNDERWATER)
		return
	if is_at_surface:
		_change_state(State.SWIM_SURFACE)
		return

	if not is_on_floor():
		if glide_active and abilities["glide"]:
			_change_state(State.GLIDE)
		elif _check_wall_contact() and velocity.y < 0.0:
			if wall_grab_enabled and Input.is_action_pressed("grab") and abilities["wall_grab"]:
				_change_state(State.WALL_GRAB)
			else:
				_change_state(State.WALL_SLIDE)
		elif velocity.y < 0.0:
			_change_state(State.FALL)
		else:
			_change_state(State.JUMP)
	else:
		air_dash_used = false
		glide_active = false
		if state in [State.FALL, State.JUMP, State.DOUBLE_JUMP]:
			var impact = abs(velocity.y)
			if impact > 8.0:
				emit_signal("landed", impact)
		if Input.is_action_pressed("crouch"):
			if move_dir.length() > 0.1:
				_change_state(State.CROUCH_WALK)
			else:
				_change_state(State.CROUCH)
		elif Input.is_action_pressed("sprint") and move_dir.length() > 0.1:
			_change_state(State.SPRINT)
		elif move_dir.length() > 0.1:
			_change_state(State.WALK)
		else:
			_change_state(State.IDLE)

func _change_state(new_state: State) -> void:
	if state == new_state: return
	emit_signal("state_changed", state, new_state)
	state = new_state

# ─── MOVEMENT APPLICATION ─────────────────────────────────────────────────────
func _apply_movement(delta: float) -> void:
	match state:
		State.IDLE:
			_apply_ground_friction(delta)
			_apply_gravity(delta)
		State.WALK:
			_apply_ground_move(delta, walk_speed)
			_apply_gravity(delta)
			_rotate_to_movement(delta)
		State.SPRINT:
			_apply_ground_move(delta, sprint_speed)
			_apply_gravity(delta)
			_rotate_to_movement(delta)
		State.CROUCH:
			_apply_ground_friction(delta)
			_apply_gravity(delta)
		State.CROUCH_WALK:
			_apply_ground_move(delta, crouch_speed)
			_apply_gravity(delta)
			_rotate_to_movement(delta)
		State.JUMP, State.DOUBLE_JUMP, State.FALL:
			_apply_air_move(delta)
			_apply_gravity(delta)
			_rotate_to_movement(delta)
		State.DASH:
			velocity = dash_direction * dash_speed
		State.WALL_SLIDE:
			_apply_wall_slide(delta)
		State.WALL_GRAB:
			_apply_wall_grab(delta)
		State.WALL_CLIMB:
			_apply_wall_climb(delta)
		State.SWIM_SURFACE:
			_apply_swim_surface(delta)
		State.SWIM_UNDERWATER:
			_apply_swim_underwater(delta)
		State.DIVE:
			_apply_dive(delta)
		State.GLIDE:
			_apply_glide(delta)
		State.FLY:
			_apply_fly(delta)
		State.LADDER:
			_apply_ladder(delta)
		State.LEDGE_GRAB:
			_apply_ledge_grab(delta)

# ─── GROUND ───────────────────────────────────────────────────────────────────
func _apply_ground_move(delta: float, speed: float) -> void:
	var target = move_dir * speed
	velocity.x = move_toward(velocity.x, target.x, acceleration * delta)
	velocity.z = move_toward(velocity.z, target.z, acceleration * delta)

func _apply_ground_friction(delta: float) -> void:
	velocity.x = move_toward(velocity.x, 0.0, friction * delta)
	velocity.z = move_toward(velocity.z, 0.0, friction * delta)

func _apply_gravity(delta: float) -> void:
	if not is_on_floor():
		var grav_mult = fall_gravity_multiplier if velocity.y < 0.0 else 1.0
		velocity.y -= gravity * grav_mult * delta
		velocity.y = max(velocity.y, max_fall_speed)
	else:
		velocity.y = -0.1

func _rotate_to_movement(delta: float) -> void:
	if move_dir.length() < 0.1: return
	if not mesh_root: return
	var target_angle = atan2(move_dir.x, move_dir.z)
	var current_angle = mesh_root.rotation.y
	mesh_root.rotation.y = lerp_angle(current_angle, target_angle, rotate_speed * delta)

# ─── AIR ──────────────────────────────────────────────────────────────────────
func _apply_air_move(delta: float) -> void:
	var target = move_dir * sprint_speed
	velocity.x = move_toward(velocity.x, target.x, air_acceleration * delta)
	velocity.z = move_toward(velocity.z, target.z, air_acceleration * delta)

# ─── JUMP ─────────────────────────────────────────────────────────────────────
func _handle_jump_input() -> void:
	jump_buffer_timer = jump_buffer_time

	if state == State.WALL_SLIDE or state == State.WALL_GRAB:
		_do_wall_jump()
		return
	if state == State.LADDER:
		velocity.y = jump_force * 0.8
		is_on_ladder = false
		return
	if is_on_floor() or coyote_timer > 0.0:
		_do_jump(jump_force)
		coyote_timer = 0.0
		return
	if jumps_remaining > 0 and abilities["double_jump"]:
		_do_double_jump()
		return

func _do_jump(force: float) -> void:
	velocity.y = force
	jumps_remaining = max_jumps - 1
	emit_signal("ability_used", "jump")

func _do_double_jump() -> void:
	velocity.y = double_jump_force
	jumps_remaining -= 1
	_change_state(State.DOUBLE_JUMP)
	emit_signal("ability_used", "double_jump")

func _handle_jump_release() -> void:
	if velocity.y > 0.0:
		velocity.y *= jump_cut_multiplier

func _post_move_checks() -> void:
	if is_on_floor():
		jumps_remaining = max_jumps
		is_coyote_active = false
		coyote_timer = coyote_time
	else:
		if prev_state == State.IDLE or prev_state == State.WALK or prev_state == State.SPRINT:
			if coyote_timer <= 0.0 and not is_coyote_active:
				coyote_timer = coyote_time
				is_coyote_active = true

# ─── DASH ─────────────────────────────────────────────────────────────────────
func _handle_dash_input() -> void:
	if not abilities["dash"]: return
	if not is_on_floor() and not air_dash_enabled: return
	if not is_on_floor() and air_dash_used: return

	var dir = move_dir if move_dir.length() > 0.1 else -global_transform.basis.z
	dir.y = 0.0
	dash_direction = dir.normalized()
	dash_timer = dash_duration
	dash_cooldown_timer = dash_cooldown
	is_dashing = true
	if not is_on_floor():
		air_dash_used = true
	velocity.y = 0.0
	emit_signal("ability_used", "dash")

# ─── WALL ─────────────────────────────────────────────────────────────────────
func _check_wall_contact() -> bool:
	if not wall_detector: return false
	return wall_detector.is_colliding()

func _get_wall_normal() -> Vector3:
	if wall_detector and wall_detector.is_colliding():
		return wall_detector.get_collision_normal()
	return Vector3.ZERO

func _apply_wall_slide(delta: float) -> void:
	wall_normal = _get_wall_normal()
	velocity.x = move_toward(velocity.x, 0.0, air_friction * delta)
	velocity.z = move_toward(velocity.z, 0.0, air_friction * delta)
	if velocity.y < -wall_slide_speed:
		velocity.y = move_toward(velocity.y, -wall_slide_speed, gravity * delta)

func _apply_wall_grab(delta: float) -> void:
	if not abilities["wall_grab"]: return
	wall_normal = _get_wall_normal()
	wall_grab_stamina_current -= delta
	if wall_grab_stamina_current <= 0.0:
		_change_state(State.WALL_SLIDE)
		return
	velocity = Vector3.ZERO
	# Wall climb if ability unlocked
	if abilities["wall_climb"] and Input.is_action_pressed("move_forward"):
		_change_state(State.WALL_CLIMB)

func _apply_wall_climb(delta: float) -> void:
	wall_grab_stamina_current -= delta * 1.5
	if wall_grab_stamina_current <= 0.0:
		_change_state(State.FALL)
		return
	velocity.y = wall_climb_speed
	velocity.x = move_toward(velocity.x, 0.0, air_friction * delta)
	velocity.z = move_toward(velocity.z, 0.0, air_friction * delta)

func _do_wall_jump() -> void:
	wall_normal = _get_wall_normal()
	var jump_dir = wall_normal
	jump_dir.y = 0.0
	jump_dir = jump_dir.normalized()
	velocity.x = jump_dir.x * wall_jump_push
	velocity.z = jump_dir.z * wall_jump_push
	velocity.y = wall_jump_force.y
	jumps_remaining = max_jumps - 1
	wall_grab_stamina_current = wall_grab_stamina
	_change_state(State.JUMP)
	emit_signal("ability_used", "wall_jump")

# ─── SWIM / DIVE ──────────────────────────────────────────────────────────────
func _on_enter_water(body: Node3D) -> void:
	if body != self: return
	is_at_surface = true
	breath_current = breath_max
	jumps_remaining = max_jumps

func _on_exit_water(body: Node3D) -> void:
	if body != self: return
	is_underwater = false
	is_at_surface = false

func _apply_swim_surface(delta: float) -> void:
	var target = move_dir * swim_speed
	velocity.x = move_toward(velocity.x, target.x, swim_acceleration * delta)
	velocity.z = move_toward(velocity.z, target.z, swim_acceleration * delta)
	velocity.y = move_toward(velocity.y, 0.0, buoyancy_force * delta)
	# Dive input
	if Input.is_action_pressed("crouch") and abilities["dive"]:
		is_underwater = true
		is_at_surface = false
		_change_state(State.DIVE)

func _apply_swim_underwater(delta: float) -> void:
	var target_h = move_dir * swim_speed
	velocity.x = move_toward(velocity.x, target_h.x, swim_acceleration * delta)
	velocity.z = move_toward(velocity.z, target_h.z, swim_acceleration * delta)
	if Input.is_action_pressed("jump"):
		velocity.y = move_toward(velocity.y, swim_speed, swim_acceleration * delta)
	elif Input.is_action_pressed("crouch"):
		velocity.y = move_toward(velocity.y, -dive_speed, dive_acceleration * delta)
	else:
		velocity.y = move_toward(velocity.y, 0.0, water_drag * delta)

func _apply_dive(delta: float) -> void:
	velocity.y = move_toward(velocity.y, -dive_speed, dive_acceleration * delta)
	var target_h = move_dir * swim_speed * 0.6
	velocity.x = move_toward(velocity.x, target_h.x, swim_acceleration * delta)
	velocity.z = move_toward(velocity.z, target_h.z, swim_acceleration * delta)

# ─── CLIMB / LEDGE ────────────────────────────────────────────────────────────
func _on_enter_ladder(body: Node3D) -> void:
	if body != self: return
	is_on_ladder = true

func _on_exit_ladder(body: Node3D) -> void:
	if body != self: return
	is_on_ladder = false

func _apply_ladder(delta: float) -> void:
	velocity.x = 0.0
	velocity.z = 0.0
	velocity.y = -input_vec.y * ladder_speed
	if Input.is_action_pressed("jump"):
		is_on_ladder = false
		velocity.y = jump_force * 0.6

func _handle_ledge_state(delta: float) -> void:
	_change_state(State.LEDGE_GRAB)
	if ledge_pull_timer > 0.0:
		# Lerp player to ledge top
		global_position = global_position.lerp(ledge_target_pos, (1.0 - ledge_pull_timer / ledge_pull_duration))
		velocity = Vector3.ZERO
	else:
		ledge_grab_active = false

func _apply_ledge_grab(_delta: float) -> void:
	velocity = Vector3.ZERO

func try_grab_ledge(ledge_pos: Vector3) -> void:
	if not abilities["climb"]: return
	ledge_grab_active = true
	ledge_pull_timer = ledge_pull_duration
	ledge_target_pos = ledge_pos
	emit_signal("ability_used", "ledge_grab")

# ─── GLIDE ────────────────────────────────────────────────────────────────────
func _start_glide() -> void:
	if not abilities["glide"]: return
	glide_active = true
	emit_signal("ability_used", "glide")

func _apply_glide(delta: float) -> void:
	var target_h = move_dir * sprint_speed * glide_horizontal_boost
	velocity.x = move_toward(velocity.x, target_h.x, air_acceleration * delta)
	velocity.z = move_toward(velocity.z, target_h.z, air_acceleration * delta)
	if velocity.y < glide_fall_speed:
		velocity.y = move_toward(velocity.y, glide_fall_speed, gravity * 0.3 * delta)

# ─── FLY ──────────────────────────────────────────────────────────────────────
func _toggle_fly() -> void:
	if not abilities["fly"]: return
	is_flying = !is_flying
	if is_flying:
		fly_stamina_current = fly_stamina
		emit_signal("ability_used", "fly")

func _apply_fly(delta: float) -> void:
	fly_stamina_current -= delta
	if fly_stamina_current <= 0.0:
		is_flying = false
		_change_state(State.FALL)
		return
	var target = move_dir * fly_speed
	if Input.is_action_pressed("jump") and hover_enabled:
		target.y = fly_speed * 0.6
	elif Input.is_action_pressed("crouch"):
		target.y = -fly_speed * 0.6
	else:
		target.y = 0.0
	velocity = velocity.lerp(target, fly_acceleration * delta)

# ─── VEHICLE ──────────────────────────────────────────────────────────────────
func _try_enter_vehicle() -> void:
	if not abilities["drive"]: return
	if not vehicle_detector: return
	var bodies = vehicle_detector.get_overlapping_bodies()
	for body in bodies:
		if body.is_in_group("vehicle") and body.global_position.distance_to(global_position) < vehicle_enter_radius:
			_enter_vehicle(body)
			return

func _enter_vehicle(vehicle: Node3D) -> void:
	in_vehicle = true
	current_vehicle = vehicle
	visible = false
	if vehicle.has_method("set_driver"):
		vehicle.set_driver(self)
	emit_signal("entered_vehicle", vehicle)
	emit_signal("ability_used", "drive")

func exit_vehicle() -> void:
	if not in_vehicle: return
	in_vehicle = false
	if current_vehicle and current_vehicle.has_method("remove_driver"):
		current_vehicle.remove_driver()
	global_position = current_vehicle.global_position + Vector3(0, 1.5, 2.0)
	current_vehicle = null
	visible = true
	emit_signal("exited_vehicle", null)

# ─── ABILITIES (Metroid-style unlock) ─────────────────────────────────────────
func unlock_ability(ability_name: String) -> void:
	if abilities.has(ability_name):
		abilities[ability_name] = true
		print("[NOMADZ] Ability unlocked: ", ability_name)

func lock_ability(ability_name: String) -> void:
	if abilities.has(ability_name):
		abilities[ability_name] = false

func has_ability(ability_name: String) -> bool:
	return abilities.get(ability_name, false)

# ─── ANIMATION ────────────────────────────────────────────────────────────────
func _update_animation() -> void:
	if not animation_tree: return
	var anim_state = animation_tree.get("parameters/playback")
	if not anim_state: return
	match state:
		State.IDLE: anim_state.travel("idle")
		State.WALK: anim_state.travel("walk")
		State.SPRINT: anim_state.travel("sprint")
		State.CROUCH: anim_state.travel("crouch")
		State.CROUCH_WALK: anim_state.travel("crouch_walk")
		State.JUMP: anim_state.travel("jump_rise")
		State.DOUBLE_JUMP: anim_state.travel("double_jump")
		State.FALL: anim_state.travel("fall")
		State.DASH: anim_state.travel("dash")
		State.WALL_SLIDE: anim_state.travel("wall_slide")
		State.WALL_GRAB: anim_state.travel("wall_grab")
		State.WALL_CLIMB: anim_state.travel("wall_climb")
		State.SWIM_SURFACE: anim_state.travel("swim_surface")
		State.SWIM_UNDERWATER: anim_state.travel("swim_underwater")
		State.DIVE: anim_state.travel("dive")
		State.LEDGE_GRAB: anim_state.travel("ledge_grab")
		State.LADDER: anim_state.travel("climb")
		State.GLIDE: anim_state.travel("glide")
		State.FLY: anim_state.travel("fly")
		State.DRIVE: anim_state.travel("idle")

# ─── DEV / PLAYER MODE TOGGLE ─────────────────────────────────────────────────
var dev_mode: bool = false

func toggle_dev_mode() -> void:
	dev_mode = !dev_mode
	if dev_mode:
		unlock_ability("fly")
		is_flying = true
		print("[NOMADZ] DEV MODE ON — God flight enabled")
	else:
		is_flying = false
		print("[NOMADZ] PLAYER MODE — abilities locked to progression")
