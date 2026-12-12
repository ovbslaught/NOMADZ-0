@tool
extends Node3D
# Floor + signs for clip_voxel_test.tscn (billboard trees, voxel wall, clip snap).
const P := preload("res://scripts/proc_primitives.gd")

func _ready() -> void:
	P.clear_generated(self)
	P.environment(self, true, Color(0.1, 0.05, 0.15), 0.45)
	var g: Node3D = P.gen(self, "TestGround")
	P.floor_box(g, "Ground", Vector2(80, 60), Color(0.14, 0.2, 0.18))
	P.label(g, "CLICK wall / B blast / R rebuild", Vector3(0, 6.2, -8), Color(1, 0.6, 0.8), 96)
	P.label(g, "clip_snap: set ClipSnap.clip_path (.ogv), call play_clip()", Vector3(0, 5.2, -8), Color(0.7, 0.9, 1), 64)
