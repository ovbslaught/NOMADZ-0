extends Node3D
## First-person / Third-person camera toggle + General 3D Template smooth zoom
## (Mouse Wheel Up/Down zooms 0.0..12.0 m; V / Start toggles FP/TP; hides skin at 0.0).

var _fp := false
var _target_len := 6.0
var _arm: SpringArm3D
var _skin: Node3D

func _ready() -> void:
	if not InputMap.has_action("camera_toggle"):
		InputMap.add_action("camera_toggle")
		var k := InputEventKey.new(); k.physical_keycode = KEY_V
		InputMap.action_add_event("camera_toggle", k)
		var b := InputEventJoypadButton.new(); b.button_index = JOY_BUTTON_START
		InputMap.action_add_event("camera_toggle", b)
	_arm = get_parent().get_node_or_null("CameraPivot/SpringArm3D")
	_skin = get_parent().get_node_or_null("Model/CyberpunkSkin")
	if _arm:
		_target_len = _arm.spring_length

func _set_fp(enable: bool) -> void:
	if _fp == enable:
		return
	_fp = enable
	var roster := get_parent().get_node_or_null("CharacterRoster")
	if roster != null and roster.has_method("set_skin_visible"):
		roster.set_skin_visible(not _fp)
	elif _skin:
		_skin.visible = not _fp

func _unhandled_input(event: InputEvent) -> void:
	if event.is_action_pressed("camera_toggle"):
		_set_fp(not _fp)
		_target_len = 0.0 if _fp else 6.0
	elif event is InputEventMouseButton and event.pressed:
		var mb := event as InputEventMouseButton
		if mb.button_index == MOUSE_BUTTON_WHEEL_UP:
			_target_len = clampf(_target_len - 1.0, 0.0, 12.0)
			_set_fp(_target_len <= 0.35)
		elif mb.button_index == MOUSE_BUTTON_WHEEL_DOWN:
			_target_len = clampf(_target_len + 1.0, 0.0, 12.0)
			_set_fp(_target_len <= 0.35)

func _process(delta: float) -> void:
	if _arm:
		_arm.spring_length = lerpf(_arm.spring_length, _target_len, minf(1.0, delta * 12.0))
