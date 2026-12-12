extends Node3D
# First-person toggle (Brett 2026-12-10): V / right-stick click.
# Third person stays the default; FP pulls the spring to 0 and hides the skin
# (gear stays, so the cannon/blade still digitize in front of you).
var _fp := false
var _arm: SpringArm3D
var _skin: Node3D

func _ready() -> void:
	if not InputMap.has_action("camera_toggle"):
		InputMap.add_action("camera_toggle")
		var k := InputEventKey.new(); k.physical_keycode = KEY_V
		InputMap.action_add_event("camera_toggle", k)
		var b := InputEventJoypadButton.new(); b.button_index = JOY_BUTTON_RIGHT_STICK
		InputMap.action_add_event("camera_toggle", b)
	_arm = get_parent().get_node_or_null("CameraPivot/SpringArm3D")
	_skin = get_parent().get_node_or_null("Model/CyberpunkSkin")

func _unhandled_input(event: InputEvent) -> void:
	if event.is_action_pressed("camera_toggle"):
		_fp = not _fp
		if _arm: _arm.spring_length = 0.0 if _fp else 6.0
		# Roster owns active-skin visibility (2026-12-10); fallback to coat guy.
		var roster := get_parent().get_node_or_null("CharacterRoster")
		if roster != null and roster.has_method("set_skin_visible"):
			roster.set_skin_visible(not _fp)
		elif _skin:
			_skin.visible = not _fp
