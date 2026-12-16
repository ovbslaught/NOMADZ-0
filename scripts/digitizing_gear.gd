extends Node3D
## Real holographic digitizing gear (weapons + thruster hoverboard) with
## custom spatial scanline / Fresnel dissolve shader. Zero flat solid cubes.

signal gear_manifested(gear_name: String)

var _gear := {}
var _t := {}
var _on := {}
var _holo_mat: ShaderMaterial
var _weapon_slot: Node3D
var _digitize_timer := 0.0
var _active_weapon := ""

func _action(n: String, key: int, btn: int, axis: int) -> void:
	if InputMap.has_action(n):
		return
	InputMap.add_action(n)
	var k := InputEventKey.new()
	k.physical_keycode = key
	InputMap.action_add_event(n, k)
	if btn >= 0:
		var b := InputEventJoypadButton.new()
		b.button_index = btn
		InputMap.action_add_event(n, b)
	if axis >= 0:
		var a := InputEventJoypadMotion.new()
		a.axis = axis
		a.axis_value = 1.0
		InputMap.action_add_event(n, a)

func _make_holo_mat(col: Color) -> ShaderMaterial:
	var sh := Shader.new()
	sh.code = """shader_type spatial;
render_mode blend_add, cull_disabled, unshaded, depth_draw_opaque;
uniform vec4 tint : source_color = vec4(0.15, 0.9, 1.0, 1.0);
uniform float dissolve : hint_range(0.0, 1.0) = 0.0;
varying vec3 v_pos;
void vertex() {
	v_pos = VERTEX;
}
void fragment() {
	float fres = pow(1.0 - clamp(abs(dot(NORMAL, VIEW)), 0.0, 1.0), 2.0);
	float scan = sin(v_pos.y * 55.0 + TIME * 18.0) * 0.5 + 0.5;
	float grid = sin(v_pos.x * 40.0 + v_pos.z * 40.0 - TIME * 10.0) * 0.5 + 0.5;
	float cut = fract(sin(dot(floor(v_pos * 18.0), vec3(12.9898, 78.233, 37.719))) * 43758.5453);
	if (cut < dissolve) discard;
	float edge = step(cut, dissolve + 0.14) * 1.4;
	vec3 col = mix(tint.rgb, vec3(1.0, 0.35, 0.9), fres * 0.45 + edge);
	ALBEDO = col * (0.65 + 0.7 * scan + 0.35 * fres);
	ALPHA = clamp(0.45 + 0.45 * fres + 0.25 * grid - dissolve * 0.6, 0.0, 1.0);
}
"""
	var sm := ShaderMaterial.new()
	sm.shader = sh
	sm.set_shader_parameter("tint", col)
	sm.set_shader_parameter("dissolve", 0.0)
	return sm

func _ready() -> void:
	_action("gear_cannon", KEY_Q, -1, JOY_AXIS_TRIGGER_LEFT)
	_action("gear_blade", KEY_R, -1, -1)
	_action("gear_board", KEY_H, -1, -1)
	_holo_mat = _make_holo_mat(Color(0.15, 0.92, 1.0, 1.0))

	_weapon_slot = Node3D.new()
	_weapon_slot.name = "DigitizedWeaponSlot"
	_weapon_slot.position = Vector3(0.36, 0.18, -0.30)
	add_child(_weapon_slot)

	# Sleek twin-thruster digitized hoverboard
	var board_root := Node3D.new()
	board_root.name = "HoverboardRig"
	board_root.position = Vector3(0.0, -0.88, 0.0)
	board_root.visible = false
	var deck := MeshInstance3D.new()
	var pm := PrismMesh.new()
	pm.size = Vector3(0.48, 0.07, 1.65)
	deck.mesh = pm
	deck.material_override = _make_holo_mat(Color(0.25, 0.82, 1.0, 1.0))
	board_root.add_child(deck)
	for sx in [-0.14, 0.14]:
		var thruster := MeshInstance3D.new()
		var cm := CylinderMesh.new()
		cm.top_radius = 0.06
		cm.bottom_radius = 0.03
		cm.height = 0.45
		thruster.mesh = cm
		thruster.rotation_degrees = Vector3(90, 0, 0)
		thruster.position = Vector3(sx, -0.02, 0.72)
		thruster.material_override = _make_holo_mat(Color(1.0, 0.42, 0.12, 1.0))
		board_root.add_child(thruster)
	add_child(board_root)
	_gear.board = board_root

func is_board_active() -> bool:
	return bool(_on.get("board", false))

func toggle_hoverboard() -> bool:
	var next := not is_board_active()
	_show("board", next)
	return next

func trigger_digitize_fx(weapon_name: String, visual_root: Node3D = null) -> void:
	_active_weapon = weapon_name
	_digitize_timer = 0.28
	if visual_root != null:
		for n in visual_root.find_children("*", "MeshInstance3D", true, false):
			var mi := n as MeshInstance3D
			if mi != null:
				mi.material_overlay = _holo_mat
		if visual_root is MeshInstance3D:
			(visual_root as MeshInstance3D).material_overlay = _holo_mat
	_holo_mat.set_shader_parameter("dissolve", 0.85)
	gear_manifested.emit(weapon_name)

func _show(n: String, on: bool) -> void:
	if not _gear.has(n):
		return
	var g := _gear[n] as Node3D
	if _on.get(n, false) == on:
		return
	_on[n] = on
	g.visible = on
	_t[n] = 0.22 if on else 0.0
	g.scale = Vector3.ONE * 0.25
	if on:
		gear_manifested.emit(n)

func _process(d: float) -> void:
	if Input.is_action_just_pressed("gear_board"):
		_show("board", not _on.get("board", false))
	if _digitize_timer > 0.0:
		_digitize_timer = maxf(0.0, _digitize_timer - d)
		_holo_mat.set_shader_parameter("dissolve", _digitize_timer / 0.28 * 0.85)
	for n in _t.keys():
		if _t[n] > 0.0:
			_t[n] = maxf(0.0, _t[n] - d)
			var g := _gear[n] as Node3D
			var k: float = 1.0 - (_t[n] / 0.22)
			g.scale = Vector3.ONE * lerpf(0.25, 1.0, k)
			g.visible = true
	if is_board_active():
		var board := _gear["board"] as Node3D
		board.position.y = -0.88 + sin(Time.get_ticks_msec() * 0.008) * 0.04
