extends SceneBase
# LOW ORBIT (2026-11-07, BUILD IT run) — station ring above the planet.
# A metal deck in orbit: the planet hangs below, stars overhead, docking
# arms reaching out. Encounter: Rook (chief of flight, Team Node).
# Lore anchor: COSMIC / TOI-201 — the transit between planet and space,
# the first step of the planet-to-space travel Brett ordered.
# Gravity stays Earth-normal for play (orbit is the setting, not a
# zero-g sim — that is a later system, stated plainly).

var _planet: Node3D = null
var _beacon: MeshInstance3D = null


func _scene_tag() -> String:
	return "LOW_ORBIT"

func _scene_id() -> String:
	return "low_orbit"



func _default_encounter() -> String:
	return "Rook"


func _default_third() -> String:
	return "Jonah"


func _sky_color() -> Color:
	return Color(0.02, 0.03, 0.09)


func _sun_energy() -> float:
	return 1.3


func _build_world() -> void:
	_floor(Vector2(80, 80), Color(0.16, 0.17, 0.2), "StationDeck")
	_build_stars()
	_build_planet()
	_build_dock_arms()
	_build_mast()


func _build_stars() -> void:
	var stars := Node3D.new()
	stars.name = "Stars"
	add_child(stars)
	var rng := RandomNumberGenerator.new()
	rng.seed = 1337
	var white := _glow_mat(Color(0.95, 0.95, 1.0))
	for i in 48:
		var a := rng.randf_range(0.0, TAU)
		var r := rng.randf_range(55.0, 95.0)
		var y := rng.randf_range(8.0, 45.0)
		_sphere(stars, "Star" + str(i), rng.randf_range(0.15, 0.5),
			Vector3(cos(a) * r, y, sin(a) * r - 20.0), white)


func _build_planet() -> void:
	var planet := Node3D.new()
	planet.name = "Planet"
	planet.position = Vector3(0, -48, -55)
	add_child(planet)
	_planet = planet
	var body_mat := _mat(Color(0.15, 0.35, 0.6), 0.7)
	_sphere(planet, "PlanetBody", 30.0, Vector3.ZERO, body_mat)
	# Atmosphere ring: a flattened torus, tilted.
	var ring := MeshInstance3D.new()
	ring.name = "AtmosphereRing"
	var tm := TorusMesh.new()
	tm.inner_radius = 31.0
	tm.outer_radius = 34.0
	tm.rings = 48
	tm.ring_segments = 12
	tm.material = _glow_mat(Color(0.4, 0.7, 1.0))
	ring.mesh = tm
	ring.rotation.x = deg_to_rad(72.0)
	planet.add_child(ring)
	# Cloud swirls: a few pale flattened spheres on the near face.
	var cloud_mat := _mat(Color(0.85, 0.9, 0.95), 0.9)
	for i in 5:
		var c := _sphere(planet, "Cloud" + str(i), 4.0 + float(i),
			Vector3(-14.0 + float(i) * 7.0, 8.0 - float(i) * 2.0, 26.0), cloud_mat)
		c.scale.y = 0.25


func _build_dock_arms() -> void:
	var arms := Node3D.new()
	arms.name = "DockArms"
	add_child(arms)
	var metal := _mat(Color(0.3, 0.32, 0.36), 0.6)
	var edge := _glow_mat(Color(1.0, 0.55, 0.15))
	for sx in [-1.0, 1.0]:
		_box(arms, "Arm", Vector3(18, 0.8, 3), Vector3(sx * 28.0, 0.4, -20), metal)
		_box(arms, "ArmEdge", Vector3(18, 0.15, 0.3), Vector3(sx * 28.0, 0.85, -18.6), edge)
		_box(arms, "ArmTip", Vector3(3, 2.2, 3), Vector3(sx * 36.0, 1.1, -20), metal)


func _build_mast() -> void:
	var mast := Node3D.new()
	mast.name = "Mast"
	mast.position = Vector3(-12, 0, -14)
	add_child(mast)
	_cylinder(mast, "MastPole", 0.15, 0.2, 9.0, Vector3(0, 4.5, 0),
		_mat(Color(0.35, 0.36, 0.4), 0.6))
	_beacon = _sphere(mast, "Beacon", 0.5, Vector3(0, 9.4, 0),
		_glow_mat(Color(1.0, 0.2, 0.2)))


func _scene_tick(_delta: float) -> void:
	if _beacon != null:
		var s := 1.0 + sin(_t * 2.5) * 0.25
		_beacon.scale = Vector3(s, s, s)


func _marker_text() -> String:
	return "LOW ORBIT — STATION RING\nThe planet hangs below. First encounter: " \
		+ _encounter_name + "\nWalk up to meet them, then tag off (G / right-stick click)"


func _structure_checks() -> bool:
	var floor_ok := get_node_or_null("StationDeck") != null
	var planet_ok := get_node_or_null("Planet") != null
	var planet_body_ok := get_node_or_null("Planet/PlanetBody") != null
	var stars := get_node_or_null("Stars")
	var stars_ok := stars != null and stars.get_child_count() >= 20
	var arms_ok := get_node_or_null("DockArms") != null
	var mast_ok := get_node_or_null("Mast/Beacon") != null
	print(_scene_tag(), "_CHECK floor=", floor_ok, " planet=", planet_ok,
		" planet_body=", planet_body_ok, " stars=", stars_ok,
		" dock_arms=", arms_ok, " beacon=", mast_ok)
	return floor_ok and planet_ok and planet_body_ok and stars_ok \
		and arms_ok and mast_ok and _common_checks()
