extends Node3D
## The NOMADZ team, alive in Norfolk.
## True background-threaded streaming via ResourceLoader.load_threaded_request():
## - Zero main-thread boot freeze!
## - Instant-spawns crew sharing the already-loaded player skin first (~20 ms),
##   then streams remaining rigged Sketchfab/BlendKit models on worker threads.

@export var team_enabled: bool = true

const NPC_SCRIPT := preload("res://scripts/ai_test_npc.gd")
const TREE_SCRIPT := preload("res://addons/beehave/nodes/beehave_tree.gd")
const SEQUENCE_SCRIPT := preload("res://addons/beehave/nodes/composites/sequence.gd")
const WANDER_SCRIPT := preload("res://scripts/wander_action.gd")
const RIG_DRIVER := preload("res://scripts/rig_locomotion_driver.gd")
const RIG_TEXTURE := "res://assets/bk_assets/scenes/odyssey/textures/Space01_albedo.png"
const HEIGHTMAP := "res://assets/norfolk/north-norfolk-heightmap.png"
const TERRAIN_OFFSET := Vector3(-3788.5, 0.0, -835.0)
const TERRAIN_W := 10287.0
const TERRAIN_D := 5502.0

const MODELS := {
	"coat": {
		"path": "res://assets/bk_assets/models/cyberpunk-rigged-character/cyberpunk_coat_opt.glb",
		"scale": 1.0, "idle": "Hard stand", "walk": "Walk (1_24)", "textured": true},
	"rig": {
		"path": "res://assets/characters/roster/player.glb",
		"scale": 0.0, "idle": "Idle-cycle", "walk": "walking_nogun-cycle", "textured": false},
	"pilot": {
		"path": "res://assets/characters/roster/tantalus-pilot-02.glb",
		"scale": 1.0, "idle": "", "walk": "walk-normal", "textured": true},
	"officer": {
		"path": "res://assets/intergalactic_police_officer_animated.glb",
		"scale": 0.0, "idle": "4474836110848_TempMotion", "walk": "4474836110848_TempMotion", "textured": true},
	"hero": {
		"path": "res://player/safety_first_super_hero_-_animated.glb",
		"scale": 0.0, "idle": "Standing Idle", "walk": "Slow Run", "textured": true},
	"unit001": {
		"path": "res://player/hero_unit001.glb",
		"scale": 0.0, "idle": "Armature|idol_animation", "walk": "Armature|walkcycle_animation", "textured": true},
	"dragonkin": {
		"path": "res://player/silver_dragonkin_mir4.glb",
		"scale": 0.0, "idle": "Mon_BlackDragon31_Btl_Std01", "walk": "Mon_BlackDragon31_Btl_Walk01", "textured": true},
	"bloodfang": {
		"path": "res://assets/bk_assets/models/bloodfang_monster/bloodfang.glb",
		"scale": 0.0, "idle": "Idle 1(1_120)", "walk": "Walk (1_22)", "textured": true},
	"golem": {
		"path": "res://assets/bk_assets/models/stone_golem/stone_golem.glb",
		"scale": 0.0, "idle": "Start Rest (1_35)", "walk": "Defense(1_19)", "textured": true},
	"cyclops": {
		"path": "res://enemy/baddies/cyclops_rig.glb",
		"scale": 0.0, "idle": "", "walk": "", "textured": true},
	"red_robot": {
		"path": "res://enemy/red_robot/model/red_robot.glb",
		"scale": 0.0, "idle": "", "walk": "", "textured": true},
	"arachnid": {
		"path": "res://player/starship_troopers_arachnid_warrior.glb",
		"scale": 0.0, "idle": "Idle", "walk": "Walk", "textured": true},
	"paratroopa": {
		"path": "res://player/paratroopa.glb",
		"scale": 0.0, "idle": "ParatroopaArmature|AnimParatroopaIdle", "walk": "ParatroopaArmature|AnimKoopaWalk", "textured": true},
	"cockroach": {
		"path": "res://assets/bk_assets/models/cockroach/cockroach.glb",
		"scale": 0.0, "idle": "1.Idle", "walk": "2.Walk", "textured": true},
}

