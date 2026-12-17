class_name CharacterRoster
extends Node
## Practical roster skin swap and full controller-rig animation binder for the
## SolOS Player (Godot 4). Attach as a child of Player (CharacterBody3D), beside Model.
##
## Entry 0 with path "" adopts the skin already in the scene (Coat Guy).
## Other entries load lazily on swap (via ResourceLoader or GLTFDocument fallback),
## merge Mixamo clips when requested, or bind RigLocomotionDriver so zero rigs
## ever glide in T-pose. Driven directly by SolPlayerController3D state + actions.

signal character_changed(index: int, character_name: String)

const MIXAMO_CLIPS := {
	"Idle": [
		"res://player/astronaut_MixamoIdle.fbx",
		"res://assets/roster/mercenary_astronaut/animations/astronaut_MixamoIdle.fbx",
	],
	"Walk": [
		"res://player/astronaut_MixamoWalk.fbx",
		"res://assets/roster/mercenary_astronaut/animations/astronaut_MixamoWalk.fbx",
	],
	"Run": [
		"res://player/astronaut_MixamoRunning.fbx",
		"res://assets/roster/mercenary_astronaut/animations/astronaut_MixamoRunning.fbx",
	],
}

@export var roster: Array[Dictionary] = [
	{
		"name": "Coat Guy", "path": "res://assets/bk_assets/models/cyberpunk-rigged-character/cyberpunk_coat_opt.glb", "scale": 1.0, "y_offset": 0.0, "yaw_deg": 0.0,
		"idle": "Hard stand", "walk": "Walk (1_24)", "run": "Run (1_18)",
	},
	{
		"name": "Sol (Astronaut)", "path": "res://player/astronaut.fbx", "scale": 0.0,
		"y_offset": 0.0, "yaw_deg": 0.0, "mixamo_fallback": true,
		"idle": "Idle", "walk": "Walk", "run": "Run",
	},
	{
		"name": "Player Rig", "path": "res://player/player.glb", "scale": 0.0,
		"y_offset": 0.0, "yaw_deg": 0.0,
		"idle": "Idle-cycle", "walk": "walking_nogun-cycle", "run": "running_nogun-cycle",
		"jump": "jump_1_up", "fall": "jump_4_falling-cycle",
		"attack": "Cannon_Charge", "shoot": "running_gun-cycle", "hit": "flinch1",
	},
	{
		"name": "Safety First Hero", "path": "res://player/safety_first_super_hero_-_animated.glb", "scale": 0.0,
		"y_offset": 0.0, "yaw_deg": 0.0,
		"idle": "Standing Idle", "walk": "Slow Run", "run": "Fast Run",
		"fly": "Flying", "wall_run": "Climbing Up Wall",
	},
	{
		"name": "Hero Unit001", "path": "res://player/hero_unit001.glb", "scale": 0.0,
		"y_offset": 0.0, "yaw_deg": 0.0,
		"idle": "Armature|idol_animation", "walk": "Armature|walkcycle_animation",
		"run": "Armature|walkcycle_animation", "shoot": "Armature|shoot_animation",
	},
	{
		"name": "Silver Dragonkin", "path": "res://player/silver_dragonkin_mir4.glb", "scale": 0.0,
		"y_offset": 0.0, "yaw_deg": 0.0,
		"idle": "Mon_BlackDragon31_Btl_Std01", "walk": "Mon_BlackDragon31_Btl_Walk01",
		"run": "Mon_BlackDragon31_Btl_Run01", "attack": "Mon_BlackDragon31_Btl_Atk01",
		"hit": "Mon_BlackDragon31_Dmg_Hit01",
	},
	{
		"name": "Bloodfang", "path": "res://assets/bk_assets/models/bloodfang_monster/bloodfang.glb", "scale": 0.0,
		"y_offset": 0.0, "yaw_deg": 0.0,
		"idle": "Idle 1(1_120)", "walk": "Walk (1_22)", "run": "Run (1_22)", "hit": "Hit (1_22)",
	},
	{
		"name": "Stone Golem", "path": "res://assets/bk_assets/models/stone_golem/stone_golem.glb", "scale": 0.0,
		"y_offset": 0.0, "yaw_deg": 0.0,
		"idle": "Start Rest (1_35)", "walk": "Defense(1_19)", "run": "Attack 2 (1_17)",
		"attack": " Attack 1 (1_24)",
	},
	{
		"name": "Arachnid Warrior", "path": "res://player/starship_troopers_arachnid_warrior.glb", "scale": 0.0,
		"y_offset": 0.0, "yaw_deg": 0.0,
		"idle": "Idle", "walk": "Walk", "run": "Walk", "attack": "Attack",
	},
	{
		"name": "Paratroopa", "path": "res://player/paratroopa.glb", "scale": 0.0,
		"y_offset": 0.0, "yaw_deg": 0.0,
		"idle": "ParatroopaArmature|AnimParatroopaIdle",
		"walk": "ParatroopaArmature|AnimKoopaWalk",
		"run": "ParatroopaArmature|AnimKoopaWalk",
	},
	{
		"name": "Tantalus Pilot", "path": "res://assets/characters/roster/tantalus-pilot-02.glb", "scale": 1.0,
		"y_offset": 0.0, "yaw_deg": 0.0,
		"idle": "walk-normal", "walk": "walk-normal", "run": "walk-normal",
	},
	{
		"name": "Realistic Survivor", "path": "res://player/realistic_male_character__survivor.glb", "scale": 0.0,
		"y_offset": 0.0, "yaw_deg": 0.0, "mixamo_fallback": true,
	},
	{
		"name": "Miles Morales", "path": "res://player/miles_morales_-_blender_cycles_with_rig.glb", "scale": 0.0,
		"y_offset": 0.0, "yaw_deg": 0.0,
	},
	{
		"name": "Spider-Man Cosmic", "path": "res://player/spider-_man_cosmic_invasion.glb", "scale": 0.0,
		"y_offset": 0.0, "yaw_deg": 0.0,
	},
	{
		"name": "Cosmic Humanoid", "path": "res://player/02_cosmic-humanoid.glb", "scale": 0.0,
		"y_offset": 0.0, "yaw_deg": 0.0,
	},
	{
		"name": "Selunae", "path": "res://assets/bk_assets/models/selunae/selunae.glb", "scale": 0.0,
		"y_offset": 0.0, "yaw_deg": 0.0,
	},
	{
		"name": "Superhero Male", "path": "res://player/Godot - UE/Superhero_Male_FullBody.gltf", "scale": 0.0,
		"y_offset": 0.0, "yaw_deg": 0.0,
	},
	{
		"name": "Superhero Female", "path": "res://player/Godot - UE/Superhero_Female_FullBody.gltf", "scale": 0.0,
		"y_offset": 0.0, "yaw_deg": 0.0,
	},
	{
		"name": "Intergalactic Officer", "path": "res://assets/intergalactic_police_officer_animated.glb", "scale": 0.0,
		"y_offset": 0.0, "yaw_deg": 0.0,
		"idle": "4474836110848_TempMotion", "walk": "4474836110848_TempMotion", "run": "4474836110848_TempMotion",
	},
]

