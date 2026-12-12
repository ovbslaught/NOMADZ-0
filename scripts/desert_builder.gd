class_name DesertBuilder
extends Node3D
## SolOS v1 — builds the rocky desert at runtime. No Blender, no imports.
## Terrain: noise-displaced plane. Rocks: scattered icospheres. Sky: the Sun.
## Sol's dude spawns at origin. SPIFF spawns nearby and wanders.

const PlayerScript := preload("res://scripts/player_controller.gd")
const SpiffScript := preload("res://scripts/spiff_agent.gd")
const ChatScript := preload("res://scripts/chat_console.gd")
const BashScript := preload("res://scripts/bash_bridge.gd")

@export var world_size: float = 100.0
@export var rock_count: int = 60

func _ready() -> void:
	_build_sky()
	_build_sun()
	_build_terrain()
	_scatter_rocks()
	_spawn_sol()
	_spawn_spiff()
	get_node("ChatConsole").say("SPIFF", "Desert's built. Half-finished, like everything worth keeping.")

func _build_sky() -> void:
	var env := WorldEnvironment.new()
	var e := Environment.new()
	e.background_mode = Environment.BG_SKY
	var sky := Sky.new()
	var mat := ProceduralSkyMaterial.new()
	mat.sky_top_color = Color(0.08, 0.05, 0.16)
	mat.sky_horizon_color = Color(0.55, 0.25, 0.12)
	mat.ground_bottom_color = Color(0.02, 0.01, 0.03)
	mat.ground_horizon_color = Color(0.35, 0.16, 0.08)
	mat.sun_angle_max = 30.0
	sky.sky_material = mat
	e.sky = sky
	e.ambient_light_source = Environment.AMBIENT_SOURCE_SKY
	e.ambient_light_energy = 0.6
	env.environment = e
	add_child(env)

func _build_sun() -> void:
	var sun := DirectionalLight3D.new()
	sun.rotation_degrees = Vector3(-48, -30, 0)
	sun.light_color = Color(1.0, 0.75, 0.5)
	sun.light_energy = 1.4
	sun.shadow_enabled = true
	add_child(sun)
	# The Sun Toucher's sun — a visible disc on the horizon.
	var disc := MeshInstance3D.new()
	var sm := SphereMesh.new()
	sm.radius = 6.0
	sm.height = 12.0
	disc.mesh = sm
	var dmat := StandardMaterial3D.new()
	dmat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	dmat.albedo_color = Color(1.0, 0.8, 0.45)
	disc.material_override = dmat
	disc.position = Vector3(-60, 25, -80)
	add_child(disc)

func _build_terrain() -> void:
	var noise := FastNoiseLite.new()
	noise.seed = 1337
	noise.frequency = 0.03
	var plane := PlaneMesh.new()
	plane.size = Vector2(world_size, world_size)
	plane.subdivide_width = 96
	plane.subdivide_depth = 96
	var arrays := plane.get_mesh_arrays()
	var verts: PackedVector3Array = arrays[ArrayMesh.ARRAY_VERTEX]
	for i in verts.size():
		var v := verts[i]
		verts[i].y = noise.get_noise_2d(v.x, v.z) * 3.0
	arrays[ArrayMesh.ARRAY_VERTEX] = verts
	var mesh := ArrayMesh.new()
	mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays)
	var ground := StaticBody3D.new()
	ground.name = "Ground"
	var mi := MeshInstance3D.new()
	mi.mesh = mesh
	var mat := StandardMaterial3D.new()
	mat.albedo_color = Color(0.55, 0.32, 0.18)
	mat.roughness = 0.95
	mi.material_override = mat
	ground.add_child(mi)
	var col := CollisionShape3D.new()
	var shape := ConcavePolygonShape3D.new()
	shape.set_faces(PackedVector3Array(mesh.get_faces()))
	col.shape = shape
	ground.add_child(col)
	add_child(ground)

func _scatter_rocks() -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed = 4242
	var rock_mat := StandardMaterial3D.new()
	rock_mat.albedo_color = Color(0.35, 0.22, 0.15)
	rock_mat.roughness = 1.0
	for i in rock_count:
		var rock := StaticBody3D.new()
		var mi := MeshInstance3D.new()
		var im := SphereMesh.new()
		im.radial_segments = 7
		im.rings = 4
		im.radius = rng.randf_range(0.4, 2.2)
		im.height = im.radius * rng.randf_range(1.2, 2.4)
		mi.mesh = im
		mi.material_override = rock_mat
		rock.add_child(mi)
		var col := CollisionShape3D.new()
		var shape := SphereShape3D.new()
		shape.radius = im.radius
		col.shape = shape
		col.position.y = im.height * 0.3
		rock.add_child(col)
		var a := rng.randf() * TAU
		var d := rng.randf_range(6.0, world_size * 0.48)
		rock.position = Vector3(cos(a) * d, 0.0, sin(a) * d)
		rock.rotation.y = rng.randf() * TAU
		add_child(rock)

func _make_capsule(color: Color) -> Node3D:
	var root := Node3D.new()
	root.name = "Model"
	var mi := MeshInstance3D.new()
	var cap := CapsuleMesh.new()
	cap.radius = 0.4
	cap.height = 1.8
	mi.mesh = cap
	var mat := StandardMaterial3D.new()
	mat.albedo_color = color
	mi.material_override = mat
	mi.position.y = 0.9
	root.add_child(mi)
	return root

func _make_camera_rig() -> Node3D:
	var pivot := Node3D.new()
	pivot.name = "CameraPivot"
	pivot.position.y = 1.5
	var arm := SpringArm3D.new()
	arm.spring_length = 3.5
	arm.margin = 0.2
	pivot.add_child(arm)
	var cam := Camera3D.new()
	arm.add_child(cam)
	return pivot

func _make_body(script: Script, color: Color, pos: Vector3) -> CharacterBody3D:
	var body := CharacterBody3D.new()
	body.set_script(script)
	var col := CollisionShape3D.new()
	var shape := CapsuleShape3D.new()
	shape.radius = 0.4
	shape.height = 1.8
	col.shape = shape
	col.position.y = 0.9
	body.add_child(col)
	body.add_child(_make_capsule(color))
	body.position = pos
	return body

func _spawn_sol() -> void:
	var sol := _make_body(PlayerScript, Color(0.2, 0.5, 0.9), Vector3(0, 1, 0))
	sol.name = "Sol"
	sol.add_to_group("player")
	sol.add_child(_make_camera_rig())
	add_child(sol)
	# NOTE: swap the blue capsule for the Cooper model when Brett downloads it.

func _spawn_spiff() -> void:
	var spiff := _make_body(SpiffScript, Color(0.9, 0.55, 0.15), Vector3(6, 1, -4))
	spiff.name = "Spiff"
	add_child(spiff)
	# NOTE: swap the orange capsule for the SPIFF pixel sprite (Sprite3D).

func _enter_tree() -> void:
	var chat := CanvasLayer.new()
	chat.set_script(ChatScript)
	chat.name = "ChatConsole"
	add_child(chat)
	var bash := Node.new()
	bash.set_script(BashScript)
	bash.name = "BashBridge"
	add_child(bash)
