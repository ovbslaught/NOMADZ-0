extends Control
## NOMADZ clean entry (2026-12-16). Dark menu; controller-first launch.
## Handles InputMap, _input, AND raw multi-joypad polling so Switch Pro / Xbox
## controllers launch PLAY reliably even if Button/InputRouter intercepts UI focus.

const DESTINATIONS := [
	["PLAY", "res://norfolk_graybox.tscn"],
]

var _status_lbl: Label
var _launching: bool = false
var _joy_armed: bool = false

func _ready() -> void:
	var bg := ColorRect.new()
	bg.color = Color(0.02, 0.02, 0.06)
	bg.set_anchors_preset(Control.PRESET_FULL_RECT)
	add_child(bg)
	var box := VBoxContainer.new()
	box.set_anchors_preset(Control.PRESET_CENTER)
	box.offset_left = -340
	box.offset_right = 340
	box.offset_top = -170
	box.offset_bottom = 170
	box.add_theme_constant_override("separation", 12)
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
			continue
		if not ResourceLoader.exists(d[1]):
			continue
		var b := Button.new()
		b.text = d[0]
		b.custom_minimum_size = Vector2(0, 42)
		b.add_theme_font_size_override("font_size", 24)
		b.pressed.connect(_go.bind(d[1]))
		box.add_child(b)
		if first == null:
			first = b
	_status_lbl = Label.new()
	_status_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_status_lbl.add_theme_color_override("font_color", Color(0.45, 0.95, 0.75))
	box.add_child(_status_lbl)
	_refresh_pad_label()
	if first:
		first.grab_focus()
	await get_tree().create_timer(0.15).timeout
	_joy_armed = true

func _refresh_pad_label() -> void:
	if _status_lbl == null or _launching:
		return
	var pads := Input.get_connected_joypads()
	if pads.is_empty():
		_status_lbl.text = "PAD: NONE  —  PRESS ENTER / SPACE / CLICK PLAY"
	else:
		_status_lbl.text = "CONTROLLER: %s  —  PRESS A / B / START" % Input.get_joy_name(pads[0])

func _go(path: String) -> void:
	if _launching:
		return
	_launching = true
	if _status_lbl:
		_status_lbl.text = "LOADING %s ..." % path
	var err := get_tree().change_scene_to_file(path)
	if err != OK:
		_launching = false
		if _status_lbl:
			_status_lbl.add_theme_color_override("font_color", Color(1.0, 0.35, 0.35))
			_status_lbl.text = "BOOT FAILED (%d): %s" % [err, path]
		push_error("entry_menu change_scene_to_file(%s) err=%d" % [path, err])

func _input(event: InputEvent) -> void:
	if _launching or not _joy_armed:
		return
	if event is InputEventJoypadButton and event.pressed:
		if event.button_index in [JOY_BUTTON_A, JOY_BUTTON_B, JOY_BUTTON_START]:
			_go(DESTINATIONS[0][1])
	elif event is InputEventKey and event.pressed and not event.echo:
		if event.physical_keycode in [KEY_ENTER, KEY_KP_ENTER, KEY_SPACE]:
			_go(DESTINATIONS[0][1])

func _process(_delta: float) -> void:
	if _launching or not _joy_armed:
		return
	_refresh_pad_label()
	for dev in Input.get_connected_joypads():
		if Input.is_joy_button_pressed(dev, JOY_BUTTON_A) or Input.is_joy_button_pressed(dev, JOY_BUTTON_B) or Input.is_joy_button_pressed(dev, JOY_BUTTON_START):
			_go(DESTINATIONS[0][1])
			return