@export_group("Input")
@export var swap_key: Key = KEY_TAB
@export var swap_button: JoyButton = JOY_BUTTON_BACK
@export var input_enabled: bool = true

@export_group("Skin")
@export var existing_skin_path: NodePath = NodePath("../Model/CyberpunkSkin")
@export var ground_y: float = -0.9
@export var legacy_animation_path: NodePath = NodePath("../AnimationHookup")
@export var target_height: float = 1.8
@export var min_auto_scale: float = 0.005
@export var max_auto_scale: float = 20.0
@export var drive_animations: bool = true
@export var idle_below: float = 0.4
@export var blend_time: float = 0.18

var current_index: int = -1

var _body: CharacterBody3D
var _model: Node3D
var _cache: Dictionary = {}    # index -> Node3D skin
var _anims: Dictionary = {}    # index -> slot dictionary
var _drivers: Dictionary = {}  # index -> RigLocomotionDriver
var _skin_hidden: bool = false
var _state_name: String = "IDLE"
var _oneshot_slot: String = ""
var _oneshot_timer: float = 0.0


func _ready() -> void:
	_body = get_parent() as CharacterBody3D
	if _body == null:
		push_warning("CharacterRoster: parent is not a CharacterBody3D, disabled.")
		set_process(false)
		return
	_model = _body.get_node_or_null("Model") as Node3D
	if _model == null:
		_model = Node3D.new()
		_model.name = "Model"
		_body.add_child(_model)
	if _body.has_signal("state_changed"):
		_body.state_changed.connect(_on_body_state_changed)
	if _body.has_signal("action_triggered"):
		_body.action_triggered.connect(_on_body_action_triggered)
	if drive_animations and not legacy_animation_path.is_empty():
		_disable_legacy_animation.call_deferred()
	if not roster.is_empty():
		swap_to(0)


