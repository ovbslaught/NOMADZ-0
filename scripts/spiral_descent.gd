extends Node2D
## SPIRAL DESCENT - original 2.5D Metroidvania start (Dec 14 2026)
## Under Arcade Island: big cylinder spiraling down, parallax curve,
## false dig path floods from the ocean. Brett's own pixel art
## (NOMADZ_PIXEL_ART_25D_SUITE CC0 art + hub textures). No franchise assets.
## Controls: stick/dpad move, A jump, X dig. Keys: A/D, Space, F.

const SPEED := 340.0
const JUMP := -720.0
const GRAV := 1600.0

var player: CharacterBody2D
var psprite: Sprite2D
var cam: Camera2D
var hud: Label
var layers: Array = []       # [node, factor]
var enemy: Area2D
var enemy_t := 0.0
var coil: Area2D
var has_coil := false
var door: StaticBody2D
var door_open := false
var dig_blocks: Array = []   # [body, false_path]
var water: Polygon2D
var water_y := 1500.0
var flooding := false
var hp := 3
var spawn := Vector2(140, 420)
var test_input := 0.0
var test_jump := false
var testing := false
var frame := 0
var anim_t := 0.0

func tex(name: String) -> Texture2D:
	for p in ["res://" + name, "res://assets/textures/" + name, "res://stages/" + name]:
		if ResourceLoader.exists(p):
			return load(p)
		if FileAccess.file_exists(p):
			var im := Image.load_from_file(p)
			if im: return ImageTexture.create_from_image(im)
	return null

func spr(parent: Node, t: Texture2D, pos: Vector2, scl: Vector2, z := 0, mod := Color.WHITE) -> Sprite2D:
	var s := Sprite2D.new()
	s.texture = t; s.position = pos; s.scale = scl; s.z_index = z; s.modulate = mod
	s.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	parent.add_child(s)
	return s

func platform(x: float, y: float, w: float, t: Texture2D, h := 48.0) -> StaticBody2D:
	var b := StaticBody2D.new()
	b.position = Vector2(x, y)
	var c := CollisionShape2D.new()
	var r := RectangleShape2D.new(); r.size = Vector2(w, h); c.shape = r
	b.add_child(c)
	var n := int(ceil(w / 128.0))
	for i in n:
		spr(b, t, Vector2(-w / 2.0 + 64.0 + i * 128.0, 0), Vector2(1, h / 128.0), 0)
	add_child(b)
	return b

