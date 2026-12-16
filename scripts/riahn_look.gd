extends Node
## RIAHN, original NOMADZ look (Dec 14, 2026). No franchise mesh, no webs, no emblem.
## Rigged base: "Safety First, Super Hero - Animated" by tonyflanagan,
## https://sketchfab.com/3d-models/safety-first-super-hero-animated-aeb34fa4cc4d40b9bc48dd4e50667b20
## CC-BY-4.0 (license read from the GLB asset block on disk). Changes: textures
## removed at runtime, solid dark luchador mask, orange hoodie colours, headwear
## and teeth hidden, short scale, original four mech arms built from primitives
## on a BoneAttachment3D to the chest/spine bone. The GLB on disk is never edited.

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
			if key == "head":
				m = _mat(Color(0.07, 0.07, 0.09), 0.62)  # solid luchador mask
			elif key == "eyes":
				m = _mat(Color(0.05, 0.03, 0.01), 0.3, 0.0, Color(1.0, 0.55, 0.08), 2.5)
			elif key == "material":
				m = _mat(Color(0.92, 0.36, 0.04), 0.85)  # orange hoodie / top
			elif key == "bottom":
				m = _mat(Color(0.13, 0.14, 0.17), 0.8)
			elif key == "shoes":
				m = _mat(Color(0.08, 0.08, 0.10), 0.6)
			else:
				m = _mat(Color(0.11, 0.12, 0.14), 0.75)  # dark tactical layer / gloves
			mi.set_surface_override_material(s, _clean(m))
	var skels := model.find_children("*", "Skeleton3D", true, false)
	if skels.is_empty():
		print("RIAHN_LOOK no_skeleton")
		return
	var skel := skels[0] as Skeleton3D
	var att := BoneAttachment3D.new()
	att.name = "RiahnBackAttachment"
	skel.add_child(att)
	att.bone_name = "mixamorig_Spine2_51"
	await get_tree().process_frame
	await get_tree().process_frame
	var root := Node3D.new()
	root.name = "MechArms"
	att.add_child(root)
	# Place in metres relative to the model (feet at model origin, back = -Z),
	# then let the chest bone carry it through every clip.
	var basis := model.global_transform.basis.orthonormalized()
	root.global_transform = Transform3D(basis, model.global_position + basis * Vector3(0.0, 1.20, -0.17))
	var gun := _mat(Color(0.16, 0.18, 0.22), 0.35, 0.85)
	var dark := _mat(Color(0.07, 0.08, 0.10), 0.45, 0.7)
	var orange := _mat(Color(0.92, 0.36, 0.04), 0.4, 0.3, Color(1.0, 0.35, 0.04), 0.8)
	_box(root, Vector3(0, 0, -0.02), Vector3(0.34, 0.44, 0.09), dark)  # dorsal plate
	_box(root, Vector3(0, 0, -0.085), Vector3(0.10, 0.30, 0.04), orange)  # spine cell
	_sphere(root, Vector3(0, 0.17, 0.06), 0.16, _mat(Color(0.85, 0.32, 0.03), 0.9), Vector3(1.15, 0.65, 1.0))  # hood cowl
	var arms := 0
	for side in [-1.0, 1.0]:
		for spec in [[0.16, 0.48, 0.12], [-0.13, -0.02, -0.44]]:
			var shoulder := Vector3(side * 0.17, spec[0], -0.04)
			var elbow := Vector3(side * 0.56, spec[1], -0.30)
			var wrist := Vector3(side * 0.82, spec[2], -0.06)
			_segment(root, shoulder, elbow, 0.040, 0.032, gun)
			_segment(root, elbow, wrist, 0.030, 0.022, dark)
			_sphere(root, shoulder, 0.060, orange)
			_sphere(root, elbow, 0.052, gun)
			_sphere(root, wrist, 0.042, orange)
			for k in [-1.0, 0.0, 1.0]:
				var tip := wrist + Vector3(side * 0.16, k * 0.07, 0.10 - absf(k) * 0.05)
				_segment(root, wrist, tip, 0.016, 0.004, gun)  # original claw / kunai tip
			arms += 1
	print("RIAHN_LOOK materials=", counts, " mech_arms=", arms, " arm_nodes=", root.get_child_count(), " bone=", att.bone_name, " bones=", skel.get_bone_count())
