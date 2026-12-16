extends Node3D
# PROCEDURAL OUTER RIM — simple, seeded, chunked. No addon, no huge system.
# Approach (stated plainly): a chunked grid generated ON DEMAND around the
# player. Chunk = 15 m square, block = 1.5 m cube. Each column's height is
# 1-3 blocks from a seeded FastNoiseLite heightmap (seed = world_seed).
# Chunks within 1 chunk of the player generate; chunks more than 2 away
# unload (queue_free). Inside the Kenney city rectangle no voxel columns
# generate — the city plane stays the floor there.
# DESTRUCTION (stated plainly): every voxel block is tracked in
# `blocks` by grid cell. Per-block path: each block is a StaticBody3D
# with its own MeshInstance3D + CollisionShape3D. Rust path: there are
# NO per-block nodes — one mesh + one chunk collision body per chunk —
# so `blocks` is a logical registry (cell -> chunk key) and positions
# come from the cell itself. A hit (arm-cannon ray, see player_3d.gd
# sol_shoot) or the autotest removes one cell from the dict — block
# count drops by exactly one. No MultiMesh bookkeeping.
# RUST PATH (2026-11-05, flag use_rust_core, default OFF): when the flag
# is ON, generate_chunk_rust builds ONE culled ArrayMesh per chunk via
# the NomadzProceduralCore GDExtension (addons/nomadz_procedural_core)
# instead of one MeshInstance3D per block, AND one StaticBody3D per
# chunk whose single ConcavePolygonShape3D is built from the same
# culled mesh faces — so collision matches the visual mesh exactly.
# One mesh node + one collision shape per chunk, period. On destroy in
# Rust mode the column height is decremented and the chunk mesh AND the
# chunk collision shape are rebuilt from the edited heightmap. The
# per-block path is the default and is never deleted.
# RIM HEIGHTMAP (2026-12-02, cloud-build slice1): the baked rim
# heightmap is assigned below (RIM_HEIGHTMAP_PATH, data copied next
# to this script) and loaded in _ready. Inside its region (world
# X/Z in [-75, 75]) height_blocks_at samples the heightmap — the
# heightmap IS the layout source there; the live noise is only the
# fallback outside the region. The heightmap was baked from this
# script's exact noise call (gen_heightmap.gd: seed 1337, simplex,
# freq 0.045) but rasterized at 128x128 over 150 m — coarser than
# the 1.5 m block grid — so some columns differ by one block from
# the raw noise call: chunk (0,2) signature is 14332 from the
# heightmap vs 14301 from raw noise (rim_heights.json). Layout is
# deterministic either way; the heightmap is fixed data.

const CITY_MIN_X: float = -36.0
const CITY_MAX_X: float = 36.0
const CITY_MIN_Z: float = -72.0
const CITY_MAX_Z: float = 16.0

const RIM_HEIGHTMAP_PATH := "res://scene/rim_heightmap_128.png"
const RIM_HEIGHTS_PATH := "res://scene/rim_heights.json"
const RIM_REGION_MIN := -75.0
const RIM_REGION_MAX := 75.0
const RIM_MAX_HEIGHT := 4.5  # metres; pixel value 255 == 3 blocks

var world_seed: int = 1337
var chunk_size: float = 15.0
var block_size: float = 1.5
var load_radius: int = 1
var unload_radius: int = 2
# Rust core flag — default OFF (see world_config.tres). Env override
# NOMADZ_RUST_CORE=1 exists ONLY for the headless autotest; the .tres
# default stays OFF until the Rust path has passed a play pass.
var use_rust_core: bool = false
var _core: RefCounted = null
var _rust_mat: StandardMaterial3D = null
var rust_heights: Dictionary = {}  # Vector2i -> PackedInt32Array (100 heights, row-major lz*10+lx)
var rust_meshes: Dictionary = {}  # Vector2i -> MeshInstance3D (one per chunk)
var rust_collision: Dictionary = {}  # Vector2i -> StaticBody3D (one chunk collision body per chunk)

var _noise: FastNoiseLite
var _rim_heightmap: Image = null
var _box_mesh: BoxMesh
var _box_shape: BoxShape3D
var _materials: Array = []
var chunks: Dictionary = {}  # Vector2i -> {"node": Node3D, "signature": int, "blocks": int}
var blocks: Dictionary = {}  # Vector3i cell -> per-block StaticBody3D, or chunk key (Vector2i) in Rust mode
var _update_timer: float = 0.0