func _ready() -> void:
	testing = "--autotest" in OS.get_cmdline_user_args()
	var rock := tex("nomadz-hub-rock.png")
	var cyber := tex("nomadz-cyber-decay-tileset.png")
	var sky := tex("nomadz-skyline.png")
	var grass := tex("nomadz-hub-grass.png")
	var wood := tex("nomadz-hub-wood.png")
	RenderingServer.set_default_clear_color(Color(0.02, 0.03, 0.08))
	# Parallax: skyline far, cylinder wall mid (curving offset in _process), pillars near
	for spec in [[sky, 0.15, -30, Color(0.5, 0.6, 0.9), 4.0], [rock, 0.45, -20, Color(0.16, 0.18, 0.26), 3.0], [cyber, 0.7, -10, Color(0.22, 0.24, 0.34, 0.85), 2.0]]:
		var n := Node2D.new(); add_child(n)
		for i in 24:
			for j in 6:
				spr(n, spec[0], Vector2(i * 380 - 400, j * 360 - 100), Vector2(spec[4], spec[4]), spec[2], spec[3])
		layers.append([n, spec[1]])
	# Spiral descent: ledges wrapping down, alternating, dropping 130px a turn
	platform(400, 520, 900, grass)                      # island lip
	var y := 520.0
	var x := 900.0
	for i in 10:
		y += 135.0
		x += 330.0 if i % 2 == 0 else 180.0
		platform(x, y, 420.0 - (i % 3) * 60.0, rock if i % 2 == 0 else cyber)
	platform(x + 500, y + 140, 1100, rock)               # bottom chamber
	platform(150, y + 140, 300, wood)
	# Dig blocks: real shortcut + false path to the ocean
	for spec in [[Vector2(760, 455), false], [Vector2(x + 250, y + 75), true]]:
		var b := platform(spec[0].x, spec[0].y, 96, wood, 130)
		var l := Label.new(); l.text = "CRACKED\n[X] DIG"; l.position = Vector2(-40, -110)
		l.add_theme_color_override("font_color", Color(1, 0.7, 0.2)); b.add_child(l)
		dig_blocks.append([b, spec[1]])
	# Door gate at chamber end, coil on a high ledge
	door = platform(x + 950, y + 40, 60, cyber, 240)
	var dl := Label.new(); dl.text = "GRATE\nNEEDS COIL"; dl.position = Vector2(-45, -190)
	dl.add_theme_color_override("font_color", Color(0.2, 0.9, 1)); door.add_child(dl)
	coil = Area2D.new(); coil.position = Vector2(1560, 700)
	var cc := CollisionShape2D.new(); var cs := CircleShape2D.new(); cs.radius = 60; cc.shape = cs
	coil.add_child(cc)
	var cspr := spr(coil, tex("nomadz-aegis-probe-spritesheet.png"), Vector2.ZERO, Vector2(3, 3), 5)
	cspr.hframes = 6
	add_child(coil)
	coil.body_entered.connect(func(_b):
		has_coil = true; coil.queue_free(); _hud())
	# Droid enemy patrolling bottom chamber
	enemy = Area2D.new(); enemy.position = Vector2(x + 500, y + 70)
	var ec := CollisionShape2D.new(); var es := CircleShape2D.new(); es.radius = 44; ec.shape = es
	enemy.add_child(ec)
	var espr := spr(enemy, tex("nomadz-scifi-droid-spritesheet.png"), Vector2.ZERO, Vector2(3, 3), 5, Color(1, 0.55, 0.5))
	espr.hframes = 8
	add_child(enemy)
	enemy.body_entered.connect(func(_b): _hurt())
	# Water (flood)
	water = Polygon2D.new(); water.z_index = 8
	water.color = Color(0.05, 0.35, 0.65, 0.72)
	add_child(water)
	# Player: Brett's Sol sheet
	player = CharacterBody2D.new(); player.position = spawn
	var pc := CollisionShape2D.new(); var pr := RectangleShape2D.new()
	pr.size = Vector2(52, 120); pc.shape = pr; player.add_child(pc)
	psprite = spr(player, tex("nomadz-sol-cope-spritesheet.png"), Vector2(0, -6), Vector2(3.2, 3.2), 10)
	psprite.hframes = 8
	var light := PointLight2D.new()
	var g := Gradient.new(); g.colors = PackedColorArray([Color(1,0.85,0.6,0.9), Color(1,0.85,0.6,0)])
	var gt := GradientTexture2D.new(); gt.gradient = g; gt.fill = GradientTexture2D.FILL_RADIAL
	gt.width = 512; gt.height = 512; gt.fill_from = Vector2(0.5,0.5); gt.fill_to = Vector2(1,0.5)
	light.texture = gt; light.energy = 0.9; player.add_child(light)
	add_child(player)
	cam = Camera2D.new(); cam.position_smoothing_enabled = true
	cam.position_smoothing_speed = 6.0; player.add_child(cam); cam.make_current()
	var cl := CanvasLayer.new(); add_child(cl)
	hud = Label.new(); hud.position = Vector2(24, 16)
	hud.add_theme_font_size_override("font_size", 26)
	hud.add_theme_color_override("font_color", Color(0.75, 0.95, 1))
	cl.add_child(hud); _hud()
	var title := Label.new(); title.text = "SPIRAL DESCENT — under Arcade Island"
	title.position = Vector2(60, 380); title.add_theme_font_size_override("font_size", 34)
	title.add_theme_color_override("font_color", Color(1, 0.75, 0.3)); add_child(title)
	if testing: _autotest()
	elif "--shot" in OS.get_cmdline_user_args(): _shot()

func _hud() -> void:
	if hud: hud.text = "HP %d   COIL %s   %s" % [hp, "YES" if has_coil else "—", "FLOOD!" if flooding else "stick move · A jump · X dig"]

func _hurt() -> void:
	hp -= 1
	if hp <= 0:
		hp = 3; player.position = spawn; player.velocity = Vector2.ZERO
	else:
		player.velocity = Vector2(-sign(player.velocity.x + 0.01) * 380, -420)
	_hud()

func dig() -> bool:
	for d in dig_blocks:
		if is_instance_valid(d[0]) and player.position.distance_to(d[0].position) < 190.0:
			var false_path: bool = d[1]
			d[0].queue_free(); dig_blocks.erase(d)
			if false_path:
				flooding = true; water_y = player.position.y + 260.0
			_hud(); return true
	return false

