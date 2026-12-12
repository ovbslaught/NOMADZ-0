@tool
extends Node3D
# Destruction + hover test (2026-12-10). Reuses voxel_destruction.gd
# (click wall / B blast / R rebuild) and hover_vehicle.gd (WASD, Shift
# boost, Space drift). Camera follows the bike. --autotest drives it,
# blasts the wall, prints proof, quits.
var _bike: CharacterBody3D
var _wall: Node3D
var _cam: Camera3D

func _ready() -> void:
	_bike = get_node_or_null("HoverBike")
	_wall = get_node_or_null("VoxelWall")
	_cam = get_node_or_null("Camera3D")
	var body := StaticBody3D.new()
	body.name = "Gen_Ground"
	var cs := CollisionShape3D.new()
	var shape := BoxShape3D.new()
	shape.size = Vector3(120, 1, 120)
	cs.shape = shape
	cs.position = Vector3(0, -0.5, 0)
	body.add_child(cs)
	var mi := MeshInstance3D.new()
	var plane := PlaneMesh.new()
	plane.size = Vector2(120, 120)
	mi.mesh = plane
	var m := StandardMaterial3D.new()
	m.albedo_color = Color(0.13, 0.15, 0.17)
	m.roughness = 0.9
	mi.material_override = m
	body.add_child(mi)
	add_child(body)
	var l := Label3D.new()
	l.text = "WASD hover / Shift boost / Space drift\nClick wall / B blast / R rebuild"
	l.position = Vector3(0, 7, -14)
	l.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	l.font_size = 72
	l.pixel_size = 0.01
	add_child(l)
	if not Engine.is_editor_hint() and "--autotest" in OS.get_cmdline_user_args():
		_autotest()

func _process(delta: float) -> void:
	if Engine.is_editor_hint() or _bike == null or _cam == null:
		return
	var want := _bike.global_position + _bike.global_transform.basis.z * 11.0 + Vector3.UP * 5.0
	_cam.global_position = _cam.global_position.lerp(want, clampf(delta * 3.0, 0.0, 1.0))
	_cam.look_at(_bike.global_position + Vector3.UP * 1.0)

func _autotest() -> void:
	await get_tree().physics_frame
	var start := _bike.global_position
	var cells_before: int = (_wall.get("_cells") as Dictionary).size()
	_bike.set("test_throttle", 1.0)
	for i in 90:
		await get_tree().physics_frame
	_bike.set("test_throttle", 0.0)
	var removed: int = _wall.call("break_sphere", Vector3(0, 2.4, 0), 1.8)
	var moved := start.distance_to(_bike.global_position)
	print("AUTOTEST moved=", snappedf(moved, 0.01), " bike_y=", snappedf(_bike.global_position.y, 0.01),
		" cells_before=", cells_before, " removed=", removed,
		" cells_after=", (_wall.get("_cells") as Dictionary).size())
	get_tree().quit(0 if moved > 3.0 and removed > 0 and _bike.global_position.y > 0.3 else 1)
