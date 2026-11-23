# One-shot headless terrain dump for the Colab PPO/ONNX boost job.
# Loads the real canon scene, calls the real OuterRim.height_blocks_at(),
# dumps seed-1337 heights for chunks -3..3, and cross-checks chunk_signature.
# Usage: godot --headless --path . --script res://scene/terrain_dump.gd
# Additive test file only — no canon gameplay code is touched.
extends SceneTree

const OUT_PATH := "/home/hatch/workspace/nomadz-0/colab-boost/terrain_seed1337.json"
const RANGE := 3  # chunks -3..3 in both axes


func _initialize() -> void:
	var packed := load("res://scene/nomadz_3d.tscn") as PackedScene
	if packed == null:
		printerr("TERRAIN_DUMP FAIL scene load")
		quit(1)
		return
	var scene := packed.instantiate()
	root.add_child(scene)
	# Let _ready() run (terrain reads world_config, builds noise).
	await process_frame
	await process_frame
	await process_frame
	var terrain := root.find_child("OuterRim", true, false)
	if terrain == null:
		printerr("TERRAIN_DUMP FAIL OuterRim not found")
		quit(1)
		return
	var chunks := {}
	var sig_ok := true
	for cx in range(-RANGE, RANGE + 1):
		for cz in range(-RANGE, RANGE + 1):
			var heights := []
			var cities := []
			for lz in 10:
				for lx in 10:
					var wx := cx * 15.0 + lx * 1.5 + 0.75
					var wz := cz * 15.0 + lz * 1.5 + 0.75
					heights.append(int(terrain.height_blocks_at(wx, wz)))
					cities.append(1 if terrain._inside_city(wx, wz) else 0)
			var key := "%d,%d" % [cx, cz]
			chunks[key] = {"h": heights, "city": cities}
			# Cross-check: recompute signature from dumped data vs engine.
			var sig := 0
			for lz in 10:
				for lx in 10:
					if cities[lz * 10 + lx] == 1:
						continue
					sig += heights[lz * 10 + lx] * 31 + lx * 7 + lz * 13
			var engine_sig := int(terrain.chunk_signature(cx, cz))
			if sig != engine_sig:
				sig_ok = false
				printerr("TERRAIN_DUMP SIG MISMATCH chunk %s dump=%d engine=%d" % [key, sig, engine_sig])
	var data := {
		"seed": 1337,
		"chunk_size": 15.0,
		"block_size": 1.5,
		"cols": 10,
		"chunk_range": [-RANGE, RANGE],
		"city_rect": {"x_min": -36.0, "x_max": 36.0, "z_min": -72.0, "z_max": 16.0},
		"columns_per_chunk": 100,
		"chunks": chunks,
		"signature_check": "PASS" if sig_ok else "FAIL",
	}
	var json_text := JSON.stringify(data)
	var f := FileAccess.open(OUT_PATH, FileAccess.WRITE)
	if f == null:
		printerr("TERRAIN_DUMP FAIL cannot write ", OUT_PATH)
		quit(1)
		return
	f.store_string(json_text)
	f.close()
	print("TERRAIN_DUMP OK chunks=%d columns=%d signature_check=%s bytes=%d" % [chunks.size(), chunks.size() * 100, data["signature_check"], json_text.length()])
	print("TERRAIN_DUMP_RESULT PASS" if sig_ok else "TERRAIN_DUMP_RESULT FAIL")
	quit(0 if sig_ok else 1)
