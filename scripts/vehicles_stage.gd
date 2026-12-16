extends Node3D
var kinds := ["silver_board", "pink_hoverboard", "hover_bike", "submersible", "spaceship", "rover"]
var vehicles := {}

func _ready() -> void:
	var sun := DirectionalLight3D.new(); sun.rotation_degrees = Vector3(-50, -35, 0); add_child(sun)
	var we := WorldEnvironment.new(); var env := Environment.new()
	env.background_mode = Environment.BG_COLOR; env.background_color = Color(0.03, 0.04, 0.1)
	env.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR; env.ambient_light_color = Color(0.5,0.55,0.7); env.ambient_light_energy = 0.7
	we.environment = env; add_child(we)
	# ground + water slab
	for spec in [[Vector3(0,-0.25,0), Vector3(300,0.5,120), Color(0.12,0.14,0.18)],
			[Vector3(60,-1.5,0), Vector3(80,0.2,60), Color(0.05,0.3,0.5,0.7)]]:
		var body := StaticBody3D.new(); var mi := MeshInstance3D.new(); var b := BoxMesh.new()
		b.size = spec[1]; var m := StandardMaterial3D.new(); m.albedo_color = spec[2]
		if spec[2].a < 1.0: m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
		b.material = m; mi.mesh = b; body.add_child(mi)
		var col := CollisionShape3D.new(); var sh := BoxShape3D.new(); sh.size = spec[1]; col.shape = sh
		if spec[2].a >= 1.0: body.add_child(col)
		body.position = spec[0]; add_child(body)
	var cam := Camera3D.new(); cam.name = "Camera3D"
	cam.position = Vector3(14, 7, 18); cam.look_at_from_position(cam.position, Vector3(2, 1.5, 0))
	add_child(cam)
	var xs := [-10.0, -6.0, -2.0, 3.0, 10.0, 18.0]
	for i in kinds.size():
		var ps: PackedScene = load("res://player/vehicle_%s.tscn" % kinds[i])
		var v = ps.instantiate()
		v.position = Vector3(xs[i], -6.0 if kinds[i] == "submersible" else 1.2, 0)
		if kinds[i] == "rover": v.position.y = 0.2
		if kinds[i] == "spaceship": v.position.y = 0.2
		add_child(v); vehicles[kinds[i]] = v
	if "--autotest" in OS.get_cmdline_user_args():
		_autotest()
	elif "--shot" in OS.get_cmdline_user_args():
		var px := [-8.0,-5.5,-3.0,0.5,6.0,11.0]
		for i in kinds.size():
			vehicles[kinds[i]].position = Vector3(px[i], 1.0, 0)
			vehicles[kinds[i]].rotation.y = 0.6
		cam.position = Vector3(1, 4.5, -16); cam.look_at_from_position(cam.position, Vector3(1,1.2,0))
		await get_tree().create_timer(0.6).timeout
		var img := get_viewport().get_texture().get_image()
		img.save_png("res://vehicles_shot.png"); print("SHOT saved"); get_tree().quit()

func _drive(v, secs: float, th: float, lift := 0.0, steer := 0.0, boost := false) -> void:
	v.test_active = true; v.t_throttle = th; v.t_lift = lift; v.t_steer = steer; v.t_boost = boost
	await get_tree().create_timer(secs).timeout
	v.t_throttle = 0.0; v.t_lift = 0.0; v.t_steer = 0.0; v.t_boost = false

func _autotest() -> void:
	await get_tree().physics_frame
	var ok := true
	for k in kinds:
		var v = vehicles[k]
		v.enter()
		var start: Vector3 = v.global_position
		var lift := -0.5 if k == "submersible" else (0.6 if k != "rover" else 0.0)
		await _drive(v, 2.0, 1.0, lift, 0.3 if k != "rover" else 0.0, k == "silver_board")
		var moved: float = start.distance_to(v.global_position)
		var speed: float = v.velocity.length()
		v.exit()
		var passed: bool = moved > 5.0 and not v.piloted
		ok = ok and passed
		print("VEHICLE ", k, " moved=", snappedf(moved,0.01), " pos=", v.global_position,
			" rider=", v.has_node("CooperRider"), " seat=", v.has_node("PilotSeat"), " pass=", passed)
	# side-scroll check on silver board
	var b = vehicles["silver_board"]
	b.side_scroll = true; b.global_position = Vector3(0, 3, 0); b.velocity = Vector3.ZERO; b.enter()
	await _drive(b, 1.5, 1.0, 0.3)
	print("SIDESCROLL x=", snappedf(b.global_position.x,0.01), " z=", b.global_position.z,
		" pass=", b.global_position.x > 8.0 and absf(b.global_position.z) < 0.01)
	ok = ok and b.global_position.x > 8.0 and absf(b.global_position.z) < 0.01
	print("AUTOTEST ", "PASS" if ok else "FAIL")
	get_tree().quit(0 if ok else 1)
