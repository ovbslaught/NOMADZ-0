extends RefCounted
# Shared light procedural helpers (lane 3, 2026-12-10). No assets, no old
# SceneBase dependency. Generated children are never owned, so @tool scenes
# preview in the editor without baking nodes into the .tscn.

static func clear_generated(root: Node3D) -> void:
	for c in root.get_children():
		if c.name.begins_with("Gen_"):
			root.remove_child(c)
			c.queue_free()

static func gen(root: Node3D, n: String) -> Node3D:
	var node := Node3D.new()
	node.name = "Gen_" + n
	root.add_child(node)
	return node

static func mat(color: Color, rough: float = 0.85) -> StandardMaterial3D:
	var m := StandardMaterial3D.new()
	m.albedo_color = color
	m.roughness = rough
	return m

static func glow(color: Color, energy: float = 1.6) -> StandardMaterial3D:
	var m := StandardMaterial3D.new()
	m.albedo_color = color
	m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	m.emission_enabled = true
	m.emission = color
	m.emission_energy_multiplier = energy
	return m

static func box(parent: Node3D, n: String, size: Vector3, pos: Vector3,
		material: Material, collide: bool = false) -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	mi.name = n
	var mesh := BoxMesh.new()
	mesh.size = size
	mesh.material = material
	mi.mesh = mesh
	mi.position = pos
	parent.add_child(mi)
	if collide:
		var body := StaticBody3D.new()
		var shape := CollisionShape3D.new()
		var s := BoxShape3D.new()
		s.size = size
		shape.shape = s
		body.add_child(shape)
		mi.add_child(body)
	return mi

static func sphere(parent: Node3D, n: String, radius: float, pos: Vector3,
		material: Material, segments: int = 24) -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	mi.name = n
	var mesh := SphereMesh.new()
	mesh.radius = radius
	mesh.height = radius * 2.0
	mesh.radial_segments = segments
	mesh.rings = maxi(6, segments / 2)
	mesh.material = material
	mi.mesh = mesh
	mi.position = pos
	parent.add_child(mi)
	return mi

static func cylinder(parent: Node3D, n: String, top_r: float, bot_r: float,
		height: float, pos: Vector3, material: Material) -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	mi.name = n
	var mesh := CylinderMesh.new()
	mesh.top_radius = top_r
	mesh.bottom_radius = bot_r
	mesh.height = height
	mesh.radial_segments = 24
	mesh.material = material
	mi.mesh = mesh
	mi.position = pos
	parent.add_child(mi)
	return mi

static func floor_box(parent: Node3D, n: String, size: Vector2,
		color: Color, y: float = -0.25) -> MeshInstance3D:
	return box(parent, n, Vector3(size.x, 0.5, size.y), Vector3(0, y, 0),
		mat(color), true)

static func label(parent: Node3D, text: String, pos: Vector3,
		color: Color, size: int = 96) -> Label3D:
	var l := Label3D.new()
	l.text = text
	l.position = pos
	l.font_size = size
	l.modulate = color
	l.outline_size = 12
	l.outline_modulate = Color(0.02, 0.0, 0.06)
	l.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	l.no_depth_test = false
	parent.add_child(l)
	return l

static func environment(root: Node3D, use_star_sky: bool,
		bg: Color, ambient: float = 0.35) -> void:
	var we := WorldEnvironment.new()
	we.name = "Gen_Environment"
	var env := Environment.new()
	var shader_path := "res://shaders/star_sky.gdshader"
	if use_star_sky and ResourceLoader.exists(shader_path):
		var sky := Sky.new()
		var sm := ShaderMaterial.new()
		sm.shader = load(shader_path) as Shader
		sky.sky_material = sm
		env.sky = sky
		env.background_mode = Environment.BG_SKY
	else:
		env.background_mode = Environment.BG_COLOR
		env.background_color = bg
	env.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	env.ambient_light_color = Color(0.55, 0.5, 0.7)
	env.ambient_light_energy = ambient
	env.glow_enabled = true
	we.environment = env
	root.add_child(we)
