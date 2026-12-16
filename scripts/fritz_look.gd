extends Node
## FRITZ, original NOMADZ glitch glider (Dec 14, 2026). Floats, no board, no
## franchise mesh or likeness. Rigged base: "Safety First, Super Hero - Animated"
## by tonyflanagan, https://sketchfab.com/3d-models/safety-first-super-hero-animated-aeb34fa4cc4d40b9bc48dd4e50667b20
## CC-BY-4.0 (license read from the GLB asset block on disk). Changes: textures
## removed at runtime, blue/cyan emissive body, headwear and teeth hidden, hover
## offset in the scene, original portal rings and glitch bars from primitives.

func _mat(c: Color, rough: float = 0.7, metal: float = 0.0, emit: Color = Color(0,0,0), energy: float = 0.0) -> StandardMaterial3D:
	var m := StandardMaterial3D.new()
	m.albedo_color = c
	m.roughness = rough
	m.metallic = metal
	if energy > 0.0:
		m.emission_enabled = true
		m.emission = emit
		m.emission_energy_multiplier = energy
	return m

func _clean(m: StandardMaterial3D) -> StandardMaterial3D:
	m.albedo_texture = null
	m.metallic_texture = null
	m.roughness_texture = null
	m.emission_texture = null
	m.normal_enabled = false
	m.ao_enabled = false
	m.heightmap_enabled = false
	return m

func _box(parent: Node3D, pos: Vector3, size: Vector3, mat: Material, rot: Vector3 = Vector3.ZERO) -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	var b := BoxMesh.new()
	b.size = size
	b.material = mat
	mi.mesh = b
	mi.position = pos
	mi.rotation = rot
	parent.add_child(mi)
	return mi

func _sphere(parent: Node3D, pos: Vector3, radius: float, mat: Material, scl: Vector3 = Vector3.ONE) -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	var s := SphereMesh.new()
	s.radius = radius
	s.height = radius * 2.0
	s.radial_segments = 16
	s.rings = 8
	s.material = mat
	mi.mesh = s
	mi.position = pos
	mi.scale = scl
	parent.add_child(mi)
	return mi

func _segment(parent: Node3D, a: Vector3, b: Vector3, r0: float, r1: float, mat: Material) -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	var c := CylinderMesh.new()
	c.top_radius = r1
	c.bottom_radius = r0
	c.height = a.distance_to(b)
	c.radial_segments = 10
	c.material = mat
	mi.mesh = c
	mi.position = (a + b) * 0.5
	mi.basis = Basis(Quaternion(Vector3.UP, (b - a).normalized()))
	parent.add_child(mi)
	return mi

func _ready() -> void:
	call_deferred("_apply")

func _apply() -> void:
	var model := get_parent().get_node_or_null("Model") as Node3D
	if model == null:
		return
	var counts := {}
	for n in model.find_children("*", "MeshInstance3D", true, false):
		var mi := n as MeshInstance3D
		if mi.mesh == null:
			continue
		for s in mi.mesh.get_surface_count():
			var src := mi.get_active_material(s)
			var key := (src.resource_name if src else "").to_lower()
			counts[key] = int(counts.get(key, 0)) + 1
			if key == "headwear" or key == "teeth":
				mi.visible = false
				continue
			var m: StandardMaterial3D
			if key == "eyes":
				m = _mat(Color(0.0, 0.05, 0.08), 0.2, 0.0, Color(0.2, 0.95, 1.0), 4.0)
			elif key == "head":
				m = _mat(Color(0.35, 0.65, 0.95), 0.25, 0.6, Color(0.05, 0.45, 0.9), 0.9)
			elif key == "material":
				m = _mat(Color(0.08, 0.30, 0.85), 0.22, 0.75, Color(0.0, 0.35, 1.0), 0.7)
			elif key == "bottom":
				m = _mat(Color(0.04, 0.12, 0.45), 0.3, 0.7, Color(0.0, 0.2, 0.8), 0.5)
			else:
				m = _mat(Color(0.10, 0.55, 0.95), 0.2, 0.8, Color(0.0, 0.6, 1.0), 0.9)
			mi.set_surface_override_material(s, _clean(m))
	var root := Node3D.new()
	root.name = "GlitchFx"
	model.add_child(root)
	root.position = Vector3(0.0, 0.95 / model.scale.y, 0.0)
	root.scale = Vector3.ONE / model.scale
	var cyan := _mat(Color(0.0, 0.7, 1.0), 0.2, 0.0, Color(0.0, 0.8, 1.0), 2.5)
	var magenta := _mat(Color(0.9, 0.1, 0.8), 0.2, 0.0, Color(1.0, 0.1, 0.9), 1.8)
	for spec in [[0.48, 0.0, cyan], [0.60, 0.5, magenta], [0.38, -0.7, cyan]]:
		var mi := MeshInstance3D.new()
		var t := TorusMesh.new()
		t.inner_radius = spec[0]
		t.outer_radius = spec[0] + 0.022
		t.rings = 40
		t.ring_segments = 8
		t.material = spec[2]
		mi.mesh = t
		mi.rotation = Vector3(spec[1], spec[1] * 0.6, 0.25)
		root.add_child(mi)
	var bars := 0
	for spec in [[-0.42, 0.55, 0.0, 0.30], [0.40, 0.25, -0.1, 0.22], [-0.38, -0.05, 0.08, 0.26], [0.44, -0.35, 0.0, 0.34], [-0.30, -0.62, -0.06, 0.20], [0.28, 0.78, 0.05, 0.18]]:
		_box(root, Vector3(spec[0], spec[1], spec[2]), Vector3(spec[3], 0.025, 0.025), cyan if bars % 2 == 0 else magenta)
		bars += 1
	print("FRITZ_LOOK materials=", counts, " fx_nodes=", root.get_child_count(), " glitch_bars=", bars, " model_y=", model.position.y)
