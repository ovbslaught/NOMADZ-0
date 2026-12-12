extends "res://scripts/real_scenes.gd"
## Cogito first-person in real Bayview (2026-12-10 slice 5). Separate safe
## scene: reuses real_scenes._norfolk() exactly (real terrain, 1,282 OSM
## buildings + collision + dress shader, crew, fever sky), swaps Sol's
## third-person rig for Cogito's own cogito_player_simple.tscn (HUD,
## interaction raycast, stamina/health, footsteps, pause menu).
## Cogito 1.2.0-rc expects InputMap actions this project never had
## (left/right/forward/back/menu/inventory/...) - they are added at RUNTIME
## here, project.godot untouched. Pad = same mapping as the Sol scene:
## left stick move, right stick look (Cogito native, axes 2/3), A or B jump
## (Switch Pro face swap), RT/RB/L3 sprint, Start menu. WASD/mouse too.
var cogito: CharacterBody3D
var _frames := 0
var _start := Vector3.ZERO

func _act(n: String) -> void:
	if not InputMap.has_action(n):
		InputMap.add_action(n)
		InputMap.action_set_deadzone(n, 0.18)

func _key(n: String, k: Key) -> void:
	_act(n)
	for e in InputMap.action_get_events(n):
		if e is InputEventKey and (e as InputEventKey).physical_keycode == k: return
	var ev := InputEventKey.new(); ev.physical_keycode = k
	InputMap.action_add_event(n, ev)

func _btn(n: String, b: JoyButton) -> void:
	_act(n)
	for e in InputMap.action_get_events(n):
		if e is InputEventJoypadButton and (e as InputEventJoypadButton).button_index == b: return
	var ev := InputEventJoypadButton.new(); ev.button_index = b; ev.device = -1
	InputMap.action_add_event(n, ev)

func _axis(n: String, a: JoyAxis, v: float) -> void:
	_act(n)
	for e in InputMap.action_get_events(n):
		if e is InputEventJoypadMotion and (e as InputEventJoypadMotion).axis == a and signf((e as InputEventJoypadMotion).axis_value) == signf(v): return
	var ev := InputEventJoypadMotion.new(); ev.axis = a; ev.axis_value = v; ev.device = -1
	InputMap.action_add_event(n, ev)

func _input_map() -> void:
	_key("forward", KEY_W); _key("forward", KEY_UP); _axis("forward", JOY_AXIS_LEFT_Y, -1.0)
	_key("back", KEY_S); _key("back", KEY_DOWN); _axis("back", JOY_AXIS_LEFT_Y, 1.0)
	_key("left", KEY_A); _key("left", KEY_LEFT); _axis("left", JOY_AXIS_LEFT_X, -1.0)
	_key("right", KEY_D); _key("right", KEY_RIGHT); _axis("right", JOY_AXIS_LEFT_X, 1.0)
	_key("jump", KEY_SPACE); _btn("jump", JOY_BUTTON_A); _btn("jump", JOY_BUTTON_B)
	_key("sprint", KEY_SHIFT); _axis("sprint", JOY_AXIS_TRIGGER_RIGHT, 1.0)
	_btn("sprint", JOY_BUTTON_RIGHT_SHOULDER); _btn("sprint", JOY_BUTTON_LEFT_STICK)
	_key("crouch", KEY_CTRL); _key("crouch", KEY_C); _btn("crouch", JOY_BUTTON_RIGHT_STICK)
	_key("menu", KEY_ESCAPE); _btn("menu", JOY_BUTTON_START)
	_key("pause", KEY_ESCAPE); _btn("pause", JOY_BUTTON_START)
	_key("inventory", KEY_TAB); _key("inventory", KEY_I); _btn("inventory", JOY_BUTTON_BACK)
	_key("interact", KEY_E); _btn("interact", JOY_BUTTON_X)
	_key("interact2", KEY_F); _btn("interact2", JOY_BUTTON_Y)
	_key("free_look", KEY_ALT)
	_key("action_primary", KEY_ENTER); _axis("action_primary", JOY_AXIS_TRIGGER_RIGHT, 1.0)
	_key("action_secondary", KEY_Q); _axis("action_secondary", JOY_AXIS_TRIGGER_LEFT, 1.0)
	for i in 4: _key("quickslot_%d" % (i + 1), [KEY_1, KEY_2, KEY_3, KEY_4][i])
	_btn("quickslot_next_wieldable", JOY_BUTTON_DPAD_RIGHT)
	_btn("quickslot_prev_wieldable", JOY_BUTTON_DPAD_LEFT)
	for n in ["inventory_assign_item", "inventory_drop_item", "inventory_move_item",
			"inventory_rotate_item", "inventory_use_item"]:
		_act(n)

func _ready() -> void:
	_input_map()
	_sky_and_light()
	_norfolk()
	var ps: PackedScene = load("res://addons/cogito/PackedScenes/cogito_player_simple.tscn")
	if ps == null:
		push_error("Cogito player scene failed to load"); return
	cogito = ps.instantiate()
	cogito.position = Vector3(0, 1.4, 8) # box feet sit 0.8 below origin
	# Tight/snappy, Brett's speeds: fast walk, 16 m/s sprint.
	cogito.set("WALKING_SPEED", 9.0)
	cogito.set("SPRINTING_SPEED", 20.0)
	cogito.set("LERP_SPEED", 14.0)
	add_child(cogito)
	var c := cogito.get_node_or_null("Body/Neck/Head/Eyes/Camera") as Camera3D
	if c: c.far = 2000.0; c.current = true
	placed.append("cogito_player_simple")
	_start = cogito.global_position
	_test = "--cogito-autotest" in OS.get_cmdline_user_args()

func _physics_process(_delta: float) -> void:
	if not _test or cogito == null: return
	_frames += 1
	if _frames == 20: Input.action_press("forward")
	if _frames == 140:
		Input.action_release("forward")
		var c := cogito.get_node_or_null("Body/Neck/Head/Eyes/Camera") as Camera3D
		print("AUTOTEST cogito placed=", placed, " start=", _start,
			" end=", cogito.global_position,
			" moved_m=%.2f" % Vector2(cogito.global_position.x - _start.x, cogito.global_position.z - _start.z).length(),
			" on_floor=", cogito.is_on_floor(),
			" camera_current=", c.current if c else false,
			" hud=", cogito.get_node_or_null("GUI/Panel/AspectRatioContainer/Player_HUD") != null,
			" actions=", ["forward", "jump", "sprint", "menu", "inventory"].map(func(a): return InputMap.action_get_events(a).size()),
			" nodes=", get_tree().get_node_count())
		for a in OS.get_cmdline_user_args():
			if a.begins_with("--cogito-shot="):
				await RenderingServer.frame_post_draw
				get_viewport().get_texture().get_image().save_png(a.trim_prefix("--cogito-shot="))
				print("SHOT ", a)
		get_tree().quit(0)
