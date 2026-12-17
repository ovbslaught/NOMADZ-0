extends CharacterBody3D
## Pilotable NOMADZ Ship — wraps Brett's real BlendKit spacecraft mesh,
## adds proximity boarding / exit with strict player possession lock, smooth
## flight (Norfolk -> Arcade Island -> Low Orbit -> Deep Space), and plasma cannons.

const PROJECTILE := preload("res://scripts/vulture_logic/energy_projectile.gd")

@export var piloted := false
@export var thrust_speed := 42.0
@export var boost_mult := 2.6
@export var vertical_speed := 24.0
@export var yaw_speed := 1.45

var debug_throttle := 0.0
var debug_lift := 0.0

var _pilot_player: Node3D = null
var _near_player: Node3D = null
var _ship_cam: Camera3D = null
var _prompt_lbl: Label3D = null
var _gun_cool := 0.0
var _real_mesh: Node3D = null

func _ready() -> void:
	_attach_real_spacecraft_mesh()
	_ensure_camera()
	_ensure_board_zone()
	if _ship_cam:
		_ship_cam.current = piloted

func _attach_real_spacecraft_mesh() -> void:
	var hull := get_node_or_null("Hull") as Node3D
	if hull == null:
		hull = Node3D.new()
		hull.name = "Hull"
		add_child(hull)
	var mesh_node := _load_first_spacecraft([
		"res://assets/vehicles/BattleSpaceship.obj",
	])
	if mesh_node == null:
		return
	# Hide primitive placeholder cylinders/boxes while keeping Hull pivot
	for c in hull.get_children():
		if c is Node3D and c.name != "NomadzMark":
			(c as Node3D).visible = false
	mesh_node.name = "BlendKitCraft"
	hull.add_child(mesh_node)
	_real_mesh = mesh_node

	# Normalize length/scale to ~11.5 m long resting slightly above y=0
	mesh_node.force_update_transform()
	var inv := mesh_node.global_transform.affine_inverse()
	var box := AABB()
	var first := true
	for n in mesh_node.find_children("*", "MeshInstance3D", true, false):
		var mi := n as MeshInstance3D
		if mi and mi.mesh:
			var b := (inv * mi.global_transform) * mi.get_aabb()
			box = b if first else box.merge(b)
			first = false
	if not first:
		var max_span := maxf(box.size.x, maxf(box.size.y, box.size.z))
		if max_span > 0.01:
			var s := clampf(11.5 / max_span, 0.05, 50.0)
			mesh_node.scale = Vector3.ONE * s
			mesh_node.position.y = -box.position.y * s + 0.35

func _load_first_spacecraft(paths: Array) -> Node3D:
	for p in paths:
		var rp := String(p)
		if ResourceLoader.exists(rp):
			var res := ResourceLoader.load(rp)
			if res is PackedScene:
				return (res as PackedScene).instantiate() as Node3D
			if res is Mesh:
				var mi := MeshInstance3D.new()
				mi.mesh = res as Mesh
				return mi
		var ap := ProjectSettings.globalize_path(rp)
		if FileAccess.file_exists(ap):
			var doc := GLTFDocument.new()
			var st := GLTFState.new()
			if doc.append_from_file(ap, st) == OK:
				return doc.generate_scene(st) as Node3D
	return null

func _ensure_camera() -> void:
	_ship_cam = get_node_or_null("ShipCamera") as Camera3D
	if _ship_cam == null:
		_ship_cam = Camera3D.new()
		_ship_cam.name = "ShipCamera"
		_ship_cam.position = Vector3(0.0, 4.8, 15.0)
		_ship_cam.rotation_degrees = Vector3(-11.0, 0.0, 0.0)
		_ship_cam.far = 18000.0
		add_child(_ship_cam)

func _ensure_board_zone() -> void:
	if get_node_or_null("BoardZone") == null:
		var zone := Area3D.new()
		zone.name = "BoardZone"
		var cs := CollisionShape3D.new()
		var sp := SphereShape3D.new()
		sp.radius = 10.5
		cs.shape = sp
		zone.add_child(cs)
		zone.body_entered.connect(func(b: Node3D) -> void:
			if b.is_in_group(&"player") or b.name == "Player":
				_near_player = b
				_update_hud_prompt())
		zone.body_exited.connect(func(b: Node3D) -> void:
			if b == _near_player:
				_near_player = null
				_update_hud_prompt())
		add_child(zone)
	_prompt_lbl = get_node_or_null("BoardPrompt") as Label3D
	if _prompt_lbl == null:
		_prompt_lbl = Label3D.new()
		_prompt_lbl.name = "BoardPrompt"
		_prompt_lbl.position = Vector3(0.0, 4.2, 0.0)
		_prompt_lbl.pixel_size = 0.012
		_prompt_lbl.billboard = BaseMaterial3D.BILLBOARD_ENABLED
		_prompt_lbl.modulate = Color(1.0, 0.72, 0.15)
		_prompt_lbl.text = "[E / T / L1] PILOT NOMADZ SHIP"
		add_child(_prompt_lbl)

