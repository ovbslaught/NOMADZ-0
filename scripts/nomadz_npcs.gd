extends Node3D
## The NOMADZ team, alive in Norfolk. Runtime spawner, no new addon.
##
## Every NPC reuses the ai_test brain exactly: scripts/ai_test_npc.gd
## (Synapse owns Idle/Wander state) + a Beehave tree whose only leaf is
## scripts/wander_action.gd (Beehave owns movement). One driver each.
##
## Skins are Brett's roster models already in the project, each PackedScene
## loaded once and instanced: coat guy, player.glb rig, Tantalus pilot,
## ball character. player.glb shipped with 0 images, so its instances get
## one shared texture off Brett's disk (odyssey Space01 albedo) tinted per
## Nomad. The male base mesh is left out on purpose: no animations, rest
## pose. Space survivor is not used.
##
## Light on purpose: 12 bodies, no shadows added, NPCs on collision layer 2
## (the player never gets blocked by them), animation state checked a few
## times a second, nothing generated in the editor.

@export var team_enabled: bool = true

const NPC_SCRIPT := preload("res://scripts/ai_test_npc.gd")
const TREE_SCRIPT := preload("res://addons/beehave/nodes/beehave_tree.gd")
const SEQUENCE_SCRIPT := preload("res://addons/beehave/nodes/composites/sequence.gd")
const WANDER_SCRIPT := preload("res://scripts/wander_action.gd")
const RIG_TEXTURE := "res://assets/bk_assets/scenes/odyssey/textures/Space01_albedo.png"
const HEIGHTMAP := "res://assets/norfolk/bayview-heightmap.png"

# model key -> path / exact scale (0 = auto-fit like CharacterRoster) /
# idle+walk clip guesses (fuzzy fallback by keyword)
const MODELS := {
	"coat": {
		"path": "res://assets/bk_assets/models/cyberpunk-rigged-character/cyberpunk-rigged-character_gltf_godot.glb",
		"scale": 1.0, "idle": "Hard stand", "walk": "Walk (1_24)", "textured": true},
	"rig": {
		"path": "res://assets/characters/roster/player.glb",
		"scale": 0.0, "idle": "Idle-cycle", "walk": "walking_nogun-cycle", "textured": false},
	"pilot": {
		"path": "res://assets/characters/roster/tantalus-pilot-02.glb",
		# Exact 1.0: GLB root scale is 0.01 (cm bones, 1.858 m mesh), so
		# AABB auto-fit saw 0.0186 m and clamped to 20x = ~37 m giant.
		"scale": 1.0, "idle": "", "walk": "walk-normal", "textured": true},
	"ball": {
		"path": "res://assets/bk_assets/models/ball-character-with-arms-and-legs-rig/ball-character-with-arms-and-legs-rig_gltf_godot.glb",
		"scale": 0.0, "idle": "", "walk": "", "textured": true},
}

