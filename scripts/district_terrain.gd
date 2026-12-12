@tool
extends MeshInstance3D
# Norfolk district terrain (lane 2, 2026-12-10): same pattern as norfolk_graybox.gd
# (Bayview) - USGS 1M DEM 4m heightmap, heights x5, @tool visible, runtime trimesh.
@export var heightmap_path := ""
@export var width_m := 1000.0
@export var depth_m := 1000.0
@export var step := 4
const H_MIN := -3.0
const H_MAX := 14.0
const HEIGHT_SCALE := 5.0

func _ready() -> void:
	_build()

func _build_flat_fallback() -> void:
	var flat := PlaneMesh.new()
	flat.size = Vector2(width_m, depth_m)
	mesh = flat
	var m := StandardMaterial3D.new()
	m.albedo_color = Color(0.18, 0.22, 0.20)
	m.roughness = 1.0
	material_override = m
	if not Engine.is_editor_hint():
		create_trimesh_collision()

func _notification(what: int) -> void:
	if what == NOTIFICATION_EDITOR_PRE_SAVE:
		mesh = null
		material_override = null
	elif what == NOTIFICATION_EDITOR_POST_SAVE:
		_build()

func _build() -> void:
	if heightmap_path.is_empty() or step < 1:
		push_error("District terrain requires a heightmap path and step >= 1")
		_build_flat_fallback()
		return
	var img := Image.load_from_file(heightmap_path)
	var nx := img.get_width() / step if img != null else 0
	var nz := img.get_height() / step if img != null else 0
	if img == null or nx < 2 or nz < 2:
		push_error("District heightmap missing or too small: " + heightmap_path)
		_build_flat_fallback()
		return
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	for z in nz - 1:
		for x in nx - 1:
			var p := [Vector2i(x, z), Vector2i(x + 1, z), Vector2i(x, z + 1),
					Vector2i(x + 1, z), Vector2i(x + 1, z + 1), Vector2i(x, z + 1)]
			for q in p:
				var h: float = lerpf(H_MIN, H_MAX, img.get_pixel(q.x * step, q.y * step).r)
				var c: Color
				if h < 0.0:
					c = Color(0.05, 0.22, 0.30)
				elif h < 0.8:
					c = Color(0.76, 0.68, 0.47)
				elif h < 6.0:
					c = Color(0.22, 0.42, 0.24).lerp(Color(0.45, 0.50, 0.32), h / 6.0)
				else:
					c = Color(0.62, 0.60, 0.55)
				st.set_color(c)
				st.add_vertex(Vector3(float(q.x) / float(nx - 1) * width_m - width_m / 2.0, h * HEIGHT_SCALE, float(q.y) / float(nz - 1) * depth_m - depth_m / 2.0))
	st.generate_normals()
	mesh = st.commit()
	var m := StandardMaterial3D.new()
	m.vertex_color_use_as_albedo = true
	m.roughness = 1.0
	material_override = m
	if not Engine.is_editor_hint():
		create_trimesh_collision()
