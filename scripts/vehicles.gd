@tool
extends Node3D
## Real vehicles/props only (BattleSpaceship.obj, meka.glb).
## BlendKit speeder/spacecraft/spaceship are attached via BlendKitAttachments.
## Zero placeholder primitive vehicles or debug signs.

func _mat(c: Color, metal := 0.0) -> StandardMaterial3D:
	var m := StandardMaterial3D.new()
	m.albedo_color = c
	m.roughness = 0.55
	m.metallic = metal
	return m


func _collider(size: Vector3, pos: Vector3) -> void:
	if Engine.is_editor_hint():
		return
	var body := StaticBody3D.new()
	var cs := CollisionShape3D.new()
	var s := BoxShape3D.new()
	s.size = size
	cs.shape = s
	cs.position = pos
	body.add_child(cs)
	add_child(body)


func _load_glb(res_path: String) -> Node3D:
	if ResourceLoader.exists(res_path):
		var ps := ResourceLoader.load(res_path) as PackedScene
		if ps != null:
			return ps.instantiate() as Node3D
	var abs_path := ProjectSettings.globalize_path(res_path)
	if FileAccess.file_exists(abs_path):
		var doc := GLTFDocument.new()
		var state := GLTFState.new()
		if doc.append_from_file(abs_path, state) == OK:
			return doc.generate_scene(state) as Node3D
	return null


func _ready() -> void:
	for c in get_children():
		c.free()

	var ship_path := "res://assets/vehicles/BattleSpaceship.obj"
	if ResourceLoader.exists(ship_path):
		var ship_mesh := ResourceLoader.load(ship_path) as Mesh
		if ship_mesh != null:
			var ship := MeshInstance3D.new()
			ship.name = "CrashedShip"
			ship.mesh = ship_mesh
			ship.material_override = _mat(Color(0.30, 0.32, 0.36), 0.65)
			ship.position = Vector3(0, -0.6, -26)
			ship.rotation_degrees = Vector3(-7, 24, 11)
			add_child(ship)
			_collider(Vector3(14, 6, 26), Vector3(0, 2, -26))
	else:
		push_warning("Vehicles: missing %s" % ship_path)

	var meka := _load_glb("res://assets/vehicles/meka.glb")
	if meka != null:
		meka.name = "MechSuit"
		meka.position = Vector3(13, 0, 0)
		meka.scale = Vector3.ONE * 4.5
		meka.rotation_degrees = Vector3(0, -25, 0)
		add_child(meka)
		_collider(Vector3(2.0, 3.3, 2.0), Vector3(13, 1.65, 0))
	else:
		push_warning("Vehicles: could not load res://assets/vehicles/meka.glb")