func _ready() -> void:
	var cfg = load("res://scene/world_config.tres") as WorldConfig
	if cfg:
		world_seed = cfg.world_seed
		chunk_size = cfg.chunk_size
		block_size = cfg.block_size
		if "use_rust_core" in cfg:
			use_rust_core = cfg.use_rust_core
	# Headless-autotest override only: NOMADZ_RUST_CORE=1 turns the Rust
	# path on for one run without touching the .tres default (OFF).
	if OS.get_environment("NOMADZ_RUST_CORE") == "1":
		use_rust_core = true
	if use_rust_core:
		if ClassDB.class_exists("NomadzProceduralCore"):
			_core = ClassDB.instantiate("NomadzProceduralCore") as RefCounted
			_rust_mat = StandardMaterial3D.new()
			_rust_mat.vertex_color_use_as_albedo = true
			_rust_mat.roughness = 0.9
			print("NOMADZ_RUST core_loaded use_rust_core=true")
		else:
			use_rust_core = false
			print("NOMADZ_RUST WARNING NomadzProceduralCore class missing, falling back to per-block path")
	_noise = FastNoiseLite.new()
	_noise.seed = world_seed
	_noise.noise_type = FastNoiseLite.TYPE_SIMPLEX
	_noise.frequency = 0.045
	# Assign the baked rim heightmap (cloud-build slice1 data, copied
	# next to this script). Loaded as a raw Image — no import step —
	# and sampled by height_blocks_at inside its region.
	var rim_img := Image.load_from_file(RIM_HEIGHTMAP_PATH)
	if rim_img != null and rim_img.get_width() > 0:
		_rim_heightmap = rim_img
		print("NOMADZ_RIM heightmap_assigned path=", RIM_HEIGHTMAP_PATH,
			" size=", _rim_heightmap.get_size(), " heights=", RIM_HEIGHTS_PATH)
	else:
		print("NOMADZ_RIM WARNING heightmap missing at ", RIM_HEIGHTMAP_PATH, ", noise-only")
	_box_mesh = BoxMesh.new()
	_box_mesh.size = Vector3(block_size, block_size, block_size)
	_box_shape = BoxShape3D.new()
	_box_shape.size = Vector3(block_size, block_size, block_size)
	# Layer colors: dirt bottom, moss mid, grass top. Shared, plain.
	for col in [Color(0.45, 0.32, 0.2), Color(0.4, 0.45, 0.3), Color(0.3, 0.55, 0.28)]:
		var m := StandardMaterial3D.new()
		m.albedo_color = col
		m.roughness = 0.9
		_materials.append(m)
	call_deferred("_update_around_player")


func _process(delta: float) -> void:
	_update_timer += delta
	if _update_timer >= 0.25:
		_update_timer = 0.0
		_update_around_player()


func _player_pos() -> Vector3:
	var p := get_node_or_null("../Player")
	if p:
		return (p as Node3D).global_position
	return Vector3.ZERO


func _inside_city(wx: float, wz: float) -> bool:
	return wx >= CITY_MIN_X and wx <= CITY_MAX_X and wz >= CITY_MIN_Z and wz <= CITY_MAX_Z


func height_blocks_at(wx: float, wz: float) -> int:
	if _rim_heightmap != null:
		var hb := _rim_height_blocks_at(wx, wz)
		if hb >= 0:
			return hb
	var t: float = clamp((_noise.get_noise_2d(wx, wz) + 1.0) * 0.5, 0.0, 1.0)
	return 1 + int(t * 2.999)


func _rim_height_blocks_at(wx: float, wz: float) -> int:
	# Sample the assigned rim heightmap. Pixel (i, j) covers world
	# X/Z in [-75, 75]; the pixel value maps ground height 0..4.5 m,
	# i.e. 0..3 blocks. Returns -1 outside the region, so the caller
	# falls back to the live noise the heightmap was baked from.
	if wx < RIM_REGION_MIN or wx >= RIM_REGION_MAX or wz < RIM_REGION_MIN or wz >= RIM_REGION_MAX:
		return -1
	var size := _rim_heightmap.get_width()
	var i := int((wx - RIM_REGION_MIN) / (RIM_REGION_MAX - RIM_REGION_MIN) * float(size))
	var j := int((wz - RIM_REGION_MIN) / (RIM_REGION_MAX - RIM_REGION_MIN) * float(size))
	var v := _rim_heightmap.get_pixel(i, j).r
	return int(round(v * RIM_MAX_HEIGHT / block_size))


func ground_height_at(wx: float, wz: float) -> float:
	if _inside_city(wx, wz):
		return 0.0
	return height_blocks_at(wx, wz) * block_size


