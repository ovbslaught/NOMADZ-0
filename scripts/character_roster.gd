class_name CharacterRoster
extends Node
## Practical roster skin swap for the SolOS Player (Godot 4). Attach as a child
## of Player (CharacterBody3D), beside Model. No addon, no autoload, no
## project.godot input-map edit.
##
## Only the visual skin under Player/Model changes. Collision, controller,
## DigitizingGear and camera are never touched. Skins MUST live under Model:
## player_controller.gd caches _model = $Model and yaws it toward the move
## direction, so a skin parented anywhere else would not face travel.
##
## Entry 0 with path "" adopts the skin already in the scene (coat guy), with
## its exact transform. Other entries load lazily on first swap and stay
## cached, hidden. A missing/unloadable path is skipped, never a crash, so
## placeholder rows are safe to leave in.
##
## Input: Tab + JOY_BUTTON_BACK (4). NOT raw button 8 -- in Godot 4 that is
## JOY_BUTTON_RIGHT_STICK, which CameraMode already uses for the FP toggle.
## See SWAP-DESIGN.md.

signal character_changed(index: int, character_name: String)

## name / path (res:// .glb/.gltf/.fbx/.tscn, "" = adopt existing skin) /
## scale (0 = auto-normalize+ground, >0 = exact) / y_offset / yaw_deg
## (180 if a model walks backwards) / idle, walk, run = exact animation
## guesses, "" or a miss falls back to fuzzy name matching.
## Rows copied PC-local 2026-12-10 (see BLACK-BOX.log); absent/unimported
## files are skipped at runtime. space_survivor is deliberately NOT a row.
@export var roster: Array[Dictionary] = [
	{"name": "Coat Guy", "path": "", "scale": 1.0, "y_offset": 0.0, "yaw_deg": 0.0,
		"idle": "Hard stand", "walk": "Walk (1_24)", "run": "Run (1_18)"},
	# PC-local copy 2026-12-10: NOMADZ-0 player/model/player.glb, 23,844,032 B,
	# 145 joints, 56 anims, 0 images/no textures. Provenance unknown --
	# private build only until settled. Auto scale/ground.
	{"name": "Player Rig", "path": "res://assets/characters/roster/player.glb", "scale": 0.0,
		"y_offset": 0.0, "yaw_deg": 0.0, "idle": "Idle-cycle", "walk": "walking_nogun-cycle", "run": "running_nogun-cycle"},
	# Extracted only source/tantalus-pilot-02.glb, 13,777,012 B, 101 joints,
	# walk-normal only (idle/run fall back to walk). Auto scale/ground.
	{"name": "Tantalus Pilot", "path": "res://assets/characters/roster/tantalus-pilot-02.glb", "scale": 0.0,
		"y_offset": 0.0, "yaw_deg": 0.0, "idle": "", "walk": "walk-normal", "run": ""},
	# 93,600 B, 56 joints, NO animations -- static/rest pose base mesh.
	{"name": "Male Base Mesh", "path": "res://assets/characters/roster/characters_male_base_mesh.glb", "scale": 0.0,
		"y_offset": 0.0, "yaw_deg": 0.0, "idle": "", "walk": "", "run": ""},
	# Already in bk_assets, 693,788 B. GLB JSON check 2026-12-10: 1 skin /
	# 359 joints, 1 mesh, 1 clip "...Action" with no locomotion keywords,
	# so expect rest/static unless that clip proves otherwise.
	{"name": "Ball Character", "path": "res://bk_assets/models/ball-character-with-arms-and-legs-rig/ball-character-with-arms-and-legs-rig_gltf_godot.glb", "scale": 0.0,
		"y_offset": 0.0, "yaw_deg": 0.0, "idle": "", "walk": "", "run": ""},
]

@export_group("Input")
@export var swap_key: Key = KEY_TAB
@export var swap_button: JoyButton = JOY_BUTTON_BACK  # 4: Xbox Back/View, Sony Select, Nintendo -
@export var input_enabled: bool = true

@export_group("Skin")
## Relative to this roster node (../ = Player). If it does not resolve, the first Model child with an
## AnimationPlayer is adopted instead.
@export var existing_skin_path: NodePath = NodePath("../Model/CyberpunkSkin")
## Feet level under Model: the 1.8 m capsule is centred on the Player origin
## and CyberpunkSkin sits at y=-0.9, so new skins ground there, not at 0.
@export var ground_y: float = -0.9
## player_animation.gd on this node caches CyberpunkSkin's AnimationPlayer
## and drives it by speed. The roster replaces it, so it is switched off
## (process only, node and script untouched) while drive_animations is on.
@export var legacy_animation_path: NodePath = NodePath("../AnimationHookup")
@export var target_height: float = 1.8
@export var min_auto_scale: float = 0.005  # cm-authored FBX needs ~0.01
@export var max_auto_scale: float = 20.0
## Turn off if another script already drives the skin's AnimationPlayer --
## two drivers calling play() will fight.
@export var drive_animations: bool = true
@export var idle_below: float = 0.4  # matches player_animation.gd
@export var run_at: float = 6.0  # between walk_speed 4.5 and run_speed 9.0
@export var blend_time: float = 0.18  # matches player_animation.gd