func _on_body_state_changed(new_state: StringName) -> void:
	_state_name = String(new_state)


func _on_body_action_triggered(action_name: StringName) -> void:
	var act := String(action_name)
	if act in ["attack", "shoot", "hit"]:
		_oneshot_slot = act
		_oneshot_timer = 0.45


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
	_play(0.0, Vector2(_body.velocity.x, _body.velocity.z).length(), true)
	character_changed.emit(i, current_name())
	return true


func current_name() -> String:
	if current_index < 0 or current_index >= roster.size():
		return ""
	return String(roster[current_index].get("name", "Character %d" % current_index))


func set_skin_visible(v: bool) -> void:
	_skin_hidden = not v
	if _cache.has(current_index):
		(_cache[current_index] as Node3D).visible = v


func _process(delta: float) -> void:
	if _oneshot_timer > 0.0:
		_oneshot_timer = maxf(0.0, _oneshot_timer - delta)
		if _oneshot_timer <= 0.0:
			_oneshot_slot = ""
	if drive_animations and _body != null and current_index >= 0:
		_play(delta, Vector2(_body.velocity.x, _body.velocity.z).length(), false)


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
		skin = _instantiate_model(path, String(entry.get("name", str(i))))
		if skin == null:
			return null
		skin.name = "Skin_%d" % i
		_model.add_child(skin)
		_fit(skin, entry)
	_cache[i] = skin
	var anim_map := _map_animations(skin, entry)
	_anims[i] = anim_map
	if anim_map.is_empty():
		var drv := RigLocomotionDriver.new()
		if drv.bind(skin):
			drv.name = "RigDriver_%d" % i
			add_child(drv)
			_drivers[i] = drv
	return skin


func _instantiate_model(path: String, label: String) -> Node3D:
	if ResourceLoader.exists(path):
		var packed := ResourceLoader.load(path) as PackedScene
		if packed != null:
			var inst := packed.instantiate() as Node3D
			if inst != null:
				return inst
	var abs_path := ProjectSettings.globalize_path(path)
	if not FileAccess.file_exists(abs_path) and path.ends_with("cyberpunk_coat_opt.glb"):
		path = "res://assets/bk_assets/models/cyberpunk-rigged-character/cyberpunk-rigged-character_gltf_godot.glb"
		if ResourceLoader.exists(path):
			var packed_fb := ResourceLoader.load(path) as PackedScene
			if packed_fb != null:
				return packed_fb.instantiate() as Node3D
		abs_path = ProjectSettings.globalize_path(path)
	if not FileAccess.file_exists(abs_path):
		push_warning("CharacterRoster: skipping %s, missing file: %s" % [label, path])
		return null
	var low := path.to_lower()
	if low.ends_with(".glb") or low.ends_with(".gltf"):
		var doc := GLTFDocument.new()
		var state := GLTFState.new()
		if doc.append_from_file(abs_path, state) == OK:
			var gen := doc.generate_scene(state) as Node3D
			if gen != null:
				return gen
	push_warning("CharacterRoster: skipping %s, unloadable scene: %s" % [label, path])
	return null


func _existing_skin() -> Node3D:
	if not existing_skin_path.is_empty():
		var named := get_node_or_null(existing_skin_path) as Node3D
		if named != null:
			return named
	var fallback: Node3D
	for child in _model.get_children():
		if child is Node3D:
			if fallback == null:
				fallback = child
			if not child.find_children("*", "AnimationPlayer", true, false).is_empty():
				return child
	return fallback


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


