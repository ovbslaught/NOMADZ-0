extends Control
## NOMADZ clean entry (2026-12-27). Dark menu only; every destination
## is an existing scene, none edited here. Buttons for scenes that are
## missing on disk are skipped, so this never points at a dead file.
## Keyboard/controller: first button grabs focus (ui_accept / arrows).
const DESTINATIONS := [
	["CLEAN DEMO", "res://scenes/clean_demo.tscn"],
	["PLAY", "res://norfolk_graybox.tscn"],
]

func _ready() -> void:
	var bg := ColorRect.new()
	bg.color = Color(0.02, 0.02, 0.06)
	bg.set_anchors_preset(Control.PRESET_FULL_RECT)
	add_child(bg)
	var box := VBoxContainer.new()
	box.set_anchors_preset(Control.PRESET_CENTER)
	box.offset_left = -340
	box.offset_right = 340
	box.offset_top = -160
	box.offset_bottom = 160
	box.add_theme_constant_override("separation", 10)
	add_child(box)
	var title := Label.new()
	title.text = "NOMADZ"
	title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	title.add_theme_font_size_override("font_size", 64)
	title.add_theme_color_override("font_color", Color(1.0, 0.62, 0.72))
	box.add_child(title)
	var sub := Label.new()
	sub.text = "[the world fell silent — pick a signal]"
	sub.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	sub.add_theme_color_override("font_color", Color(0.65, 0.85, 1.0))
	box.add_child(sub)
	var first: Button
	for d in DESTINATIONS:
		if d[1] == "":
			var h := Label.new()
			h.text = d[0]
			h.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
			h.add_theme_color_override("font_color", Color(1.0, 0.62, 0.72))
			box.add_child(h)
			continue
		if not ResourceLoader.exists(d[1]):
			continue
		var b := Button.new()
		b.text = d[0]
		b.custom_minimum_size = Vector2(0, 34)
		b.add_theme_font_size_override("font_size", 22)
		b.pressed.connect(_go.bind(d[1]))
		box.add_child(b)
		if first == null:
			first = b
	if first:
		first.grab_focus()

func _go(path: String) -> void:
	get_tree().change_scene_to_file(path)

func _unhandled_input(event: InputEvent) -> void:
	# Controller first: project ui_accept is keys only (proven 2026-12-16),
	# so the joypad jump/accept button (0) starts PLAY directly.
	if event is InputEventJoypadButton and event.pressed and event.button_index == JOY_BUTTON_A:
		_go(DESTINATIONS[0][1])
