extends CharacterBody3D
## NOMADZ vehicles — original meshes, board.gd flight numbers (Slice 8).
## Kinds: silver_board, pink_hoverboard, hover_bike, submersible, spaceship, rover
## Pad: left stick thrust/steer, joy0 up, joy1 down, joy5 boost, joy2 enter/exit.
## side_scroll=true locks z=0 (3D model in 2D space); false = free 3D yaw.
@export var kind := "silver_board"
@export var side_scroll := false
@export var piloted := false
# board.gd numbers
var thrust_speed := 14.0
var reverse_speed := 6.0
var vertical_speed := 10.0
var yaw_speed := 1.8
var accel := 6.0
var boost_mult := 1.8
var test_active := false
var t_throttle := 0.0
var t_steer := 0.0
var t_lift := 0.0
var t_boost := false
var _bank := 0.0
var mesh_root: Node3D
var rider: Node3D
var _prev_enter := false

const SPEEDS := {
	"silver_board": [14.0, 6.0, 10.0, 1.8], "pink_hoverboard": [12.0, 6.0, 7.0, 2.2],
	"hover_bike": [18.0, 6.0, 6.0, 1.4], "submersible": [7.0, 4.0, 4.0, 0.9],
	"spaceship": [18.0, 6.0, 8.0, 0.7], "rover": [10.0, 5.0, 0.0, 1.2]}

func _ready() -> void:
	var s: Array = SPEEDS.get(kind, SPEEDS["silver_board"])
	thrust_speed = s[0]; reverse_speed = s[1]; vertical_speed = s[2]; yaw_speed = s[3]
	mesh_root = Node3D.new(); mesh_root.name = "Mesh"; add_child(mesh_root)
	match kind:
		"silver_board": _board(Color(0.85,0.88,0.92), Color(0.1,0.8,0.9), 0.7, 2.4)
		"pink_hoverboard": _board(Color(0.95,0.25,0.65), Color(0.2,0.9,0.8), 0.38, 1.0)
		"hover_bike": _bike()
		"submersible": _sub()
		"spaceship": _ship()
		"rover": _rover()
	if kind in ["silver_board", "pink_hoverboard", "hover_bike"]:
		_add_cooper()
	var col := CollisionShape3D.new()
	var shape := BoxShape3D.new()
	shape.size = Vector3(2.2, 2.0, 9.2) if kind == "spaceship" else Vector3(1.2, 1.4, 2.6)
	col.shape = shape; col.position.y = 0.8; add_child(col)
	var seat := Marker3D.new(); seat.name = "PilotSeat"; seat.position.y = 1.0; add_child(seat)
	var dock := Marker3D.new(); dock.name = "DockPoint"; dock.position = Vector3(2, 0, 0); add_child(dock)
	if side_scroll:
		rotation.y = -PI / 2.0

func enter() -> void: piloted = true
func exit() -> void: piloted = false; velocity *= 0.3

func _physics_process(delta: float) -> void:
	var enter_now := Input.is_joy_button_pressed(0, JOY_BUTTON_X) or Input.is_key_pressed(KEY_F)
	if enter_now and not _prev_enter and not test_active:
		piloted = not piloted
	_prev_enter = enter_now
	if not piloted:
		if kind == "rover" and not is_on_floor():
			velocity.y -= 20.0 * delta; move_and_slide()
		return
	var throttle := t_throttle; var steer := t_steer; var lift := t_lift; var boosting := t_boost
	if not test_active:
		throttle = -Input.get_joy_axis(0, JOY_AXIS_LEFT_Y)
		steer = -Input.get_joy_axis(0, JOY_AXIS_LEFT_X)
		if Input.is_key_pressed(KEY_W): throttle = 1.0
		if Input.is_key_pressed(KEY_S): throttle = -1.0
		if Input.is_key_pressed(KEY_A): steer = 1.0
		if Input.is_key_pressed(KEY_D): steer = -1.0
		lift = (1.0 if Input.is_joy_button_pressed(0, JOY_BUTTON_A) or Input.is_key_pressed(KEY_SPACE) else 0.0) \
			- (1.0 if Input.is_joy_button_pressed(0, JOY_BUTTON_B) or Input.is_key_pressed(KEY_C) else 0.0)
		boosting = Input.is_joy_button_pressed(0, JOY_BUTTON_RIGHT_SHOULDER) or Input.is_key_pressed(KEY_SHIFT)
	if absf(throttle) < 0.12: throttle = 0.0
	if absf(steer) < 0.12: steer = 0.0
	var speed := thrust_speed * (boost_mult if boosting else 1.0)
	var target := Vector3.ZERO
	if side_scroll:
		target.x = throttle * (speed if throttle >= 0.0 else reverse_speed)
		target.y = lift * vertical_speed
		rotation.y = -PI / 2.0 if throttle >= 0.0 else PI / 2.0
	else:
		rotation.y += steer * yaw_speed * delta
		var fwd := -global_transform.basis.z
		target += fwd * throttle * (speed if throttle >= 0.0 else reverse_speed)
		target.y = lift * vertical_speed * (boost_mult if boosting else 1.0)
	_bank = lerpf(_bank, steer * 0.45, 8.0 * delta)
	mesh_root.rotation.z = _bank
	mesh_root.rotation.x = lerpf(mesh_root.rotation.x, -throttle * 0.18, 8.0 * delta)
	if kind == "rover":
		target.y = velocity.y - 20.0 * delta if not is_on_floor() else -1.0
	velocity = velocity.lerp(target, clampf(accel * delta, 0.0, 1.0))
	if kind == "rover": velocity.y = target.y
	move_and_slide()
	if side_scroll: global_position.z = 0.0
	if kind == "submersible": global_position.y = minf(global_position.y, -2.0)

