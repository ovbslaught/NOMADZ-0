extends CharacterBody3D
## Original NOMADZ ship, built from primitives Dec 14 2026. No imported mesh.
## Drop in anywhere: origin is on the ground under the hull, nose is -Z.
## piloted=false by default so it parks while a character walks around it.
## Set piloted=true to fly: left stick Y throttle, left stick X steer,
## joy 0 / Space up, joy 1 / C down, joy 5 / Shift boost. Keys W/S/A/D too.
@export var piloted := false
@export var thrust_speed := 18.0
@export var vertical_speed := 9.0
@export var yaw_speed := 1.1
var debug_throttle := 0.0
var debug_lift := 0.0

func _physics_process(delta: float) -> void:
	if not piloted:
		return
	var throttle := debug_throttle - Input.get_joy_axis(0, JOY_AXIS_LEFT_Y)
	var steer := -Input.get_joy_axis(0, JOY_AXIS_LEFT_X)
	if Input.is_key_pressed(KEY_W): throttle += 1.0
	if Input.is_key_pressed(KEY_S): throttle -= 1.0
	if Input.is_key_pressed(KEY_A): steer += 1.0
	if Input.is_key_pressed(KEY_D): steer -= 1.0
	throttle = clampf(throttle, -1.0, 1.0)
	steer = clampf(steer, -1.0, 1.0)
	if absf(throttle) < 0.08: throttle = 0.0
	if absf(steer) < 0.08: steer = 0.0
	var lift := debug_lift
	if Input.is_joy_button_pressed(0, JOY_BUTTON_A) or Input.is_key_pressed(KEY_SPACE): lift += 1.0
	if Input.is_joy_button_pressed(0, JOY_BUTTON_B) or Input.is_key_pressed(KEY_C): lift -= 1.0
	var boost := 1.9 if Input.is_joy_button_pressed(0, JOY_BUTTON_RIGHT_SHOULDER) or Input.is_key_pressed(KEY_SHIFT) else 1.0
	rotation.y += steer * yaw_speed * delta
	var hull := get_node_or_null("Hull") as Node3D
	if hull:
		hull.rotation.z = lerpf(hull.rotation.z, steer * 0.35, 5.0 * delta)
		hull.rotation.x = lerpf(hull.rotation.x, -throttle * 0.08, 5.0 * delta)
	var forward := -global_transform.basis.z
	forward.y = 0.0
	var target := forward.normalized() * throttle * thrust_speed * boost
	target.y = lift * vertical_speed
	velocity = velocity.lerp(target, clampf(3.5 * delta, 0.0, 1.0))
	move_and_slide()
