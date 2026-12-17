@tool
extends Node3D
## NOMADZ-0 underground — procedural, merged meshes, no external assets.
## One MeshInstance3D per layer (5 total), NOT thousands of nodes.
## PLAYABLE COMPRESSED HUB: the real Downtown/Midtown/HRBT tunnels are
## kilometres outside the 2710x2396 m Bayview tile (see UNDERGROUND-DESIGN.md).
## Directions/depth order are kept true; distances are compressed and the
## whole layer sits on a Y offset so it can load additively under Bayview.
## Generated children are NOT owned by the edited scene, so nothing bakes
## into the .tscn; the meshes rebuild from these numbers every load.

@export var show_shafts := true
@export var show_sewers := true
@export var show_tunnels := true
@export var show_deep_ocean := true
@export var show_crater := true
@export var build_collision := true

const SEWER_Y := -35.0
const TUNNEL_Y := -70.0
const OCEAN_Y := -180.0
const CRATER_CENTER := Vector3(0.0, -330.0, -500.0)
const CRATER_R := 1000.0  # real radius ~42.5 km; compressed, see design doc

var _built: bool = false
var _check_t: float = 0.0

func _ready() -> void:
	# Standalone underground.tscn or editor builds immediately; when embedded under Norfolk,
	# procedurally generate underground layers ON THE FLY when player nears shaft or descends!
	if Engine.is_editor_hint() or (get_tree() and get_tree().current_scene == self):
		rebuild()

func _process(delta: float) -> void:
	if _built or Engine.is_editor_hint():
		return
	_check_t += delta
	if _check_t < 0.5:
		return
	_check_t = 0.0
	var par := get_parent()
	var pl := par.get_node_or_null("Player") as Node3D if par else null
	if pl == null:
		return
	if pl.global_position.y < -15.0 or pl.global_position.distance_to(Vector3(60, 21.5, -300)) < 95.0:
		rebuild()

func rebuild() -> void:
	_built = true
	for c in get_children():
		if c.name.begins_with("Gen_"):
			c.queue_free()
	if show_shafts:
		_add_layer("Gen_Shafts", _shafts())
	if show_sewers:
		_add_layer("Gen_SewersSteam", _sewers())
	if show_tunnels:
		_add_layer("Gen_Tunnels", _tunnels())
	if show_deep_ocean:
		_add_layer("Gen_DeepOcean", _deep_ocean())
	if show_crater:
		_add_layer("Gen_Crater", _crater())

func set_layer_visible(layer: String, on: bool) -> void:
	var n := get_node_or_null("Gen_" + layer)
	if n:
		n.visible = on

# ---------- layer builders (each returns ONE merged mesh) ----------

func _shafts() -> ArrayMesh:
	var st := _begin()
	# Entrance shafts. Live PC spawn confirmed 2026-12-10: Player
	# (0, 21.5, -300), terrain ~18.0 m there / ~20.3 m at the shaft.
	# Shaft +60 m east, collar to y=24 so it reads; portal does entry
	# (the DEM has no hole), player never spawns over it.
	_tube(st, [Vector3(60, 24, -300), Vector3(60, SEWER_Y, -300),
		Vector3(60, TUNNEL_Y, -300)], 6.0, 12, Color(0.10, 0.35, 0.42))
	# Ocean View beach / dive shaft, north edge of tile (approx, see doc).
	_tube(st, [Vector3(350, 6, -1050), Vector3(350, -90, -1050),
		Vector3(350, OCEAN_Y + 4.0, -1050)], 8.0, 12, Color(0.05, 0.22, 0.38))
	# Crater drop: ocean floor -> crater rim terrace (Kaela's domain gate).
	_tube(st, [Vector3(350, OCEAN_Y + 4.0, -1050), Vector3(420, -260, -980),
		Vector3(500, CRATER_CENTER.y + 55.0, -900)], 9.0, 12, Color(0.25, 0.12, 0.35))
	return _commit(st)

func _sewers() -> ArrayMesh:
	# Procedural utility grid under Bayview. NOT real sewer data (City of
	# Norfolk stormwater pipes exist in open data - swap-in noted in doc).
	var st := _begin()
	for i in 5:
		var z := -900.0 + float(i) * 450.0
		_tube(st, _dip(Vector3(-1200, SEWER_Y, z), Vector3(1200, SEWER_Y, z), 3.0, 16),
			3.0, 8, Color(0.16, 0.20, 0.16))
		var x := -1000.0 + float(i) * 500.0
		_tube(st, _dip(Vector3(x, SEWER_Y - 4.0, -1050), Vector3(x, SEWER_Y - 4.0, 1050), 3.0, 16),
			3.0, 8, Color(0.14, 0.18, 0.15))
	# Steam main: smaller, hot-coloured, one spine east-west.
	_tube(st, _dip(Vector3(-1200, SEWER_Y + 5.0, -120), Vector3(1200, SEWER_Y + 5.0, -120), 2.0, 16),
		1.4, 8, Color(0.55, 0.22, 0.08))
	return _commit(st)

