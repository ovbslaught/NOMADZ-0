extends SceneTree
# Headless proof for the 2026-12-04 double-bind fix (build-queue 5b
# NEW HOLE): joypad button 4 fired BOTH sol_flip and tag_off.
# Run: godot --headless --path . -s test/check_tag_off_bindings.gd
# Prints TAGOFF_BIND_CHECK lines; quit code 0 = PASS, 1 = FAIL.

func _joy_buttons(action: StringName) -> Array:
	var out: Array = []
	for e in InputMap.action_get_events(action):
		if e is InputEventJoypadButton:
			out.append((e as InputEventJoypadButton).button_index)
	return out

func _has_key(action: StringName, code: Key) -> bool:
	for e in InputMap.action_get_events(action):
		if e is InputEventKey and (e as InputEventKey).keycode == code:
			return true
	return false

var _checked := false

func _init() -> void:
	var tag := TagOffSwap.new()
	root.add_child(tag)  # _ready() registers tag_off (fires on first frame)

func _process(_delta: float) -> bool:
	if _checked:
		return false
	_checked = true  # first frame: _ready() has run by now
	var fails: Array[String] = []
	var flip_btns := _joy_buttons(&"sol_flip")
	var tag_btns := _joy_buttons(&"tag_off")
	print("TAGOFF_BIND_CHECK sol_flip_buttons=", flip_btns)
	print("TAGOFF_BIND_CHECK tag_off_buttons=", tag_btns)
	if not flip_btns.has(4):
		fails.append("sol_flip lost joypad button 4")
	if tag_btns.has(4):
		fails.append("tag_off still bound to joypad button 4 (double-bind)")
	if not tag_btns.has(11):
		fails.append("tag_off not bound to joypad button 11")
	if not _has_key(&"tag_off", KEY_G):
		fails.append("tag_off lost G key")
	if not _has_key(&"sol_flip", KEY_U):
		fails.append("sol_flip lost U key")
	# No joypad button may serve two of the checked actions.
	for b in tag_btns:
		if flip_btns.has(b):
			fails.append("joypad button %d shared by sol_flip and tag_off" % b)
	if fails.is_empty():
		print("TAGOFF_BIND_CHECK result=PASS")
		quit(0)
	else:
		for f in fails:
			print("TAGOFF_BIND_CHECK FAIL: ", f)
		print("TAGOFF_BIND_CHECK result=FAIL")
		quit(1)
	return true
