extends Node3D
## THE EYE (2026-12-10) - the corrupted Helix Nebula, NGC 7293.
## Brett: "deep deep far off... menacing staring at you but you can't get
## to it." So it is not a place. Every frame it re-pins itself to a fixed
## direction and a fixed distance from the ACTIVE CAMERA: fly at it for an
## hour and it is exactly as far away, exactly as big, still staring.
## If the camera's far plane is shorter than the distance, both distance
## and size scale down together, so the angular size never changes and it
## works dropped into any scene. Own procedural shader, no image.
## Use: add this script as a Node3D in any scene (or instance
## eye_norfolk_base.tscn, which already has it). Hidden below ground.

@export var sky_direction := Vector3(0.20, 0.27, -1.0)  # NNE, ~15 deg up
@export var distance_m := 1500.0
@export var size_m := 580.0  # at distance_m; huge on purpose
@export var hide_below_y := -12.0  # no Eye in the tunnels
@export var corruption := 0.55

var _quad: MeshInstance3D
var last_distance := 0.0  # read by the autotest

func _ready() -> void:
	_quad = MeshInstance3D.new()
	_quad.name = "EyeQuad"
	var q := QuadMesh.new()
	q.size = Vector2.ONE
	_quad.mesh = q
	var path := "res://shaders/corrupted_eye.gdshader"
	if ResourceLoader.exists(path):
		var m := ShaderMaterial.new()
		m.shader = load(path)
		m.set_shader_parameter("corruption", corruption)
		_quad.material_override = m
	# Never culled by its own bounds, never lit, never shadowed.
	_quad.custom_aabb = AABB(Vector3(-2, -2, -2), Vector3(4, 4, 4))
	_quad.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(_quad)

func _process(_delta: float) -> void:
	var cam := get_viewport().get_camera_3d()
	if cam == null:
		return
	visible = cam.global_position.y > hide_below_y
	if not visible:
		return
	var used := minf(distance_m, cam.far * 0.85)
	last_distance = used
	global_position = cam.global_position + sky_direction.normalized() * used
	var s := size_m * used / distance_m
	_quad.scale = Vector3(s, s, 1.0)
	# Face the camera dead on. It does not look away.
	if global_position.distance_to(cam.global_position) > 0.01:
		look_at(cam.global_position, Vector3.UP)