# name / model / offset from player spawn (metres) / label+tint colour.
# Ring around spawn, clear of the glitch panel and the underground shaft.
const TEAM := [
	["FRITZ", "coat", Vector3(8, 0, -4), Color(0.2, 0.8, 1.0)],
	["NORA", "rig", Vector3(-8, 0, -5), Color(0.75, 0.85, 1.0)],
	["SPIFF", "pilot", Vector3(12, 0, 4), Color(1.0, 0.55, 0.15)],
	["ASH", "coat", Vector3(-13, 0, 3), Color(0.65, 0.65, 0.7)],
	["NODE", "rig", Vector3(6, 0, 10), Color(0.3, 1.0, 0.6)],
	["SIFT", "coat", Vector3(-6, 0, 11), Color(1.0, 0.35, 0.8)],
	["ROOK", "pilot", Vector3(18, 0, -10), Color(0.9, 0.25, 0.2)],
	["JONAH", "rig", Vector3(-18, 0, -9), Color(0.25, 0.5, 0.9)],
	["RIAHN", "coat", Vector3(16, 0, 13), Color(0.55, 0.3, 0.9)],
	["PROXY", "rig", Vector3(-16, 0, 14), Color(0.35, 0.35, 0.4)],
	["BENSON BYTEZ", "ball", Vector3(0, 0, 16), Color(1.0, 0.85, 0.25)],
	["MERLIN", "coat", Vector3(0, 0, -16), Color(0.45, 0.9, 0.9)],
	# Brett Dec 10: shadow figures stay, same size as characters (1.81 m
	# coat rig), as cryptids. 5th field = shadow material, no label colour.
	["SHADOW CRYPTID", "coat", Vector3(24, 0, -18), Color(0.05, 0.05, 0.08), true],
	["SHADOW CRYPTID 2", "coat", Vector3(-24, 0, 18), Color(0.05, 0.05, 0.08), true],
	["SHADOW CRYPTID 3", "coat", Vector3(2, 0, 26), Color(0.05, 0.05, 0.08), true],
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
	_height_img = (load(HEIGHTMAP) as Texture2D).get_image()
	var rig_tex := load(RIG_TEXTURE) as Texture2D
	var spawned := 0
	for i in TEAM.size():
		if _spawn(TEAM[i], origin, i, rig_tex):
			spawned += 1
	print("NOMADZ NPCs spawned: ", spawned, " of ", TEAM.size())

func _spawn(entry: Array, origin: Vector3, index: int, rig_tex: Texture2D) -> bool:
	var npc_name := String(entry[0])
	var spec: Dictionary = MODELS[entry[1]]
	var packed := _scene(String(spec["path"]))
	if packed == null:
		push_warning("NomadzNPCs: skipping %s, model not loadable: %s" % [npc_name, spec["path"]])
		return false

	var body := CharacterBody3D.new()
	body.name = npc_name
	body.set_script(NPC_SCRIPT)
	body.collision_layer = 2
	body.collision_mask = 1
	body.floor_snap_length = 0.4
	# Stagger the Synapse Idle/Wander clock so the team never moves as one.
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

	var skin := packed.instantiate() as Node3D
	if skin == null:
		body.free()
		return false
	skin.name = "Skin"
	body.add_child(skin)
	if entry.size() > 4 and bool(entry[4]):
		var sm := StandardMaterial3D.new()
		sm.albedo_color = Color(0.02, 0.02, 0.04)
		sm.roughness = 1.0
		sm.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		for node in skin.find_children("*", "MeshInstance3D", true, false):
			(node as MeshInstance3D).material_override = sm
	elif not bool(spec["textured"]):
		_paint(skin, entry[3], rig_tex)

	# NameLabel removed 2026-12-12 (Brett)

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

	add_child(body)
	_fit(skin, float(spec["scale"]))
	if npc_name == "FRITZ" and ResourceLoader.exists("res://scripts/fritz_float.gd"):
		# Brett Dec 10: Fritz floats, relaxed, tiny stardust, NO board (the
		# silver board is Sol's). Skin only -- capsule/brain/wander untouched.
		var fl: Node3D = load("res://scripts/fritz_float.gd").new()
		fl.name = "FritzFloat"; skin.add_child(fl); fl.call("setup", skin)
	_npcs.append(_anim_entry(body, skin, spec))
	return true

func _scene(path: String) -> PackedScene:
	if not _scenes.has(path):
		_scenes[path] = ResourceLoader.load(path) as PackedScene if ResourceLoader.exists(path) else null
	return _scenes[path]

## Same fit as CharacterRoster: capsule centre is the body origin, feet at
## y=-0.9. Exact scale for the coat guy (known good in game), AABB auto-fit
## to 1.8 m for the rest.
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

## Bayview heightmap, same numbers as norfolk_graybox.gd (2710x2396 m,
## -3..14 m, TRUE 1:1 metres), so NPCs land on the ground instead of dropping in.
func _terrain_y(x: float, z: float, fallback: float) -> float:
	if _height_img == null:
		return fallback
	var px := clampi(int((x / 2710.0 + 0.5) * _height_img.get_width()), 0, _height_img.get_width() - 1)
	var pz := clampi(int((z / 2396.0 + 0.5) * _height_img.get_height()), 0, _height_img.get_height() - 1)
	return lerpf(-3.0, 14.0, _height_img.get_pixel(px, pz).r)

# --- animation: idle/walk from the rig's own clips, by body speed ----------

func _anim_entry(body: CharacterBody3D, skin: Node3D, spec: Dictionary) -> Dictionary:
	var players := skin.find_children("*", "AnimationPlayer", true, false)
	if players.is_empty():
		return {"body": body, "ap": null, "idle": "", "walk": "", "cur": ""}
	var ap := players[0] as AnimationPlayer
	var idle := _pick(ap, String(spec["idle"]), "idle")
	var walk := _pick(ap, String(spec["walk"]), "walk")
	for n in [idle, walk]:
		if n != "":
			ap.get_animation(n).loop_mode = Animation.LOOP_LINEAR
	return {"body": body, "ap": ap, "idle": idle, "walk": walk, "cur": ""}

func _pick(ap: AnimationPlayer, exact: String, keyword: String) -> String:
	if exact != "" and ap.has_animation(exact):
		return exact
	if exact == "":
		return ""  # no clip of this kind on this rig; do not guess one in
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
		if ap == null:
			continue
		var body := npc["body"] as CharacterBody3D
		var speed := Vector2(body.velocity.x, body.velocity.z).length()
		var want := String(npc["idle"]) if body.name == "FRITZ" else String(npc["walk"] if speed >= 0.4 else npc["idle"]) # floating, not marching
		if want == String(npc["cur"]):
			continue
		npc["cur"] = want
		if want == "":
			ap.pause()  # walk-only rig standing still, not marching in place
		else:
			ap.play(want, 0.18)
