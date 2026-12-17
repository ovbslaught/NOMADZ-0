extends Node3D
## Universal Voxel Destruction System for NOMADZ-0:
## - Builds destructible Atomic-Age x 80s Arcade multi-voxel structures around
##   Norfolk spawn & Ocean View Beach using lightweight MultiMeshInstance3D grids.
## - explode_at(world_pos, radius, force, tint): carves out voxels in nearby
##   structures AND bursts flying gravity-bound voxel rubble cubes + shockwave
##   from ANY house, road, pier, or terrain surface hit by attacks/weapons/spells!

const VOXEL_SIZE := 0.65
const MAX_DEBRIS := 180

class VoxelChunk:
	var root: Node3D
	var origin: Vector3
	var size: Vector3i
	var mmi: MultiMeshInstance3D
	var body: StaticBody3D
	var voxels: PackedByteArray
	var cols: PackedColorArray
	var dirty: bool = false

var _chunks: Array[VoxelChunk] = []
var _debris_mesh: BoxMesh
var _debris_unit_mesh: BoxMesh
var _shock_torus: TorusMesh
var _mat_cache: Dictionary = {}
var _debris_pool: Array[Dictionary] = []

func _ready() -> void:
	add_to_group(&"voxel_world")
	_debris_mesh = BoxMesh.new()
	_debris_mesh.size = Vector3.ONE * (VOXEL_SIZE * 0.82)
	var mat := StandardMaterial3D.new()
	mat.vertex_color_use_as_albedo = true
	mat.roughness = 0.65
	_debris_mesh.material = mat
	_debris_unit_mesh = BoxMesh.new()
	_debris_unit_mesh.size = Vector3.ONE
	_shock_torus = TorusMesh.new()
	_shock_torus.inner_radius = 0.3; _shock_torus.outer_radius = 0.55; _shock_torus.rings = 14; _shock_torus.ring_segments = 6
	if not Engine.is_editor_hint():
		_spawn_arcade_structures.call_deferred()

func _spawn_arcade_structures() -> void:
	# Atomic-Age x 80s Arcade voxel arches, brick walls, neon monoliths & beach huts near spawn
	_create_vox_box("RetroArch_Left", Vector3(-9.0, 4.0, -310.0), Vector3i(4, 9, 4), Color(1.0, 0.30, 0.72), true)
	_create_vox_box("RetroArch_Right", Vector3(9.0, 4.0, -310.0), Vector3i(4, 9, 4), Color(0.18, 0.92, 1.0), true)
	_create_vox_box("RetroArch_Span", Vector3(-9.0, 9.8, -310.0), Vector3i(32, 3, 4), Color(1.0, 0.68, 0.22), true)
	_create_vox_box("AtomicPillar_A", Vector3(-16.0, 3.8, -296.0), Vector3i(4, 10, 4), Color(0.32, 1.0, 0.45), true)
	_create_vox_box("AtomicPillar_B", Vector3(16.0, 3.8, -296.0), Vector3i(4, 10, 4), Color(0.85, 0.35, 1.0), true)
	_create_vox_box("NorfolkBrickWall_N", Vector3(-14.0, 3.8, -330.0), Vector3i(18, 6, 3), Color(0.76, 0.42, 0.36), false)
	_create_vox_box("NorfolkBrickWall_W", Vector3(-24.0, 3.8, -308.0), Vector3i(3, 6, 16), Color(0.72, 0.56, 0.46), false)
	_create_vox_box("ArcadeRubbleFort", Vector3(12.0, 3.8, -326.0), Vector3i(10, 7, 10), Color(0.25, 0.75, 0.95), true)
	_create_vox_box("BeachKiosk_A", Vector3(-12.0, 2.4, -598.0), Vector3i(8, 6, 6), Color(1.0, 0.52, 0.65), true)
	_create_vox_box("BeachKiosk_B", Vector3(8.0, 2.4, -598.0), Vector3i(8, 6, 6), Color(0.22, 0.95, 0.85), true)

func _create_vox_box(nm: String, base_pos: Vector3, sz: Vector3i, base_col: Color, neon_stripes: bool) -> void:
	var vc := VoxelChunk.new()
	vc.origin = base_pos
	vc.size = sz
	var total := sz.x * sz.y * sz.z
	vc.voxels = PackedByteArray()
	vc.voxels.resize(total)
	vc.cols = PackedColorArray()
	vc.cols.resize(total)
	var rng := RandomNumberGenerator.new()
	rng.seed = nm.hash()
	for x in sz.x:
		for y in sz.y:
			for z in sz.z:
				var idx := x + (y + z * sz.y) * sz.x
				vc.voxels[idx] = 1
				var c := base_col
				if neon_stripes and (y % 3 == 0):
					c = c.lightened(0.28)
				else:
					c = c.darkened(rng.randf_range(0.0, 0.25))
				vc.cols[idx] = c
	vc.root = Node3D.new(); vc.root.name = nm; vc.root.position = base_pos
	add_child(vc.root)
	vc.mmi = MultiMeshInstance3D.new()
	var mm := MultiMesh.new()
	mm.transform_format = MultiMesh.TRANSFORM_3D
	mm.use_colors = true
	mm.mesh = _debris_mesh
	vc.mmi.multimesh = mm
	vc.root.add_child(vc.mmi)
	vc.body = StaticBody3D.new()
	var cs := CollisionShape3D.new()
	var bx := BoxShape3D.new()
	bx.size = Vector3(sz.x, sz.y, sz.z) * VOXEL_SIZE
	cs.shape = bx
	cs.position = bx.size * 0.5
	vc.body.add_child(cs)
	vc.root.add_child(vc.body)
	_chunks.append(vc)
	_rebuild_chunk_mm(vc)