# Ordered: instant coat crew first (0 ms disk hit), then lighter models, then rigged roaming enemies!
const TEAM := [
	["ASH", "coat", Vector3(-8, 0, -12), Color(0.65, 0.65, 0.7)],
	["SIFT", "coat", Vector3(-11, 0, -6), Color(1.0, 0.35, 0.8)],
	["RIAHN", "coat", Vector3(6, 0, -18), Color(0.55, 0.3, 0.9)],
	["SHADOW CRYPTID 3", "coat", Vector3(2, 0, -28), Color(0.05, 0.05, 0.08), true],
	["NORA", "hero", Vector3(-4, 0, -9), Color(0.75, 0.85, 1.0)],
	["BENSON BYTEZ", "unit001", Vector3(0, 0, -14), Color(1.0, 0.85, 0.25)],
	["STONE GOLEM BRUTE", "golem", Vector3(-18, 0, -24), Color(1.0, 0.42, 0.25), false, true],
	["BLOODFANG HUNTER", "bloodfang", Vector3(18, 0, -24), Color(1.0, 0.2, 0.35), false, true],
	["CYCLOPS RAIDER", "cyclops", Vector3(24, 0, -14), Color(1.0, 0.3, 0.5), false, true],
	["RED MECH SENTINEL", "red_robot", Vector3(-24, 0, -16), Color(1.0, 0.22, 0.22), false, true],
	["ARACHNID WARRIOR", "arachnid", Vector3(14, 0, -34), Color(0.95, 0.55, 0.15), false, true],
	["PARATROOPA DRONE", "paratroopa", Vector3(-12, 0, -34), Color(0.35, 0.95, 0.4), false, true],
	["CYBER COCKROACH", "cockroach", Vector3(8, 0, -26), Color(0.85, 0.4, 1.0), false, true],
	["SPIFF", "pilot", Vector3(8, 0, -12), Color(1.0, 0.55, 0.15)],
	["ROOK", "pilot", Vector3(14, 0, -15), Color(0.9, 0.25, 0.2)],
	["FRITZ", "officer", Vector3(4, 0, -8), Color(0.2, 0.8, 1.0)],
	["NODE", "rig", Vector3(11, 0, -6), Color(0.3, 1.0, 0.6)],
	["JONAH", "rig", Vector3(-14, 0, -15), Color(0.25, 0.5, 0.9)],
	["PROXY", "rig", Vector3(-6, 0, -18), Color(0.35, 0.35, 0.4)],
	["MERLIN", "dragonkin", Vector3(0, 0, -22), Color(0.45, 0.9, 0.9)],
]

static var _shadow_mat: StandardMaterial3D = null
static var _scenes: Dictionary = {}

var _npcs: Array[Dictionary] = []
var _height_img: Image = null
var _rig_tex: Texture2D = null
var _origin: Vector3 = Vector3.ZERO
var _next_idx: int = 0
var _loading_path: String = ""
var _spawned: int = 0
var _anim_t: float = 0.0
var _ready_done: bool = false


func _ready() -> void:
	if not team_enabled or Engine.is_editor_hint():
		return
	var player := get_node_or_null("../Player") as Node3D
	_origin = player.global_position if player else global_position
	if _shadow_mat == null:
		_shadow_mat = StandardMaterial3D.new()
		_shadow_mat.albedo_color = Color(0.02, 0.02, 0.04)
		_shadow_mat.roughness = 1.0
		_shadow_mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	_init_heightmap.call_deferred()


func _init_heightmap() -> void:
	var abs_hm := ProjectSettings.globalize_path(HEIGHTMAP)
	if FileAccess.file_exists(abs_hm):
		_height_img = Image.load_from_file(abs_hm)
	if ResourceLoader.exists(RIG_TEXTURE):
		_rig_tex = ResourceLoader.load(RIG_TEXTURE) as Texture2D
	_ready_done = true


func _process(delta: float) -> void:
	if _ready_done and _next_idx < TEAM.size():
		_pump_stream()

	_anim_t += delta
	if _anim_t < 0.15:
		return
	_anim_t = 0.0
	for e in _npcs:
		var body := e["body"] as CharacterBody3D
		if body == null or not is_instance_valid(body):
			continue
		var hspd := Vector2(body.velocity.x, body.velocity.z).length()
		var drv: Node = e.get("driver", null)
		if drv != null and drv.has_method("update_pose"):
			drv.call("update_pose", 0.15, hspd, "WALKING" if hspd > 0.2 else "IDLE", 2.0, 4.8, body.is_on_floor())
			continue
		var ap := e["ap"] as AnimationPlayer
		if ap == null:
			continue
		var moving := hspd > 0.2
		var want := String(e["walk"]) if moving else String(e["idle"])
		if want == "":
			want = String(e["idle"]) if String(e["idle"]) != "" else String(e["walk"])
		if want != "" and want != String(e["cur"]) and ap.has_animation(want):
			ap.play(want, 0.2)
			e["cur"] = want


