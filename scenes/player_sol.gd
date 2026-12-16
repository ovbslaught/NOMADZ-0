extends CharacterBody3D
# SOL — minimal playable-proof controller (Dec 3, 2026).
# Keyboard (WASD/arrows via the built-in ui_* actions) + left-stick
# joypad. Gravity, floor movement, jump on ui_accept (Space/Enter/pad A).
# Headless autotest: with env NOMADZ_AUTOTEST=1 the script presses
# ui_right through the REAL input path for 60 physics frames, prints
# start/end positions, then quits — that print is the movement proof.

const SPEED := 5.0
const JUMP_VELOCITY := 4.5

var _autotest := false
var _frames := 0
var _start_pos := Vector3.ZERO
var _guide_move: GUIDEAction
var _guide_context: GUIDEMappingContext


func _ready() -> void:
	_start_pos = global_position
	_autotest = OS.get_environment("NOMADZ_AUTOTEST") == "1"
	print("SOL_PLAYER ready pos=", _start_pos, " autotest=", _autotest)
	_setup_guide_controller()
	Input.joy_connection_changed.connect(_on_joy_connection_changed)
	print("SOL_CONTROLLER connected=", Input.get_connected_joypads(), " names=", Input.get_connected_joypads().map(func(id): return Input.get_joy_name(id)))


func _on_joy_connection_changed(device: int, connected: bool) -> void:
	print("SOL_CONTROLLER device=", device, " connected=", connected, " name=", Input.get_joy_name(device) if connected else "")


# GUIDE controller: Brett's existing res://actions_move.tres (AXIS_2D) and
# the enabled GUIDE autoload. The flattened example contexts point at missing
# guide_examples actions, so the context is assembled here from that real
# action instead of enabling a broken .tres. joy_index -1 = any pad.
func _setup_guide_controller() -> void:
	_guide_move = load("res://actions_move.tres") as GUIDEAction
	if _guide_move == null or GUIDE == null:
		push_warning("SOL_CONTROLLER GUIDE unavailable; InputMap still active")
		return
	var joy := GUIDEInputJoyAxis2D.new()
	joy.x = JOY_AXIS_LEFT_X
	joy.y = JOY_AXIS_LEFT_Y
	joy.joy_index = -1
	var input_mapping := GUIDEInputMapping.new()
	input_mapping.input = joy
	var action_mapping := GUIDEActionMapping.new()
	action_mapping.action = _guide_move
	action_mapping.input_mappings = [input_mapping]
	_guide_context = GUIDEMappingContext.new()
	_guide_context.display_name = "NOMADZ Controller"
	_guide_context.mappings = [action_mapping]
	GUIDE.enable_mapping_context(_guide_context)
	print("SOL_CONTROLLER GUIDE context enabled, any joypad")


func _physics_process(delta: float) -> void:
	if not is_on_floor():
		velocity += get_gravity() * delta

	if _autotest:
		_frames += 1
		if _frames == 10:
			Input.action_press("ui_right")
			print("SOL_AUTOTEST press ui_right pos=", global_position)
		elif _frames == 70:
			Input.action_release("ui_right")
			print("SOL_AUTOTEST release ui_right pos=", global_position)
		elif _frames == 90:
			print("SOL_AUTOTEST result start=", _start_pos,
				" end=", global_position,
				" dx=", snapped(global_position.x - _start_pos.x, 0.01))
			get_tree().quit()

	# InputMap move_* already carries WASD/arrows + left stick + D-pad on
	# device -1 (any pad); ui_* kept for the autotest, GUIDE for the stick.
	var input_dir := Input.get_vector("move_left", "move_right", "move_forward", "move_back")
	var ui_dir := Input.get_vector("ui_left", "ui_right", "ui_up", "ui_down")
	if ui_dir.length() > input_dir.length():
		input_dir = ui_dir
	if _guide_move != null and _guide_move.value_axis_2d.length() > 0.2 and _guide_move.value_axis_2d.length() > input_dir.length():
		input_dir = _guide_move.value_axis_2d
	var direction := (transform.basis * Vector3(input_dir.x, 0.0, input_dir.y)).normalized()
	if direction:
		var speed := SPEED * (1.7 if Input.is_action_pressed("sprint") else 1.0)
		velocity.x = direction.x * speed
		velocity.z = direction.z * speed
	else:
		velocity.x = move_toward(velocity.x, 0.0, SPEED)
		velocity.z = move_toward(velocity.z, 0.0, SPEED)

	if (Input.is_action_just_pressed("jump") or Input.is_action_just_pressed("ui_accept")) and is_on_floor():
		velocity.y = JUMP_VELOCITY

	move_and_slide()