func _mat(c: Color, metal := 0.6, emis := 0.0) -> StandardMaterial3D:
	var m := StandardMaterial3D.new(); m.albedo_color = c; m.metallic = metal; m.roughness = 0.35
	if c.a < 1.0: m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	if emis > 0.0:
		m.emission_enabled = true; m.emission = c; m.emission_energy_multiplier = emis
	return m

func _box(p: Vector3, s: Vector3, c: Color, r := Vector3.ZERO, e := 0.0) -> void:
	var mi := MeshInstance3D.new(); var b := BoxMesh.new(); b.size = s
	b.material = _mat(c, 0.6, e); mi.mesh = b; mi.position = p; mi.rotation = r; mesh_root.add_child(mi)

func _sph(p: Vector3, rad: float, c: Color, sc := Vector3.ONE, e := 0.0) -> void:
	var mi := MeshInstance3D.new(); var s := SphereMesh.new(); s.radius = rad; s.height = rad * 2.0
	s.material = _mat(c, 0.5, e); mi.mesh = s; mi.position = p; mi.scale = sc; mesh_root.add_child(mi)

func _cyl(p: Vector3, rad: float, h: float, c: Color, r := Vector3.ZERO, e := 0.0) -> void:
	var mi := MeshInstance3D.new(); var s := CylinderMesh.new()
	s.top_radius = rad; s.bottom_radius = rad; s.height = h
	s.material = _mat(c, 0.6, e); mi.mesh = s; mi.position = p; mi.rotation = r; mesh_root.add_child(mi)

func _torus(p: Vector3, inner: float, outer: float, c: Color) -> void:
	var mi := MeshInstance3D.new(); var s := TorusMesh.new()
	s.inner_radius = inner; s.outer_radius = outer; s.material = _mat(c, 0.6, 1.2)
	mi.mesh = s; mi.position = p; mi.rotation.x = PI / 2.0; mesh_root.add_child(mi)

const GREY := Color(0.16, 0.17, 0.2)
const SILVER := Color(0.75, 0.78, 0.82)
const ORANGE := Color(1.0, 0.45, 0.05)
const CYAN := Color(0.1, 0.8, 0.9)

func _board(deck: Color, glow: Color, w: float, l: float) -> void:
	_box(Vector3(0, 0, 0), Vector3(w, 0.08, l), deck)
	_box(Vector3(0, 0.06, 0.1), Vector3(w * 0.8, 0.03, l * 0.8), GREY)
	_box(Vector3(0, 0.12, -l / 2.0), Vector3(w * 0.7, 0.06, 0.4), deck, Vector3(-0.5, 0, 0))
	_box(Vector3(0, 0.08, 0), Vector3(0.1, 0.02, l * 0.7), ORANGE, Vector3.ZERO, 0.8)
	for x in [-w / 2.0, w / 2.0]:
		_box(Vector3(x, -0.03, 0), Vector3(0.05, 0.05, l * 0.9), glow, Vector3.ZERO, 2.0)
	for z in [-l * 0.35, l * 0.35]:
		_cyl(Vector3(0, -0.1, z), w * 0.32, 0.08, glow, Vector3.ZERO, 1.5)

func _bike() -> void:
	_box(Vector3(0, 0.55, 0), Vector3(0.35, 0.35, 1.9), GREY)
	_box(Vector3(0, 0.75, -0.6), Vector3(0.3, 0.25, 0.7), SILVER, Vector3(-0.25, 0, 0))
	_box(Vector3(0, 0.85, 0.35), Vector3(0.4, 0.12, 0.8), Color(0.05,0.05,0.07))
	_box(Vector3(0, 0.6, 0), Vector3(0.38, 0.1, 1.2), ORANGE, Vector3.ZERO, 0.6)
	_cyl(Vector3(0, 1.05, -0.75), 0.03, 0.7, SILVER, Vector3(0, 0, PI / 2.0))
	_cyl(Vector3(0, 0.85, -0.75), 0.04, 0.5, SILVER, Vector3(0.4, 0, 0))
	_torus(Vector3(0, 0.35, -1.0), 0.28, 0.38, CYAN)
	_torus(Vector3(0, 0.35, 1.0), 0.28, 0.38, CYAN)
	_sph(Vector3(0, 0.7, -1.05), 0.1, Color(1,0.9,0.5), Vector3.ONE, 2.5)

