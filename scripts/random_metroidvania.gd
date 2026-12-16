extends Node3D
## RANDOM METROIDVANIA — island only (Dec 14 2026).
## Brett: randomize Metroidvania maps, texture them, put the player in.
## Seeded graph first: spine of rooms, branches, coil before the gate,
## exit behind the gate, dig shortcut, enemy spawns. BFS validates the
## map is solvable (start->coil ungated, coil->exit gated) BEFORE any
## geometry is built; bad seeds are rejected, never shipped.
## Real 3D chibi Cooper side-scrolling on z=0 (PC: player_sol_chibi25d,
## VM: hero_cooper with the same chibi scale), Brett's own hub/cyber art,
## retro grit + toon outline. Pinterest is reference only, not textures.
## Controls: stick move, A jump, X dig, Select/R reroll seed.

var seed_v := 20261214
var map: Dictionary
var world: Node3D
var player: CharacterBody3D
var cam: Camera3D
var hud: Label
var coil: Sprite3D
var has_coil := false
var door: StaticBody3D
var door_open := false
var dig_blocks: Array = []
var sprites: Array = []
var layers: Array = []
var spawn := Vector3(0, 1.5, 0)
var testing := false
var t := 0.0
var prev_x := false
var prev_r := false
var skel: Skeleton3D
var head_bone := -1

const THEMES := ["nomadz-hub-rock.png", "nomadz-cyber-decay-tileset.png",
	"nomadz-hub-plaster.png", "nomadz-hub-wood.png", "gothicvania-tileset.png"]
## 2D packs Dec 14: Gothicvania Cemetery CC0 (public-license.pdf in zip),
## Glitch cavern CC0 (Tiny Speck public-domain release, logo/trademark excluded).

# ---------- map graph (pure data, testable without geometry) ----------
func gen_map(s: int) -> Dictionary:
	var rng := RandomNumberGenerator.new(); rng.seed = s
	var rooms: Array = []   # {x,y,w,theme,kind}
	var edges: Array = []   # [a,b,needs_coil]
	var n := rng.randi_range(7, 9)
	var y := 0.0
	for i in n:
		if i > 0: y = clampf(y + rng.randf_range(-3.0, 3.0), -6.0, 6.0)
		rooms.append({"x": i * 14.0, "y": y, "w": rng.randf_range(9.0, 12.0),
			"theme": rng.randi_range(0, THEMES.size() - 1), "kind": "spine"})
		if i > 0: edges.append([i - 1, i, false])
	var gate_room := n - 2                     # last two rooms behind gate
	for e in edges:
		if e[1] == gate_room: e[2] = true
	# coil branch hangs off an early ungated room, always
	var coil_host := rng.randi_range(1, 2)
	var up := rng.randf() < 0.5
	rooms.append({"x": rooms[coil_host].x + 4.0, "y": rooms[coil_host].y + (6.5 if up else -6.5),
		"w": 8.0, "theme": rng.randi_range(0, 3), "kind": "coil"})
	edges.append([coil_host, rooms.size() - 1, false])
	var coil_room := rooms.size() - 1
	# extra branches with enemies / loot, some behind gate
	var branches := rng.randi_range(2, 4)
	for b in branches:
		var host := rng.randi_range(0, n - 1)
		var dir := 1.0 if rng.randf() < 0.5 else -1.0
		rooms.append({"x": rooms[host].x + rng.randf_range(-3.0, 5.0),
			"y": rooms[host].y + dir * rng.randf_range(6.0, 8.0), "w": rng.randf_range(7.0, 10.0),
			"theme": rng.randi_range(0, 3), "kind": "branch"})
		edges.append([host, rooms.size() - 1, host >= gate_room])
	var enemies: Array = []
	for i in rooms.size():
		if i != 0 and rng.randf() < 0.65:
			enemies.append([i, rng.randf_range(-3.0, 3.0)])
	return {"seed": s, "rooms": rooms, "edges": edges, "coil": coil_room,
		"exit": n - 1, "gate": gate_room, "enemies": enemies, "n_spine": n}

