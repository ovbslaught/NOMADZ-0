extends Node3D
## Ship scene only (2026-12-10): start in first person. Reuses the shared
## camera_mode.gd (V / R3 still toggles) instead of forking it; this just
## flips its starting state and pulls the spring in. No Cogito autoloads.

func _ready() -> void:
	if Engine.is_editor_hint():
		return
	var mode := get_parent().get_node_or_null("CameraMode")
	if mode:
		mode.set("_fp", true)
	var arm := get_parent().get_node_or_null("CameraPivot/SpringArm3D") as SpringArm3D
	if arm:
		arm.spring_length = 0.0
