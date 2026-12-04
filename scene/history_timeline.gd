extends SceneBase
# HISTORY TIMELINE (2026-11-07, BUILD IT run) — the corridor of eras.
# A long timeline hall: three era gates stand along it — SIGNALVERSE
# PRIME (1980s), the ASHEN EPOCH (the Eye won), REDSHIFT (the Broken
# Halo Run). Walking the hall is walking the lore. Encounter: Node
# (rune analyst, lore keeper). Lore anchor: the Worldline itself —
# the highway between eras (dive §5.2). More era gates slot in here
# the same way the ocean pattern slots scenes into the HQ picker.
# This is the home of the tale/parables missions (M1–M7).

const GATES := [
	{"name": "PRIME", "label": "SIGNALVERSE PRIME\n1980s — the Awakening", "color": Color(0.9, 0.6, 0.2), "z": -24.0},
	{"name": "ASHEN", "label": "ASHEN EPOCH\nThe Eye won", "color": Color(0.7, 0.15, 0.15), "z": 0.0},
	{"name": "REDSHIFT", "label": "REDSHIFT\nThe Broken Halo Run", "color": Color(0.3, 0.6, 1.0), "z": 24.0},
]


func _scene_tag() -> String:
	return "HISTORY"

func _scene_id() -> String:
	return "history_timeline"



func _default_encounter() -> String:
	return "Node"


func _default_third() -> String:
	return "Merlin"


func _build_world() -> void:
	_floor(Vector2(24, 120), Color(0.35, 0.3, 0.25), "TimelineFloor")
	_build_gates()
	_build_markers()


func _build_gates() -> void:
	var hall := Node3D.new()
	hall.name = "EraGates"
	add_child(hall)
	var pillar_mat := _mat(Color(0.55, 0.5, 0.45), 0.85)
	for g in GATES:
		var gate := Node3D.new()
		gate.name = "Gate_" + str(g["name"])
		gate.position = Vector3(0, 0, float(g["z"]))
		hall.add_child(gate)
		_box(gate, "PillarL", Vector3(1.2, 7, 1.2), Vector3(-6, 3.5, 0), pillar_mat)
		_box(gate, "PillarR", Vector3(1.2, 7, 1.2), Vector3(6, 3.5, 0), pillar_mat)
		_box(gate, "Lintel", Vector3(13.2, 1.2, 1.2), Vector3(0, 7.2, 0), pillar_mat)
		# The era panel: a glowing slab under the lintel.
		_box(gate, "EraPanel", Vector3(10, 3, 0.4), Vector3(0, 4.6, 0),
			_glow_mat(g["color"]))
		var label := Label3D.new()
		label.name = "EraLabel"
		label.text = str(g["label"])
		label.position = Vector3(0, 2.2, 1.2)
		gate.add_child(label)


func _build_markers() -> void:
	# Timeline ticks down the centre line, one per decade-ish step.
	var ticks := Node3D.new()
	ticks.name = "TimelineTicks"
	add_child(ticks)
	var tick_mat := _glow_mat(Color(0.95, 0.85, 0.4))
	for i in 11:
		_box(ticks, "Tick" + str(i), Vector3(2.0, 0.1, 0.5),
			Vector3(0, 0.06, -50.0 + float(i) * 10.0), tick_mat)


func _spawn_positions() -> Array:
	# Spawn along the corridor, clear of the gates.
	return [Vector3(0, 0.05, -8), Vector3(4, 0.05, 4), Vector3(-4, 0.05, -2)]


func _marker_text() -> String:
	return "HISTORY — TIMELINE CORRIDOR\nThree era gates. First encounter: " \
		+ _encounter_name + "\nWalk up to meet them, then tag off (G / right-stick click)"


func _structure_checks() -> bool:
	var floor_ok := get_node_or_null("TimelineFloor") != null
	var hall := get_node_or_null("EraGates")
	var gates_ok := hall != null and hall.get_child_count() == 3
	var prime_ok := get_node_or_null("EraGates/Gate_PRIME/EraPanel") != null
	var ashen_ok := get_node_or_null("EraGates/Gate_ASHEN/EraPanel") != null
	var redshift_ok := get_node_or_null("EraGates/Gate_REDSHIFT/EraPanel") != null
	var ticks := get_node_or_null("TimelineTicks")
	var ticks_ok := ticks != null and ticks.get_child_count() == 11
	print(_scene_tag(), "_CHECK floor=", floor_ok, " gates=", gates_ok,
		" prime=", prime_ok, " ashen=", ashen_ok, " redshift=", redshift_ok,
		" ticks=", ticks_ok)
	return floor_ok and gates_ok and prime_ok and ashen_ok \
		and redshift_ok and ticks_ok and _common_checks()
