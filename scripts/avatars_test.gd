extends Node3D
## NOMADZ avatars in-game, first pass (2026-12-10). Runtime spawner only:
## 9 vertex-painted rigged GLBs (106 joints, idle+run_fwd, no textures) +
## pixelated likeness cards from Brett's ACTUAL avatar pictures.
## Sift has no picture on file - skipped, not invented.
## WASD move, arrows turn, R = run, I = idle, M = menu/help overlay.
const AvatarSkin := preload("res://scripts/avatar_skin.gd")
# Node dead centre. [file, label, card_width_m, scale]
const ROSTER := [
	["ash", "ASH", 0.70, 0.88], ["nova", "NOVA", 0.60, 0.90],
	["spiff", "SPIFF", 0.62, 1.0], ["nora", "NORA", 0.42, 1.0],
	["node", "NODE", 0.55, 1.0], ["fritz", "FRITZ", 0.56, 1.0],
	["sol_x", "SOL_X", 0.40, 1.0], ["widget", "WIDGET", 0.52, 0.85],
	["stinky-cheeks", "STINKY CHEEKS", 0.60, 0.72],
]
var _cam: Camera3D
var _skins: Array = []
var _help: Label

func _ready() -> void:
	var we := WorldEnvironment.new()
	var env := Environment.new()
	env.background_mode = Environment.BG_COLOR
	env.background_color = Color(0.015, 0.015, 0.04)
	env.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	env.ambient_light_color = Color(0.45, 0.5, 0.7)
	env.ambient_light_energy = 0.8
	we.environment = env
	add_child(we)
	var sun := DirectionalLight3D.new()
	sun.rotation_degrees = Vector3(-38.0, 160.0, 0.0)
	sun.light_energy = 1.2
	sun.shadow_enabled = false
	add_child(sun)
	var ground := MeshInstance3D.new()
	var plane := PlaneMesh.new()
	plane.size = Vector2(30.0, 16.0)
	var gm := StandardMaterial3D.new()
	gm.albedo_color = Color(0.05, 0.05, 0.09)
	plane.material = gm
	ground.mesh = plane
	add_child(ground)
	for i in ROSTER.size():
		var r: Array = ROSTER[i]
		var s = AvatarSkin.new()
		s.name = String(r[1]).replace(" ", "_")
		s.model_path = "res://assets/avatars/%s.glb" % r[0]
		s.card_path = "res://assets/avatars/%s_card.png" % r[0]
		s.character_height_m = 1.75
		s.card_width_m = float(r[2])
		s.position = Vector3((float(i) - 4.0) * 1.45, 0.0, 0.0)
		s.scale = Vector3.ONE * float(r[3])
		add_child(s)
		_skins.append(s)
		var lab := Label3D.new()
		lab.text = String(r[1])
		lab.billboard = BaseMaterial3D.BILLBOARD_ENABLED
		lab.no_depth_test = true
		lab.pixel_size = 0.004
		lab.modulate = Color(0.2, 0.95, 1.0)
		lab.position = Vector3(s.position.x, 2.05, 0.0)
		add_child(lab)
	_cam = Camera3D.new()
	_cam.fov = 70.0
	_cam.far = 100.0
	add_child(_cam)
	_cam.position = Vector3(0.0, 1.7, -8.5)
	_cam.look_at(Vector3(0.0, 1.05, 0.0), Vector3.UP)
	_cam.current = true
	var layer := CanvasLayer.new()
	add_child(layer)
	_help = Label.new()
	_help.text = "NOMADZ AVATARS - Node centre\nWASD move  Arrows turn  R run  I idle  M hide this\nWalk round them: card fades by the side, vertex mesh carries the back.\nSift: no picture on file yet."
	_help.position = Vector2(18.0, 14.0)
	_help.add_theme_color_override("font_color", Color(0.2, 0.95, 1.0))
	layer.add_child(_help)

func _unhandled_input(event: InputEvent) -> void:
	if event is InputEventKey and event.pressed and not event.echo:
		match (event as InputEventKey).keycode:
			KEY_M: _help.visible = not _help.visible
			KEY_R:
				for s in _skins: s.play_clip("run_fwd")
			KEY_I:
				for s in _skins: s.play_clip("idle")

func _process(delta: float) -> void:
	if _cam == null: return
	var v := Vector3.ZERO
	if Input.is_key_pressed(KEY_W): v -= _cam.global_transform.basis.z
	if Input.is_key_pressed(KEY_S): v += _cam.global_transform.basis.z
	if Input.is_key_pressed(KEY_A): v -= _cam.global_transform.basis.x
	if Input.is_key_pressed(KEY_D): v += _cam.global_transform.basis.x
	v.y = 0.0
	if v.length() > 0.01: _cam.position += v.normalized() * 3.2 * delta
	if Input.is_key_pressed(KEY_LEFT): _cam.rotate_y(1.4 * delta)
	if Input.is_key_pressed(KEY_RIGHT): _cam.rotate_y(-1.4 * delta)
	if Input.is_key_pressed(KEY_UP): _cam.position.y += 1.6 * delta
	if Input.is_key_pressed(KEY_DOWN): _cam.position.y = maxf(0.5, _cam.position.y - 1.6 * delta)
