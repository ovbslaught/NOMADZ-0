extends SceneBase
# CYBER JUNGLE (2026-11-07, BUILD IT run) — neon jungle, data vines.
# A dark jungle floor under glowing canopy: neon trees, glow mushrooms,
# vertical data vines, a lit data-stream path. Encounter: Eli Bytze
# (engineer/hacker, Proton Blade). Lore anchor: CORE Book II — mantle paths and
# crystal jungles; the Ghost Network's green places. No ROMs, no
# cores here — this is a place, not an emulator.

var _stream: Array = []


func _scene_tag() -> String:
	return "CYBER_JUNGLE"

func _scene_id() -> String:
	return "cyber_jungle"



func _default_encounter() -> String:
	# Roster name is "Eli Bytze" (Bytze, not Bytez — the lore's
	# "Bytez" spelling does not match the 16-agent roster).
	return "Eli Bytze"


func _default_third() -> String:
	return "Proxy"


func _sky_color() -> Color:
	return Color(0.02, 0.09, 0.08)


func _sun_energy() -> float:
	return 0.7


func _build_world() -> void:
	_floor(Vector2(100, 100), Color(0.04, 0.09, 0.07), "JungleFloor")
	_build_trees()
	_build_mushrooms()
	_build_vines()
	_build_stream()


func _build_trees() -> void:
	var grove := Node3D.new()
	grove.name = "Grove"
	add_child(grove)
	var rng := RandomNumberGenerator.new()
	rng.seed = 2026
	var trunk := _mat(Color(0.08, 0.12, 0.1), 0.95)
	var canopies: Array = [
		_glow_mat(Color(0.1, 0.9, 0.8)),
		_glow_mat(Color(0.9, 0.2, 0.8)),
		_glow_mat(Color(0.6, 1.0, 0.2)),
	]
	for i in 8:
		var a := rng.randf_range(0.0, TAU)
		var r := rng.randf_range(14.0, 42.0)
		var x := cos(a) * r
		var z := sin(a) * r - 6.0
		var tree := Node3D.new()
		tree.name = "Tree" + str(i)
		tree.position = Vector3(x, 0, z)
		grove.add_child(tree)
		var h := rng.randf_range(5.0, 9.0)
		_cylinder(tree, "Trunk", 0.35, 0.5, h, Vector3(0, h / 2.0, 0), trunk)
		var cm: Material = canopies[i % canopies.size()]
		_sphere(tree, "Canopy", rng.randf_range(1.8, 3.0), Vector3(0, h + 1.0, 0), cm)
		_sphere(tree, "Canopy2", rng.randf_range(1.0, 1.6),
			Vector3(rng.randf_range(-1.5, 1.5), h + 0.2, rng.randf_range(-1.5, 1.5)), cm)


func _build_mushrooms() -> void:
	var patch := Node3D.new()
	patch.name = "Mushrooms"
	add_child(patch)
	var rng := RandomNumberGenerator.new()
	rng.seed = 99
	var stem := _mat(Color(0.85, 0.85, 0.8), 0.9)
	for i in 6:
		var a := rng.randf_range(0.0, TAU)
		var r := rng.randf_range(8.0, 30.0)
		var shroom := Node3D.new()
		shroom.name = "Shroom" + str(i)
		shroom.position = Vector3(cos(a) * r, 0, sin(a) * r - 4.0)
		patch.add_child(shroom)
		_cylinder(shroom, "Stem", 0.18, 0.25, 1.0, Vector3(0, 0.5, 0), stem)
		var cap := _sphere(shroom, "Cap", 0.7, Vector3(0, 1.15, 0),
			_glow_mat(Color(0.2, 0.7, 1.0)))
		cap.scale.y = 0.55


func _build_vines() -> void:
	var vines := Node3D.new()
	vines.name = "Vines"
	add_child(vines)
	var rng := RandomNumberGenerator.new()
	rng.seed = 555
	for i in 10:
		var a := rng.randf_range(0.0, TAU)
		var r := rng.randf_range(12.0, 38.0)
		var h := rng.randf_range(3.0, 8.0)
		var col := Color(0.1, 0.9, 0.8) if i % 2 == 0 else Color(0.9, 0.3, 0.9)
		_box(vines, "Vine" + str(i), Vector3(0.15, h, 0.15),
			Vector3(cos(a) * r, h / 2.0, sin(a) * r - 6.0), _glow_mat(col))


func _build_stream() -> void:
	# A lit data-stream path down the middle of the clearing.
	var stream := Node3D.new()
	stream.name = "DataStream"
	add_child(stream)
	var cyan := _glow_mat(Color(0.1, 0.85, 1.0))
	for i in 8:
		var seg := _box(stream, "Seg" + str(i), Vector3(1.2, 0.08, 2.4),
			Vector3(0, 0.06, -14.0 + float(i) * 3.6), cyan)
		_stream.append(seg)


func _scene_tick(_delta: float) -> void:
	# The data stream pulses segment by segment, like a signal running.
	for i in _stream.size():
		var seg := _stream[i] as MeshInstance3D
		var phase := sin(_t * 2.0 - float(i) * 0.7)
		seg.scale = Vector3(1.0, 1.0 + phase * 0.4, 1.0)


func _marker_text() -> String:
	return "CYBER JUNGLE — CRYSTAL GROVE\nNeon canopy, data vines. First encounter: " \
		+ _encounter_name + "\nWalk up to meet them, then tag off (G / right-stick click)"


func _structure_checks() -> bool:
	var floor_ok := get_node_or_null("JungleFloor") != null
	var grove := get_node_or_null("Grove")
	var trees_ok := grove != null and grove.get_child_count() == 8
	var patch := get_node_or_null("Mushrooms")
	var shrooms_ok := patch != null and patch.get_child_count() == 6
	var vines := get_node_or_null("Vines")
	var vines_ok := vines != null and vines.get_child_count() == 10
	var stream := get_node_or_null("DataStream")
	var stream_ok := stream != null and stream.get_child_count() == 8
	print(_scene_tag(), "_CHECK floor=", floor_ok, " trees=", trees_ok,
		" mushrooms=", shrooms_ok, " vines=", vines_ok, " stream=", stream_ok)
	return floor_ok and trees_ok and shrooms_ok and vines_ok \
		and stream_ok and _common_checks()