# --- animation + Mixamo binding --------------------------------------------

func _map_animations(skin: Node3D, entry: Dictionary) -> Dictionary:
	var players := skin.find_children("*", "AnimationPlayer", true, false)
	var ap: AnimationPlayer = players[0] as AnimationPlayer if not players.is_empty() else null
	if (ap == null or ap.get_animation_list().is_empty()) and bool(entry.get("mixamo_fallback", false)):
		ap = _attach_mixamo_clips(skin)
	if ap == null or ap.get_animation_list().is_empty():
		return {}

	var m := {
		"player": ap,
		"idle": _pick(ap, String(entry.get("idle", "")), ["idle", "stand", "breath", "rest"]),
		"walk": _pick(ap, String(entry.get("walk", "")), ["walk"]),
		"run": _pick(ap, String(entry.get("run", "")), ["run", "sprint", "jog"]),
		"jump": _pick(ap, String(entry.get("jump", "")), ["jump_1", "jump", "leap"]),
		"fall": _pick(ap, String(entry.get("fall", "")), ["fall", "midair", "inair"]),
		"fly": _pick(ap, String(entry.get("fly", "")), ["flying", "fly", "glide"]),
		"wall_run": _pick(ap, String(entry.get("wall_run", "")), ["climb", "wall"]),
		"crouch": _pick(ap, String(entry.get("crouch", "")), ["crouch"]),
		"swim": _pick(ap, String(entry.get("swim", "")), ["swim"]),
		"attack": _pick(ap, String(entry.get("attack", "")), ["atk", "attack", "charge", "blade"]),
		"shoot": _pick(ap, String(entry.get("shoot", "")), ["shoot", "gun", "cannon"]),
		"hit": _pick(ap, String(entry.get("hit", "")), ["hit", "flinch", "dmg"]),
	}
	if m["walk"] == "":
		m["walk"] = m["run"]
	if m["run"] == "":
		m["run"] = m["walk"]
	if m["idle"] == "":
		m["idle"] = m["walk"]
	if m["walk"] == "" and m["run"] == "" and m["idle"] == "":
		return {}

	for slot in ["idle", "walk", "run", "fall", "fly", "wall_run", "crouch", "swim"]:
		var anim := ap.get_animation(m[slot]) if m[slot] != "" else null
		if anim != null:
			anim.loop_mode = Animation.LOOP_LINEAR
	return m


func _attach_mixamo_clips(skin: Node3D) -> AnimationPlayer:
	var skels := skin.find_children("*", "Skeleton3D", true, false)
	if skels.is_empty():
		return null
	var skel := skels[0] as Skeleton3D
	var bone_lookup := {}
	for bi in skel.get_bone_count():
		var bname := skel.get_bone_name(bi)
		bone_lookup[_norm_bone(bname)] = bname

	var skel_rel := String(skin.get_path_to(skel))
	var ap := AnimationPlayer.new()
	ap.name = "MixamoAnimationPlayer"
	skin.add_child(ap)
	var lib := AnimationLibrary.new()
	var added := 0

	for clip_name in MIXAMO_CLIPS:
		var loaded_anim: Animation = null
		for src_path in MIXAMO_CLIPS[clip_name]:
			if not ResourceLoader.exists(src_path):
				continue
			var ps := ResourceLoader.load(src_path) as PackedScene
			if ps == null:
				continue
			var inst := ps.instantiate()
			var src_ap := inst.get_node_or_null("AnimationPlayer") as AnimationPlayer
			if src_ap == null:
				var found := inst.find_children("*", "AnimationPlayer", true, false)
				if not found.is_empty():
					src_ap = found[0] as AnimationPlayer
			if src_ap != null and not src_ap.get_animation_list().is_empty():
				loaded_anim = src_ap.get_animation(src_ap.get_animation_list()[0]).duplicate()
			inst.free()
			if loaded_anim != null:
				break
		if loaded_anim == null:
			continue

		for i in range(loaded_anim.get_track_count() - 1, -1, -1):
			var tp := String(loaded_anim.track_get_path(i))
			var colon := tp.find(":")
			if colon == -1:
				loaded_anim.remove_track(i)
				continue
			var sub_bone := tp.substr(colon + 1)
			var norm := _norm_bone(sub_bone)
			if not bone_lookup.has(norm):
				loaded_anim.remove_track(i)
				continue
			loaded_anim.track_set_path(i, NodePath("%s:%s" % [skel_rel, bone_lookup[norm]]))
		if loaded_anim.get_track_count() > 0:
			loaded_anim.loop_mode = Animation.LOOP_LINEAR
			lib.add_animation(clip_name, loaded_anim)
			added += 1

	if added == 0:
		ap.queue_free()
		return null
	ap.add_animation_library("", lib)
	return ap