func _tunnels() -> ArrayMesh:
	# Real headings, compressed distances. Downtown ~E-W (I-264, Elizabeth
	# River south), Midtown ~NW-SE (US-58), HRBT ~N (I-64 to Hampton).
	# Radius 7 m = playable bore, not surveyed bore diameter.
	var st := _begin()
	_tube(st, _dip(Vector3(-750, TUNNEL_Y, 700), Vector3(250, TUNNEL_Y, 700), 26.0, 28),
		7.0, 12, Color(0.22, 0.24, 0.30))  # Downtown
	_tube(st, _dip(Vector3(-850, TUNNEL_Y, 100), Vector3(-150, TUNNEL_Y, 380), 24.0, 28),
		7.0, 12, Color(0.20, 0.26, 0.28))  # Midtown
	_tube(st, _dip(Vector3(-650, TUNNEL_Y, -250), Vector3(-650, TUNNEL_Y, -1150), 30.0, 28),
		7.5, 12, Color(0.18, 0.22, 0.34))  # HRBT
	# Lore maintenance connectors to the central hub (0, TUNNEL_Y, 0).
	_tube(st, _dip(Vector3(0, TUNNEL_Y, 0), Vector3(60, TUNNEL_Y, -300), 4.0, 12),
		4.0, 10, Color(0.30, 0.18, 0.36))
	_tube(st, _dip(Vector3(0, TUNNEL_Y, 0), Vector3(250, TUNNEL_Y, 700), 4.0, 12),
		4.0, 10, Color(0.30, 0.18, 0.36))
	_tube(st, _dip(Vector3(0, TUNNEL_Y, 0), Vector3(-650, TUNNEL_Y, -250), 4.0, 12),
		4.0, 10, Color(0.30, 0.18, 0.36))
	_tube(st, _dip(Vector3(0, TUNNEL_Y, 0), Vector3(-150, TUNNEL_Y, 380), 4.0, 12),
		4.0, 10, Color(0.30, 0.18, 0.36))
	_disc(st, Vector3(0, TUNNEL_Y - 4.0, 0), 45.0, 24, Color(0.12, 0.10, 0.20))
	return _commit(st)

func _deep_ocean() -> ArrayMesh:
	# Stylized bay floor north of Bayview + two trench channels. Real bay is
	# shallow; trenches/depth are lore + entertainment scaling (doc).
	var st := _begin()
	var nx := 48
	var nz := 24
	var size := Vector2(2600.0, 1300.0)
	var origin := Vector3(-1300.0, OCEAN_Y, -1600.0)
	var pts: Array = []
	for j in nz + 1:
		var row: Array = []
		for i in nx + 1:
			var x := origin.x + size.x * float(i) / float(nx)
			var z := origin.z + size.y * float(j) / float(nz)
			var y := OCEAN_Y + sin(x * 0.008) * 6.0 + cos(z * 0.011) * 5.0
			# Trench 1 (shipping-channel echo) and trench 2 (crater fault).
			y -= 22.0 * exp(-pow((z + 1150.0 - sin(x * 0.002) * 120.0) / 90.0, 2.0))
			y -= 32.0 * exp(-pow((x - 350.0 + (z + 1000.0) * 0.25) / 70.0, 2.0))
			row.append(Vector3(x, y, z))
		pts.append(row)
	for j in nz:
		for i in nx:
			var c := Color(0.03, 0.10, 0.18).lerp(Color(0.02, 0.04, 0.10),
				clampf((OCEAN_Y - pts[j][i].y) / 60.0, 0.0, 1.0))
			_quad(st, pts[j][i], pts[j + 1][i], pts[j + 1][i + 1], pts[j][i + 1], c)
	return _commit(st)

