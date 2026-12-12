@tool
extends Node3D
# PIXEL/VOXEL DESTRUCTION (light slice) — small grid wall in ONE MultiMesh.
# Click = break a sphere of voxels where the camera ray hits; B = blast the
# center; R = rebuild. Debris is capped plain meshes with gravity, no physics
# bodies, so it stays snappy. Scale path: chunk this grid, don't grow it.
@export var grid := Vector3i(20, 12, 2)
@export var voxel := 0.4
@export var break_radius := 1.1
@export var max_debris := 28

var _cells: Dictionary = {} # Vector3i -> Color
var _mmi: MultiMeshInstance3D
var _debris: Array = [] # [MeshInstance3D, Vector3 velocity, float life]

func _ready() -> void:
	rebuild()

func rebuild() -> void:
	_cells.clear()
	for x in grid.x:
		for y in grid.y:
			for z in grid.z:
				# Atomic-age checker + peach band, pixel-art readable.
				var c := Color(0.85, 0.55, 0.4) if (x + y) % 2 == 0 else Color(0.2, 0.55, 0.6)
				if y == grid.y - 2:
					c = Color(1.0, 0.3, 0.7)
				_cells[Vector3i(x, y, z)] = c
	_refresh()

func _refresh() -> void:
	if not is_instance_valid(_mmi):
		_mmi = MultiMeshInstance3D.new()
		_mmi.name = "Gen_Voxels"
		add_child(_mmi)
	var mm := MultiMesh.new()
	mm.transform_format = MultiMesh.TRANSFORM_3D
	mm.use_colors = true
	var bm := BoxMesh.new()
	bm.size = Vector3.ONE * voxel * 0.96
	var mat := StandardMaterial3D.new()
	mat.vertex_color_use_as_albedo = true
	mat.roughness = 0.8
	bm.material = mat
	mm.mesh = bm
	mm.instance_count = _cells.size()
	var i := 0
	for cell in _cells:
		mm.set_instance_transform(i, Transform3D(Basis.IDENTITY, _center(cell)))
		mm.set_instance_color(i, _cells[cell])
		i += 1
	_mmi.multimesh = mm

func _center(cell: Vector3i) -> Vector3:
	return (Vector3(cell) + Vector3(0.5, 0.5, 0.5)
		- Vector3(grid.x, 0, grid.z) * 0.5) * voxel

func break_sphere(local_pos: Vector3, radius: float) -> int:
	var removed: Array[Vector3i] = []
	for cell in _cells:
		if _center(cell).distance_to(local_pos) <= radius:
			removed.append(cell)
	for cell in removed:
		_spawn_debris(_center(cell), _cells[cell])
		_cells.erase(cell)
	if not removed.is_empty():
		_refresh()
	return removed.size()

func _spawn_debris(pos: Vector3, color: Color) -> void:
	if Engine.is_editor_hint() or _debris.size() >= max_debris:
		return
	var mi := MeshInstance3D.new()
	var bm := BoxMesh.new()
	bm.size = Vector3.ONE * voxel * 0.7
	var m := StandardMaterial3D.new()
	m.albedo_color = color
	bm.material = m
	mi.mesh = bm
	mi.position = pos
	add_child(mi)
	var v := Vector3(randf_range(-2, 2), randf_range(2, 5), randf_range(1, 4))
	_debris.append([mi, v, 1.4])

func _process(delta: float) -> void:
	for d in _debris.duplicate():
		var mi: MeshInstance3D = d[0]
		d[1] = (d[1] as Vector3) + Vector3(0, -12, 0) * delta
		d[2] = float(d[2]) - delta
		mi.position += (d[1] as Vector3) * delta
		mi.rotate_x(delta * 6.0)
		if float(d[2]) <= 0.0:
			mi.queue_free()
			_debris.erase(d)

func _unhandled_input(event: InputEvent) -> void:
	if event is InputEventKey and event.pressed:
		match (event as InputEventKey).keycode:
			KEY_B: print("voxel blast removed ", break_sphere(Vector3(0, grid.y * voxel * 0.5, 0), break_radius * 1.6))
			KEY_R: rebuild()
	elif event is InputEventMouseButton and event.pressed \
			and (event as InputEventMouseButton).button_index == MOUSE_BUTTON_LEFT:
		var cam := get_viewport().get_camera_3d()
		if cam == null:
			return
		var at := (event as InputEventMouseButton).position
		var from := to_local(cam.project_ray_origin(at))
		var dir := (global_transform.basis.inverse() * cam.project_ray_normal(at)).normalized()
		for step in 400: # 0.1m march, 40m max: no physics needed
			var p := from + dir * float(step) * 0.1
			var cell := Vector3i(int(floor(p.x / voxel + grid.x * 0.5)),
				int(floor(p.y / voxel)), int(floor(p.z / voxel + grid.z * 0.5)))
			if _cells.has(cell):
				break_sphere(p, break_radius)
				return