func _bfs(m: Dictionary, from: int, coil_held: bool) -> Array:
	var seen := [from]; var q := [from]
	while q:
		var c: int = q.pop_front()
		for e in m.edges:
			if e[2] and not coil_held: continue
			var o := -1
			if e[0] == c: o = e[1]
			elif e[1] == c: o = e[0]
			if o >= 0 and o not in seen:
				seen.append(o); q.append(o)
	return seen

func solvable(m: Dictionary) -> bool:
	return m.coil in _bfs(m, 0, false) and m.exit not in _bfs(m, 0, false) \
		and m.exit in _bfs(m, 0, true) and _bfs(m, 0, true).size() == m.rooms.size()

func signature(m: Dictionary) -> String:
	var parts: Array = []
	for r in m.rooms: parts.append("%.1f,%.1f,%d,%s" % [r.x, r.y, r.theme, r.kind])
	return "|".join(parts).md5_text().left(10)

# ---------- geometry ----------
func tex(n: String) -> Texture2D:
	for p in ["res://assets/textures/" + n, "res://metroidvania/textures/" + n, "res://" + n]:
		if ResourceLoader.exists(p): return load(p)
		if FileAccess.file_exists(p):
			var im := Image.load_from_file(p)
			if im: return ImageTexture.create_from_image(im)
	return null

func mat(n: String, tint := Color.WHITE, rep := Vector3(4, 1, 1), outline := false) -> StandardMaterial3D:
	var m := StandardMaterial3D.new()
	m.albedo_texture = tex(n); m.albedo_color = tint
	m.texture_filter = BaseMaterial3D.TEXTURE_FILTER_NEAREST
	m.set("texture_repeat", 1); m.uv1_scale = rep; m.roughness = 0.9
	m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	if outline:
		for p in ["res://shaders/toon_outline.gdshader", "res://metroidvania/shaders/toon_outline.gdshader"]:
			if ResourceLoader.exists(p):
				var o := ShaderMaterial.new(); o.shader = load(p)
				o.set_shader_parameter("outline_width", 0.05)
				o.set_shader_parameter("outline_color", Color(0.03, 0.03, 0.07))
				m.next_pass = o; break
	return m

func platform(pos: Vector3, size: Vector3, n: String, tint := Color.WHITE) -> StaticBody3D:
	var b := StaticBody3D.new(); b.position = pos
	var c := CollisionShape3D.new()
	var s := BoxShape3D.new(); s.size = size; c.shape = s; b.add_child(c)
	var mi := MeshInstance3D.new()
	var box := BoxMesh.new(); box.size = size
	box.material = mat(n, tint, Vector3(maxf(1.0, size.x / 2.0), maxf(1.0, size.y), 1), true)
	mi.mesh = box; b.add_child(mi); world.add_child(b)
	return b

func billboard(n: String, pos: Vector3, frames: int, px := 0.04, tint := Color.WHITE) -> Sprite3D:
	var s := Sprite3D.new()
	s.texture = tex(n); s.hframes = frames; s.pixel_size = px
	s.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	s.texture_filter = BaseMaterial3D.TEXTURE_FILTER_NEAREST
	s.modulate = tint; s.position = pos; s.shaded = false
	world.add_child(s); sprites.append(s)
	return s

func _ledges(a: Vector3, b: Vector3, theme: String) -> void:
	# stepping ledges, rise per hop kept under the chibi jump
	var hops := maxi(1, int(ceil(absf(b.y - a.y) / 1.6)))
	hops = maxi(hops, int(ceil(absf(b.x - a.x) / 4.5)) - 1)
	for i in range(1, hops + 1):
		var f := float(i) / float(hops + 1)
		platform(a.lerp(b, f) + Vector3(0, -0.25, 0), Vector3(2.6, 0.5, 3), theme)

