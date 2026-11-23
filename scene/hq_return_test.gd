extends Node
# HQ return-to-HQ headless proof — entry scene (additive test only).
# Spawns the persistent driver as a direct child of the tree root,
# then hands over to the HQ hub. The driver survives scene changes;
# this scene root is freed by the change. Gameplay never touches it.

func _ready() -> void:
	var driver: Node = load("res://scene/hq_return_driver.gd").new()
	driver.name = "HQReturnTestDriver"
	# _ready runs while the tree is busy setting up children: both
	# calls must be deferred, in this order, or add_child fails.
	get_tree().root.add_child.call_deferred(driver)
	get_tree().change_scene_to_file.call_deferred("res://scene/hq_hub.tscn")
