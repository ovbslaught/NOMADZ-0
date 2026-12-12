extends Node3D
# Red nebula sky (own FBM shader) + Brett's BlendKit red planet, Cycles-rendered
# to texture because Blender procedural/volume materials do not survive glTF.
# Hyper-real effects against voxel ground, per Brett Dec 10 2026.
func _ready() -> void:
	var we := WorldEnvironment.new(); var e := Environment.new()
	e.background_mode = Environment.BG_SKY; var sky := Sky.new()
	var sm := ShaderMaterial.new(); sm.shader = load("res://shaders/red_nebula.gdshader")
	sky.sky_material = sm; e.sky = sky; e.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	e.ambient_light_color = Color(0.25,0.08,0.12); e.ambient_light_energy = 0.7; we.environment = e; add_child(we)
	var sun := DirectionalLight3D.new(); sun.rotation_degrees = Vector3(-35,-40,0); sun.light_color=Color(1,0.55,0.45); add_child(sun)
	var q := MeshInstance3D.new(); var qm := QuadMesh.new(); qm.size = Vector2(180,101)
	var m := StandardMaterial3D.new(); m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	m.albedo_texture = load("res://assets/red_planet_render.webp"); qm.material=m; q.mesh=qm
	q.position = Vector3(18,38,-170); add_child(q)
	var rng := RandomNumberGenerator.new(); rng.seed = 1313
	for x in range(-14,15):
		for z in range(-10,7):
			var hgt: float = 0.5 + abs(sin(x*0.7)*cos(z*0.6))*1.6 + rng.randf()*0.4
			var v := MeshInstance3D.new(); var bm := BoxMesh.new(); bm.size=Vector3(1,hgt,1)
			var vm := StandardMaterial3D.new(); vm.albedo_color=Color(0.10+rng.randf()*0.08,0.05,0.10+rng.randf()*0.08)
			vm.texture_filter=BaseMaterial3D.TEXTURE_FILTER_NEAREST; bm.material=vm; v.mesh=bm
			v.position=Vector3(x,hgt/2,z); add_child(v)
	if get_viewport().get_camera_3d() == null:
		var c:=Camera3D.new(); c.position=Vector3(0,4,16); c.far=600; add_child(c); c.look_at(Vector3(4,7,-20))
	print("RED_NEBULA_READY")
