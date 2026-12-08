extends SceneTree

# Rig inspector: loads every model in the swap roster, reports skeleton
# bones + animation clips. Run: godot --headless --path . -s res://test/inspect_rigs.gd
# Test tooling only; prints RIG_INSPECT lines and quits.

const PATHS := [
	"res://assets/sketchfab/sol_x_forge7_v2.glb",
	"res://assets/sketchfab/space_survivor_26_sx66.glb",
	"res://assets/sketchfab/astronaut_7_tbdq.glb",
	"res://assets/sketchfab/tantalus_pilot_02.glb",
	"res://assets/sketchfab/male_base_mesh.glb",
	"res://assets/sketchfab/deadpool_rigged.glb",
	"res://assets/sketchfab/meka.glb",
	"res://assets/sketchfab/DarthVader.fbx",
	"res://assets/sketchfab/Dragon.fbx",
	"res://assets/sketchfab/astronaught_3_1.fbx",
]


func _find(n: Node, cls: String) -> Node:
	if n.get_class() == cls:
		return n
	for c in n.get_children():
		var r := _find(c, cls)
		if r:
			return r
	return null


func _init() -> void:
	for p in PATHS:
		var ps := load(p) as PackedScene
		if ps == null:
			print("RIG_INSPECT path=", p, " LOAD_FAILED")
			continue
		var inst := ps.instantiate()
		var skel := _find(inst, "Skeleton3D") as Skeleton3D
		var ap := _find(inst, "AnimationPlayer") as AnimationPlayer
		var bones := skel.get_bone_count() if skel else 0
		var clips: Array = ap.get_animation_list() if ap else []
		print("RIG_INSPECT path=", p, " skeleton=", skel != null,
			" bones=", bones, " anim_player=", ap != null, " clips=", clips)
		inst.free()
	print("RIG_INSPECT done")
	quit()