func build(s: int) -> void:
	seed_v = s
	map = gen_map(s)
	var tries := 0
	while not solvable(map) and tries < 50:
		tries += 1; map = gen_map(s + tries * 7919)
	if world and is_instance_valid(world): world.queue_free()
	world = Node3D.new(); add_child(world)
	sprites.clear(); dig_blocks.clear(); layers.clear()
	has_coil = false; door_open = false
	# parallax art layers
	for spec in [["gothicvania-background.png", -27.0, 0.08, Color.WHITE, Vector2(190, 42), Vector3(12, 3, 1), 2.0],
			["glitch-cavern-sky.png", -24.0, 0.12, Color.WHITE, Vector2(190, 40), Vector3(1, 1, 1), 2.0],
			["glitch-cavern-bg2.png", -18.0, 0.30, Color.WHITE, Vector2(190, 34), Vector3(1, 1, 1), 0.0],
			["gothicvania-mountains.png", -14.0, 0.45, Color(0.9, 0.95, 1.0, 0.95), Vector2(190, 16), Vector3(20, 1, 1), 1.0],
			["glitch-cavern-bg1.png", -10.0, 0.60, Color.WHITE, Vector2(190, 39), Vector3(1, 1, 1), -1.0],
			["gothicvania-graveyard.png", -5.0, 0.80, Color.WHITE, Vector2(190, 9), Vector3(16, 1, 1), -4.0]]:
		var mi := MeshInstance3D.new()
		var q := QuadMesh.new(); q.size = spec[4]
		var m := mat(spec[0], spec[3], spec[5])
		m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
		q.material = m; mi.mesh = q; mi.position = Vector3(45, spec[6], spec[1])
		world.add_child(mi); layers.append([mi, spec[2], mi.position])
	var rooms: Array = map.rooms
	for i in rooms.size():
		var r: Dictionary = rooms[i]
		var theme: String = THEMES[r.theme]
		platform(Vector3(r.x, r.y - 0.3, 0), Vector3(r.w, 0.6, 3.5),
			"nomadz-hub-grass.png" if i == 0 else theme)
		platform(Vector3(r.x, r.y + 5.2, -1.2), Vector3(r.w, 0.5, 1.2), theme, Color(0.55, 0.58, 0.7))  # ceiling trim
		var l := Label3D.new()
		l.text = ["START", "COIL", "EXIT"][0 if i == 0 else (1 if i == map.coil else 2)] if i in [0, map.coil, map.exit] else ""
		l.pixel_size = 0.02; l.modulate = Color(0.4, 0.95, 1); l.position = Vector3(r.x, r.y + 3.4, 0)
		l.billboard = BaseMaterial3D.BILLBOARD_ENABLED; world.add_child(l)
	for e in map.edges:
		var a: Dictionary = rooms[e[0]]; var b: Dictionary = rooms[e[1]]
		_ledges(Vector3(a.x + a.w / 2.0 - 1.0, a.y, 0) if b.x >= a.x else Vector3(a.x, a.y, 0),
			Vector3(b.x - b.w / 2.0 + 1.0, b.y, 0) if b.x >= a.x else Vector3(b.x, b.y, 0),
			THEMES[b.theme])
	# gate at gate room entrance, coil in coil room
	var g: Dictionary = rooms[map.gate]
	door = platform(Vector3(g.x - g.w / 2.0 + 0.6, g.y + 1.8, 0), Vector3(0.8, 3.6, 3.5),
		"nomadz-cyber-decay-tileset.png", Color(0.4, 0.9, 1))
	var c: Dictionary = rooms[map.coil]
	coil = billboard("nomadz-aegis-probe-spritesheet.png", Vector3(c.x, c.y + 1.2, 0), 6, 0.05, Color(1, 0.85, 0.3))
	# dig shortcut blocks in two spine rooms
	var rng := RandomNumberGenerator.new(); rng.seed = s ^ 0x5eed
	for k in 2:
		var r: Dictionary = rooms[rng.randi_range(1, map.n_spine - 1)]
		dig_blocks.append(platform(Vector3(r.x + rng.randf_range(-2, 2), r.y + 1.0, 0),
			Vector3(1.4, 2.0, 2), "nomadz-hub-wood.png", Color(1, 0.75, 0.45)))
	for en in map.enemies:
		var r: Dictionary = rooms[en[0]]
		billboard("nomadz-scifi-droid-spritesheet.png", Vector3(r.x + en[1], r.y + 1.0, 0), 8, 0.04, Color(1, 0.6, 0.55))
	spawn = Vector3(rooms[0].x - 3.0, rooms[0].y + 1.5, 0)
	_hud()

