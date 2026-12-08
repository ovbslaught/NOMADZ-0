## liminal_street_builder.gd — procedurally builds the 2005 liminal suburb
## for res://prototypes/liminal_street_2005.tscn (BadDream reel ref:
## orange-red storm sky, porches/lawns/mailboxes/poles/parked cars, trees
## swaying in wind). All meshes are procedural Box/Cylinder/Prism/Sphere —
## no textures, no AI pictures, no downloads. Deterministic (seeded RNG).
## Counts are exposed for the proof driver.
class_name LiminalStreetBuilder
extends Node3D

const HOUSE_NUMBERS := ["1405", "1423", "1415", "1409", "1419", "1411"]

var house_count := 0
var tree_count := 0
var mailbox_count := 0
var pole_count := 0
var car_count := 0
var cloud_count := 0

var _rng := RandomNumberGenerator.new()
var _trees: Array[Node3D] = []

# Palette: bone/cream/grays/browns + neon orange accents (canon).
# No neon green here — green is reserved for XUR's trail / Nebula things.
var _siding := [
	Color(0.82, 0.76, 0.64), Color(0.72, 0.66, 0.55), Color(0.62, 0.52, 0.42),
	Color(0.78, 0.72, 0.62), Color(0.55, 0.48, 0.40), Color(0.85, 0.80, 0.70),
]
var _roofs := [Color(0.22, 0.16, 0.12), Color(0.30, 0.24, 0.20), Color(0.18, 0.18, 0.20)]
var _cars := [Color(0.12, 0.16, 0.28), Color(0.30, 0.10, 0.10), Color(0.25, 0.25, 0.26)]


func _ready() -> void:
	_rng.seed = 20051113
	_build_clouds()
	_build_houses()
	_build_mailboxes()
	_build_poles()
	_build_cars()
	_build_trees()


func tree_canopy_angles() -> Array:
	var out: Array = []
	for t in _trees:
		var pivot := t.get_node_or_null("CanopyPivot") as Node3D
		if pivot != null:
			out.append(absf(pivot.rotation.z) + absf(pivot.rotation.x))
	return out


# --- materials ---------------------------------------------------------------

func _mat(color: Color, emission: Color = Color(0, 0, 0), energy: float = 0.0) -> StandardMaterial3D:
	var m := StandardMaterial3D.new()
	m.albedo_color = color
	if energy > 0.0:
		m.emission_enabled = true
		m.emission = emission
		m.emission_energy_multiplier = energy
	return m


func _box(parent: Node3D, pos: Vector3, size: Vector3, mat: Material, rot_y: float = 0.0) -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	var mesh := BoxMesh.new()
	mesh.size = size
	mi.mesh = mesh
	mi.position = pos
	mi.rotation.y = rot_y
	mi.material_override = mat
	parent.add_child(mi)
	return mi


func _cyl(parent: Node3D, pos: Vector3, r_top: float, r_bottom: float, h: float, mat: Material) -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	var mesh := CylinderMesh.new()
	mesh.top_radius = r_top
	mesh.bottom_radius = r_bottom
	mesh.height = h
	mi.mesh = mesh
	mi.position = pos
	mi.material_override = mat
	parent.add_child(mi)
	return mi


func _sphere(parent: Node3D, pos: Vector3, r: float, scale: Vector3, mat: Material) -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	var mesh := SphereMesh.new()
	mesh.radius = r
	mesh.height = r * 2.0
	mi.mesh = mesh
	mi.position = pos
	mi.scale = scale
	mi.material_override = mat
	parent.add_child(mi)
	return mi


# --- clouds: dark storm bellies, lit orange from below ------------------------

func _build_clouds() -> void:
	var dark := _mat(Color(0.07, 0.06, 0.09))
	var glow := _mat(Color(0.10, 0.05, 0.02), Color(1.0, 0.32, 0.07), 1.4)
	var spots := [
		Vector3(-18, 30, -20), Vector3(8, 34, -45), Vector3(24, 28, -8),
		Vector3(-6, 36, -62), Vector3(14, 31, -70),
	]
	for s in spots:
		var sc := Vector3(_rng.randf_range(7.0, 11.0), _rng.randf_range(1.0, 1.6), _rng.randf_range(3.5, 5.5))
		_sphere(self, s, 1.0, sc, dark)
		# Orange underbelly, slightly smaller and lower — the fire below.
		_sphere(self, s + Vector3(0, -0.9, 0), 1.0, sc * Vector3(0.85, 0.55, 0.85), glow)
		cloud_count += 1