func _crater() -> ArrayMesh:
	# Chesapeake Bay impact structure, shape-true, scale-compressed:
	# central uplift, inner basin, peak ring, flat annular trough, outer rim.
	var st := _begin()
	var rings := 28
	var sides := 64
	var pts: Array = []
	for r in rings + 1:
		var t := float(r) / float(rings)  # 0 centre .. 1 outer rim
		var y := CRATER_CENTER.y
		y += 70.0 * exp(-pow(t / 0.10, 2.0))          # central uplift
		y -= 35.0 * exp(-pow((t - 0.22) / 0.10, 2.0)) # inner basin
		y += 55.0 * exp(-pow((t - 0.42) / 0.06, 2.0)) # peak ring
		y += 18.0 * smoothstep(0.50, 0.85, t)         # annular trough rise
		y += 65.0 * exp(-pow((t - 0.97) / 0.05, 2.0)) # outer rim / slump blocks
		var row: Array = []
		for s in sides + 1:
			var a := TAU * float(s) / float(sides)
			var wob := 1.0 + 0.03 * sin(a * 7.0 + t * 9.0)
			row.append(CRATER_CENTER + Vector3(cos(a) * CRATER_R * t * wob,
				y - CRATER_CENTER.y + sin(a * 13.0) * 4.0 * t, sin(a) * CRATER_R * t * wob))
		pts.append(row)
	for r in rings:
		for s in sides:
			var t := float(r) / float(rings)
			var c := Color(0.16, 0.08, 0.24).lerp(Color(0.08, 0.07, 0.12), t)
			if absf(t - 0.42) < 0.05:
				c = Color(0.35, 0.16, 0.45)  # peak ring reads at distance
			_quad(st, pts[r][s], pts[r][s + 1], pts[r + 1][s + 1], pts[r + 1][s], c)
	return _commit(st)

# ---------- small merged-mesh helpers ----------

func _begin() -> SurfaceTool:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	return st

func _commit(st: SurfaceTool) -> ArrayMesh:
	st.generate_normals()
	return st.commit()

func _dip(a: Vector3, b: Vector3, depth: float, segs: int) -> Array:
	var out: Array = []
	for i in segs + 1:
		var t := float(i) / float(segs)
		var p := a.lerp(b, t)
		p.y -= depth * sin(PI * t)  # portals high, bore low under the river
		out.append(p)
	return out

func _tube(st: SurfaceTool, path: Array, radius: float, sides: int, col: Color) -> void:
	var rings: Array = []
	for i in path.size():
		var p: Vector3 = path[i]
		var tan: Vector3
		if i == 0:
			tan = (path[1] - p).normalized()
		elif i == path.size() - 1:
			tan = (p - path[i - 1]).normalized()
		else:
			tan = (path[i + 1] - path[i - 1]).normalized()
		var side := tan.cross(Vector3.UP)
		if side.length() < 0.01:
			side = tan.cross(Vector3.RIGHT)
		side = side.normalized()
		var up := side.cross(tan).normalized()
		var ring: Array = []
		for s in sides + 1:
			var a := TAU * float(s) / float(sides)
			ring.append(p + (side * cos(a) + up * sin(a)) * radius)
		rings.append(ring)
	for i in rings.size() - 1:
		for s in sides:
			# Slight banding so speed/distance reads in a bore.
			var c := col * (0.82 if i % 4 == 0 else 1.0)
			_quad(st, rings[i][s], rings[i][s + 1], rings[i + 1][s + 1], rings[i + 1][s], c)

func _disc(st: SurfaceTool, center: Vector3, radius: float, sides: int, col: Color) -> void:
	for s in sides:
		var a := TAU * float(s) / float(sides)
		var b := TAU * float(s + 1) / float(sides)
		st.set_color(col)
		st.add_vertex(center)
		st.add_vertex(center + Vector3(cos(b), 0, sin(b)) * radius)
		st.add_vertex(center + Vector3(cos(a), 0, sin(a)) * radius)

func _quad(st: SurfaceTool, a: Vector3, b: Vector3, c: Vector3, d: Vector3, col: Color) -> void:
	st.set_color(col)
	st.add_vertex(a); st.add_vertex(b); st.add_vertex(c)
	st.add_vertex(a); st.add_vertex(c); st.add_vertex(d)

func _add_layer(layer_name: String, mesh: ArrayMesh) -> void:
	var mi := MeshInstance3D.new()
	mi.name = layer_name
	mi.mesh = mesh
	var m := StandardMaterial3D.new()
	m.vertex_color_use_as_albedo = true
	m.roughness = 0.95
	m.cull_mode = BaseMaterial3D.CULL_DISABLED  # bores seen from inside
	mi.material_override = m
	add_child(mi)
	if build_collision:
		var body := StaticBody3D.new()
		body.name = "Body"
		var shape := CollisionShape3D.new()
		var concave := ConcavePolygonShape3D.new()
		concave.backface_collision = true
		concave.set_faces(mesh.get_faces())
		shape.shape = concave
		body.add_child(shape)
		mi.add_child(body)