var current_index: int = -1

var _body: CharacterBody3D
var _model: Node3D
var _cache: Dictionary = {}   # index -> Node3D skin
var _anims: Dictionary = {}   # index -> {"player": AnimationPlayer, "idle"/"walk"/"run": String}
var _skin_hidden: bool = false  # first-person hide, see set_skin_visible()

func _ready() -> void:
	_body = get_parent() as CharacterBody3D
	if _body == null:
		push_warning("CharacterRoster: parent is not a CharacterBody3D, disabled.")
		set_process(false)
		return
	_model = _body.get_node_or_null("Model") as Node3D
	if _model == null:
		# Children _ready() before the parent, so the controller will still
		# find this when it caches $Model.
		_model = Node3D.new()
		_model.name = "Model"
		_body.add_child(_model)
	if drive_animations and not legacy_animation_path.is_empty():
		_disable_legacy_animation.call_deferred()
	if not roster.is_empty():
		swap_to(0)

func _disable_legacy_animation() -> void:
	var legacy := get_node_or_null(legacy_animation_path)
	if legacy != null:
		legacy.set_process(false)
		legacy.set_physics_process(false)

func _unhandled_input(event: InputEvent) -> void:
	if not input_enabled:
		return
	var hit := false
	if event is InputEventKey:
		var k := event as InputEventKey
		hit = k.pressed and not k.echo and k.keycode == swap_key
	elif event is InputEventJoypadButton:
		var j := event as InputEventJoypadButton
		hit = j.pressed and j.button_index == swap_button
	if hit:
		swap_next()
		get_viewport().set_input_as_handled()

## Next loadable roster entry, wrapping. Returns false if nothing else loads
## (the current skin stays up). This is what LanSecondScreen's
## character_swap should call and return.
func swap_next() -> bool:
	for step in range(1, roster.size() + 1):
		var i := (current_index + step) % roster.size()
		if i != current_index and swap_to(i):
			return true
	return false

func swap_to(i: int) -> bool:
	if i < 0 or i >= roster.size() or _model == null:
		return false
	var skin := _skin(i)
	if skin == null:
		return false
	for cached in _cache.values():
		(cached as Node3D).visible = false
	skin.visible = not _skin_hidden
	current_index = i
	_play(Vector2(_body.velocity.x, _body.velocity.z).length(), true)
	character_changed.emit(i, current_name())
	return true

func current_name() -> String:
	if current_index < 0 or current_index >= roster.size():
		return ""
	return String(roster[current_index].get("name", "Character %d" % current_index))

## First-person hook, REQUIRED wiring: camera_mode.gd caches
## Model/CyberpunkSkin and hides that node, so after a swap FP would hide an
## already-hidden skin and leave the active body in the camera. Point its
## visibility line here: roster.set_skin_visible(not first_person).
func set_skin_visible(v: bool) -> void:
	_skin_hidden = not v
	if _cache.has(current_index):
		(_cache[current_index] as Node3D).visible = v

func _process(_delta: float) -> void:
	if drive_animations and _body != null and current_index >= 0:
		_play(Vector2(_body.velocity.x, _body.velocity.z).length(), false)

# --- loading ---------------------------------------------------------------

func _skin(i: int) -> Node3D:
	if _cache.has(i):
		return _cache[i]
	var entry := roster[i]
	var path := String(entry.get("path", ""))
	var skin: Node3D
	if path.is_empty():
		skin = _existing_skin()
		if skin == null:
			push_warning("CharacterRoster: no existing skin under Model to adopt.")
			return null
	else:
		if not ResourceLoader.exists(path):
			push_warning("CharacterRoster: skipping %s, not in project: %s" % [entry.get("name", i), path])
			return null
		var packed := ResourceLoader.load(path) as PackedScene
		if packed == null:
			push_warning("CharacterRoster: skipping %s, not a scene/model: %s" % [entry.get("name", i), path])
			return null
		skin = packed.instantiate() as Node3D
		if skin == null:
			return null
		skin.name = "Skin_%d" % i
		_model.add_child(skin)
		_fit(skin, entry)
	_cache[i] = skin
	_anims[i] = _map_animations(skin, entry)
	return skin