func chunk_signature(cx: int, cz: int) -> int:
	# Pure function of seed + coordinates only — no nodes involved.
	# Recomputing it must give the same number, on any run, for the
	# same seed. That is the determinism check.
	var sig := 0
	var cols := int(chunk_size / block_size)
	for lx in cols:
		for lz in cols:
			var wx := cx * chunk_size + lx * block_size + block_size * 0.5
			var wz := cz * chunk_size + lz * block_size + block_size * 0.5
			if _inside_city(wx, wz):
				continue
			sig += height_blocks_at(wx, wz) * 31 + lx * 7 + lz * 13
	return sig


func generate_chunk(cx: int, cz: int) -> void:
	var key := Vector2i(cx, cz)
	if chunks.has(key):
		return
	# Skip chunks fully inside the city rectangle.
	var x0 := cx * chunk_size
	var z0 := cz * chunk_size
	if x0 >= CITY_MIN_X and x0 + chunk_size <= CITY_MAX_X and z0 >= CITY_MIN_Z and z0 + chunk_size <= CITY_MAX_Z:
		return
	var node := Node3D.new()
	node.name = "Chunk_%d_%d" % [cx, cz]
	add_child(node)
	var count := 0
	var cols := int(chunk_size / block_size)
	for lx in cols:
		for lz in cols:
			var wx := cx * chunk_size + lx * block_size + block_size * 0.5
			var wz := cz * chunk_size + lz * block_size + block_size * 0.5
			if _inside_city(wx, wz):
				continue
			var h := height_blocks_at(wx, wz)
			for layer in h:
				var body := StaticBody3D.new()
				body.name = "Voxel_%d_%d_%d" % [lx, layer, lz]
				body.position = Vector3(wx, layer * block_size + block_size * 0.5, wz)
				body.add_to_group("voxel_block")
				var cell := Vector3i(int(floor(wx / block_size)), layer, int(floor(wz / block_size)))
				body.set_meta("cell", cell)
				var mesh_inst := MeshInstance3D.new()
				mesh_inst.mesh = _box_mesh
				mesh_inst.material_override = _materials[min(layer, _materials.size() - 1)]
				body.add_child(mesh_inst)
				var col_shape := CollisionShape3D.new()
				col_shape.shape = _box_shape
				body.add_child(col_shape)
				node.add_child(body)
				blocks[cell] = body
				count += 1
	var sig := chunk_signature(cx, cz)
	chunks[key] = {"node": node, "signature": sig, "blocks": count}
	print("NOMADZ_RIM chunk_generated cx=", cx, " cz=", cz, " blocks=", count, " signature=", sig)


