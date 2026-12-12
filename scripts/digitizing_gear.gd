extends Node3D
# Original digitizing gear (Brett, 2026-12-10): nothing carried visibly.
# Cannon manifests on the arm while held, proton blade on use, hoverboard on toggle.
# Cannon: hold ZL / Q.  Blade: Minus / R.  Hoverboard: Plus / H.
# Placeholder emissive meshes, hidden by default; pop+flicker = the digitize.
var _gear := {}
var _t := {}
var _on := {}

func _action(n: String, key: int, btn: int, axis: int) -> void:
    if InputMap.has_action(n): return
    InputMap.add_action(n)
    var k := InputEventKey.new(); k.physical_keycode = key; InputMap.action_add_event(n, k)
    if btn >= 0:
        var b := InputEventJoypadButton.new(); b.button_index = btn; InputMap.action_add_event(n, b)
    if axis >= 0:
        var a := InputEventJoypadMotion.new(); a.axis = axis; a.axis_value = 1.0; InputMap.action_add_event(n, a)

func _box(size: Vector3, pos: Vector3, c: Color) -> MeshInstance3D:
    var mi := MeshInstance3D.new()
    var bm := BoxMesh.new(); bm.size = size; mi.mesh = bm
    var m := StandardMaterial3D.new()
    m.albedo_color = c; m.emission_enabled = true; m.emission = c; m.emission_energy_multiplier = 2.2
    mi.material_override = m; mi.position = pos; mi.visible = false
    add_child(mi)
    return mi

func _ready() -> void:
    _action("gear_cannon", KEY_Q, -1, JOY_AXIS_TRIGGER_LEFT)
    _action("gear_blade", KEY_R, JOY_BUTTON_BACK, -1)
    _action("gear_board", KEY_H, JOY_BUTTON_START, -1)
    var cannon := MeshInstance3D.new()
    var cyl := CylinderMesh.new(); cyl.top_radius = 0.09; cyl.bottom_radius = 0.13; cyl.height = 0.55
    cannon.mesh = cyl
    var m := StandardMaterial3D.new()
    m.albedo_color = Color(0.1,0.8,1.0); m.emission_enabled = true
    m.emission = Color(0.1,0.8,1.0); m.emission_energy_multiplier = 2.2
    cannon.material_override = m
    cannon.rotation_degrees = Vector3(90, 0, 0)
    cannon.position = Vector3(0.38, 0.25, -0.35); cannon.visible = false
    add_child(cannon)
    _gear.cannon = cannon
    _gear.blade = _box(Vector3(0.03, 1.15, 0.09), Vector3(-0.42, 0.55, -0.1), Color(1.0,0.25,0.75))
    _gear.board = _box(Vector3(0.42, 0.05, 1.5), Vector3(0, -0.98, 0), Color(0.75,0.85,1.0))

func _show(n: String, on: bool) -> void:
    var g: MeshInstance3D = _gear[n]
    if _on.get(n, false) == on: return
    _on[n] = on
    g.visible = on
    _t[n] = 0.18 if on else 0.0
    g.scale = Vector3.ONE * 0.2

func _process(d: float) -> void:
    _show("cannon", Input.is_action_pressed("gear_cannon"))
    if Input.is_action_just_pressed("gear_blade"): _show("blade", not _on.get("blade", false))
    if Input.is_action_just_pressed("gear_board"): _show("board", not _on.get("board", false))
    for n in _t:
        if _t[n] > 0.0:
            _t[n] = maxf(0.0, _t[n] - d)
            var g: MeshInstance3D = _gear[n]
            g.scale = Vector3.ONE * (1.0 - _t[n] / 0.18 * 0.8)
            g.visible = _t[n] <= 0.0 or int(_t[n] * 60.0) % 2 == 0
