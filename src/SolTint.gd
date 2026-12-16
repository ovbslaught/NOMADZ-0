extends MeshInstance3D

var sol_render: Node
var use_extension: bool = false
var base_color: Color = Color(0.12, 0.38, 0.75)

func _ready() -> void:
	if ClassDB.class_exists("SolRender"):
		sol_render = ClassDB.instantiate("SolRender")
		if sol_render:
			add_child(sol_render)
			use_extension = true
			print("SolTint: SolRender extension active")
	else:
		print("SolTint: SolRender unavailable, using fallback tint")

	if material_override == null:
		material_override = StandardMaterial3D.new()
		var mat := material_override as StandardMaterial3D
		mat.albedo_color = base_color
		mat.emission_enabled = true
		mat.emission = base_color * 0.1

func _process(_delta: float) -> void:
	var tint: Color
	if use_extension and sol_render and is_instance_valid(sol_render) and sol_render.has_method("get_sol_tint"):
		tint = sol_render.call("get_sol_tint")
	else:
		var t := Time.get_ticks_msec() * 0.001
		var hue := fposmod(t * 0.04, 1.0)
		tint = Color.from_hsv(hue, 0.5, 0.75)

	var mat := material_override as StandardMaterial3D
	if mat:
		var lerped := base_color.lerp(tint, 0.3)
		mat.albedo_color = lerped if _color_finite(lerped) else base_color
		mat.emission = tint * 0.2
		if not _color_finite(mat.emission):
			mat.emission = base_color * 0.1

func _color_finite(c: Color) -> bool:
	return is_finite(c.r) and is_finite(c.g) and is_finite(c.b) and is_finite(c.a)
