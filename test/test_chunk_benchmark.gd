extends GdUnitTestSuite
# R3-J1 — GdUnit4 benchmark: chunk generation, per-block path vs Rust core.
# Fixed seed 1337 (from res://scene/world_config.tres), fixed 4x4 rim chunk
# grid at cx,cz in 8..11 (world 120..180 m, far outside the Kenney city
# rectangle X -36..36 / Z -72..16). Three passes on fresh Terrain instances
# per run; the run's path is decided by terrain.use_rust_core, which reads
# the .tres flag (default OFF) with the NOMADZ_RUST_CORE=1 env override.
# Run A (no env) = per-block path. Run B (NOMADZ_RUST_CORE=1) = Rust path.
# The whole measurement is synchronous inside one test function, so the
# deferred _update_around_player and _process never run mid-measurement.
# No canon file is edited by this suite; it only reads and measures.

const TerrainScript := preload("res://scene/terrain.gd")

const BENCH_CHUNKS: Array[Vector2i] = [
	Vector2i(8, 8), Vector2i(9, 8), Vector2i(10, 8), Vector2i(11, 8),
	Vector2i(8, 9), Vector2i(9, 9), Vector2i(10, 9), Vector2i(11, 9),
	Vector2i(8, 10), Vector2i(9, 10), Vector2i(10, 10), Vector2i(11, 10),
	Vector2i(8, 11), Vector2i(9, 11), Vector2i(10, 11), Vector2i(11, 11),
]

const PASSES := 3


func test_benchmark_chunk_generation() -> void:
	var grand_total_ms := 0
	var grand_blocks := 0
	var first_pass_sigs: Array = []
	for pass_idx in PASSES:
		var terrain: Node3D = TerrainScript.new()
		add_child(terrain)
		assert_int(terrain.world_seed).is_equal(1337)
		var path_name := "rust" if terrain.use_rust_core else "per-block"
		var total_ms := 0
		var sigs: Array = []
		for key in BENCH_CHUNKS:
			var t0 := Time.get_ticks_msec()
			if terrain.use_rust_core:
				terrain.generate_chunk_rust(key.x, key.y)
			else:
				terrain.generate_chunk(key.x, key.y)
			var dt: int = Time.get_ticks_msec() - t0
			total_ms += dt
			sigs.append(int(terrain.chunks[key]["signature"]))
			print("GDUNIT_BENCH pass=", pass_idx, " chunk cx=", key.x, " cz=", key.y,
				" path=", path_name, " ms=", dt,
				" blocks=", int(terrain.chunks[key]["blocks"]),
				" signature=", int(terrain.chunks[key]["signature"]))
		# Determinism: every stored signature must equal a fresh recompute.
		for i in BENCH_CHUNKS.size():
			var k: Vector2i = BENCH_CHUNKS[i]
			assert_int(int(terrain.chunks[k]["signature"])).is_equal(terrain.chunk_signature(k.x, k.y))
		# Same signatures on every pass (same seed => same terrain).
		if pass_idx == 0:
			first_pass_sigs = sigs
		else:
			assert_array(sigs).is_equal(first_pass_sigs)
		assert_int(terrain.chunks.size()).is_equal(BENCH_CHUNKS.size())
		var total_blocks := 0
		for k in terrain.chunks:
			total_blocks += int(terrain.chunks[k]["blocks"])
		assert_int(total_blocks).is_greater(0)
		var c := {"nodes": 0, "mesh_instances": 0, "static_bodies": 0, "triangles": 0}
		_walk(terrain, c)
		# Path-shape assertions: per-block = one MeshInstance per block;
		# Rust = exactly one mesh instance per chunk.
		if terrain.use_rust_core:
			assert_int(int(c["mesh_instances"])).is_equal(BENCH_CHUNKS.size())
		else:
			assert_int(int(c["mesh_instances"])).is_equal(total_blocks)
		assert_int(int(c["triangles"])).is_greater(0)
		grand_total_ms += total_ms
		grand_blocks += total_blocks
		print("GDUNIT_BENCH_SUMMARY pass=", pass_idx, " path=", path_name,
			" seed=1337 chunks=", BENCH_CHUNKS.size(),
			" total_blocks=", total_blocks,
			" total_ms=", total_ms,
			" mean_ms_per_chunk=", float(total_ms) / float(BENCH_CHUNKS.size()),
			" mesh_instances=", int(c["mesh_instances"]),
			" static_bodies=", int(c["static_bodies"]),
			" triangles=", int(c["triangles"]),
			" total_nodes=", int(c["nodes"]))
		terrain.queue_free()
	print("GDUNIT_BENCH_GRAND path=", "rust" if OS.get_environment("NOMADZ_RUST_CORE") == "1" else "per-block",
		" passes=", PASSES, " grand_total_ms=", grand_total_ms,
		" mean_total_ms_per_pass=", float(grand_total_ms) / float(PASSES),
		" mean_ms_per_chunk=", float(grand_total_ms) / float(PASSES * BENCH_CHUNKS.size()),
		" grand_blocks=", grand_blocks)
	print("GDUNIT_BENCH_RESULT PASS")


func _walk(node: Node, c: Dictionary) -> void:
	c["nodes"] = int(c["nodes"]) + 1
	if node is MeshInstance3D:
		c["mesh_instances"] = int(c["mesh_instances"]) + 1
		var mi := node as MeshInstance3D
		var m := mi.mesh
		if m is BoxMesh:
			c["triangles"] = int(c["triangles"]) + 12
		elif m is ArrayMesh:
			var arrays := (m as ArrayMesh).surface_get_arrays(0)
			var idx: PackedInt32Array = arrays[Mesh.ARRAY_INDEX]
			c["triangles"] = int(c["triangles"]) + idx.size() / 3
	if node is StaticBody3D:
		c["static_bodies"] = int(c["static_bodies"]) + 1
	for child in node.get_children():
		_walk(child, c)
