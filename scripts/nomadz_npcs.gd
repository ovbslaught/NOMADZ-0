extends Node3D
## The NOMADZ team, alive in Norfolk. Runtime spawner using real rigged
## Sketchfab, BlendKit, and Player models (zero Rigify ball-character stand-ins).

@export var team_enabled: bool = true

const NPC_SCRIPT := preload("res://scripts/ai_test_npc.gd")
const TREE_SCRIPT := preload("res://addons/beehave/nodes/beehave_tree.gd")
const SEQUENCE_SCRIPT := preload("res://addons/beehave/nodes/composites/sequence.gd")
const WANDER_SCRIPT := preload("res://scripts/wander_action.gd")
const RIG_TEXTURE := "res://assets/bk_assets/scenes/odyssey/textures/Space01_albedo.png"
const HEIGHTMAP := "res://assets/norfolk/north-norfolk-heightmap.png"
const TERRAIN_OFFSET := Vector3(-3788.5, 0.0, -835.0)
const TERRAIN_W := 10287.0
const TERRAIN_D := 5502.0

const MODELS := {
	"coat": {
		"path": "res://assets/bk_assets/models/cyberpunk-rigged-character/cyberpunk-rigged-character_gltf_godot.glb",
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
}

const TEAM := [
	["FRITZ", "officer", Vector3(4, 0, -8), Color(0.2, 0.8, 1.0)],
	["NORA", "hero", Vector3(-4, 0, -9), Color(0.75, 0.85, 1.0)],
	["SPIFF", "pilot", Vector3(8, 0, -12), Color(1.0, 0.55, 0.15)],
	["ASH", "coat", Vector3(-8, 0, -12), Color(0.65, 0.65, 0.7)],
	["NODE", "rig", Vector3(11, 0, -6), Color(0.3, 1.0, 0.6)],
	["SIFT", "coat", Vector3(-11, 0, -6), Color(1.0, 0.35, 0.8)],
	["ROOK", "pilot", Vector3(14, 0, -15), Color(0.9, 0.25, 0.2)],
	["JONAH", "rig", Vector3(-14, 0, -15), Color(0.25, 0.5, 0.9)],
	["RIAHN", "coat", Vector3(6, 0, -18), Color(0.55, 0.3, 0.9)],
	["PROXY", "rig", Vector3(-6, 0, -18), Color(0.35, 0.35, 0.4)],
	["BENSON BYTEZ", "unit001", Vector3(0, 0, -14), Color(1.0, 0.85, 0.25)],
	["MERLIN", "dragonkin", Vector3(0, 0, -22), Color(0.45, 0.9, 0.9)],
	["SHADOW CRYPTID", "bloodfang", Vector3(18, 0, -24), Color(0.05, 0.05, 0.08), true],
	["SHADOW CRYPTID 2", "golem", Vector3(-18, 0, -24), Color(0.05, 0.05, 0.08), true],
	["SHADOW CRYPTID 3", "coat", Vector3(2, 0, -28), Color(0.05, 0.05, 0.08), true],
]

var _npcs: Array[Dictionary] = []
var _scenes: Dictionary = {}
var _height_img: Image
var _anim_t := 0.0


func _ready() -> void:
	if not team_enabled or Engine.is_editor_hint():
		return
	var player := get_node_or_null("../Player") as Node3D
	var origin := player.global_position if player else global_position
	if ResourceLoader.exists(HEIGHTMAP):
		var hm_tex := ResourceLoader.load(HEIGHTMAP) as Texture2D
		if hm_tex != null:
			_height_img = hm_tex.get_image()
	if _height_img == null:
		var abs_hm := ProjectSettings.globalize_path(HEIGHTMAP)
		if FileAccess.file_exists(abs_hm):
			_height_img = Image.load_from_file(abs_hm)
	var rig_tex: Texture2D = ResourceLoader.load(RIG_TEXTURE) as Texture2D if ResourceLoader.exists(RIG_TEXTURE) else null
	var spawned := 0
	for i in TEAM.size():
		if _spawn(TEAM[i], origin, i, rig_tex):
			spawned += 1
	print("NOMADZ NPCs spawned: ", spawned, " of ", TEAM.size())


func _spawn(entry: Array, origin: Vector3, index: int, rig_tex: Texture2D) -> bool:
	var npc_name := String(entry[0])
	var model_key := String(entry[1])
	if not MODELS.has(model_key):
		return false
	var spec: Dictionary = MODELS[model_key]
	var skin := _instantiate_skin(String(spec["path"]))
	if skin == null:
		push_warning("NomadzNPCs: skipping %s, model not loadable: %s" % [npc_name, spec["path"]])
		return false

	var body := CharacterBody3D.new()
	body.name = npc_name
	body.set_script(NPC_SCRIPT)
	body.collision_layer = 2
	body.collision_mask = 1
	body.floor_snap_length = 0.4
	body.set("_t", fmod(float(index) * 0.73, 3.0))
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
		var sm := StandardMaterial3D.new()
		sm.albedo_color = Color(0.02, 0.02, 0.04)
		sm.roughness = 1.0
		sm.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		for node in skin.find_children("*", "MeshInstance3D", true, false):
			(node as MeshInstance3D).material_override = sm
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


func _instantiate_skin(path: String) -> Node3D:
	if _scenes.has(path):
		var cached := _scenes[path] as PackedScene
		return cached.instantiate() as Node3D if cached != null else null
	if ResourceLoader.exists(path):
		var ps := ResourceLoader.load(path) as PackedScene
		if ps != null:
			_scenes[path] = ps
			return ps.instantiate() as Node3D
	var abs_path := ProjectSettings.globalize_path(path)
	if FileAccess.file_exists(abs_path) and (path.to_lower().ends_with(".glb") or path.to_lower().ends_with(".gltf")):
		var doc := GLTFDocument.new()
		var state := GLTFState.new()
		if doc.append_from_file(abs_path, state) == OK:
			return doc.generate_scene(state) as Node3D
	_scenes[path] = null
	return null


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
	if players.is_empty():
		return {"body": body, "ap": null, "idle": "", "walk": "", "cur": ""}
	var ap := players[0] as AnimationPlayer
	var idle := _pick(ap, String(spec["idle"]), "idle")
	var walk := _pick(ap, String(spec["walk"]), "walk")
	for n in [idle, walk]:
		if n != "" and ap.has_animation(n):
			ap.get_animation(n).loop_mode = Animation.LOOP_LINEAR
	return {"body": body, "ap": ap, "idle": idle, "walk": walk, "cur": ""}


func _pick(ap: AnimationPlayer, exact: String, keyword: String) -> String:
	if exact != "" and ap.has_animation(exact):
		return exact
	if exact == "":
		return ""
	for n in ap.get_animation_list():
		if keyword in n.to_lower():
			return n
	return ""


func _process(delta: float) -> void:
	_anim_t += delta
	if _anim_t < 0.15:
		return
	_anim_t = 0.0
	for npc in _npcs:
		var ap := npc["ap"] as AnimationPlayer
		if ap == null or not is_instance_valid(ap):
			continue
		var body := npc["body"] as CharacterBody3D
		if not is_instance_valid(body):
			continue
		var speed := Vector2(body.velocity.x, body.velocity.z).length()
		var want := String(npc["idle"]) if body.name == "FRITZ" else String(npc["walk"] if speed >= 0.4 else npc["idle"])
		if want == String(npc["cur"]):
			continue
		npc["cur"] = want
		if want == "":
			ap.pause()
		else:
			ap.play(want, 0.18)
