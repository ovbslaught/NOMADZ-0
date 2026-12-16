extends "res://scripts/player_controller.gd"
## NOMADZ universal character tree (VM-built Dec 13 2026).
## Drag a GLB under Model in the editor, OR set model_scene / model_path below.
## PC graft Dec 13 2026: extends canon scripts/player_controller.gd (9,739 B,
## sha 944c13be...) so input/velocity/camera are the canon controller, one
## script only. This layer loads the model, finds AnimationPlayer/Skeleton3D, plays
## idle/walk/run by horizontal speed. Gear hooks are empty on purpose
## (cannon/blade/board digitize in later; no fake primitives).

@export var character_name: String = "sol"
@export var model_scene: PackedScene
@export_file("*.glb", "*.gltf", "*.tscn") var model_path: String = "res://assets/avatars/sol_quaternius_animated.glb"
@export_group("Material Slots")
@export var body_material_override: Material
@export var head_material_override: Material
@export_group("Animation")
@export var walk_speed: float = 0.25
@export var run_speed: float = 3.2
@export var idle_clip: String = "idle"
@export var walk_clip: String = "walk"
@export var run_clip: String = "run"

var animation_player: AnimationPlayer
var skeleton: Skeleton3D
var current_clip: String = ""

func _ready() -> void:
	super()
	$CameraPivot/SpringArm3D.add_excluded_object(get_rid())
	if $Model.get_child_count() == 0:
		var scene: PackedScene = model_scene
		if scene == null and model_path != "":
			scene = load(model_path)
		if scene != null:
			$Model.add_child(scene.instantiate())
	_bind_model()

func set_model(path: String, roster_name: String = "") -> bool:
	## Roster swap: same tree, different mesh. Returns false if the file won't load.
	var scene: PackedScene = load(path)
	if scene == null:
		return false
	for c in $Model.get_children():
		$Model.remove_child(c)
		c.queue_free()
	model_path = path
	if roster_name != "":
		character_name = roster_name
	$Model.add_child(scene.instantiate())
	_bind_model()
	return true

func _bind_model() -> void:
	animation_player = null
	skeleton = null
	current_clip = ""
	_find($Model)
	if body_material_override != null:
		for m in _meshes($Model):
			m.material_override = body_material_override
	play_clip(idle_clip)

func _find(n: Node) -> void:
	if n is AnimationPlayer and animation_player == null:
		animation_player = n
	if n is Skeleton3D and skeleton == null:
		skeleton = n
	for c in n.get_children():
		_find(c)

func _meshes(n: Node) -> Array:
	var out := []
	if n is MeshInstance3D:
		out.append(n)
	for c in n.get_children():
		out += _meshes(c)
	return out

func resolve_clip(wanted: String) -> String:
	## Exact name first, then aliases (stand=idle), then substring. "" = model lacks it.
	if animation_player == null:
		return ""
	var clips := animation_player.get_animation_list()
	if wanted in clips:
		return wanted
	var aliases := {"idle": ["stand", "standing"], "walk": ["walking"], "run": ["running", "jog"]}
	for a in aliases.get(wanted, []):
		if a in clips:
			return a
	for c in clips:
		if wanted in c.to_lower():
			return c
	return ""

func play_clip(wanted: String) -> String:
	var clip := resolve_clip(wanted)
	if clip != "" and clip != current_clip:
		animation_player.play(clip)
		current_clip = clip
	return clip

func _physics_process(delta: float) -> void:
	super(delta)
	var speed := Vector2(velocity.x, velocity.z).length()
	if speed >= run_speed:
		play_clip(run_clip)
	elif speed >= walk_speed:
		play_clip(walk_clip)
	else:
		play_clip(idle_clip)
