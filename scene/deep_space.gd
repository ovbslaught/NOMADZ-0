extends SceneBase
# DEEP SPACE (2026-11-07, BUILD IT run) — the black between the stars.
# A derelict platform on the Redshift band: the Rust Prophet at anchor,
# drifting asteroids, a pulsing beacon. Encounter: Nora (Redshift-era
# captain, Rust Prophet). Lore anchor: REDSHIFT — the Broken Halo Run
# waypoints (Pilgrim's Maw, Mirror Graveyard, Basilica, the Anchor).
# The platform is the playable ground; the asteroids drift clear of it.

var _beacon: MeshInstance3D = null
var _asteroids: Array = []


func _scene_tag() -> String:
	return "DEEP_SPACE"

func _scene_id() -> String:
	return "deep_space"



func _default_encounter() -> String:
	return "Nora"


func _default_third() -> String:
	# "Wren" is not in the 16-agent roster; Fritz (Team Node, TOI-201)
	# is the deep-space fit on file.
	return "Fritz"


func _sky_color() -> Color:
	return Color(0.005, 0.005, 0.02)


func _sun_energy() -> float:
	return 0.8


func _build_world() -> void:
	_floor(Vector2(60, 60), Color(0.1, 0.1, 0.13), "Platform")
	_build_stars()
	_build_asteroids()
	_build_ship()
	_build_beacon()


func _build_stars() -> void:
	var stars := Node3D.new()
	stars.name = "Stars"
	add_child(stars)
	var rng := RandomNumberGenerator.new()
	rng.seed = 4242
	var white := _glow_mat(Color(0.95, 0.95, 1.0))
	var amber := _glow_mat(Color(1.0, 0.75, 0.45))
	for i in 72:
		var a := rng.randf_range(0.0, TAU)
		var r := rng.randf_range(50.0, 110.0)
		var y := rng.randf_range(-10.0, 50.0)
		_sphere(stars, "Star" + str(i), rng.randf_range(0.12, 0.45),
			Vector3(cos(a) * r, y, sin(a) * r - 10.0),
			white if i % 4 != 0 else amber)


func _build_asteroids() -> void:
	var field := Node3D.new()
	field.name = "Asteroids"
	add_child(field)
	var rng := RandomNumberGenerator.new()
	rng.seed = 777
	var rock := _mat(Color(0.32, 0.3, 0.28), 0.95)
	for i in 12:
		var a := rng.randf_range(0.0, TAU)
		var r := rng.randf_range(28.0, 55.0)
		var rock_n := _sphere(field, "Rock" + str(i),
			rng.randf_range(1.5, 5.0),
			Vector3(cos(a) * r, rng.randf_range(2.0, 18.0), sin(a) * r - 10.0), rock)
		_asteroids.append(rock_n)


func _build_ship() -> void:
	# The Rust Prophet at anchor — hull, bridge, engine glow.
	var ship := Node3D.new()
	ship.name = "RustProphet"
	ship.position = Vector3(12, 3, -18)
	ship.rotation.y = deg_to_rad(-25.0)
	add_child(ship)
	var hull_mat := _mat(Color(0.4, 0.35, 0.3), 0.7)
	_box(ship, "Hull", Vector3(10, 2.2, 3.2), Vector3.ZERO, hull_mat)
	_box(ship, "Bridge", Vector3(2.5, 1.4, 2.2), Vector3(2.5, 1.7, 0), hull_mat)
	_cylinder(ship, "EngineL", 0.5, 0.5, 1.2, Vector3(-5.2, 0, 0.8),
		_glow_mat(Color(1.0, 0.5, 0.15)))
	_cylinder(ship, "EngineR", 0.5, 0.5, 1.2, Vector3(-5.2, 0, -0.8),
		_glow_mat(Color(1.0, 0.5, 0.15)))
	var mast := _cylinder(ship, "Mast", 0.08, 0.08, 3.0, Vector3(0, 2.5, 0), hull_mat)
	mast.rotation.z = PI / 2.0


func _build_beacon() -> void:
	var pole := Node3D.new()
	pole.name = "BeaconPole"
	pole.position = Vector3(-10, 0, -10)
	add_child(pole)
	_cylinder(pole, "Pole", 0.12, 0.16, 6.0, Vector3(0, 3.0, 0),
		_mat(Color(0.35, 0.36, 0.4), 0.6))
	_beacon = _sphere(pole, "Beacon", 0.6, Vector3(0, 6.4, 0),
		_glow_mat(Color(0.3, 0.9, 1.0)))


func _scene_tick(delta: float) -> void:
	if _beacon != null:
		var s := 1.0 + sin(_t * 2.0) * 0.3
		_beacon.scale = Vector3(s, s, s)
	for a in _asteroids:
		(a as Node3D).rotate_y(delta * 0.05)


func _marker_text() -> String:
	return "DEEP SPACE — REDSHIFT BAND\nThe Rust Prophet at anchor. First encounter: " \
		+ _encounter_name + "\nWalk up to meet them, then tag off (G / right-stick click)"


func _structure_checks() -> bool:
	var platform_ok := get_node_or_null("Platform") != null
	var stars := get_node_or_null("Stars")
	var stars_ok := stars != null and stars.get_child_count() >= 40
	var field := get_node_or_null("Asteroids")
	var rocks_ok := field != null and field.get_child_count() == 12
	var ship_ok := get_node_or_null("RustProphet/Hull") != null \
		and get_node_or_null("RustProphet/Bridge") != null
	var beacon_ok := get_node_or_null("BeaconPole/Beacon") != null
	print(_scene_tag(), "_CHECK platform=", platform_ok, " stars=", stars_ok,
		" asteroids=", rocks_ok, " rust_prophet=", ship_ok, " beacon=", beacon_ok)
	return platform_ok and stars_ok and rocks_ok and ship_ok \
		and beacon_ok and _common_checks()