func _rebuild_chunk_mm(vc: VoxelChunk) -> void:
	vc.dirty = false
	var count := 0
	for b in vc.voxels:
		if b != 0: count += 1
	var mm := vc.mmi.multimesh
	mm.instance_count = count
	if count == 0:
		for c in vc.body.get_children():
			if c is CollisionShape3D: (c as CollisionShape3D).disabled = true
		return
	var k := 0
	var sz := vc.size
	for x in sz.x:
		for y in sz.y:
			for z in sz.z:
				var idx := x + (y + z * sz.y) * sz.x
				if vc.voxels[idx] == 0:
					continue
				var lp := Vector3(x + 0.5, y + 0.5, z + 0.5) * VOXEL_SIZE
				mm.set_instance_transform(k, Transform3D(Basis.IDENTITY, lp))
				mm.set_instance_color(k, vc.cols[idx])
				k += 1

func explode_at(world_pos: Vector3, radius: float = 3.2, force: float = 14.0, tint: Color = Color(0.95, 0.45, 0.65)) -> int:
	var carved := 0
	var r_sq := radius * radius
	for vc in _chunks:
		var sz := vc.size
		var box_center := vc.origin + Vector3(sz.x, sz.y, sz.z) * (VOXEL_SIZE * 0.5)
		if box_center.distance_to(world_pos) > radius + float(maxi(sz.x, maxi(sz.y, sz.z))) * VOXEL_SIZE:
			continue
		for x in sz.x:
			for y in sz.y:
				for z in sz.z:
					var idx := x + (y + z * sz.y) * sz.x
					if vc.voxels[idx] == 0:
						continue
					var wp := vc.origin + Vector3(x + 0.5, y + 0.5, z + 0.5) * VOXEL_SIZE
					if wp.distance_squared_to(world_pos) <= r_sq:
						vc.voxels[idx] = 0
						vc.dirty = true
						carved += 1
						if (carved % 2) == 0:
							_spawn_debris(wp, (wp - world_pos).normalized() * force + Vector3.UP * (force * 0.55), vc.cols[idx])
		if vc.dirty:
			_rebuild_chunk_mm(vc)
	# Always burst surface voxel pixels on ANY Norfolk building/road/ground hit!
	var burst_cnt := maxi(6, mini(18, int(radius * 4.0) - mini(carved, 8)))
	for i in burst_cnt:
		var dir := Vector3(randf_range(-1.0, 1.0), randf_range(0.3, 1.4), randf_range(-1.0, 1.0)).normalized()
		var c := tint.lerp(Color(0.25, 0.92, 1.0), randf() * 0.45)
		_spawn_debris(world_pos + dir * 0.35, dir * randf_range(force * 0.5, force * 1.15), c)
	_spawn_shock_ring(world_pos, radius, tint)
	return carved + burst_cnt

func _cached_debris_mat(col: Color) -> StandardMaterial3D:
	# Quantize color to 8-step bucket so max ~32 cached GPU materials instead of 1000s!
	var key := "%d_%d_%d" % [int(col.r * 5.0), int(col.g * 5.0), int(col.b * 5.0)]
	if _mat_cache.has(key):
		return _mat_cache[key] as StandardMaterial3D
	var m := StandardMaterial3D.new()
	m.albedo_color = col
	m.emission_enabled = true; m.emission = col; m.emission_energy_multiplier = 0.65
	_mat_cache[key] = m
	return m

func _spawn_debris(pos: Vector3, vel: Vector3, col: Color) -> void:
	if _debris_pool.size() >= MAX_DEBRIS:
		var oldest: Dictionary = _debris_pool.pop_front()
		if is_instance_valid(oldest["node"]):
			(oldest["node"] as Node).queue_free()
	var mi := MeshInstance3D.new()
	mi.mesh = _debris_unit_mesh
	mi.material_override = _cached_debris_mat(col)
	mi.scale = Vector3.ONE * randf_range(0.28, 0.56)
	add_child(mi)
	mi.global_position = pos
	_debris_pool.append({
		"node": mi,
		"vel": vel,
		"rot": Vector3(randf_range(-9, 9), randf_range(-9, 9), randf_range(-9, 9)),
		"life": randf_range(1.6, 2.8)
	})

func _spawn_shock_ring(pos: Vector3, radius: float, col: Color) -> void:
	var mi := MeshInstance3D.new()
	var m := StandardMaterial3D.new(); m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	m.albedo_color = Color(col, 0.85); m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	mi.mesh = _shock_torus
	mi.material_override = m
	add_child(mi); mi.global_position = pos + Vector3(0, 0.15, 0)
	var tw := mi.create_tween()
	tw.tween_property(mi, "scale", Vector3.ONE * radius, 0.24)
	tw.parallel().tween_property(m, "albedo_color:a", 0.0, 0.24)
	tw.tween_callback(mi.queue_free)

func _process(delta: float) -> void:
	for i in range(_debris_pool.size() - 1, -1, -1):
		var d: Dictionary = _debris_pool[i]
		d["life"] = float(d["life"]) - delta
		var mi := d["node"] as MeshInstance3D
		if d["life"] <= 0.0 or not is_instance_valid(mi):
			if is_instance_valid(mi): mi.queue_free()
			_debris_pool.remove_at(i)
			continue
		var v: Vector3 = d["vel"]
		v.y -= 24.0 * delta
		mi.global_position += v * delta
		if mi.global_position.y < 3.85 and v.y < 0.0:
			mi.global_position.y = 3.85
			v.y = -v.y * 0.35
			v.x *= 0.65; v.z *= 0.65
		d["vel"] = v
		var r: Vector3 = d["rot"]
		mi.rotation += r * delta