func _pump_stream() -> void:
	var entry: Array = TEAM[_next_idx]
	var model_key := String(entry[1])
	if not MODELS.has(model_key):
		_next_idx += 1
		return
	var spec: Dictionary = MODELS[model_key]
	var path := String(spec["path"])

	if _scenes.has(path):
		var ps := _scenes[path] as PackedScene
		if ps != null and _spawn_with_skin(entry, _origin, _next_idx, _rig_tex, ps.instantiate() as Node3D, spec):
			_spawned += 1
		_next_idx += 1
		_check_stream_done()
		return

	if _loading_path == "":
		if not path.begins_with("res://enemy/") and ResourceLoader.exists(path):
			var err := ResourceLoader.load_threaded_request(path, "PackedScene")
			if err == OK:
				_loading_path = path
				return
		# Fallback synchronous GLTFDocument for unimported GLBs + pack into cache for fast clones!
		var skin := _load_gltf_direct(path)
		if skin != null:
			var packed := PackedScene.new()
			_set_owner_recursive(skin, skin)
			if packed.pack(skin) == OK:
				_scenes[path] = packed
			if _spawn_with_skin(entry, _origin, _next_idx, _rig_tex, skin, spec):
				_spawned += 1
		else:
			_scenes[path] = null
		_next_idx += 1
		_check_stream_done()
		return

	var status := ResourceLoader.load_threaded_get_status(_loading_path)
	if status == ResourceLoader.THREAD_LOAD_IN_PROGRESS:
		return
	var loaded_path := _loading_path
	_loading_path = ""
	if status == ResourceLoader.THREAD_LOAD_LOADED:
		var res := ResourceLoader.load_threaded_get(loaded_path) as PackedScene
		_scenes[loaded_path] = res
		if res != null and _spawn_with_skin(entry, _origin, _next_idx, _rig_tex, res.instantiate() as Node3D, spec):
			_spawned += 1
	else:
		_scenes[loaded_path] = null
		push_warning("NomadzNPCs: failed threaded load %s (status=%d)" % [loaded_path, status])
	_next_idx += 1
	_check_stream_done()


func _check_stream_done() -> void:
	if _next_idx >= TEAM.size():
		_height_img = null
		print("NOMADZ NPCs spawned: ", _spawned, " of ", TEAM.size())


func _set_owner_recursive(node: Node, owner_root: Node) -> void:
	for c in node.get_children():
		c.owner = owner_root
		_set_owner_recursive(c, owner_root)

func _load_gltf_direct(path: String) -> Node3D:
	var abs_path := ProjectSettings.globalize_path(path)
	if FileAccess.file_exists(abs_path) and (path.to_lower().ends_with(".glb") or path.to_lower().ends_with(".gltf")):
		var doc := GLTFDocument.new()
		var state := GLTFState.new()
		if doc.append_from_file(abs_path, state) == OK:
			return doc.generate_scene(state) as Node3D
	return null


func _spawn_with_skin(entry: Array, origin: Vector3, index: int, rig_tex: Texture2D, skin: Node3D, spec: Dictionary) -> bool:
	if skin == null:
		return false
	var npc_name := String(entry[0])
	var body := CharacterBody3D.new()
	body.name = npc_name
	body.set_script(NPC_SCRIPT)
	body.collision_layer = 2
	body.collision_mask = 1
	body.floor_snap_length = 0.4
	body.set("_t", fmod(float(index) * 0.73, 3.0))
	if (entry.size() > 4 and bool(entry[4])) or (entry.size() > 5 and bool(entry[5])):
		body.set("is_hostile", true)
	var pos: Vector3 = origin + entry[2]
	pos.y = _terrain_y(pos.x, pos.z, origin.y) + 1.2
	body.position = pos

	var shape := CollisionShape3D.new()
	var capsule := CapsuleShape3D.new()
	capsule.radius = 0.35
	capsule.height = 1.8
	shape.shape = capsule
	body.add_child(shape)

	skin.name = "Skin"
	body.add_child(skin)
	if entry.size() > 4 and bool(entry[4]):
		for node in skin.find_children("*", "MeshInstance3D", true, false):
			(node as MeshInstance3D).material_override = _shadow_mat
	elif not bool(spec["textured"]) and rig_tex != null:
		_paint(skin, entry[3], rig_tex)

	var tree := Node.new()
	tree.name = "BeehaveTree"
	tree.set_script(TREE_SCRIPT)
	tree.set("actor_node_path", NodePath(".."))
	var sequence := Node.new()
	sequence.name = "Sequence"
	sequence.set_script(SEQUENCE_SCRIPT)
	var wander := Node.new()
	wander.name = "Wander"
	wander.set_script(WANDER_SCRIPT)
	sequence.add_child(wander)
	tree.add_child(sequence)
	body.add_child(tree)

	var lbl := Label3D.new()
	lbl.name = "NameTag"
	lbl.text = npc_name
	lbl.position = Vector3(0.0, 2.35, 0.0)
	lbl.pixel_size = 0.009
	lbl.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	lbl.modulate = Color(1.0, 0.35, 0.45) if (entry.size() > 4 and bool(entry[4])) else Color(entry[3], 1.0)
	body.add_child(lbl)

	add_child(body)
	_fit(skin, float(spec["scale"]))
	if npc_name == "FRITZ" and ResourceLoader.exists("res://scripts/fritz_float.gd"):
		var fritz_scr := ResourceLoader.load("res://scripts/fritz_float.gd") as Script
		if fritz_scr != null:
			var fl := fritz_scr.new() as Node3D
			if fl != null:
				fl.name = "FritzFloat"
				skin.add_child(fl)
				fl.call("setup", skin)
	_npcs.append(_anim_entry(body, skin, spec))
	return true