func _sub() -> void:
	_sph(Vector3(0, 0.9, -0.4), 0.85, Color(0.4, 0.8, 0.9, 0.35))
	_box(Vector3(0, 0.5, 0.6), Vector3(1.3, 0.8, 1.8), ORANGE)
	_box(Vector3(0, 1.0, 0.8), Vector3(0.8, 0.4, 1.0), GREY)
	for x in [-0.9, 0.9]:
		_cyl(Vector3(x, 0.5, 0.9), 0.28, 1.2, SILVER, Vector3(PI / 2.0, 0, 0))
		_box(Vector3(x * 0.8, 0.3, -0.9), Vector3(0.12, 0.12, 0.9), SILVER, Vector3(0, x * 0.3, 0))
		_sph(Vector3(x * 0.6, 1.2, -1.0), 0.12, Color(1,0.95,0.7), Vector3.ONE, 3.0)
	_box(Vector3(0, 0.05, 0.3), Vector3(1.4, 0.1, 2.0), GREY)

func _ship() -> void:
	# VM copy of original NOMADZ hauler dims; PC res://player/spaceship_nomadz.tscn is canon
	_box(Vector3(0, 1.6, 0.5), Vector3(2.2, 2.1, 7.0), GREY)
	_box(Vector3(0, 1.4, -3.8), Vector3(1.4, 1.2, 2.2), SILVER, Vector3(0.15, 0, 0))
	_sph(Vector3(0, 2.2, -3.2), 0.7, Color(0.1,0.5,0.7,0.7), Vector3(1, 0.6, 1.4))
	_box(Vector3(0, 2.9, 1.0), Vector3(0.3, 0.5, 5.0), SILVER)
	_box(Vector3(0, 1.7, 0), Vector3(2.3, 0.3, 4.0), ORANGE, Vector3.ZERO, 0.5)
	for x in [-2.6, 2.6]:
		_cyl(Vector3(x, 1.3, 1.2), 0.55, 4.6, SILVER, Vector3(PI / 2.0, 0, 0))
		_sph(Vector3(x, 1.3, 3.6), 0.45, CYAN, Vector3.ONE, 2.5)
		_box(Vector3(x * 0.65, 1.5, 0.8), Vector3(1.6, 0.12, 2.0), GREY)
	_box(Vector3(0, 3.2, 3.6), Vector3(0.15, 1.4, 1.2), ORANGE)
	for p in [Vector3(0,0.4,-3), Vector3(-1.4,0.4,2.5), Vector3(1.4,0.4,2.5)]:
		_cyl(p, 0.08, 0.9, SILVER)

func _rover() -> void:
	_box(Vector3(0, 0.7, 0), Vector3(1.6, 0.5, 3.0), GREY)
	_box(Vector3(0, 1.25, -0.3), Vector3(1.4, 0.7, 1.6), SILVER)
	_box(Vector3(0, 1.3, -1.15), Vector3(1.2, 0.5, 0.1), Color(0.1,0.5,0.7,0.8), Vector3(-0.3,0,0))
	_box(Vector3(0, 0.75, 0), Vector3(1.65, 0.15, 2.0), ORANGE, Vector3.ZERO, 0.5)
	for x in [-0.9, 0.9]:
		for z in [-1.2, 0.0, 1.2]:
			_cyl(Vector3(x, 0.42, z), 0.42, 0.3, Color(0.05,0.05,0.06), Vector3(0, 0, PI / 2.0))
	_sph(Vector3(-0.5, 0.8, -1.55), 0.1, Color(1,0.9,0.5), Vector3.ONE, 2.5)
	_sph(Vector3(0.5, 0.8, -1.55), 0.1, Color(1,0.9,0.5), Vector3.ONE, 2.5)

func _add_cooper() -> void:
	var ps: PackedScene = load("res://cooper.glb")
	if ps == null: return
	rider = ps.instantiate(); rider.name = "CooperRider"; add_child(rider)
	var aabb := AABB(); var first := true
	for mi in rider.find_children("*", "MeshInstance3D", true, false):
		var a: AABB = mi.global_transform * mi.get_aabb()
		aabb = a if first else aabb.merge(a); first = false
	if aabb.size.y > 0.01:
		var k := 1.8 / aabb.size.y
		rider.scale = Vector3.ONE * k
		rider.position.y = (0.1 if kind != "hover_bike" else 0.35) - aabb.position.y * k
	print("RIDER ", kind, " aabb=", aabb.size)
