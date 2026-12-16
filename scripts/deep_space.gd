@tool
extends Node3D
## DEEP SPACE — Redshift platform + asteroid field + beacon.
## Real planets, nebula, and spacecraft come from BlendKitAttachments in deep_space.tscn.

const P := preload("res://scripts/proc_primitives.gd")
var _beacon: MeshInstance3D
var _asteroids: Array[Node3D] = []
var _t := 0.0


func _ready() -> void:
	P.clear_generated(self)
	P.environment(self, true, Color(0.005, 0.005, 0.02), 0.18)
	var g: Node3D = P.gen(self, "Redshift")
	P.floor_box(g, "Platform", Vector2(60, 60), Color(0.1, 0.1, 0.13))
	var rng := RandomNumberGenerator.new()
	rng.seed = 777
	var rock: Material = P.mat(Color(0.3, 0.28, 0.26), 0.95)
	_asteroids.clear()
	for i in 14:
		var a := rng.randf_range(0.0, TAU)
		var r := rng.randf_range(30.0, 65.0)
		var n := P.sphere(g, "Rock" + str(i), rng.randf_range(1.5, 5.0),
			Vector3(cos(a) * r, rng.randf_range(-4.0, 18.0), sin(a) * r - 10.0), rock, 10)
		n.scale = Vector3(1.0, rng.randf_range(0.6, 1.0), rng.randf_range(0.7, 1.2))
		_asteroids.append(n)
	P.cylinder(g, "BeaconPole", 0.12, 0.16, 6.0, Vector3(-10, 3, -10), P.mat(Color(0.35, 0.36, 0.4), 0.6))
	_beacon = P.sphere(g, "Beacon", 0.6, Vector3(-10, 6.4, -10), P.glow(Color(0.3, 0.9, 1.0)))


func _process(delta: float) -> void:
	if Engine.is_editor_hint():
		return
	_t += delta
	if is_instance_valid(_beacon):
		var s := 1.0 + sin(_t * 2.0) * 0.3
		_beacon.scale = Vector3(s, s, s)
	for a in _asteroids:
		if is_instance_valid(a):
			a.rotate_y(delta * 0.05)
