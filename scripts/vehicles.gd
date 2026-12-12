@tool
extends Node3D
# Vehicles/props lineup (lane 2, 2026-12-10). Brett's own files first:
#  Crashed ship = BattleSpaceship.obj (PC NOMADZ-0 root, 18,712 faces, .mtl missing
#    on disk so a dark hull material is applied here; license/provenance unknown).
#  Mech suit = meka.glb (PC NOMADZ-0/player, Metasequoia export, unrigged, 0.735 m
#    native, scaled x4.5 to ~3.3 m; embedded texture).
#  Hoverboard + hover bikes = ORIGINAL placeholders (no hoverboard/bike mesh found
#    on PC/VM; Akira bike and Silver Surfer board are other IP, left out).
# No controller here: digitizing_gear.gd already owns the board toggle.
# Children are built in code and never serialized into the .tscn.

func _mat(c: Color, glow := 0.0, metal := 0.0) -> StandardMaterial3D:
	var m := StandardMaterial3D.new()
	m.albedo_color = c
	m.roughness = 0.55
	m.metallic = metal
	if glow > 0.0:
		m.emission_enabled = true
		m.emission = c
		m.emission_energy_multiplier = glow
	return m

func _add(parent: Node3D, mesh: Mesh, pos: Vector3, mat: Material, rot := Vector3.ZERO) -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	mi.mesh = mesh
	mi.material_override = mat
	mi.position = pos
	mi.rotation_degrees = rot
	parent.add_child(mi)
	return mi

func _box(parent: Node3D, size: Vector3, pos: Vector3, mat: Material, rot := Vector3.ZERO) -> MeshInstance3D:
	var b := BoxMesh.new(); b.size = size
	return _add(parent, b, pos, mat, rot)

func _label(text: String, pos: Vector3) -> void:
	var l := Label3D.new()
	l.text = text
	l.position = pos
	l.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	l.font_size = 96
	l.pixel_size = 0.01
	add_child(l)

func _collider(size: Vector3, pos: Vector3) -> void:
	if Engine.is_editor_hint(): return
	var body := StaticBody3D.new()
	var cs := CollisionShape3D.new()
	var s := BoxShape3D.new(); s.size = size
	cs.shape = s; cs.position = pos
	body.add_child(cs)
	add_child(body)

func _hoverbike(at: Vector3, accent: Color) -> void:
	var n := Node3D.new(); n.position = at; add_child(n)
	var dark := _mat(Color(0.16, 0.17, 0.20), 0.0, 0.6)
	var glow := _mat(accent, 2.4)
	_box(n, Vector3(0.42, 0.28, 1.9), Vector3(0, 0.62, 0), dark, Vector3(-4, 0, 0)) # spine
	_box(n, Vector3(0.36, 0.16, 0.8), Vector3(0, 0.82, 0.35), _mat(Color(0.08, 0.08, 0.10))) # seat
	_box(n, Vector3(0.34, 0.34, 0.55), Vector3(0, 0.72, -0.95), dark, Vector3(18, 0, 0)) # nose cowl
	_box(n, Vector3(0.62, 0.05, 0.05), Vector3(0, 1.02, -0.55), dark) # bars
	for z in [-0.95, 0.95]:
		var t := TorusMesh.new(); t.inner_radius = 0.26; t.outer_radius = 0.34
		_add(n, t, Vector3(0, 0.38, z), glow, Vector3(90, 0, 0)) # hover ring
	for x in [-0.30, 0.30]:
		var c := CylinderMesh.new(); c.top_radius = 0.09; c.bottom_radius = 0.13; c.height = 0.7
		_add(n, c, Vector3(x, 0.55, 0.75), dark, Vector3(90, 0, 0)) # thruster pods
		_box(n, Vector3(0.10, 0.10, 0.06), Vector3(x, 0.55, 1.12), glow)

func _ready() -> void:
	for c in get_children(): c.free()
	var ground := PlaneMesh.new(); ground.size = Vector2(90, 70)
	_add(self, ground, Vector3(0, 0, -8), _mat(Color(0.13, 0.14, 0.16)))
	# Crashed ship: nose-down, rolled, half settled into the ground.
	var ship_mesh: Mesh = load("res://assets/vehicles/BattleSpaceship.obj")
	if ship_mesh:
		var ship := _add(self, ship_mesh, Vector3(0, -0.6, -26), _mat(Color(0.30, 0.32, 0.36), 0.0, 0.65), Vector3(-7, 24, 11))
		ship.name = "CrashedShip"
	else:
		push_warning("BattleSpaceship.obj not imported yet - placeholder hull")
		_box(self, Vector3(6, 3, 26), Vector3(0, 1.2, -26), _mat(Color(0.3, 0.32, 0.36), 0.0, 0.65), Vector3(-7, 24, 11))
	_collider(Vector3(14, 6, 26), Vector3(0, 2, -26))
	_label("CRASHED SHIP", Vector3(0, 10, -26))
	# Mech suit (meka, unrigged prop for now).
	var meka: PackedScene = load("res://assets/vehicles/meka.glb")
	if meka:
		var m: Node3D = meka.instantiate()
		m.name = "MechSuit"
		m.position = Vector3(13, 0, 0)
		m.scale = Vector3.ONE * 4.5
		m.rotation_degrees = Vector3(0, -25, 0)
		add_child(m)
	else:
		push_warning("meka.glb not imported yet")
	_collider(Vector3(2.0, 3.3, 2.0), Vector3(13, 1.65, 0))
	_label("MECH (meka, unrigged)", Vector3(13, 4.4, 0))
	# Hover bikes x2 + hoverboard, original placeholders.
	_hoverbike(Vector3(4, 0, 0), Color(0.1, 0.8, 1.0))
	_hoverbike(Vector3(7.5, 0, 1.5), Color(1.0, 0.45, 0.1))
	_label("HOVER BIKES (placeholder)", Vector3(5.7, 2.6, 0.7))
	var n := Node3D.new(); n.position = Vector3(-5, 0.35, 0); n.rotation_degrees = Vector3(0, 20, 0); add_child(n)
	var pale := _mat(Color(0.75, 0.85, 1.0), 0.7, 0.4)
	_box(n, Vector3(0.44, 0.05, 1.5), Vector3.ZERO, pale)
	_box(n, Vector3(0.40, 0.05, 0.35), Vector3(0, 0.09, -0.88), pale, Vector3(-24, 0, 0)) # kicked nose
	_box(n, Vector3(0.40, 0.05, 0.30), Vector3(0, 0.07, 0.86), pale, Vector3(20, 0, 0))
	_box(n, Vector3(0.10, 0.02, 1.4), Vector3(0, -0.045, 0), _mat(Color(0.1, 0.8, 1.0), 3.0)) # glow keel
	_label("HOVERBOARD (placeholder)", Vector3(-5, 2.2, 0))
