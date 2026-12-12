extends Node3D

func _ready() -> void:
	var count := get_child_count()
	var valid := 0
	print("[BATCH1-VERIFY] Loaded Batch1Showcase with ", count, " prefab instances.")
	for child in get_children():
		var col := child.get_node_or_null("CollisionShape3D")
		var vis := child.get_node_or_null("VisualModel")
		if col != null and vis != null:
			valid += 1
		print("[BATCH1-VERIFY]   -> ", child.name, " (", child.get_class(), ") | Collision=", col != null, " | VisualModel=", vis != null)
	print("[BATCH1-VERIFY] SUMMARY: ", valid, "/", count, " PREFABS FULLY VERIFIED WITH 3D VISUAL MODEL + COLLISION.")