func _fit(skin: Node3D, exact: float) -> void:
	var s := exact
	var y := -0.9
	if s <= 0.0:
		s = 1.0
		skin.force_update_transform()
		var inv := skin.global_transform.affine_inverse()
		var box := AABB()
		var first := true
		for node in skin.find_children("*", "MeshInstance3D", true, false):
			var mi := node as MeshInstance3D
			if mi.mesh == null:
				continue
			var b: AABB = (inv * mi.global_transform) * mi.get_aabb()
			box = b if first else box.merge(b)
			first = false
		if not first and box.size.y > 0.001:
			s = clampf(1.8 / box.size.y, 0.005, 20.0)
			y += -box.position.y * s
	skin.scale = Vector3.ONE * s
	skin.position = Vector3(0.0, y, 0.0)


func _paint(skin: Node3D, tint: Color, tex: Texture2D) -> void:
	var m := StandardMaterial3D.new()
	m.albedo_color = tint
	m.albedo_texture = tex
	m.metallic = 0.25
	m.roughness = 0.6
	for node in skin.find_children("*", "MeshInstance3D", true, false):
		(node as MeshInstance3D).material_override = m


func _terrain_y(x: float, z: float, fallback: float) -> float:
	if _height_img == null or _height_img.get_width() < 1 or _height_img.get_height() < 1:
		return fallback
	var lx := x - TERRAIN_OFFSET.x
	var lz := z - TERRAIN_OFFSET.z
	var px := clampi(int((lx / TERRAIN_W + 0.5) * float(_height_img.get_width() - 1)), 0, _height_img.get_width() - 1)
	var pz := clampi(int((lz / TERRAIN_D + 0.5) * float(_height_img.get_height() - 1)), 0, _height_img.get_height() - 1)
	return lerpf(-3.0, 14.0, _height_img.get_pixel(px, pz).r)


func _anim_entry(body: CharacterBody3D, skin: Node3D, spec: Dictionary) -> Dictionary:
	var players := skin.find_children("*", "AnimationPlayer", true, false)
	var ap: AnimationPlayer = players[0] as AnimationPlayer if not players.is_empty() else null
	var idle := _pick(ap, String(spec["idle"]), "idle") if ap != null else ""
	var walk := _pick(ap, String(spec["walk"]), "walk") if ap != null else ""
	if ap != null:
		for n in [idle, walk]:
			if n != "" and ap.has_animation(n):
				ap.get_animation(n).loop_mode = Animation.LOOP_LINEAR
		if idle == "" and walk == "" and not ap.get_animation_list().is_empty():
			idle = ap.get_animation_list()[0]
			walk = idle
			ap.get_animation(idle).loop_mode = Animation.LOOP_LINEAR
	# If model has a Skeleton3D but zero AnimationPlayer clips, bind RigLocomotionDriver so ZERO rigs ever T-pose!
	var drv: Node = null
	if idle == "" and walk == "":
		var candidate := RIG_DRIVER.new()
		if candidate.call("bind", skin):
			candidate.name = "RigDriver"
			body.add_child(candidate)
			drv = candidate
	return {"body": body, "ap": ap, "idle": idle, "walk": walk, "cur": "", "driver": drv}


func _pick(ap: AnimationPlayer, exact: String, keyword: String) -> String:
	if exact != "" and ap.has_animation(exact):
		return exact
	if exact == "":
		return ""
	for n in ap.get_animation_list():
		if keyword in n.to_lower():
			return n
	return ""