func generate_chunk_rust(cx: int, cz: int) -> void:
	# Rust path: ONE culled ArrayMesh per chunk (visuals) + ONE
	# chunk collision body (one ConcavePolygonShape3D from the same
	# mesh faces). Heights come from the SAME FastNoiseLite noise as the
	# per-block path, so signatures and block counts match exactly.
	var key := Vector2i(cx, cz)
	if chunks.has(key) or _core == null:
		return
	var x0 := cx * chunk_size
	var z0 := cz * chunk_size
	if x0 >= CITY_MIN_X and x0 + chunk_size <= CITY_MAX_X and z0 >= CITY_MIN_Z and z0 + chunk_size <= CITY_MAX_Z:
		return
	var cols := int(chunk_size / block_size)
	var heights := PackedInt32Array()
	heights.resize(cols * cols)
	var count := 0
	for lx in cols:
		for lz in cols:
			var wx := cx * chunk_size + lx * block_size + block_size * 0.5
			var wz := cz * chunk_size + lz * block_size + block_size * 0.5
			var h := 0
			if not _inside_city(wx, wz):
				h = height_blocks_at(wx, wz)
				count += h
			heights[lz * cols + lx] = h
	var node := Node3D.new()
	node.name = "Chunk_%d_%d" % [cx, cz]
	add_child(node)
	var mesh: ArrayMesh = _core.call("build_chunk_mesh", world_seed, heights)
	var stats: Dictionary = _core.call("chunk_stats", world_seed, heights)
	var mesh_inst := MeshInstance3D.new()
	mesh_inst.name = "ChunkMesh"
	mesh_inst.mesh = mesh
	mesh_inst.material_override = _rust_mat
	# Rust mesh coords are chunk-local (0..15); the chunk node sits at
	# the origin, so offset the mesh to the chunk's world origin.
	mesh_inst.position = Vector3(cx * chunk_size, 0.0, cz * chunk_size)
	node.add_child(mesh_inst)
	# ONE collision body per chunk: a single ConcavePolygonShape3D built
	# from the same culled ArrayMesh faces, so collision matches the
	# visual mesh exactly. The body sits at the same chunk origin as
	# the mesh instance, so the shape's chunk-local faces line up.
	# No per-block bodies in Rust mode.
	var col_body := StaticBody3D.new()
	col_body.name = "ChunkCollision"
	col_body.position = Vector3(cx * chunk_size, 0.0, cz * chunk_size)
	col_body.add_to_group("voxel_block")
	col_body.set_meta("chunk_key", key)
	var col_shape_node := CollisionShape3D.new()
	col_shape_node.name = "ChunkShape"
	var concave := ConcavePolygonShape3D.new()
	var faces := _mesh_faces(mesh)
	concave.set_faces(faces)
	col_shape_node.shape = concave
	col_body.add_child(col_shape_node)
	node.add_child(col_body)
	# Logical registry only: cell -> chunk key. No per-block nodes in
	# Rust mode; destroy_block_near / destroy_body work from cells.
	for lx in cols:
		for lz in cols:
			var h: int = heights[lz * cols + lx]
			if h <= 0:
				continue
			var wx := cx * chunk_size + lx * block_size + block_size * 0.5
			var wz := cz * chunk_size + lz * block_size + block_size * 0.5
			for layer in h:
				var cell := Vector3i(int(floor(wx / block_size)), layer, int(floor(wz / block_size)))
				blocks[cell] = key
	var sig := chunk_signature(cx, cz)
	chunks[key] = {"node": node, "signature": sig, "blocks": count}
	rust_heights[key] = heights
	rust_meshes[key] = mesh_inst
	rust_collision[key] = col_body
	print("NOMADZ_RUST chunk_generated cx=", cx, " cz=", cz, " blocks=", count,
		" signature=", sig, " mesh_nodes=1", " mesh_triangles=", stats.get("triangles", -1),
		" mesh_faces=", stats.get("faces", -1), " old_nodes=", stats.get("nodes_old", -1),
		" old_triangles=", stats.get("triangles_old", -1),
		" collision_bodies=1", " collision_faces=", faces.size() / 3)


func _mesh_faces(mesh: ArrayMesh) -> PackedVector3Array:
	# Faces of the culled chunk mesh, in chunk-local coords — the same
	# space the ChunkMesh instance and the ChunkCollision body live in.
	# Single source of truth: the Rust-built mesh, so collision matches
	# the visual mesh exactly.
	var faces := PackedVector3Array()
	if mesh == null or mesh.get_surface_count() == 0:
		return faces
	var arrays := mesh.surface_get_arrays(0)
	var verts: PackedVector3Array = arrays[Mesh.ARRAY_VERTEX]
	var idx: PackedInt32Array = arrays[Mesh.ARRAY_INDEX]
	if idx.is_empty():
		# Non-indexed mesh: vertices are already in triangle order.
		return verts
	for i in range(0, idx.size() - 2, 3):
		faces.append(verts[idx[i]])
		faces.append(verts[idx[i + 1]])
		faces.append(verts[idx[i + 2]])
	return faces


func _cell_center(cell: Vector3i) -> Vector3:
	# World position of a registry cell's center. Identical to the
	# position a per-block body would have had, so destroy_block_near
	# picks the same block on both paths.
	return Vector3(cell.x * block_size + block_size * 0.5,
		cell.y * block_size + block_size * 0.5,
		cell.z * block_size + block_size * 0.5)


func _rebuild_rust_chunk(key: Vector2i) -> void:
	# Rebuild one chunk's Rust mesh AND its chunk collision shape from
	# its edited heightmap (destroy).
	if _core == null or not rust_heights.has(key) or not rust_meshes.has(key):
		return
	var heights: PackedInt32Array = rust_heights[key]
	var mesh: ArrayMesh = _core.call("build_chunk_mesh", world_seed, heights)
	(rust_meshes[key] as MeshInstance3D).mesh = mesh
	if rust_collision.has(key):
		var body: StaticBody3D = rust_collision[key] as StaticBody3D
		var shape_node := body.get_node_or_null("ChunkShape") as CollisionShape3D
		if shape_node != null and shape_node.shape is ConcavePolygonShape3D:
			(shape_node.shape as ConcavePolygonShape3D).set_faces(_mesh_faces(mesh))
	var count := 0
	for v in heights:
		count += v
	if chunks.has(key):
		chunks[key]["blocks"] = count


