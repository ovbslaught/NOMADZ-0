extends CharacterBody3D
## Pilotable NOMADZ Deep-Sea Submersible
## Parked at Ocean View shoreline; dive straight to -60 m Chesapeake Impact Crater.
## Supports drop-in custom .glb via custom_model_path, spotlights, and sonar pulse.

@export var custom_model_path: String = ""
@export var piloted: bool = false
@export var thrust_speed: float = 20.0
@export var boost_mult: float = 1.9
@export var dive_speed: float = 14.0
@export var yaw_speed: float = 1.65

var _pilot_player: Node3D = null
var _near_player: Node3D = null
var _cam: Camera3D = null
var _prompt_lbl: Label3D = null
var _prop: Node3D = null
var _hull: Node3D = null
var _sonar_cool: float = 0.0

func _ready() -> void:
	_build_visuals()
	_ensure_collider()
	_ensure_camera()
	_ensure_board_zone()
	var dock := Node3D.new()
	dock.name = "DockPoint"
	dock.position = Vector3(3.8, 1.4, 0.0)
	add_child(dock)

func _build_visuals() -> void:
	_hull = Node3D.new()
	_hull.name = "SubHull"
	add_child(_hull)

	if not custom_model_path.is_empty():
		var loaded := _load_glb(custom_model_path)
		if loaded != null:
			_hull.add_child(loaded)
			return

	var yellow := StandardMaterial3D.new()
	yellow.albedo_color = Color(0.96, 0.72, 0.10)
	yellow.metallic = 0.45
	yellow.roughness = 0.28
	var titanium := StandardMaterial3D.new()
	titanium.albedo_color = Color(0.14, 0.17, 0.22)
	titanium.metallic = 0.85
	titanium.roughness = 0.35
	var glass := StandardMaterial3D.new()
	glass.albedo_color = Color(0.15, 0.92, 1.0, 0.55)
	glass.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	glass.emission_enabled = true
	glass.emission = Color(0.1, 0.85, 1.0)
	glass.emission_energy_multiplier = 1.2

	var body := MeshInstance3D.new()
	var cap := CapsuleMesh.new(); cap.radius = 1.15; cap.height = 5.4
	cap.material = yellow; body.mesh = cap
	body.rotation_degrees.x = 90.0
	_hull.add_child(body)

	var nose := MeshInstance3D.new()
	var sp := SphereMesh.new(); sp.radius = 0.95; sp.height = 1.9
	sp.material = glass; nose.mesh = sp
	nose.position = Vector3(0, 0.08, -2.1)
	_hull.add_child(nose)

	var tower := MeshInstance3D.new()
	var bm := BoxMesh.new(); bm.size = Vector3(0.75, 1.15, 1.55)
	bm.material = titanium; tower.mesh = bm
	tower.position = Vector3(0, 1.15, -0.3)
	_hull.add_child(tower)

	for sx in [-1.2, 1.2]:
		var fin := MeshInstance3D.new()
		var fm := BoxMesh.new(); fm.size = Vector3(1.1, 0.14, 0.75)
		fm.material = titanium; fin.mesh = fm
		fin.position = Vector3(sx, 0.0, 0.6)
		_hull.add_child(fin)
		var spot := SpotLight3D.new()
		spot.light_color = Color(0.55, 0.95, 1.0)
		spot.light_energy = 3.5
		spot.spot_range = 85.0
		spot.spot_angle = 36.0
		spot.position = Vector3(sx * 0.5, -0.1, -2.4)
		_hull.add_child(spot)

	_prop = Node3D.new()
	_prop.position = Vector3(0, 0, 2.85)
	for i in 3:
		var blade := MeshInstance3D.new()
		var blm := BoxMesh.new(); blm.size = Vector3(0.16, 1.25, 0.06)
		blm.material = titanium; blade.mesh = blm
		blade.rotation_degrees.z = float(i) * 60.0
		_prop.add_child(blade)
	_hull.add_child(_prop)

