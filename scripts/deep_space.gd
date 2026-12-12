@tool
extends Node3D
# DEEP SPACE — healed from Nov 7 canon (Redshift band, Rust Prophet at
# anchor, Nora/Fritz) without old SceneBase. Existing star_sky shader;
# the fever dream is gone out here: deep cold, gospel-quiet, one wrong thing
# on the horizon (The Listener — never explained in-scene).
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
	for i in 14:
		var a := rng.randf_range(0.0, TAU)
		var r := rng.randf_range(30.0, 65.0)
		var n := P.sphere(g, "Rock" + str(i), rng.randf_range(1.5, 5.0),
			Vector3(cos(a) * r, rng.randf_range(-4.0, 18.0), sin(a) * r - 10.0), rock, 10)
		n.scale = Vector3(1.0, rng.randf_range(0.6, 1.0), rng.randf_range(0.7, 1.2))
		_asteroids.append(n)
	_ship(g)
	P.cylinder(g, "BeaconPole", 0.12, 0.16, 6.0, Vector3(-10, 3, -10), P.mat(Color(0.35, 0.36, 0.4), 0.6))
	_beacon = P.sphere(g, "Beacon", 0.6, Vector3(-10, 6.4, -10), P.glow(Color(0.3, 0.9, 1.0)))
	# The Listener: a black body eating the nebula, one cold slit of light.
	var listener := P.sphere(g, "TheListener", 26.0, Vector3(-70, 34, -160),
		P.mat(Color(0.01, 0.01, 0.02), 1.0), 32)
	listener.scale = Vector3(1.4, 0.85, 0.6)
	var slit := P.box(g, "ListenerSlit", Vector3(16, 0.35, 0.5), Vector3(-70, 34, -143),
		P.glow(Color(0.65, 0.85, 1.0), 2.5))
	slit.rotation.z = deg_to_rad(-4.0)
	P.label(g, "DEEP SPACE — REDSHIFT BAND", Vector3(0, 5, -14), Color(0.7, 0.75, 0.95), 128)

func _ship(g: Node3D) -> void:
	var ship := Node3D.new()
	ship.name = "RustProphet"
	ship.position = Vector3(12, 3, -18)
	ship.rotation.y = deg_to_rad(-25.0)
	g.add_child(ship)
	var hull: Material = P.mat(Color(0.4, 0.35, 0.3), 0.7)
	P.box(ship, "Hull", Vector3(10, 2.2, 3.2), Vector3.ZERO, hull)
	P.box(ship, "Bridge", Vector3(2.5, 1.4, 2.2), Vector3(2.5, 1.7, 0), hull)
	for sz in [-0.8, 0.8]:
		var e := P.cylinder(ship, "Engine", 0.5, 0.5, 1.2, Vector3(-5.2, 0, sz),
			P.glow(Color(1.0, 0.5, 0.15)))
		e.rotation.z = PI / 2.0
	P.cylinder(ship, "Mast", 0.08, 0.08, 3.0, Vector3(0, 2.5, 0), hull)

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