func _destroy_cell(cell: Vector3i) -> bool:
	# Remove exactly one block: erase its registry cell, free its body
	# if it has one (per-block path), and in Rust mode decrement that
	# column's height and rebuild the chunk mesh AND the chunk collision
	# shape from the edited heightmap.
	if not blocks.has(cell):
		return false
	var entry = blocks[cell]
	blocks.erase(cell)
	if entry is Node:
		(entry as Node).queue_free()
	if use_rust_core and _core != null:
		var pos := _cell_center(cell)
		var key := _rust_chunk_key_for_pos(pos)
		if rust_heights.has(key):
			var heights: PackedInt32Array = rust_heights[key]
			var cols := int(chunk_size / block_size)
			var lx := int(floor((pos.x - key.x * chunk_size) / block_size))
			var lz := int(floor((pos.z - key.y * chunk_size) / block_size))
			if lx >= 0 and lx < cols and lz >= 0 and lz < cols:
				var idx := lz * cols + lx
				if heights[idx] > 0:
					heights[idx] = heights[idx] - 1
					rust_heights[key] = heights
					_rebuild_rust_chunk(key)
	return true


func _rust_chunk_key_for_pos(pos: Vector3) -> Vector2i:
	return Vector2i(int(floor(pos.x / chunk_size)), int(floor(pos.z / chunk_size)))


func _update_around_player() -> void:
	var pos := _player_pos()
	var pcx := int(floor(pos.x / chunk_size))
	var pcz := int(floor(pos.z / chunk_size))
	for dx in range(-load_radius, load_radius + 1):
		for dz in range(-load_radius, load_radius + 1):
			if use_rust_core:
				generate_chunk_rust(pcx + dx, pcz + dz)
			else:
				generate_chunk(pcx + dx, pcz + dz)
	var dead: Array = []
	for key in chunks.keys():
		if max(abs(key.x - pcx), abs(key.y - pcz)) > unload_radius:
			dead.append(key)
	for key in dead:
		var node: Node3D = chunks[key]["node"] as Node3D
		if use_rust_core:
			# Rust mode: registry values are chunk keys, no per-block
			# nodes to ancestor-check — erase this chunk's cells.
			var dead_cells: Array = []
			for cell in blocks.keys():
				if blocks[cell] == key:
					dead_cells.append(cell)
			for cell in dead_cells:
				blocks.erase(cell)
		else:
			# Remove this chunk's blocks from the global dict first.
			for cell in blocks.keys():
				var b: Node = blocks[cell] as Node
				if b and b.is_inside_tree() and node.is_ancestor_of(b):
					blocks.erase(cell)
		rust_heights.erase(key)
		rust_meshes.erase(key)
		rust_collision.erase(key)
		if node:
			node.queue_free()
		chunks.erase(key)


func destroy_body(body: Node) -> bool:
	# Per-block path: the ray hit a per-block body, which carries its
	# cell in metadata. Rust path: the ray hit the chunk's single
	# collision body (no per-block nodes exist — the existing
	# player->terrain call passes the body only, not the hit point),
	# so destroy the top block of the column nearest the player
	# inside that chunk. Either way exactly one registry cell is
	# removed, and in Rust mode the chunk mesh + shape are rebuilt.
	if body == null:
		return false
	if body.has_meta("cell"):
		return _destroy_cell(body.get_meta("cell") as Vector3i)
	if body.has_meta("chunk_key"):
		var key: Vector2i = body.get_meta("chunk_key") as Vector2i
		var ppos := _player_pos()
		var best_cell := Vector3i.ZERO
		var best_d := 1e18
		var found := false
		for cell in blocks.keys():
			if blocks[cell] != key:
				continue
			var d: float = _cell_center(cell).distance_squared_to(ppos)
			if d < best_d:
				best_d = d
				best_cell = cell
				found = true
		if not found:
			return false
		return _destroy_cell(best_cell)
	return false


func destroy_block_near(pos: Vector3) -> Dictionary:
	# Autotest / fallback helper: destroy the closest block to pos.
	# Positions come from the registry cells (no per-block nodes in
	# Rust mode), so this works identically on both paths.
	var best_cell := Vector3i.ZERO
	var best_d := 1e18
	var found := false
	for cell in blocks.keys():
		var d: float = _cell_center(cell).distance_squared_to(pos)
		if d < best_d:
			best_d = d
			best_cell = cell
			found = true
	var before := blocks.size()
	if not found:
		return {"ok": false, "before": before, "after": before, "cell": best_cell}
	_destroy_cell(best_cell)
	return {"ok": true, "before": before, "after": blocks.size(), "cell": best_cell}