func _load_glb(rp: String) -> Node3D:
	if ResourceLoader.exists(rp):
		var ps := ResourceLoader.load(rp) as PackedScene
		if ps: return ps.instantiate() as Node3D
	var ap := ProjectSettings.globalize_path(rp)
	if FileAccess.file_exists(ap):
		var doc := GLTFDocument.new(); var st := GLTFState.new()
		if doc.append_from_file(ap, st) == OK:
			return doc.generate_scene(st) as Node3D
	return null

func _ensure_collider() -> void:
	var cs := CollisionShape3D.new()
	var bx := BoxShape3D.new(); bx.size = Vector3(2.4, 2.2, 5.4)
	cs.shape = bx
	add_child(cs)

func _ensure_camera() -> void:
	_cam = Camera3D.new()
	_cam.name = "SubCamera"
	_cam.position = Vector3(0.0, 2.8, 8.8)
	_cam.rotation_degrees = Vector3(-12.0, 0.0, 0.0)
	_cam.far = 10000.0
	add_child(_cam)

func _ensure_board_zone() -> void:
	var z := Area3D.new(); z.name = "BoardZone"
	var cs := CollisionShape3D.new(); var sp := SphereShape3D.new(); sp.radius = 8.5
	cs.shape = sp; z.add_child(cs)
	z.body_entered.connect(func(b: Node3D) -> void:
		if b.is_in_group(&"player") or b.name == "Player":
			_near_player = b
			_update_prompt())
	z.body_exited.connect(func(b: Node3D) -> void:
		if b == _near_player:
			_near_player = null
			_update_prompt())
	add_child(z)
	_prompt_lbl = Label3D.new()
	_prompt_lbl.position = Vector3(0, 2.7, 0)
	_prompt_lbl.pixel_size = 0.011
	_prompt_lbl.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	_prompt_lbl.modulate = Color(0.2, 0.95, 1.0)
	_prompt_lbl.text = "[E / T / L1] PILOT SUBMERSIBLE"
	add_child(_prompt_lbl)

func _update_prompt() -> void:
	var t := _pilot_player if piloted else _near_player
	if t == null: return
	var hud := t.get_node_or_null("ActionHUD")
	if hud and hud.has_method("set_prompt"):
		if piloted:
			hud.call("set_prompt", "[E/T/L1] EXIT SUB  |  [SPACE/A] SURFACE  |  [CTRL/C] DIVE  |  [Q/LT] SONAR  (DEPTH %.1fm)" % maxf(0.0, -global_position.y))
		elif _near_player != null:
			hud.call("set_prompt", "[E / T / L1] PILOT SUBMERSIBLE")
		else:
			hud.call("set_prompt", "")

func enter_sub(player_node: Node3D) -> bool:
	if piloted or player_node == null: return false
	_pilot_player = player_node
	piloted = true
	if player_node.has_method("set_piloting_ship"):
		player_node.call("set_piloting_ship", true, self)
	if _cam: _cam.current = true
	if _prompt_lbl: _prompt_lbl.visible = false
	_update_prompt()
	return true

func exit_sub() -> bool:
	if not piloted: return false
	piloted = false
	velocity = Vector3.ZERO
	if _cam: _cam.current = false
	if _pilot_player != null:
		if _pilot_player.has_method("set_piloting_ship"):
			_pilot_player.call("set_piloting_ship", false, self)
		var hud := _pilot_player.get_node_or_null("ActionHUD")
		if hud and hud.has_method("set_prompt"): hud.call("set_prompt", "")
	_pilot_player = null
	if _prompt_lbl: _prompt_lbl.visible = true
	return true

func _unhandled_input(event: InputEvent) -> void:
	var pressed := false
	if InputMap.has_action("interact") and event.is_action_pressed("interact"):
		pressed = true
	elif event is InputEventKey and (event as InputEventKey).pressed and not (event as InputEventKey).echo and (event as InputEventKey).physical_keycode in [KEY_E, KEY_T]:
		pressed = true
	if not pressed: return
	if piloted:
		exit_sub()
		get_viewport().set_input_as_handled()
	elif _near_player != null:
		enter_sub(_near_player)
		get_viewport().set_input_as_handled()

