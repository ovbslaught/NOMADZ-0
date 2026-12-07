extends MeshInstance3D

var sol_render: Node
var use_extension: bool = false
var base_color: Color = Color(0.12, 0.38, 0.75)

func _ready() -> void:
	# Prefer Rust SolRender GDExtension if loaded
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
		(material_override as StandardMaterial3D).albedo_color = base_color

func _process(_delta: float) -> void:
	var tint: Color
	if use_extension and sol_render and is_instance_valid(sol_render) and sol_render.has_method("get_sol_tint"):
		tint = sol_render.call("get_sol_tint")
	else:
		# Fallback cosmic cycle - clamped for stable Linux demo
		var t := Time.get_ticks_msec() * 0.001
		var hue := fposmod(t * 0.05, 1.0)
		tint = Color.from_hsv(hue, 0.55, 0.8)
	
	var mat := material_override as StandardMaterial3D
	if mat:
		mat.albedo_color = base_color.lerp(tint, 0.25)
		mat.emission_enabled = true
		mat.emission = tint * 0.15
		# Prevent NaN / extreme values on long runs
		if not mat.albedo_color.is_finite():
			mat.albedo_color = base_color
