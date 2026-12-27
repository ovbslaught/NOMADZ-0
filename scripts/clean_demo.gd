extends Node3D
## NOMADZ-0 clean demo (2026-12-27). Self-contained. No external assets, no autoloads.
## Proves runtime on stripped project.godot for Linux/Android APK export.

var _label: Label
var _mesh: MeshInstance3D
var _time: float = 0.0

func _ready() -> void:
	# Camera
	var cam := Camera3D.new()
	cam.position = Vector3(0, 2.5, 6)
	cam.look_at(Vector3.ZERO)
	add_child(cam)

	# Simple rotating mesh (built-in)
	_mesh = MeshInstance3D.new()
	var box := BoxMesh.new()
	box.size = Vector3(1.5, 1.5, 1.5)
	_mesh.mesh = box
	var mat := StandardMaterial3D.new()
	mat.albedo_color = Color(0.2, 0.8, 1.0)
	mat.emission_enabled = true
	mat.emission = Color(0.1, 0.4, 0.6)
	_mesh.material_override = mat
	add_child(_mesh)

	# Light
	var light := DirectionalLight3D.new()
	light.rotation_degrees = Vector3(-45, 30, 0)
	light.light_energy = 1.2
	add_child(light)

	# UI overlay
	var canvas := CanvasLayer.new()
	add_child(canvas)
	_label = Label.new()
	_label.text = "NOMADZ-0 CLEAN DEMO\nexport verified"
	_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	_label.set_anchors_preset(Control.PRESET_FULL_RECT)
	_label.add_theme_font_size_override("font_size", 32)
	_label.add_theme_color_override("font_color", Color(1, 0.7, 0.8))
	canvas.add_child(_label)

	# Input hint
	var hint := Label.new()
	hint.text = "[esc / back to menu]"
	hint.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	hint.set_anchors_preset(Control.PRESET_BOTTOM_WIDE)
	hint.offset_top = -40
	hint.add_theme_font_size_override("font_size", 16)
	hint.add_theme_color_override("font_color", Color(0.6, 0.8, 1))
	canvas.add_child(hint)

func _process(delta: float) -> void:
	_time += delta
	if _mesh:
		_mesh.rotation.y = _time * 0.8
		_mesh.rotation.x = sin(_time * 0.5) * 0.3
	if _label:
		_label.modulate.a = 0.7 + 0.3 * sin(_time * 2.0)

func _unhandled_input(event: InputEvent) -> void:
	if event.is_action_pressed("ui_cancel") or (event is InputEventKey and event.keycode == KEY_ESCAPE):
		get_tree().change_scene_to_file("res://entry.tscn")
	if event is InputEventJoypadButton and event.pressed and event.button_index == JOY_BUTTON_B:
		get_tree().change_scene_to_file("res://entry.tscn")
