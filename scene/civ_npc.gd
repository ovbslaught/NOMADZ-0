extends Node3D
# Civilization NPC: a plain simulation citizen for the HQ NPC-count
# wiring (R3-J2). NOT a nomad, NOT an agent from nomads_roster.json,
# no control-swapping, no roster load anywhere in this file.
# Visual marker only for now — a teal box body on a deterministic
# grid spot. Behaviour (wander, work, talk) is a later job; this file
# proves the COUNT wiring, nothing more.

var civ_index: int = -1
var display_name: String = "CivNPC-?"


func setup(index: int, pos: Vector3) -> void:
	civ_index = index
	display_name = "CivNPC-%d" % index
	position = pos
	name = display_name
	var mesh := MeshInstance3D.new()
	var box := BoxMesh.new()
	box.size = Vector3(0.6, 1.7, 0.6)
	mesh.mesh = box
	# Box centre 0.85 above the floor: the 1.7 m body stands ON the
	# street (y 0..1.7), not half-sunk into it.
	mesh.position = Vector3(0.0, 0.85, 0.0)
	var mat := StandardMaterial3D.new()
	mat.albedo_color = Color(0.35, 0.55, 0.65, 1.0)
	mesh.material_override = mat
	mesh.name = "Body"
	add_child(mesh)