func _physics_process(delta: float) -> void:
	frame += 1
	var axis := test_input
	if not testing:
		axis = Input.get_axis("ui_left", "ui_right")
		if abs(Input.get_joy_axis(0, JOY_AXIS_LEFT_X)) > 0.25: axis = Input.get_joy_axis(0, JOY_AXIS_LEFT_X)
		if Input.is_key_pressed(KEY_A): axis = -1
		if Input.is_key_pressed(KEY_D): axis = 1
	player.velocity.x = axis * SPEED
	player.velocity.y += GRAV * delta
	var jump := test_jump or (not testing and (Input.is_action_just_pressed("ui_accept") or Input.is_joy_button_pressed(0, JOY_BUTTON_A) or Input.is_key_pressed(KEY_SPACE)))
	if jump and player.is_on_floor(): player.velocity.y = JUMP
	test_jump = false
	if not testing and (Input.is_joy_button_pressed(0, JOY_BUTTON_X) or Input.is_key_pressed(KEY_F)): dig()
	player.move_and_slide()
	if abs(axis) > 0.1:
		psprite.flip_h = axis < 0
		anim_t += delta * 8.0; psprite.frame = int(anim_t) % 8
	# Cylinder curve: parallax bends with depth
	for l in layers:
		l[0].position = Vector2(player.position.x * (1.0 - l[1]) * 0.0 + sin(player.position.y / 700.0) * 120.0 * l[1], player.position.y * (1.0 - l[1]) * 0.35)
	enemy_t += delta
	if is_instance_valid(enemy): enemy.position.x += sin(enemy_t * 0.9) * 130.0 * delta
	if has_coil and not door_open and player.position.distance_to(door.position) < 220.0:
		door_open = true; door.queue_free(); _hud()
	if flooding:
		water_y -= 26.0 * delta
		water.polygon = PackedVector2Array([Vector2(-600, water_y), Vector2(7000, water_y + sin(frame * 0.08) * 8), Vector2(7000, water_y + 900), Vector2(-600, water_y + 900)])
		if player.position.y > water_y + 40: _hurt(); player.position.y = water_y - 160
	if player.position.y > 3200: player.position = spawn; player.velocity = Vector2.ZERO

func _shot() -> void:
	await get_tree().create_timer(0.6).timeout
	player.position = Vector2(1250, 760)
	await get_tree().create_timer(0.5).timeout
	get_viewport().get_texture().get_image().save_png(OS.get_cmdline_user_args()[-1])
	print("SHOT DONE"); get_tree().quit()

func _autotest() -> void:
	await get_tree().physics_frame
	var start := player.position
	for i in 30: await get_tree().physics_frame
	var floored := player.is_on_floor()
	test_input = 1.0
	for i in 70: await get_tree().physics_frame
	var moved := player.position.x - start.x
	test_input = 0.0
	for i in 20: await get_tree().physics_frame
	var y0 := player.position.y; test_jump = true; var min_y := y0
	for i in 50:
		await get_tree().physics_frame; min_y = min(min_y, player.position.y)
	var jumped := y0 - min_y
	# coil pickup
	player.position = coil.position; player.velocity = Vector2.ZERO
	for i in 12: await get_tree().physics_frame
	# real dig
	player.position = Vector2(660, 440); player.velocity = Vector2.ZERO
	await get_tree().physics_frame
	var dug := dig()
	# false dig floods
	var fb = dig_blocks[0][0]
	player.position = fb.position + Vector2(-120, -40); player.velocity = Vector2.ZERO
	await get_tree().physics_frame
	var false_dug := dig()
	var wy := water_y
	for i in 30: await get_tree().physics_frame
	# door opens with coil
	player.position = door.position + Vector2(-150, 0); player.velocity = Vector2.ZERO
	for i in 12: await get_tree().physics_frame
	var ok := floored and moved > 250 and jumped > 80 and has_coil and dug and false_dug and flooding and water_y < wy and door_open
	print("SPIRAL floored=%s moved_px=%.0f jump_px=%.0f coil=%s dig=%s false_dig=%s flooding=%s water_rose=%.0f door=%s enemy=%s" % [floored, moved, jumped, has_coil, dug, false_dug, flooding, wy - water_y, door_open, is_instance_valid(enemy)])
	print("SPIRAL-AUTOTEST " + ("PASS" if ok else "FAIL"))
	get_tree().quit(0 if ok else 1)
