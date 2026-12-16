extends "res://scripts/orbital_camera.gd"
## Starter orbital camera as player_3d.gd's CameraHolder.
## player_3d.gd hard-requires $CameraHolder/Camera3D (direct child) and
## owns right-stick yaw itself; the starter orbital script keeps mouse
## orbit, right-stick pitch, zoom and the SpringArm. Camera3D copies the
## spring arm end every frame so collision/zoom still move the real camera.

func _process(delta: float) -> void:
	var yaw := rotation.y
	super(delta)
	rotation.y = yaw # pad yaw is player_3d's; do not double-rotate
	var arm_end := get_node_or_null("SpringArm/ArmEnd") as Node3D
	var cam := get_node_or_null("Camera3D") as Camera3D
	if arm_end and cam:
		cam.global_transform = arm_end.global_transform
