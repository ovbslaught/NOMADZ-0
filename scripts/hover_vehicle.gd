@tool
extends CharacterBody3D
# Original light hover vehicle (2026-12-10). Shift is a 4-wheeler car
# simulator, so hover bikes/boards get this spring-hover body instead:
# raycast ground spring + damping, steering that scales with speed,
# lateral grip (drift when handbrake), banking visual. No addon needed.
# W/S or left stick Y = throttle, A/D or stick X = steer,
# Shift/RT = boost, Space = handbrake/drift.
@export var hover_height := 1.1
@export var max_speed := 22.0
@export var acceleration := 18.0
@export var turn_rate := 1.7
@export var grip := 7.0
var test_throttle := 0.0
var _visual: Node3D

func _ready() -> void:
	for c in get_children():
		c.free()
	var cs := CollisionShape3D.new()
	var shape := BoxShape3D.new()
	shape.size = Vector3(0.7, 0.5, 2.0)
	cs.shape = shape
	add_child(cs)
	_visual = Node3D.new()
	_visual.name = "Visual"
	add_child(_visual)
	_box(Vector3(0.42, 0.24, 1.9), Vector3(0, 0.1, 0), Color(0.16, 0.17, 0.20), 0.0)
	_box(Vector3(0.36, 0.14, 0.8), Vector3(0, 0.28, 0.35), Color(0.08, 0.08, 0.10), 0.0)
	_box(Vector3(0.34, 0.3, 0.5), Vector3(0, 0.18, -0.95), Color(0.16, 0.17, 0.20), 0.0)
	_box(Vector3(0.62, 0.05, 0.05), Vector3(0, 0.48, -0.55), Color(0.16, 0.17, 0.20), 0.0)
	for z in [-0.95, 0.95]:
		var mi := MeshInstance3D.new()
		var t := TorusMesh.new()
		t.inner_radius = 0.24
		t.outer_radius = 0.32
		mi.mesh = t
		mi.material_override = _mat(Color(0.1, 0.8, 1.0), 2.4)
		mi.position = Vector3(0, -0.15, z)
		mi.rotation_degrees = Vector3(90, 0, 0)
		_visual.add_child(mi)

func _mat(c: Color, glow: float) -> StandardMaterial3D:
	var m := StandardMaterial3D.new()
	m.albedo_color = c
	m.roughness = 0.5
	if glow > 0.0:
		m.emission_enabled = true
		m.emission = c
		m.emission_energy_multiplier = glow
	return m

func _box(size: Vector3, pos: Vector3, c: Color, glow: float) -> void:
	var mi := MeshInstance3D.new()
	var b := BoxMesh.new()
	b.size = size
	mi.mesh = b
	mi.material_override = _mat(c, glow)
	mi.position = pos
	_visual.add_child(mi)

func _physics_process(delta: float) -> void:
	if Engine.is_editor_hint():
		return
	var throttle := test_throttle
	var steer := 0.0
	if throttle == 0.0:
		throttle = (1.0 if Input.is_physical_key_pressed(KEY_W) else 0.0) \
			- (1.0 if Input.is_physical_key_pressed(KEY_S) else 0.0) \
			- Input.get_joy_axis(0, JOY_AXIS_LEFT_Y)
		steer = (1.0 if Input.is_physical_key_pressed(KEY_A) else 0.0) \
			- (1.0 if Input.is_physical_key_pressed(KEY_D) else 0.0) \
			- Input.get_joy_axis(0, JOY_AXIS_LEFT_X)
	throttle = clampf(throttle, -1.0, 1.0)
	steer = clampf(steer, -1.0, 1.0)
	var boost := 1.6 if Input.is_physical_key_pressed(KEY_SHIFT) else 1.0
	var forward := -global_transform.basis.z
	forward.y = 0.0
	forward = forward.normalized()
	var right := global_transform.basis.x
	right.y = 0.0
	right = right.normalized()
	var speed_fwd := velocity.dot(forward)
	rotate_y(steer * turn_rate * delta * clampf(absf(speed_fwd) / 6.0, 0.25, 1.0) * signf(speed_fwd if absf(speed_fwd) > 0.5 else throttle if throttle != 0.0 else 1.0))
	velocity += forward * throttle * acceleration * boost * delta
	# Lateral grip: bleed sideways velocity; Space loosens it into a drift.
	var g := 1.2 if Input.is_physical_key_pressed(KEY_SPACE) else grip
	velocity -= right * velocity.dot(right) * clampf(g * delta, 0.0, 1.0)
	# Drag + cap on the flat plane.
	var flat := Vector3(velocity.x, 0, velocity.z)
	flat = flat.move_toward(Vector3.ZERO, 2.5 * delta) if throttle == 0.0 else flat
	if flat.length() > max_speed * boost:
		flat = flat.normalized() * max_speed * boost
	velocity.x = flat.x
	velocity.z = flat.z
	# Hover spring over whatever is below.
	var query := PhysicsRayQueryParameters3D.create(global_position + Vector3.UP * 1.0, global_position + Vector3.DOWN * 8.0)
	query.exclude = [get_rid()]
	var hit := get_world_3d().direct_space_state.intersect_ray(query)
	if hit:
		var target_y: float = (hit.position as Vector3).y + hover_height
		velocity.y += ((target_y - global_position.y) * 30.0 - velocity.y * 6.0) * delta
	else:
		velocity.y -= 18.0 * delta
	move_and_slide()
	if is_instance_valid(_visual):
		_visual.rotation.z = lerpf(_visual.rotation.z, -steer * 0.35, delta * 6.0)
		_visual.position.y = sin(Time.get_ticks_msec() / 300.0) * 0.04
