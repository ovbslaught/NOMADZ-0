extends GdUnitTestSuite
# Chunk-level collision proof (Rust path) — GdUnit suite, additive only.
# Run with the Rust env override (default .tres flag stays OFF):
#   NOMADZ_RUST_CORE=1 <godot> --headless --path . -s res://addons/gdUnit4/bin/GdUnitCmdTool.gd -a res://test/test_chunk_collision.gd --ignoreHeadlessMode -rd res://reports/
# Proves: one chunk body + one shape per chunk; destroy removes exactly
# one registry block AND rebuilds the collision shape (faces array changes).

const TerrainScript := preload("res://scene/terrain.gd")


func test_chunk_collision_one_body_one_shape_and_destroy() -> void:
	var terrain: Node3D = TerrainScript.new()
	add_child(terrain)
	if not terrain.use_rust_core:
		print("CHUNKCOL_SKIP rust_not_enabled (run with NOMADZ_RUST_CORE=1)")
		terrain.queue_free()
		return
	var key := Vector2i(8, 8)
	terrain.generate_chunk_rust(key.x, key.y)
	# One body, one shape for the chunk.
	assert_int(terrain.rust_collision.size()).is_equal(1)
	var body: StaticBody3D = terrain.rust_collision[key] as StaticBody3D
	assert_bool(body.is_in_group("voxel_block")).is_true()
	var shape_node := body.get_node_or_null("ChunkShape") as CollisionShape3D
	assert_object(shape_node).is_not_null()
	var shape := shape_node.shape as ConcavePolygonShape3D
	assert_object(shape).is_not_null()
	# Node census of this one chunk: chunk node + mesh + body + shape = 4.
	var c := {"nodes": 0, "static_bodies": 0, "mesh_instances": 0}
	_walk(terrain, c)
	assert_int(int(c["nodes"])).is_equal(5)  # terrain root + 4
	assert_int(int(c["static_bodies"])).is_equal(1)
	assert_int(int(c["mesh_instances"])).is_equal(1)
	# Destroy: closest block to the chunk center, from above.
	var faces_before: PackedVector3Array = shape.get_faces()
	var faces_before_n := faces_before.size() / 3
	var blocks_before: int = terrain.blocks.size()
	var chunk_blocks_before: int = terrain.chunks[key]["blocks"]
	var tris_before: int = ((terrain.rust_meshes[key].mesh as ArrayMesh).surface_get_arrays(0)[Mesh.ARRAY_INDEX] as PackedInt32Array).size() / 3
	var res: Dictionary = terrain.destroy_block_near(Vector3(8 * 15 + 7.5, 10.0, 8 * 15 + 7.5))
	var faces_after: PackedVector3Array = shape.get_faces()
	var faces_after_n := faces_after.size() / 3
	var blocks_after: int = terrain.blocks.size()
	var chunk_blocks_after: int = terrain.chunks[key]["blocks"]
	var tris_after: int = ((terrain.rust_meshes[key].mesh as ArrayMesh).surface_get_arrays(0)[Mesh.ARRAY_INDEX] as PackedInt32Array).size() / 3
	print("CHUNKCOL_CHECK chunk_bodies=", terrain.rust_collision.size(),
		" body_name=", body.name, " in_voxel_group=", body.is_in_group("voxel_block"))
	print("CHUNKCOL_CHECK faces_before=", faces_before_n, " faces_after=", faces_after_n,
		" faces_changed=", faces_before != faces_after)
	print("CHUNKCOL_CHECK tris_before=", tris_before, " tris_after=", tris_after)
	print("CHUNKCOL_CHECK blocks_before=", blocks_before, " blocks_after=", blocks_after)
	print("CHUNKCOL_CHECK chunk_blocks_before=", chunk_blocks_before,
		" chunk_blocks_after=", chunk_blocks_after)
	print("CHUNKCOL_CHECK destroy=", res)
	print("CHUNKCOL_CHECK nodes=", int(c["nodes"]), " static_bodies=", int(c["static_bodies"]))
	assert_bool(bool(res.get("ok", false))).is_true()
	assert_int(blocks_after).is_equal(blocks_before - 1)
	assert_int(chunk_blocks_after).is_equal(chunk_blocks_before - 1)
	assert_bool(faces_before != faces_after).is_true()
	print("CHUNKCOL_RESULT PASS")
	terrain.queue_free()


func _walk(node: Node, c: Dictionary) -> void:
	c["nodes"] = int(c["nodes"]) + 1
	if node is MeshInstance3D:
		c["mesh_instances"] = int(c["mesh_instances"]) + 1
	if node is StaticBody3D:
		c["static_bodies"] = int(c["static_bodies"]) + 1
	for child in node.get_children():
		_walk(child, c)