func _update_hud_prompt() -> void:
	var target := _pilot_player if piloted else _near_player
	if target == null:
		return
	var hud := target.get_node_or_null("ActionHUD")
	if hud and hud.has_method("set_prompt"):
		if piloted:
			hud.call("set_prompt", "[E / T / L1] EXIT SHIP   |   [SHIFT/B] BOOST   |   [Q/LT] PLASMA CANNONS")
		elif _near_player != null:
			hud.call("set_prompt", "[E / T / L1] BOARD NOMADZ SHIP")
		else:
			hud.call("set_prompt", "")

func toggle_pilot(player_node: Node3D) -> bool:
	if not piloted:
		return enter_ship(player_node)
	return exit_ship()

func enter_ship(player_node: Node3D) -> bool:
	if piloted or player_node == null:
		return false
	_pilot_player = player_node
	piloted = true
	if player_node.has_method("set_piloting_ship"):
		player_node.call("set_piloting_ship", true, self)
	if _ship_cam:
		_ship_cam.current = true
	if _prompt_lbl:
		_prompt_lbl.visible = false
	_update_hud_prompt()
	return true

func exit_ship() -> bool:
	if not piloted:
		return false
	piloted = false
	velocity = Vector3.ZERO
	if _ship_cam:
		_ship_cam.current = false
	if _pilot_player != null:
		if _pilot_player.has_method("set_piloting_ship"):
			_pilot_player.call("set_piloting_ship", false, self)
		var hud := _pilot_player.get_node_or_null("ActionHUD")
		if hud and hud.has_method("set_prompt"):
			hud.call("set_prompt", "")
	_pilot_player = null
	if _prompt_lbl:
		_prompt_lbl.visible = true
	return true

func _unhandled_input(event: InputEvent) -> void:
	var pressed := false
	if InputMap.has_action("interact") and event.is_action_pressed("interact"):
		pressed = true
	elif event is InputEventKey and (event as InputEventKey).pressed and not (event as InputEventKey).echo and (event as InputEventKey).physical_keycode in [KEY_E, KEY_T]:
		pressed = true
	if not pressed:
		return
	if piloted:
		exit_ship()
		get_viewport().set_input_as_handled()
	elif _near_player != null:
		enter_ship(_near_player)
		get_viewport().set_input_as_handled()

func _fire_ship_cannons() -> void:
	if _gun_cool > 0.0 or get_tree().current_scene == null:
		return
	_gun_cool = 0.22
	var fwd := -global_transform.basis.z.normalized()
	for sx in [-2.0, 2.0]:
		var p: Area3D = PROJECTILE.new()
		p.setup(fwd, 120.0, 40.0, self, Color(1.0, 0.55, 0.15))
		get_tree().current_scene.add_child(p)
		p.global_position = global_position + global_transform.basis.x * sx + Vector3(0, 1.4, 0) + fwd * 5.2

func _physics_process(delta: float) -> void:
	_gun_cool = maxf(0.0, _gun_cool - delta)
	if not piloted:
		if _near_player == null:
			var sc := get_tree().current_scene
			var pl := sc.get_node_or_null("Player") as Node3D if sc else null
			if pl and pl.global_position.distance_to(global_position) <= 10.5:
				_near_player = pl
				_update_hud_prompt()
		elif _near_player.global_position.distance_to(global_position) > 11.5:
			var prev := _near_player
			_near_player = null
			var hud := prev.get_node_or_null("ActionHUD")
			if hud and hud.has_method("set_prompt"):
				hud.call("set_prompt", "")
		return

	if _pilot_player != null:
		_pilot_player.global_position = global_position + Vector3(0, 1.5, 0)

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
	if Input.is_joy_button_pressed(0, JOY_BUTTON_B) or Input.is_key_pressed(KEY_C) or Input.is_key_pressed(KEY_CTRL): lift -= 1.0

	var boost := boost_mult if (Input.is_joy_button_pressed(0, JOY_BUTTON_RIGHT_SHOULDER) or Input.is_key_pressed(KEY_SHIFT)) else 1.0
	if Input.is_action_pressed("gear_cannon") or Input.is_key_pressed(KEY_Q):
		_fire_ship_cannons()

	rotation.y += steer * yaw_speed * delta
	var hull := get_node_or_null("Hull") as Node3D
	if hull:
		hull.rotation.z = lerpf(hull.rotation.z, steer * 0.35, 5.0 * delta)
		hull.rotation.x = lerpf(hull.rotation.x, -throttle * 0.12 + lift * 0.15, 5.0 * delta)

	var forward := -global_transform.basis.z
	forward.y = 0.0
	var target := forward.normalized() * throttle * thrust_speed * boost
	target.y = lift * vertical_speed * (1.4 if boost > 1.0 else 1.0)
	velocity = velocity.lerp(target, clampf(4.2 * delta, 0.0, 1.0))
	move_and_slide()
