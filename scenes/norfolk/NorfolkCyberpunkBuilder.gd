@tool
class_name NorfolkCyberpunkBuilder
extends Node3D
## Ingests GeoJSON building footprints (from OpenStreetMap via Overpass)
## and extrudes them into a playable 3D district.
## Origin: Town Point Park / Waterside Marina (36.8458 N, -76.2938 W).
## +X = East, -Z = North (Godot convention), +Y = Up (meters).

@export_file("*.geojson", "*.json") var geojson_path: String = "res://data/norfolk_chunk.geojson"
@export var origin_lat: float = 36.8458
@export var origin_lon: float = -76.2938
@export var generate_collisions: bool = true

@onready var buildings_root: Node3D = $Buildings if has_node("Buildings") else self

func build_district() -> void:
	if not FileAccess.file_exists(geojson_path):
		printerr("GeoJSON file missing: ", geojson_path)
		return

	var file: FileAccess = FileAccess.open(geojson_path, FileAccess.READ)
	var parsed: Variant = JSON.parse_string(file.get_as_text())
	file.close()

	if not (parsed is Dictionary and parsed.has("features")):
		printerr("Invalid GeoJSON schema")
		return

	var count := 0
	for feature in parsed["features"]:
		var geom: Dictionary = feature.get("geometry", {})
		var props: Dictionary = feature.get("properties", {})
		if geom.get("type", "") in ["Polygon", "MultiPolygon"]:
			_spawn_building(geom, props)
			count += 1
		elif geom.get("type", "") == "Point":
			# Centroid-only features (Overpass `out tags center`): extrude a
			# default footprint box so lighter queries still produce massing.
			_spawn_point_building(geom, props)
			count += 1
	print("NorfolkCyberpunkBuilder: spawned %d buildings" % count)

func _spawn_building(geom: Dictionary, props: Dictionary) -> void:
	var rings: Array = geom["coordinates"]
	var outer_ring: Array = rings[0] if geom["type"] == "Polygon" else rings[0][0]
	if outer_ring.size() < 3:
		return

	var pts: PackedVector2Array = PackedVector2Array()
	var lat_rad: float = deg_to_rad(origin_lat)
	var m_x: float = (PI / 180.0) * 6378137.0 * cos(lat_rad)
	var m_z: float = 111132.954

	for pt in outer_ring:
		var x: float = (pt[0] - origin_lon) * m_x
		var z: float = -(pt[1] - origin_lat) * m_z
		pts.append(Vector2(x, z))

	var height: float = _calc_height(props)
	_extrude(pts, props, height)

func _extrude(pts: PackedVector2Array, props: Dictionary, height: float) -> void:
	"""Extrudes a footprint ring into a closed-wall building mesh."""
	var st: SurfaceTool = SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)

	var n: int = pts.size()
	if pts[0] == pts[n - 1]:
		n -= 1

	# Extrude side walls
	for i in range(n):
		var next_i: int = (i + 1) % n
		var p1: Vector2 = pts[i]
		var p2: Vector2 = pts[next_i]

		var b1: Vector3 = Vector3(p1.x, 0.0, p1.y)
		var b2: Vector3 = Vector3(p2.x, 0.0, p2.y)
		var t1: Vector3 = Vector3(p1.x, height, p1.y)
		var t2: Vector3 = Vector3(p2.x, height, p2.y)

		st.add_vertex(b1); st.add_vertex(t1); st.add_vertex(b2)
		st.add_vertex(b2); st.add_vertex(t1); st.add_vertex(t2)

	st.generate_normals()
	var mesh: ArrayMesh = st.commit()

	var mi: MeshInstance3D = MeshInstance3D.new()
	mi.mesh = mesh
	mi.name = str(props.get("name", "Building")).replace("/", "_")
	buildings_root.add_child(mi)

	if generate_collisions:
		var sb: StaticBody3D = StaticBody3D.new()
		var col: CollisionShape3D = CollisionShape3D.new()
		col.shape = mesh.create_trimesh_shape()
		sb.add_child(col)
		mi.add_child(sb)

func _footprint_half_size(props: Dictionary) -> float:
	# Default square-footprint half-size (m) for centroid-only buildings.
	var btype: String = str(props.get("building", ""))
	if btype in ["commercial", "office", "hotel", "apartments", "dormitory"]:
		return 14.0
	if btype in ["industrial", "warehouse"]:
		return 20.0
	if btype in ["house", "residential", "detached", "terrace"]:
		return 7.0
	return 8.0

func _spawn_point_building(geom: Dictionary, props: Dictionary) -> void:
	var coords: Array = geom.get("coordinates", [])
	if coords.size() < 2:
		return
	var lat_rad: float = deg_to_rad(origin_lat)
	var m_x: float = (PI / 180.0) * 6378137.0 * cos(lat_rad)
	var m_z: float = 111132.954
	var cx: float = (float(coords[0]) - origin_lon) * m_x
	var cz: float = -(float(coords[1]) - origin_lat) * m_z
	var h2: float = _footprint_half_size(props)
	var corners: PackedVector2Array = PackedVector2Array([
		Vector2(cx - h2, cz - h2), Vector2(cx + h2, cz - h2),
		Vector2(cx + h2, cz + h2), Vector2(cx - h2, cz + h2),
	])
	_extrude(corners, props, _calc_height(props))

func _calc_height(props: Dictionary) -> float:
	if props.has("height"):
		var h: String = str(props["height"]).replace("m", "").strip_edges()
		if h.is_valid_float():
			return h.to_float()
	if props.has("building:levels"):
		var l: float = str(props["building:levels"]).to_float()
		if l > 0.0:
			return l * 3.5
	# Norfolk landmark heuristics
	var bname: String = str(props.get("name", "")).to_lower()
	if "dominion tower" in bname:
		return 104.0
	if "wells fargo" in bname or "bank of america" in bname:
		return 85.0
	if "norfolk southern" in bname:
		return 75.0
	if "the main" in bname or "hilton" in bname:
		return 80.0
	if "waterside" in bname:
		return 22.0
	# Zoning fallbacks
	var btype: String = str(props.get("building", ""))
	if btype in ["commercial", "office", "hotel"]:
		return 28.0
	if btype in ["apartments", "dormitory"]:
		return 18.0
	if btype in ["industrial", "warehouse"]:
		return 10.0
	return 14.0 # Ghent residential standard (2-3 stories)
