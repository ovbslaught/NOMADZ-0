extends Control
## NOMADZ clean entry (2026-12-10). Dark menu only; every destination
## is an existing scene, none edited here. Buttons for scenes that are
## missing on disk are skipped, so this never points at a dead file.
## Keyboard/controller: first button grabs focus (ui_accept / arrows).
const DESTINATIONS := [
	["SOL START — station (ring to Norfolk)", "res://sol_spaceman_start.tscn"],
	["BAYVIEW — real Norfolk (ring to Ocean View)", "res://norfolk_real_dressing.tscn"],
	["OCEAN VIEW — real (ring back to Bayview)", "res://ocean_view_real.tscn"],
	["COGITO FP — first person Bayview", "res://cogito_norfolk.tscn"],
	["NORFOLK graybox (NPCs, underground)", "res://norfolk_graybox.tscn"],
	["OCEAN VIEW district (plain)", "res://ocean_view.tscn"],
	["NAVAL BASE district", "res://naval_base.tscn"],
	["VEHICLES", "res://vehicles.tscn"],
	["ARCADE ISLAND", "res://arcade_island.tscn"],
	["LOW ORBIT", "res://low_orbit.tscn"],
	["DEEP SPACE", "res://deep_space.tscn"],
	["CLIP VOXEL TEST", "res://clip_voxel_test.tscn"],
	["UNDERGROUND", "res://underground.tscn"],
	["SKELETON (original)", "res://skeleton.tscn"],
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
	box.offset_top = -360
	box.offset_bottom = 360
	box.add_theme_constant_override("separation", 6)
	add_child(box)
	var title := Label.new()
	title.text = "NOMADZ"
	title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	title.add_theme_font_size_override("font_size", 48)
	title.add_theme_color_override("font_color", Color(1.0, 0.62, 0.72))
	box.add_child(title)
	var sub := Label.new()
	sub.text = "[the world fell silent — pick a signal]"
	sub.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	sub.add_theme_color_override("font_color", Color(0.65, 0.85, 1.0))
	box.add_child(sub)
	var first: Button
	for d in DESTINATIONS:
		if not ResourceLoader.exists(d[1]):
			continue
		var b := Button.new()
		b.text = d[0]
		b.custom_minimum_size = Vector2(0, 36)
		b.add_theme_font_size_override("font_size", 19)
		b.pressed.connect(_go.bind(d[1]))
		box.add_child(b)
		if first == null:
			first = b
	if first:
		first.grab_focus()

func _go(path: String) -> void:
	get_tree().change_scene_to_file(path)

func _unhandled_input(event: InputEvent) -> void:
	# Built-in ui_up/ui_down/ui_accept cover dpad, stick and A. B also
	# confirms (Switch Pro face labels swap vs Xbox, same as in-game).
	if event is InputEventJoypadButton and event.pressed and event.button_index == JOY_BUTTON_B:
		var f := get_viewport().gui_get_focus_owner()
		if f is Button: (f as Button).pressed.emit()