# --- houses: body + prism roof + porch + door + windows ------------------------

func _build_houses() -> void:
	# Six houses, three per side, street runs along -Z from the POV house.
	var slots := [
		Vector3(-13, 0, -8), Vector3(13, 0, -8),
		Vector3(-13, 0, -24), Vector3(13, 0, -24),
		Vector3(-13, 0, -40), Vector3(13, 0, -40),
	]
	for i in slots.size():
		_house(slots[i], i)


func _house(at: Vector3, idx: int) -> void:
	var g := Node3D.new()
	g.name = "House%d" % idx
	g.position = at
	# Face the street: -X side faces +X, +X side faces -X.
	g.rotation.y = -PI / 2.0 if at.x < 0.0 else PI / 2.0
	add_child(g)
	var w := _rng.randf_range(6.5, 8.0)
	var d := _rng.randf_range(5.5, 6.5)
	var h := _rng.randf_range(3.4, 4.2)
	var siding := _mat(_siding[idx % _siding.size()])
	var roof_mat := _mat(_roofs[idx % _roofs.size()])
	var trim := _mat(Color(0.88, 0.84, 0.76))
	var glass := _mat(Color(0.10, 0.09, 0.11), Color(0.55, 0.22, 0.05), 0.35)
	_box(g, Vector3(0, h / 2.0, 0), Vector3(w, h, d), siding)
	# Prism roof, ridge along Z (depth).
	var roof := MeshInstance3D.new()
	var prism := PrismMesh.new()
	prism.size = Vector3(w + 0.6, 2.0, d + 0.6)
	prism.left_to_right = 0.5
	roof.mesh = prism
	roof.position = Vector3(0, h + 1.0, 0)
	roof.material_override = roof_mat
	g.add_child(roof)
	# Porch: slab + two posts + flat roof, front face (+Z local after rotation faces street).
	_box(g, Vector3(0, 0.15, d / 2.0 + 0.9), Vector3(w * 0.7, 0.3, 1.8), trim)
	_cyl(g, Vector3(-w * 0.28, 1.3, d / 2.0 + 1.6), 0.09, 0.09, 2.3, trim)
	_cyl(g, Vector3(w * 0.28, 1.3, d / 2.0 + 1.6), 0.09, 0.09, 2.3, trim)
	_box(g, Vector3(0, 2.55, d / 2.0 + 0.9), Vector3(w * 0.7, 0.15, 1.9), roof_mat)
	# Front door (closed, dark wood) + windows.
	_box(g, Vector3(-w * 0.22, 1.15, d / 2.0 + 0.03), Vector3(0.95, 2.2, 0.12), _mat(Color(0.30, 0.18, 0.10)))
	_box(g, Vector3(w * 0.22, 1.7, d / 2.0 + 0.03), Vector3(1.3, 1.1, 0.1), glass)
	_box(g, Vector3(-w * 0.22, 1.7, -d / 2.0 - 0.03), Vector3(1.3, 1.1, 0.1), glass)
	house_count += 1


# --- mailboxes with house numbers (1405 / 1423 / 1415 from the reel) ----------

func _build_mailboxes() -> void:
	var post_mat := _mat(Color(0.35, 0.32, 0.28))
	var box_mat := _mat(Color(0.16, 0.22, 0.16))
	var slots := [
		Vector3(-8.6, 0, -8), Vector3(8.6, 0, -8),
		Vector3(-8.6, 0, -24), Vector3(8.6, 0, -24),
		Vector3(-8.6, 0, -40), Vector3(8.6, 0, -40),
	]
	for i in slots.size():
		var g := Node3D.new()
		g.name = "Mailbox%d" % i
		g.position = slots[i]
		add_child(g)
		_box(g, Vector3(0, 0.5, 0), Vector3(0.09, 1.0, 0.09), post_mat)
		_box(g, Vector3(0, 1.1, 0), Vector3(0.55, 0.28, 0.3), box_mat)
		var label := Label3D.new()
		label.text = HOUSE_NUMBERS[i % HOUSE_NUMBERS.size()]
		label.font_size = 64
		label.pixel_size = 0.0025
		label.position = Vector3(0, 1.12, 0.18)
		label.modulate = Color(0.9, 0.85, 0.7)
		g.add_child(label)
		mailbox_count += 1