func _spawn_player() -> void:
	var path := ""
	for p in ["res://player/player_sol_chibi25d.tscn", "res://playground/third_person/hero_cooper.tscn"]:
		if ResourceLoader.exists(p): path = p; break
	player = (load(path) as PackedScene).instantiate() as CharacterBody3D
	for n in player.find_children("*", "Camera3D", true, false): (n as Camera3D).current = false
	if "hero_cooper" in path:
		var model := player.get_node_or_null("Model") as Node3D
		if model: model.scale = model.scale * Vector3(1.1, 0.75, 1.1)  # same chibi as PC scene
		player.set("jump_velocity", 11.0)
	player.position = spawn
	add_child(player)
	cam.current = true
	for n in player.find_children("*", "Skeleton3D", true, false):
		skel = n as Skeleton3D; break
	if skel:
		for i in skel.get_bone_count():
			var b := skel.get_bone_name(i).to_lower()
			if b.ends_with("head"): head_bone = i; break

func _ready() -> void:
	testing = OS.get_environment("METRO_AUTOTEST") == "1"
	if OS.get_environment("METRO_SEED") != "": seed_v = int(OS.get_environment("METRO_SEED"))
	process_physics_priority = 100
	RenderingServer.set_default_clear_color(Color(0.02, 0.03, 0.08))
	var we := WorldEnvironment.new(); var env := Environment.new()
	env.background_mode = Environment.BG_COLOR; env.background_color = Color(0.02, 0.03, 0.08)
	env.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	env.ambient_light_color = Color.WHITE; env.ambient_light_energy = 0.9
	we.environment = env; add_child(we)
	var sun := DirectionalLight3D.new()
	sun.rotation_degrees = Vector3(-35, -25, 0); sun.light_energy = 1.1; add_child(sun)
	cam = Camera3D.new(); cam.projection = Camera3D.PROJECTION_ORTHOGONAL
	cam.size = 8.5; cam.far = 90.0; cam.position = Vector3(0, 2, 18); add_child(cam); cam.current = true
	var cl := CanvasLayer.new(); cl.layer = 10; add_child(cl)
	for p in ["res://shaders/nomadz_retro_grit.gdshader", "res://metroidvania/shaders/nomadz_retro_grit.gdshader"]:
		if ResourceLoader.exists(p):
			var rect := ColorRect.new(); rect.set_anchors_preset(Control.PRESET_FULL_RECT)
			rect.mouse_filter = Control.MOUSE_FILTER_IGNORE
			var sh := ShaderMaterial.new(); sh.shader = load(p)
			sh.set_shader_parameter("pixel_size", 3.0); rect.material = sh; cl.add_child(rect); break
	var cl2 := CanvasLayer.new(); cl2.layer = 11; add_child(cl2)
	hud = Label.new(); hud.position = Vector2(24, 16)
	hud.add_theme_font_size_override("font_size", 26)
	hud.add_theme_color_override("font_color", Color(0.75, 0.95, 1)); cl2.add_child(hud)
	build(seed_v)
	_spawn_player()
	if testing: _autotest()
	elif OS.get_environment("METRO_SHOT") != "": _shot()

func _hud() -> void:
	if hud and map:
		hud.text = "RANDOM METROIDVANIA  seed %d  rooms %d  COIL %s  stick · A jump · X dig · Select reroll" % [
			seed_v, map.rooms.size(), "YES" if has_coil else "—"]

func dig() -> bool:
	for d in dig_blocks:
		if is_instance_valid(d) and player.global_position.distance_to(d.global_position) < 3.0:
			d.queue_free(); dig_blocks.erase(d); return true
	return false

func _physics_process(delta: float) -> void:
	t += delta
	if player == null: return
	var holder := player.get_node_or_null("CameraHolder") as Node3D
	if holder: holder.rotation.y = 0.0
	var p := player.global_position; p.z = 0.0; player.global_position = p
	player.velocity.z = 0.0
	if not testing:
		var xb := Input.is_joy_button_pressed(0, JOY_BUTTON_X) or Input.is_key_pressed(KEY_F)
		if xb and not prev_x: dig()
		prev_x = xb
		var rb := Input.is_joy_button_pressed(0, JOY_BUTTON_BACK) or Input.is_key_pressed(KEY_R)
		if rb and not prev_r:
			build(randi()); player.global_position = spawn; player.velocity = Vector3.ZERO
		prev_r = rb
	if is_instance_valid(coil) and player.global_position.distance_to(coil.global_position) < 1.8:
		has_coil = true; coil.queue_free(); _hud()
	if has_coil and not door_open and is_instance_valid(door) and player.global_position.distance_to(door.global_position) < 3.5:
		door_open = true; door.queue_free(); _hud()
	if player.global_position.y < -30.0:
		player.global_position = spawn; player.velocity = Vector3.ZERO
	for s in sprites:
		if is_instance_valid(s): s.frame = int(t * 8.0) % s.hframes

