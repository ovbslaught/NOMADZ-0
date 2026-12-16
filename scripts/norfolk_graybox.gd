@tool
extends MeshInstance3D
# Bayview, Norfolk VA - USGS 1M DEM, 4m heightmap, -3..14m.
# @tool: terrain is VISIBLE in the editor, not runtime-only.
# TRUE 1:1 metres (Dec 12 2026): x5 DEM against 1:1 buildings/Sol was the
# sunken-building bug. Brett hub-grass texture; collision is runtime-only.
# 2026-12-16 registration fix: integer width/STEP dropped the last DEM
# rows/cols (north tile: pixels 0..2568 of 2571, 0..1372 of 1375) and
# stretched the rest over the full 10287x5502 m UTM extent (+0.15%/+0.26%,
# up to ~12 m at the east/south edges). Grid now ends on the last DEM
# pixel and vertices sit at their true pixel fraction of W/D. Vertical:
# 8-bit DEM -3..14 m, pixel 45 = 0.0 m, HEIGHT_SCALE 1.0, no exaggeration.
@export var W := 2710.0
@export var D := 2396.0
@export var heightmap_file := "bayview-heightmap.png"
const H_MIN := -3.0
const H_MAX := 14.0
const HEIGHT_SCALE := 1.0 # 1 unit = 1 m on every axis
@export var STEP := 3
var build_stats := {}

func _texture(file: String) -> Texture2D:
	var path := "res://assets/textures/" + file
	if not FileAccess.file_exists(path): path = "res://" + file
	var img := Image.load_from_file(ProjectSettings.globalize_path(path))
	return ImageTexture.create_from_image(img) if img != null else null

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
	var hm := "res://assets/norfolk/" + heightmap_file
	if not FileAccess.file_exists(hm): hm = "res://" + heightmap_file
	var img := Image.load_from_file(ProjectSettings.globalize_path(hm))
	var nx := int(ceil(float(img.get_width() - 1) / float(STEP))) + 1 if img != null else 0
	var nz := int(ceil(float(img.get_height() - 1) / float(STEP))) + 1 if img != null else 0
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
				var px := mini(q.x * STEP, img.get_width() - 1)
				var pz := mini(q.y * STEP, img.get_height() - 1)
				var h: float = lerpf(H_MIN, H_MAX, img.get_pixel(px, pz).r)
				var c: Color
				if h < 0.0:
					c = Color(0.10, 0.32, 0.55) # bay floor, under the blue ocean plane
				elif h < 0.8:
					c = Color(1.15, 0.95, 0.60) # shore / sand
				elif h < 6.0:
					c = Color(0.85, 1.25, 0.85) # land, over hub grass
				else:
					c = Color(0.65, 1.0, 0.70) # high ground
				var pos := Vector3(float(px) / float(img.get_width() - 1) * W - W / 2.0, h * HEIGHT_SCALE, float(pz) / float(img.get_height() - 1) * D - D / 2.0)
				st.set_color(c); st.set_uv(Vector2(pos.x, pos.z) / 7.0)
				st.add_vertex(pos)
	st.generate_normals()
	mesh = st.commit()
	build_stats = {"width_m": W, "depth_m": D, "vertical_scale": HEIGHT_SCALE, "grid": Vector2i(nx, nz), "aabb": mesh.get_aabb()}
	var m := StandardMaterial3D.new()
	m.albedo_texture = _texture("Texture/grass.jpg") # Brett 1024 grass, 2026-12-16; vertex tint still splits bay/shore/land
	m.vertex_color_use_as_albedo = true
	m.texture_filter = BaseMaterial3D.TEXTURE_FILTER_NEAREST_WITH_MIPMAPS
	m.set("texture_repeat", 1)
	m.roughness = 1.0
	material_override = m
	if not Engine.is_editor_hint():
		create_trimesh_collision()