func _sonar_ping() -> void:
	if _sonar_cool > 0.0 or get_tree().current_scene == null:
		return
	_sonar_cool = 1.1
	var mi := MeshInstance3D.new()
	var sm := SphereMesh.new(); sm.radius = 0.5; sm.height = 1.0
	var mat := StandardMaterial3D.new(); mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	mat.albedo_color = Color(0.15, 0.95, 1.0, 0.45); mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	sm.material = mat; mi.mesh = sm
	get_tree().current_scene.add_child(mi); mi.global_position = global_position
	var tw := mi.create_tween()
	tw.tween_property(mi, "scale", Vector3.ONE * 160.0, 1.2)
	tw.parallel().tween_property(mat, "albedo_color:a", 0.0, 1.2)
	tw.tween_callback(mi.queue_free)

func _physics_process(delta: float) -> void:
	_sonar_cool = maxf(0.0, _sonar_cool - delta)
	if not piloted:
		var sc := get_tree().current_scene
		var pl := sc.get_node_or_null("Player") as Node3D if sc else null
		if pl and pl.global_position.distance_to(global_position) <= 9.0:
			_near_player = pl
			_update_prompt()
		elif _near_player != null and _near_player.global_position.distance_to(global_position) > 10.5:
			var prev := _near_player; _near_player = null
			var hud := prev.get_node_or_null("ActionHUD")
			if hud and hud.has_method("set_prompt"): hud.call("set_prompt", "")
		return

	if _pilot_player:
		_pilot_player.global_position = global_position
	var throttle := -Input.get_joy_axis(0, JOY_AXIS_LEFT_Y)
	var steer := -Input.get_joy_axis(0, JOY_AXIS_LEFT_X)
	if Input.is_key_pressed(KEY_W): throttle += 1.0
	if Input.is_key_pressed(KEY_S): throttle -= 1.0
	if Input.is_key_pressed(KEY_A): steer += 1.0
	if Input.is_key_pressed(KEY_D): steer -= 1.0
	throttle = clampf(throttle, -1.0, 1.0); steer = clampf(steer, -1.0, 1.0)
	if absf(throttle) < 0.08: throttle = 0.0
	if absf(steer) < 0.08: steer = 0.0
	var lift := 0.0
	if Input.is_joy_button_pressed(0, JOY_BUTTON_A) or Input.is_key_pressed(KEY_SPACE): lift += 1.0
	if Input.is_joy_button_pressed(0, JOY_BUTTON_X) or Input.is_key_pressed(KEY_C) or Input.is_key_pressed(KEY_CTRL): lift -= 1.0
	var boost := boost_mult if (Input.is_joy_button_pressed(0, JOY_BUTTON_RIGHT_SHOULDER) or Input.is_key_pressed(KEY_SHIFT)) else 1.0
	if Input.is_action_pressed("gear_cannon") or Input.is_key_pressed(KEY_Q):
		_sonar_ping()

	rotation.y += steer * yaw_speed * delta
	if _hull:
		_hull.rotation.z = lerpf(_hull.rotation.z, steer * 0.25, 5.0 * delta)
		_hull.rotation.x = lerpf(_hull.rotation.x, lift * 0.25, 5.0 * delta)
	if _prop:
		_prop.rotate_z(delta * (6.0 + absf(throttle) * 24.0 * boost))
	var fwd := -global_transform.basis.z; fwd.y = 0.0
	var target := fwd.normalized() * throttle * thrust_speed * boost
	target.y = lift * dive_speed
	velocity = velocity.lerp(target, minf(1.0, 4.0 * delta))
	# Keep submersible underwater or skimming surface (y <= 0.4)
	if global_position.y > 0.4 and velocity.y > 0.0:
		velocity.y = 0.0
	move_and_slide()
	_update_prompt()