func _existing_skin() -> Node3D:
	if not existing_skin_path.is_empty():
		var named := get_node_or_null(existing_skin_path) as Node3D
		if named != null:
			return named
	# Prefer a child that actually has an AnimationPlayer, so a gear/prop
	# node sitting under Model is never adopted as the body.
	var fallback: Node3D
	for child in _model.get_children():
		if child is Node3D:
			if fallback == null:
				fallback = child
			if not child.find_children("*", "AnimationPlayer", true, false).is_empty():
				return child
	return fallback

## Exact scale assumes a feet origin, placed at ground_y + y_offset.
## Scale 0 measures the combined
## mesh AABB, scales to target_height (clamped) and grounds the feet.
## Skinned AABBs are rest/T-pose and can lie (stray verts, big custom AABB),
## so a known model should get an exact scale once seen in game.
func _fit(skin: Node3D, entry: Dictionary) -> void:
	var s := float(entry.get("scale", 0.0))
	var y := ground_y + float(entry.get("y_offset", 0.0))
	if s <= 0.0:
		s = 1.0
		var box := _aabb(skin)
		if box.size.y > 0.001:
			s = clampf(target_height / box.size.y, min_auto_scale, max_auto_scale)
			y += -box.position.y * s
	skin.scale = Vector3.ONE * s
	skin.position = Vector3(0.0, y, 0.0)
	skin.rotation.y = deg_to_rad(float(entry.get("yaw_deg", 0.0)))

func _aabb(skin: Node3D) -> AABB:
	skin.force_update_transform()
	var inv := skin.global_transform.affine_inverse()
	var out := AABB()
	var first := true
	for node in skin.find_children("*", "MeshInstance3D", true, false):
		var mi := node as MeshInstance3D
		if mi.mesh == null:
			continue
		var box: AABB = (inv * mi.global_transform) * mi.get_aabb()
		out = box if first else out.merge(box)
		first = false
	return out

# --- animation -------------------------------------------------------------

func _map_animations(skin: Node3D, entry: Dictionary) -> Dictionary:
	var players := skin.find_children("*", "AnimationPlayer", true, false)
	if players.is_empty():
		push_warning("CharacterRoster: %s has no AnimationPlayer, it will glide in rest pose." % entry.get("name", "?"))
		return {}
	var ap := players[0] as AnimationPlayer
	var m := {
		"player": ap,
		"idle": _pick(ap, String(entry.get("idle", "")), ["idle", "stand", "breath"]),
		"walk": _pick(ap, String(entry.get("walk", "")), ["walk"]),
		"run": _pick(ap, String(entry.get("run", "")), ["run", "sprint", "jog"]),
	}
	if m["walk"] == "":
		m["walk"] = m["run"]  # single-locomotion-clip rigs
	if m["run"] == "":
		m["run"] = m["walk"]
	if m["idle"] == "":
		m["idle"] = m["walk"]
	for slot in ["idle", "walk", "run"]:
		var anim := ap.get_animation(m[slot]) if m[slot] != "" else null
		if anim != null:
			anim.loop_mode = Animation.LOOP_LINEAR  # glTF imports often arrive non-looping
	return m

## Exact guess first (case-insensitive), then best keyword hit, penalising
## combat/strafe/aim/junk takes so "walking gun" never beats "walk".
func _pick(ap: AnimationPlayer, guess: String, keywords: Array) -> String:
	var names := ap.get_animation_list()
	for n in names:
		if not guess.is_empty() and n.to_lower() == guess.to_lower():
			return n
	var best := ""
	var best_score := -9999
	for n in names:
		var l := n.to_lower()
		if "t_pose" in l or "tpose" in l or "t-pose" in l or "reset" in l:
			continue
		var score := -9999
		for k in keywords.size():
			if String(keywords[k]) in l:
				score = 100 - k * 10
				break
		if score == -9999:
			continue
		for bad in ["combat", "gun", "strafe", "aim", "crouch", "jump", "back",
				"left", "right", "object_", "noexp", "eyes", "flinch", "death"]:
			if bad in l:
				score -= 25
		score -= mini(l.length(), 30)  # short, plain names win ties
		if score > best_score:
			best_score = score
			best = n
	return best

func _play(speed: float, force: bool) -> void:
	if not drive_animations or not _anims.has(current_index):
		return
	var m: Dictionary = _anims[current_index]
	if m.is_empty():
		return
	var ap := m["player"] as AnimationPlayer
	var slot := "idle" if speed < idle_below else ("run" if speed >= run_at else "walk")
	var want := String(m[slot])
	if want.is_empty() or not is_instance_valid(ap):
		return
	# Mild foot-speed sync. One locomotion clip for both slots (single-clip rig's
	# run_fwd) is referenced to 7 m/s, so it slows down at walk speed.
	var ref := 7.0 if m["walk"] == m["run"] else (9.0 if slot == "run" else 4.5)
	ap.speed_scale = 1.0 if slot == "idle" else clampf(speed / ref, 0.5, 1.4)
	if force or ap.current_animation != want:
		ap.play(want, blend_time)