func _process(_d: float) -> void:
	if skel and head_bone >= 0: skel.set_bone_pose_scale(head_bone, Vector3(1.35, 1.35, 1.35))
	if player == null or cam == null: return
	var p := player.global_position
	cam.position = Vector3(p.x + 1.5, p.y + 1.8, 18); cam.rotation = Vector3.ZERO
	for l in layers:
		var base: Vector3 = l[2]
		l[0].position = base + Vector3(p.x * (1.0 - l[1]) * 0.4, p.y * (1.0 - l[1]) * 0.3, 0)

func _shot() -> void:
	for i in 50: await get_tree().physics_frame
	Input.action_press("sol_right" if InputMap.has_action("sol_right") else "move_right", 1.0)
	for i in 45: await get_tree().physics_frame
	Input.action_release("sol_right" if InputMap.has_action("sol_right") else "move_right")
	for i in 8: await get_tree().process_frame
	get_viewport().get_texture().get_image().save_png(OS.get_environment("METRO_SHOT"))
	print("METRO SHOT DONE seed=", seed_v, " pos=", player.global_position)
	get_tree().quit()

func _autotest() -> void:
	var sigs: Array = []; var sols: Array = []; var counts: Array = []
	for s in [20261214, 777, 31337]:
		var m := gen_map(s)
		sigs.append(signature(m)); sols.append(solvable(m)); counts.append(m.rooms.size())
		print("METRO seed=", s, " rooms=", m.rooms.size(), " spine=", m.n_spine,
			" coil_room=", m.coil, " gate=", m.gate, " enemies=", m.enemies.size(),
			" solvable=", solvable(m), " sig=", signature(m))
	var different: bool = sigs[0] != sigs[1] and sigs[1] != sigs[2] and sigs[0] != sigs[2]
	# reroll proof: rebuild another seed, then back
	build(777); var reroll_rooms: int = map.rooms.size()
	build(20261214); player.global_position = spawn; player.velocity = Vector3.ZERO
	for i in 50: await get_tree().physics_frame
	var floored := player.is_on_floor()
	var start := player.global_position
	var right := "sol_right" if InputMap.has_action("sol_right") else "move_right"
	Input.action_press(right, 1.0)
	for i in 70: await get_tree().physics_frame
	Input.action_release(right)
	var moved := player.global_position.x - start.x
	for i in 25: await get_tree().physics_frame
	var y0 := player.global_position.y; var peak := y0
	var jump_a := "sol_jump" if InputMap.has_action("sol_jump") else "jump"
	Input.action_press(jump_a, 1.0)
	for i in 4: await get_tree().physics_frame
	Input.action_release(jump_a)
	for i in 70:
		await get_tree().physics_frame
		peak = maxf(peak, player.global_position.y)
	player.global_position = coil.global_position; player.velocity = Vector3.ZERO
	for i in 8: await get_tree().physics_frame
	player.global_position = door.global_position + Vector3(-2, 0, 0)
	for i in 8: await get_tree().physics_frame
	var dug := false
	if dig_blocks:
		player.global_position = dig_blocks[0].global_position + Vector3(-1.5, 0, 0); dug = dig()
	var bones := skel.get_bone_count() if skel else 0
	print("METRO floored=", floored, " moved_m=", snapped(moved, 0.01), " jump_m=", snapped(peak - y0, 0.01),
		" bones=", bones, " coil=", has_coil, " door_open=", door_open, " dig=", dug,
		" different=", different, " solvable=", sols, " rooms=", counts, " reroll_rooms=", reroll_rooms)
	print("METRO PASS" if different and sols == [true, true, true] and moved > 1.0 and peak - y0 > 0.4 and bones > 20 and has_coil and door_open else "METRO FAIL")
	get_tree().quit()
