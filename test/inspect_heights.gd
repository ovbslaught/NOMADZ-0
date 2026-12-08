extends SceneTree

# Rig height probe: instantiates the FBX models, measures the combined
# mesh AABB height so the swap registry can scale each model to Sol's
# ~0.87 m in-game height. Run: godot --headless --path . -s res://test/inspect_heights.gd

const PATHS := [
	"res://assets/sketchfab/DarthVader.fbx",
	"res://assets/sketchfab/Dragon.fbx",
	"res://assets/sketchfab/astronaught_3_1.fbx",
	"res://assets/sketchfab/astronaut_7_tbdq.glb",
	"res://assets/sketchfab/deadpool_rigged.glb",
	"res://assets/sketchfab/male_base_mesh.glb",
	"res://assets/sketchfab/tantalus_pilot_02.glb",
]

var _frame := 0
var _insts: Array = []


func _aabb(n: Node, out: AABB, first: bool) -> Array:
	for c in n.get_children():
		if c is MeshInstance3D:
			var mi := c as MeshInstance3D
			var a: AABB = mi.global_transform * mi.get_aabb()
			if first:
				out = a
				first = false
			else:
				out = out.merge(a)
		var r := _aabb(c, out, first)
		out = r[0]
		first = r[1]
	return [out, first]


func _initialize() -> void:
	for p in PATHS:
		var ps := load(p) as PackedScene
		if ps == null:
			print("HEIGHT path=", p, " LOAD_FAILED")
			continue
		var inst := ps.instantiate()
		root.add_child(inst)
		_insts.append([p, inst])


func _process(_delta: float) -> bool:
	_frame += 1
	if _frame < 2:
		return false
	for pair in _insts:
		var r := _aabb(pair[1], AABB(), true)
		var a: AABB = r[0]
		print("HEIGHT path=", pair[0], " size=", a.size, " pos=", a.position)
	print("HEIGHT done")
	quit()
	return true
