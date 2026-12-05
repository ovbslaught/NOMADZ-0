extends Camera3D

@export var target_path: NodePath = "../Player"
@export var offset: Vector3 = Vector3(0, 4, 8)
@export var smooth_speed: float = 5.0

var target: Node3D

func _ready() -> void:
	target = get_node_or_null(target_path)
	if not target:
		push_warning("CameraFollow: target not found at " + str(target_path))

func _process(delta: float) -> void:
	if not target:
		return
	var desired := target.global_position + offset
	global_position = global_position.lerp(desired, smooth_speed * delta)
	look_at(target.global_position + Vector3(0, 1.5, 0))