# --- utility poles + wires -----------------------------------------------------

func _build_poles() -> void:
	var wood := _mat(Color(0.32, 0.24, 0.16))
	var wire_mat := _mat(Color(0.05, 0.05, 0.06))
	var zs := [-2.0, -18.0, -34.0, -50.0]
	var prev: Vector3 = Vector3.ZERO
	for i in zs.size():
		for side in [-6.4, 6.4]:
			var g := Node3D.new()
			g.name = "Pole%d_%d" % [i, 1 if side > 0.0 else 0]
			g.position = Vector3(side, 0, zs[i])
			add_child(g)
			_cyl(g, Vector3(0, 3.5, 0), 0.11, 0.14, 7.0, wood)
			_box(g, Vector3(0, 6.4, 0), Vector3(1.8, 0.12, 0.12), wood)
			pole_count += 1
		# One wire run down each side between this pole and the last.
		if i > 0:
			for side in [-6.4, 6.4]:
				var a := Vector3(side, 6.4, zs[i - 1])
				var b := Vector3(side, 6.4, zs[i])
				var mid := (a + b) / 2.0
				var wire := _box(self, mid, Vector3(0.03, 0.03, absf(a.z - b.z)), wire_mat)
				wire.position = mid
		prev = Vector3(0, 0, zs[i])


# --- parked cars ---------------------------------------------------------------

func _build_cars() -> void:
	var spots := [
		Vector3(-4.6, 0, -13), Vector3(4.6, 0, -29),
		Vector3(-4.6, 0, -45),
	]
	for i in spots.size():
		var g := Node3D.new()
		g.name = "Car%d" % i
		g.position = Vector3(spots[i].x, 0, spots[i].z)
		add_child(g)
		var paint := _mat(_cars[i % _cars.size()])
		var dark := _mat(Color(0.08, 0.08, 0.09))
		_box(g, Vector3(0, 0.55, 0), Vector3(1.8, 0.6, 4.2), paint)
		_box(g, Vector3(0, 1.1, -0.2), Vector3(1.6, 0.55, 2.2), paint)
		for wx in [-0.85, 0.85]:
			for wz in [-1.4, 1.4]:
				_cyl(g, Vector3(wx, 0.3, wz), 0.3, 0.3, 0.22, dark)
		car_count += 1


# --- trees: trunk + canopy pivot (sway script lives on the pivot) --------------

func _build_trees() -> void:
	var trunk_mat := _mat(Color(0.25, 0.18, 0.12))
	var leaf_mat := _mat(Color(0.09, 0.20, 0.07))
	var spots := [
		Vector3(-10.5, 0, -4), Vector3(10.5, 0, -14), Vector3(-11, 0, -18),
		Vector3(11, 0, -30), Vector3(-10, 0, -33), Vector3(10.5, 0, -46),
		Vector3(-11, 0, -52), Vector3(11, 0, -56), Vector3(-9.5, 0, -60),
		Vector3(9.5, 0, -62),
	]
	for i in spots.size():
		var g := Node3D.new()
		g.name = "Tree%d" % i
		g.position = spots[i]
		add_child(g)
		_cyl(g, Vector3(0, 1.4, 0), 0.14, 0.2, 2.8, trunk_mat)
		var pivot := Node3D.new()
		pivot.name = "CanopyPivot"
		pivot.position = Vector3(0, 2.8, 0)
		pivot.set_script(load("res://prototypes/liminal_tree_sway.gd"))
		g.add_child(pivot)
		var sway := pivot as LiminalTreeSway
		sway.phase = _rng.randf_range(0.0, TAU)
		sway.amplitude = _rng.randf_range(0.10, 0.16)
		sway.frequency = _rng.randf_range(1.4, 2.0)
		var r1 := _rng.randf_range(1.0, 1.5)
		var r2 := _rng.randf_range(0.8, 1.1)
		_sphere(pivot, Vector3(0, 0.9, 0), r1, Vector3(1.0, 0.85, 1.0), leaf_mat)
		_sphere(pivot, Vector3(0.6, 0.4, 0.3), r2, Vector3(1.0, 0.8, 1.0), leaf_mat)
		_sphere(pivot, Vector3(-0.5, 0.5, -0.3), r2 * 0.9, Vector3(1.0, 0.8, 1.0), leaf_mat)
		_trees.append(g)
		tree_count += 1
