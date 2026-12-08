extends SceneTree

# Headless model inspector: bones + animation clips per model file.
# Run from the canon worktree after --import:
#   godot --headless --path . -s res://test/inspect_models.gd -- \
#     res://assets/sketchfab/<file> [...]
# Prints MODEL_INFO lines, one per file. Exits 0.

func _init() -> void:
	var args := OS.get_cmdline_user_args()
	for path in args:
		var ps := load(path) as PackedScene
		if ps == null:
			print("MODEL_INFO path=", path, " LOAD_FAIL")
			continue
		var inst := ps.instantiate() as Node3D
		if inst == null:
			print("MODEL_INFO path=", path, " INSTANTIATE_FAIL")
			continue
		var bones := 0
		for c in inst.find_children("*", "Skeleton3D", true, false):
			bones = (c as Skeleton3D).get_bone_count()
			break
		var clips: Array = []
		for c in inst.find_children("*", "AnimationPlayer", true, false):
			clips = (c as AnimationPlayer).get_animation_list()
			break
		var meshes := 0
		for c in inst.find_children("*", "MeshInstance3D", true, false):
			meshes += 1
		print("MODEL_INFO path=", path, " bones=", bones,
			" clips=", clips, " meshes=", meshes)
		inst.free()
	quit(0)
