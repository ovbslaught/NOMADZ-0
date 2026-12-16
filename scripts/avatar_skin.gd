@tool
extends Node3D
## NOMADZ hybrid avatar: rigged vertex-painted mesh + pixelated likeness card.
##
## Why hybrid: the light rigged body has 55 head verts - vertex paint alone
## can never be a face. The mesh carries silhouette/animation/palette from
## every angle; a cutout bust card (head+shoulders, same pixel shader) carries
## the actual likeness from the front and fades out before it can look flat
## from the side/back. No UVs, no per-character textures on the mesh, one
## 512px PNG per Nomad.
##
## UNTESTED IN GODOT (built on the VM, editor was busy with other lanes).
## First run, pin exactly three things by eye: front_sign_z (card on the chest
## vs the back / mirrored), card_width_m, card_forward_m. Everything else is
## plain engine API.
##
## Use: put avatar_skin.gd + avatar_pixel.gdshader in the same folder, then
##   var s := AvatarSkinScript.new()  # or attach to a Node3D in a scene
##   s.model_path = "res://assets/characters/avatars/fritz_forge7_vertex.glb"
##   s.card_path  = "res://assets/characters/avatars/fritz_card.png"
##   npc.add_child(s)
## Or call dress_existing(model_node) on a body the NPC spawner already made.

@export var model_path := ""
@export var card_path := ""
@export var character_height_m := 1.80
@export var card_width_m := 0.52        # head+shoulders, NOT full torso width
@export var card_forward_m := 0.15      # just proud of the chest/face plane
@export var front_sign_z := -1.0        # Godot forward is -Z; flip if the import faces +Z
@export var pixel_cells := 110.0
@export var card_enabled := true

var _card: MeshInstance3D
var _card_mat: ShaderMaterial

func _ready() -> void:
	if model_path != "" and Engine.is_editor_hint() and ResourceLoader.exists(model_path):
		# Editor: runtime GLTF gives ImporterMeshInstance3D placeholders that
		# do not render; the imported PackedScene does. Generated children
		# have no owner, so nothing extra is serialized into the scene.
		var ps := load(model_path) as PackedScene
		if ps != null:
			var em := ps.instantiate() as Node3D
			add_child(em)
			dress_existing(em)
			play_clip("idle")
			return
	if model_path != "":
		# Runtime GLTF, NOT load(): no editor import/.import/UID needed, so a
		# busy editor never has to import 9 GLBs before this scene runs.
		var doc := GLTFDocument.new()
		var state := GLTFState.new()
		var err := doc.append_from_file(ProjectSettings.globalize_path(model_path), state)
		if err != OK:
			push_warning("avatar_skin: GLTF load failed %s %s" % [err, model_path]); return
		var model := doc.generate_scene(state) as Node3D
		if model == null:
			push_warning("avatar_skin: no scene from " + model_path); return
		add_child(model)
		dress_existing(model)
		play_clip("idle")
	elif card_path != "":
		_add_card(self)

func _shader() -> Shader:
	return load("res://shaders/avatar_pixel.gdshader") as Shader

## Posterised vertex-colour material on every surface + the card.
func dress_existing(model: Node3D) -> void:
	var mat := ShaderMaterial.new()
	mat.shader = _shader()
	mat.set_shader_parameter("use_texture", false)
	for n in model.find_children("*", "MeshInstance3D", true, false):
		var mi := n as MeshInstance3D
		if mi.mesh == null: continue
		for i in mi.mesh.get_surface_count():
			mi.set_surface_override_material(i, mat)
	if card_enabled and card_path != "":
		_add_card(self)

func _add_card(parent: Node3D) -> void:
	var img := Image.load_from_file(ProjectSettings.globalize_path(card_path))
	if img == null:
		push_warning("avatar_skin: cannot load card " + card_path); return
	var tex := ImageTexture.create_from_image(img)
	var aspect := float(tex.get_width()) / float(maxi(tex.get_height(), 1))
	var h := card_width_m / aspect
	var quad := QuadMesh.new()                 # faces +Z
	quad.size = Vector2(card_width_m, h)
	_card_mat = ShaderMaterial.new()
	_card_mat.shader = _shader()
	_card_mat.set_shader_parameter("use_texture", true)
	_card_mat.set_shader_parameter("albedo_tex", tex)
	_card_mat.set_shader_parameter("pixel_cells", pixel_cells)
	quad.material = _card_mat
	_card = MeshInstance3D.new()
	_card.name = "LikenessCard"
	_card.mesh = quad
	_card.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	# Top of the art sits a hair above the mesh head; card hangs over
	# head+shoulders and the vertex body takes over below it.
	_card.position = Vector3(0.0, character_height_m + 0.02 - h * 0.5,
			card_forward_m * front_sign_z)
	_card.rotation.y = 0.0 if front_sign_z > 0.0 else PI
	parent.add_child(_card)

func _process(_delta: float) -> void:
	if _card == null: return
	var cam := get_viewport().get_camera_3d()
	if cam == null: return
	# Front hemisphere only: full card facing you, gone by the side view,
	# vertex mesh alone from behind. Root-attached on purpose - a chest-bone
	# BoneAttachment3D follows idle sway but its rest orientation differs per
	# rig (Forge7 has no neck/head bone at all, spine_006 is the top), so root
	# is the placement that is right on every base without per-rig tuning.
	var fwd := global_transform.basis.z * front_sign_z
	var to_cam := (cam.global_position - global_position).normalized()
	var d := fwd.normalized().dot(to_cam)
	var a := smoothstep(0.05, 0.45, d)
	_card.visible = a > 0.02
	if _card.visible:
		_card_mat.set_shader_parameter("opacity", a)

func play_clip(clip: String) -> void:
	for n in find_children("*", "AnimationPlayer", true, false):
		var ap := n as AnimationPlayer
		if ap.has_animation(clip):
			ap.get_animation(clip).loop_mode = Animation.LOOP_LINEAR
			ap.play(clip)
