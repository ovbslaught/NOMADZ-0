extends Node3D
## NOMADZ-0 playable v0.1 — run, swap, surf, fly.
## 1/2/3 = swap character (Deadpool / Iron Man / Surfer)
## F = hop on/off the hoverboard. WASD move, Space jump, mouse orbit.
## On board: W/S thrust, A/D steer, Space/C up/down, Shift boost.

const CHARACTERS := [
	{"name": "Deadpool", "path": "res://playground/third_person/models/deadpool/deadpool.glb", "scale": 0.0254},
	{"name": "Iron Man", "path": "res://playground/third_person/models/iron_man/iron_man.glb", "scale": 1.0},
	{"name": "Surfer", "path": "res://playground/third_person/models/silver_surfer/silver_surfer.glb", "scale": 1.0},
]

@onready var player: CharacterBody3D = $Player
@onready var model_holder: Node3D = $Player/Model
@onready var cam_pivot: Node3D = $Player/CamPivot
@onready var board: CharacterBody3D = $Board

var _char_index := 0
var _on_board := false
var _loaded: Array = []


func _ready() -> void:
	for c in CHARACTERS:
		if ResourceLoader.exists(c["path"]):
			_loaded.append(ResourceLoader.load(c["path"]))
		else:
			_loaded.append(null)
			push_warning("Character model missing: ", c["path"])
	_swap_character(0)
	board.visible = false
	board.set_physics_process(false)


func _unhandled_input(event: InputEvent) -> void:
	if event.is_action_pressed("char_1"):
		_swap_character(0)
	elif event.is_action_pressed("char_2"):
		_swap_character(1)
	elif event.is_action_pressed("char_3"):
		_swap_character(2)
	elif event.is_action_pressed("toggle_board"):
		_toggle_board()
	elif event is InputEventKey and event.pressed and not event.echo:
		match event.keycode:
			KEY_G:
				_spawn_primitive("cube")
			KEY_H:
				_spawn_primitive("sphere")
			KEY_J:
				_spawn_primitive("cylinder")


func _spawn_primitive(kind: String) -> void:
	var mesh: Mesh
	match kind:
		"cube":
			mesh = BoxMesh.new()
			mesh.size = Vector3(1, 1, 1)
		"sphere":
			mesh = SphereMesh.new()
			mesh.radius = 0.5
			mesh.height = 1.0
		"cylinder":
			mesh = CylinderMesh.new()
			mesh.top_radius = 0.5
			mesh.bottom_radius = 0.5
			mesh.height = 1.0
	var mi := MeshInstance3D.new()
	mi.mesh = mesh
	var mat := StandardMaterial3D.new()
	mat.albedo_color = Color(0.6, 0.6, 0.65)
	mi.set_surface_override_material(0, mat)
	var body := RigidBody3D.new()
	body.add_child(mi)
	var col := CollisionShape3D.new()
	col.shape = mesh.create_convex_shape()
	body.add_child(col)
	var anchor: Node3D = board if _on_board else player
	body.global_transform = anchor.global_transform
	body.position += Vector3(0, 1.0, -2.0)
	add_child(body)
	print("Spawned ", kind)


func _swap_character(idx: int) -> void:
	_char_index = idx
	for child in model_holder.get_children():
		child.queue_free()
	var packed: PackedScene = _loaded[idx]
	if packed == null:
		push_warning("Cannot swap to ", CHARACTERS[idx]["name"], ": model not loaded")
		return
	var instance: Node3D = packed.instantiate()
	instance.scale = Vector3.ONE * CHARACTERS[idx]["scale"]
	model_holder.add_child(instance)
	# Rider on the board mirrors the current character.
	for child in board.get_node("Rider").get_children():
		child.queue_free()
	var rider_copy: Node3D = packed.instantiate()
	rider_copy.scale = Vector3.ONE * CHARACTERS[idx]["scale"]
	board.get_node("Rider").add_child(rider_copy)
	print("Swapped to ", CHARACTERS[idx]["name"])


func _toggle_board() -> void:
	_on_board = not _on_board
	if _on_board:
		# Hop on: hide walker, show board at player position.
		board.global_transform = player.global_transform
		player.visible = false
		player.set_physics_process(false)
		board.visible = true
		board.set_physics_process(true)
		# Move camera pivot to the board.
		cam_pivot.get_parent().remove_child(cam_pivot)
		board.add_child(cam_pivot)
		cam_pivot.position = Vector3(0, 1.6, 0)
		print("On the board — W/S thrust, Space/C up/down, Shift boost, F to hop off")
	else:
		# Hop off: back to feet.
		player.global_transform = board.global_transform
		board.visible = false
		board.set_physics_process(false)
		player.visible = true
		player.set_physics_process(true)
		cam_pivot.get_parent().remove_child(cam_pivot)
		player.add_child(cam_pivot)
		cam_pivot.position = Vector3(0, 1.6, 0)
		print("On foot")
