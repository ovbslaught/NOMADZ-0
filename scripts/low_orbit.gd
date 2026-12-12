@tool
extends Node3D
# LOW ORBIT — healed from Nov 7 canon (station ring, planet below, Rook's
# deck, TOI-201 transit) without old SceneBase. Star sky = existing
# shaders/star_sky.gdshader. Gravity Earth-normal; zero-g is a later system.
const P := preload("res://scripts/proc_primitives.gd")
var _beacon: MeshInstance3D
var _planet: Node3D
var _t := 0.0

func _ready() -> void:
	P.clear_generated(self)
	P.environment(self, true, Color(0.02, 0.03, 0.09), 0.3)
	var g: Node3D = P.gen(self, "Station")
	P.floor_box(g, "StationDeck", Vector2(80, 80), Color(0.16, 0.17, 0.2))
	_planet_build(g)
	var metal: Material = P.mat(Color(0.3, 0.32, 0.36), 0.6)
	var edge: Material = P.glow(Color(1.0, 0.55, 0.15))
	for sx in [-1.0, 1.0]:
		P.box(g, "DockArm", Vector3(18, 0.8, 3), Vector3(sx * 28.0, 0.4, -20), metal, true)
		P.box(g, "ArmEdge", Vector3(18, 0.15, 0.3), Vector3(sx * 28.0, 0.85, -18.6), edge)
		P.box(g, "ArmTip", Vector3(3, 2.2, 3), Vector3(sx * 36.0, 1.1, -20), metal)
	# Habitat ring placeholder + hub.
	var ring := MeshInstance3D.new()
	ring.name = "HabitatRing"
	var tm := TorusMesh.new()
	tm.inner_radius = 9.0
	tm.outer_radius = 11.0
	tm.rings = 32
	tm.ring_segments = 10
	tm.material = metal
	ring.mesh = tm
	ring.position = Vector3(14, 10, -28)
	g.add_child(ring)
	P.cylinder(g, "Hub", 1.2, 1.2, 7.0, Vector3(14, 10, -28), metal)
	P.cylinder(g, "MastPole", 0.15, 0.2, 9.0, Vector3(-12, 4.5, -14), metal)
	_beacon = P.sphere(g, "Beacon", 0.5, Vector3(-12, 9.4, -14), P.glow(Color(1, 0.2, 0.2)))
	P.label(g, "LOW ORBIT — STATION RING", Vector3(0, 5, -16), Color(0.6, 0.85, 1.0), 128)

func _planet_build(g: Node3D) -> void:
	_planet = Node3D.new()
	_planet.name = "Planet"
	_planet.position = Vector3(0, -52, -70)
	g.add_child(_planet)
	P.sphere(_planet, "PlanetBody", 34.0, Vector3.ZERO, P.mat(Color(0.13, 0.32, 0.58), 0.7), 48)
	# Parallel-Norfolk coast smear: peach landmass patches, no texture.
	for i in 6:
		var p := P.sphere(_planet, "Land", 5.0 + float(i % 3) * 2.0,
			Vector3(-18.0 + float(i) * 7.0, 14.0 - float(i) * 3.0, 27.0),
			P.mat(Color(0.35, 0.42, 0.28), 0.9), 16)
		p.scale = Vector3(1.3, 0.7, 0.25)
	for i in 5:
		var c := P.sphere(_planet, "Cloud", 4.0 + float(i),
			Vector3(-14.0 + float(i) * 7.0, 10.0 - float(i) * 2.0, 30.0),
			P.mat(Color(0.9, 0.88, 0.92), 0.95), 16)
		c.scale.y = 0.25
	var atmo := P.sphere(_planet, "Atmosphere", 35.2, Vector3.ZERO,
		P.mat(Color(0.35, 0.65, 1.0, 0.14), 0.1), 48)
	var m := (atmo.mesh as SphereMesh).material as StandardMaterial3D
	m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	m.cull_mode = BaseMaterial3D.CULL_DISABLED

func _process(delta: float) -> void:
	if Engine.is_editor_hint():
		return
	_t += delta
	if is_instance_valid(_beacon):
		var s := 1.0 + sin(_t * 2.5) * 0.25
		_beacon.scale = Vector3(s, s, s)
	if is_instance_valid(_planet):
		_planet.rotate_y(delta * 0.004)