func _norm_bone(raw: String) -> String:
	var s := raw.to_lower()
	for prefix in ["mixamorig:", "def-", "mch-", "org-"]:
		if s.begins_with(prefix):
			s = s.substr(prefix.length())
	var re := RegEx.new()
	re.compile("_\\d+$")
	return re.sub(s, "", true)


func _pick(ap: AnimationPlayer, guess: String, keywords: Array) -> String:
	var names := ap.get_animation_list()
	if not guess.is_empty():
		for n in names:
			if n == guess or n.to_lower() == guess.to_lower():
				return n
	var best := ""
	var best_score := -9999
	for n in names:
		var l := n.to_lower()
		if "t_pose" in l or "tpose" in l or "t-pose" in l or "reset" in l or "a pose" in l:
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
			if bad in l and not (bad in keywords):
				score -= 25
		score -= mini(l.length(), 30)
		if score > best_score:
			best_score = score
			best = n
	return best


func _play(delta: float, speed: float, force: bool) -> void:
	if not drive_animations or _body == null:
		return
	var walk_v = _body.get("walk_speed")
	var run_v = _body.get("run_speed")
	var walk_ref := float(walk_v) if walk_v != null else 9.0
	var run_ref := float(run_v) if run_v != null else 20.0
	var run_at := (walk_ref + run_ref) * 0.5

	if _drivers.has(current_index):
		var drv: RigLocomotionDriver = _drivers[current_index]
		drv.update_pose(delta, speed, _state_name, walk_ref, run_ref, _body.is_on_floor())
		return

	if not _anims.has(current_index):
		return
	var m: Dictionary = _anims[current_index]
	if m.is_empty():
		return
	var ap := m["player"] as AnimationPlayer
	if not is_instance_valid(ap):
		return

	var slot := ""
	if not _oneshot_slot.is_empty() and String(m.get(_oneshot_slot, "")) != "":
		slot = _oneshot_slot
	elif _state_name == "FLYING" and String(m.get("fly", "")) != "":
		slot = "fly"
	elif _body.has_method("is_wall_running") and _body.is_wall_running() and String(m.get("wall_run", "")) != "":
		slot = "wall_run"
	elif _state_name == "CROUCHING" and String(m.get("crouch", "")) != "":
		slot = "crouch"
	elif _state_name == "SWIMMING" and String(m.get("swim", "")) != "":
		slot = "swim"
	elif not _body.is_on_floor() or _state_name == "JUMPING":
		if _body.velocity.y > 0.5 and String(m.get("jump", "")) != "":
			slot = "jump"
		elif String(m.get("fall", "")) != "":
			slot = "fall"
		else:
			slot = "run" if speed >= run_at else ("walk" if speed >= idle_below else "idle")
	elif _state_name == "DASHING" or _state_name == "RUNNING" or speed >= run_at:
		slot = "run"
	elif speed >= idle_below:
		slot = "walk"
	else:
		slot = "idle"

	var want := String(m.get(slot, ""))
	if want.is_empty():
		want = String(m.get("idle", ""))
	if want.is_empty():
		return

	var is_loco := slot in ["walk", "run"]
	if is_loco:
		var ref := (walk_ref + run_ref) * 0.5 if m["walk"] == m["run"] else (run_ref if slot == "run" else walk_ref)
		ap.speed_scale = clampf(speed / maxf(ref, 0.1), 0.5, 1.5)
	else:
		ap.speed_scale = 1.0
	if force or ap.current_animation != want:
		ap.play(want, blend_time)
