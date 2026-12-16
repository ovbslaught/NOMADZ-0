@tool
extends Node3D
## LOW ORBIT — station deck + dock arms + beacon.
## Real planets, star city, and spacecraft come from BlendKitAttachments in low_orbit.tscn.

const P := preload("res://scripts/proc_primitives.gd")
var _beacon: MeshInstance3D
var _t := 0.0


func _ready() -> void:
	P.clear_generated(self)
	P.environment(self, true, Color(0.02, 0.03, 0.09), 0.3)
	var g: Node3D = P.gen(self, "Station")
	P.floor_box(g, "StationDeck", Vector2(80, 80), Color(0.16, 0.17, 0.2))
	var metal: Material = P.mat(Color(0.3, 0.32, 0.36), 0.6)
	var edge: Material = P.glow(Color(1.0, 0.55, 0.15))
	for sx in [-1.0, 1.0]:
		P.box(g, "DockArm", Vector3(18, 0.8, 3), Vector3(sx * 28.0, 0.4, -20), metal, true)
		P.box(g, "ArmEdge", Vector3(18, 0.15, 0.3), Vector3(sx * 28.0, 0.85, -18.6), edge)
		P.box(g, "ArmTip", Vector3(3, 2.2, 3), Vector3(sx * 36.0, 1.1, -20), metal)
	P.cylinder(g, "MastPole", 0.15, 0.2, 9.0, Vector3(-12, 4.5, -14), metal)
	_beacon = P.sphere(g, "Beacon", 0.5, Vector3(-12, 9.4, -14), P.glow(Color(1, 0.2, 0.2)))


func _process(delta: float) -> void:
	if Engine.is_editor_hint():
		return
	_t += delta
	if is_instance_valid(_beacon):
		var s := 1.0 + sin(_t * 2.5) * 0.25
		_beacon.scale = Vector3(s, s, s)
