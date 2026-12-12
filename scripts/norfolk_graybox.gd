@tool
extends MeshInstance3D
# Bayview, Norfolk VA - USGS 1M DEM, 4m heightmap, -3..14m.
# @tool: terrain is VISIBLE in the editor, not runtime-only.
# Heights x5 so flat Norfolk reads; collision is runtime-only.
const W := 2710.0
const D := 2396.0
const H_MIN := -3.0
const H_MAX := 14.0
const HEIGHT_SCALE := 5.0
const STEP := 3

func _ready() -> void:
	_build()

func _notification(what: int) -> void:
	# Never serialize the generated mesh into the .tscn (keeps the scene small).
	if what == NOTIFICATION_EDITOR_PRE_SAVE:
		mesh = null
		material_override = null
	elif what == NOTIFICATION_EDITOR_POST_SAVE:
		_build()

func _build() -> void:
	var tex := load("res://assets/norfolk/bayview-heightmap.png") as Texture2D
	var img := tex.get_image() if tex != null else null
	var nx := img.get_width() / STEP if img != null else 0
	var nz := img.get_height() / STEP if img != null else 0
	if img == null or nx < 2 or nz < 2:
		push_error("Norfolk heightmap missing or too small")
		return
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	for z in nz - 1:
		for x in nx - 1:
			var p := [Vector2i(x, z), Vector2i(x + 1, z), Vector2i(x, z + 1),
					Vector2i(x + 1, z), Vector2i(x + 1, z + 1), Vector2i(x, z + 1)]
			for q in p:
				var h: float = lerpf(H_MIN, H_MAX, img.get_pixel(q.x * STEP, q.y * STEP).r)
				var c: Color
				if h < 0.0:
					c = Color(0.05, 0.22, 0.30) # bay floor, under the blue ocean plane
				elif h < 0.8:
					c = Color(0.76, 0.68, 0.47) # shore / sand
				elif h < 6.0:
					c = Color(0.22, 0.42, 0.24).lerp(Color(0.45, 0.50, 0.32), h / 6.0) # land
				else:
					c = Color(0.62, 0.60, 0.55) # high ground
				st.set_color(c)
				st.add_vertex(Vector3(float(q.x) / float(nx - 1) * W - W / 2.0, h * HEIGHT_SCALE, float(q.y) / float(nz - 1) * D - D / 2.0))
	st.generate_normals()
	mesh = st.commit()
	var m := StandardMaterial3D.new()
	m.vertex_color_use_as_albedo = true
	m.roughness = 1.0
	material_override = m
	if not Engine.is_editor_hint():
		create_trimesh_collision()
