extends Node
# CivNPC spawner (R3-J2): on scene entry, reads the HQState NPC count
# (HQState.load_from_user() -> user://hq_state.tres, the value Brett
# sets in the HQ hub) and spawns exactly that many CIVILIZATION NPCs.
# Plain simulation citizens only — never reads nomads_roster.json,
# never touches nomad_3d.gd, no control-swapping, no roster changes.
# This spawner is written so the city scene can adopt it later by
# adding one node; the test scene proves the wiring headlessly first.
# Autotest: CIV_NPC_AUTOTEST=1 prints CIV_NPC_RESULT and quits
# (exit 0 on PASS, 1 on FAIL).

const CivNPCScript := preload("res://scene/civ_npc.gd")

var expected: int = 0
var spawned: int = 0
var names: Array = []


func _ready() -> void:
	var state := HQState.load_from_user()
	expected = maxi(0, int(state.npc_count))
	print("CIV_NPC_CHECK hq_npc_count=", expected)
	var container := Node3D.new()
	container.name = "CivNPCs"
	add_child(container)
	for i in expected:
		var npc = CivNPCScript.new()
		var col := i % 5
		var row := i / 5
		var pos := Vector3(float(col) * 2.0 - 4.0, 0.0, float(row) * 2.0 - 4.0)
		container.add_child(npc)
		npc.setup(i, pos)
		names.append(npc.display_name)
	spawned = container.get_child_count()
	print("CIV_NPC_CHECK spawned=", spawned, " expected=", expected, " names=", names)
	call_deferred("_finish")


func _finish() -> void:
	if OS.get_environment("CIV_NPC_AUTOTEST") != "1":
		return
	var ok := spawned == expected
	print("CIV_NPC_RESULT ", "PASS" if ok else "FAIL", " spawned=", spawned, " expected=", expected)
	get_tree().quit(0 if ok else 1)
