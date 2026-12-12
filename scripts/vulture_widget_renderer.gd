extends Node3D
## VULTURE widget renderer (own code, 2026-12-10).
## Reads vulture-widget/1 JSON specs at runtime and builds a dark 3D panel
## plus a 2D control for each. Specs carry data only -- buttons may name an
## allowlisted action, never a shell string. Nothing here executes a spec.
## Drop specs in res://vulture_widgets/ (or set spec_dir), call reload().

@export var spec_dir := "res://vulture_widgets"
const ACTIONS := ["refresh", "nodes", "doctor", "arch", "code", "none"]
var widgets: Array = []
var _layer: CanvasLayer
signal widget_action(widget_name: String, action: String)

func _ready() -> void:
	reload()

func reload() -> int:
	for c in get_children():
		c.queue_free()
	widgets.clear()
	_layer = CanvasLayer.new()
	add_child(_layer)
	var dir := DirAccess.open(spec_dir)
	if dir == null:
		push_warning("VULTURE: no spec dir " + spec_dir)
		return 0
	var files: Array = []
	for f in dir.get_files():
		if f.ends_with(".json"):
			files.append(f)
	files.sort()
	var i := 0
	for f in files:
		var spec = _load(spec_dir + "/" + f)
		if spec.is_empty():
			continue
		_build(spec, i)
		widgets.append(spec)
		i += 1
	print("VULTURE_WIDGETS_BUILT ", widgets.size())
	return widgets.size()

func _load(path: String) -> Dictionary:
	var txt := FileAccess.get_file_as_string(path)
	var s = JSON.parse_string(txt)
	if typeof(s) != TYPE_DICTIONARY or s.get("schema", "") != "vulture-widget/1":
		push_warning("VULTURE: bad spec " + path)
		return {}
	return s

func _build(spec: Dictionary, index: int) -> void:
	var fields: Array = spec.get("fields", [])
	var h := 0.7 + fields.size() * 0.20
	var root := Node3D.new()
	root.name = "Widget_" + str(spec.get("name", index))
	root.position = Vector3(index * 2.4, h * 0.5, 0)
	add_child(root)
	var mesh := MeshInstance3D.new()
	var box := BoxMesh.new()
	box.size = Vector3(2.3, h, 0.08)
	var mat := StandardMaterial3D.new()
	mat.albedo_color = Color(0.05, 0.04, 0.09)
	mat.roughness = 0.6
	box.material = mat
	mesh.mesh = box
	root.add_child(mesh)
	var lines := [str(spec.get("title", spec.get("name", "?")))]
	for f in fields:
		lines.append("%s   %s" % [str(f.get("label", "")), str(f.get("value", ""))])
	var label := Label3D.new()
	label.text = "\n".join(lines)
	label.font_size = 42
	label.pixel_size = 0.0028
	label.modulate = Color(0.85, 0.75, 1.0)
	label.outline_size = 6
	label.position = Vector3(0, 0, 0.06)
	root.add_child(label)
	# 2D control: same spec, real buttons
	var panel := PanelContainer.new()
	panel.position = Vector2(16 + index * 320, 16)
	var sb := StyleBoxFlat.new()
	sb.bg_color = Color(0.05, 0.04, 0.09, 0.92)
	sb.border_color = Color(0.55, 0.3, 0.9)
	sb.set_border_width_all(2)
	sb.set_content_margin_all(12)
	panel.add_theme_stylebox_override("panel", sb)
	var vb := VBoxContainer.new()
	panel.add_child(vb)
	var t := Label.new()
	t.text = lines[0]
	t.add_theme_font_size_override("font_size", 20)
	t.add_theme_color_override("font_color", Color(0.85, 0.75, 1.0))
	vb.add_child(t)
	for j in range(1, lines.size()):
		var l := Label.new()
		l.text = lines[j]
		l.add_theme_color_override("font_color", Color(0.8, 0.8, 0.85))
		vb.add_child(l)
	for b in spec.get("buttons", []):
		var action := str(b.get("action", "none"))
		if action not in ACTIONS:
			continue
		var btn := Button.new()
		btn.text = str(b.get("label", action))
		var wname := str(spec.get("name", ""))
		btn.pressed.connect(func() -> void:
			print("VULTURE_ACTION ", wname, " ", action)
			widget_action.emit(wname, action)
			if action == "refresh":
				reload())
		vb.add_child(btn)
	_layer.add_child(panel)
