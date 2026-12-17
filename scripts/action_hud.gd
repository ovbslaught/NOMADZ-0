extends CanvasLayer
## Lightweight dark-theme NOMADZ-0 Action HUD:
## Displays HP, Frequency Mana, Active Weapon/Mode, Active Spell, Combo/Hit,
## Dive depth + Underwater tint overlay, Ship/Interact prompt, and Controls.

var _player: Node
var _combat: Node
var _power: Node
var _gear: Node

var _water_tint: ColorRect
var _water_mat: ShaderMaterial
var _stats_lbl: Label
var _status_lbl: Label
var _prompt_lbl: Label
var _controls_lbl: Label
var _combo_txt: String = ""
var _combo_t: float = 0.0
var _charge_lvl: int = 0
var _charge_frac: float = 0.0
var _prompt_txt: String = ""
var _pad_txt: String = "PAD: NONE"
var _pad_poll_t: float = 0.5

func _ready() -> void:
	layer = 10
	_player = get_parent()
	_combat = _player.get_node_or_null("CombatSystem") if _player else null
	_power = _player.get_node_or_null("PowerSystem") if _player else null
	_gear = _player.get_node_or_null("Model/DigitizingGear") if _player else null

	_water_tint = ColorRect.new()
	_water_tint.set_anchors_preset(Control.PRESET_FULL_RECT)
	_water_tint.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_water_tint.color = Color(0.02, 0.22, 0.42, 0.0)
	var wsh := Shader.new()
	wsh.code = """shader_type canvas_item;
uniform float intensity = 0.0;
uniform float depth_norm = 0.0;
float hash2(vec2 p) { return fract(sin(dot(p, vec2(127.1, 311.7))) * 43758.5453); }
float vnoise(vec2 p) {
	vec2 i = floor(p); vec2 f = fract(p); vec2 u = f * f * (3.0 - 2.0 * f);
	return mix(mix(hash2(i), hash2(i + vec2(1.0, 0.0)), u.x), mix(hash2(i + vec2(0.0, 1.0)), hash2(i + vec2(1.0, 1.0)), u.x), u.y);
}
void fragment() {
	vec2 uv = SCREEN_UV;
	float n1 = vnoise(uv * 9.0 + vec2(TIME * 0.45, -TIME * 0.32));
	float n2 = vnoise(uv * 16.0 - vec2(TIME * 0.38, TIME * 0.52) + n1 * 1.4);
	float caustic = pow(clamp(1.0 - abs(n1 - n2) * 3.8, 0.0, 1.0), 3.0) * (1.0 - depth_norm * 0.65);
	vec3 shallow_col = vec3(0.03, 0.34, 0.48);
	vec3 twilight_col = vec3(0.02, 0.13, 0.32);
	vec3 abyss_col = vec3(0.01, 0.03, 0.11);
	vec3 tint = mix(mix(shallow_col, twilight_col, clamp(depth_norm * 2.0, 0.0, 1.0)), abyss_col, clamp((depth_norm - 0.5) * 2.0, 0.0, 1.0));
	float vig = smoothstep(0.32, 1.05, length(uv - 0.5) * 1.45);
	vec3 col = tint + vec3(0.18, 0.65, 0.82) * caustic * 0.32;
	COLOR = vec4(col, intensity * (0.68 + vig * 0.42));
}
"""
	_water_mat = ShaderMaterial.new()
	_water_mat.shader = wsh
	_water_mat.set_shader_parameter("intensity", 0.0)
	_water_mat.set_shader_parameter("depth_norm", 0.0)
	_water_tint.material = _water_mat
	add_child(_water_tint)

	var panel := PanelContainer.new()
	panel.position = Vector2(14, 44)
	var sb := StyleBoxFlat.new()
	sb.bg_color = Color(0.04, 0.05, 0.09, 0.78)
	sb.border_color = Color(0.18, 0.85, 1.0, 0.65)
	sb.set_border_width_all(1)
	sb.set_corner_radius_all(6)
	sb.set_content_margin_all(10)
	panel.add_theme_stylebox_override("panel", sb)
	add_child(panel)

	var vbox := VBoxContainer.new()
	panel.add_child(vbox)
	_stats_lbl = Label.new()
	_stats_lbl.add_theme_color_override("font_color", Color(0.88, 0.96, 1.0))
	vbox.add_child(_stats_lbl)
	_status_lbl = Label.new()
	_status_lbl.add_theme_color_override("font_color", Color(0.35, 0.92, 1.0))
	vbox.add_child(_status_lbl)

	_prompt_lbl = Label.new()
	_prompt_lbl.set_anchors_preset(Control.PRESET_CENTER_BOTTOM)
	_prompt_lbl.position = Vector2(-180, -110)
	_prompt_lbl.custom_minimum_size = Vector2(360, 32)
	_prompt_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_prompt_lbl.add_theme_color_override("font_color", Color(1.0, 0.75, 0.2))
	add_child(_prompt_lbl)

	_controls_lbl = Label.new()
	_controls_lbl.set_anchors_preset(Control.PRESET_BOTTOM_LEFT)
	_controls_lbl.position = Vector2(14, -36)
	_controls_lbl.add_theme_color_override("font_color", Color(0.62, 0.72, 0.85, 0.85))
	_controls_lbl.text = "[Y/LMB] Combo  [RB/RMB] Heavy/Slam  [R3] ProtonBlade  [D-L/R / 1-5] Weapon  [LT/Q] Cannon  [D-Up/Dn / Z,X] Spell  [A/Space] 2xJump/Surface  [B/E] 2xDash  [X/Ctrl] Dive  [L1/T] Ship/Sub"
	add_child(_controls_lbl)

	if _combat and _combat.has_signal("combo_changed"):
		_combat.connect("combo_changed", func(step: int, target: String, dmg: float) -> void:
			_combo_txt = "COMBO x%d -> %s (-%.0f)" % [step, target, dmg]
			_combo_t = 2.0)
	if _combat and _combat.has_signal("charge_updated"):
		_combat.connect("charge_updated", func(lvl: int, frac: float) -> void:
			_charge_lvl = lvl
			_charge_frac = frac)

func set_prompt(txt: String) -> void:
	_prompt_txt = txt

func _process(delta: float) -> void:
	if _combo_t > 0.0:
		_combo_t -= delta
		if _combo_t <= 0.0:
			_combo_txt = ""
	if _player == null:
		return
	var hp := float(_player.get("current_health"))
	var mhp := float(_player.get("max_health"))
	var fh := get_node_or_null("/root/FrequencyHarmonics")
	var mana := float(fh.get("mana")) if fh else (float(_power.get("_local_mana")) if _power else 100.0)
	var max_mana := float(fh.get("max_mana")) if fh else 100.0
	var st_idx := int(_player.get("state"))
	var st_name: String = ["IDLE", "WALK", "RUN", "CROUCH", "SWIM/DIVE", "FLY", "SHIP PILOT", "AIR", "DASH"][clampi(st_idx, 0, 8)]
	var wp := String(_combat.call("current_weapon_name")) if _combat else "MELEE"
	var sp := String(_power.call("current_spell_name")) if _power else "ALPHA"
	var hb := " | BOARD" if (_gear and _gear.call("is_board_active")) else ""
	var sh_txt := " | SHIELD" if bool(_player.get("shield_active")) else ""
	var d_rem := clampi(int(_player.get("dashes_remaining")), 0, 2)
	var j_rem := clampi(int(_player.get("jumps_remaining")), 0, 2)
	var pips := "DASH %s%s  JMP %s%s" % ["●" if d_rem >= 1 else "○", "●" if d_rem >= 2 else "○", "●" if j_rem >= 1 else "○", "●" if j_rem >= 2 else "○"]
	var y: float = (_player as Node3D).global_position.y
	var in_w := bool(_player.get("is_in_water"))
	var depth := ""
	if in_w and y < -0.25:
		var d_m := -y
		var zone := "CRATER" if d_m > 48.0 else ("ABYSSAL" if d_m > 25.0 else ("TWILIGHT" if d_m > 6.0 else "SURFACE"))
		var lamp := " | LAMP" if d_m > 4.5 else ""
		depth = " | DEPTH %.1fm [%s]%s" % [d_m, zone, lamp]
	var chg := ("  |  CHARGE LVL %d" % _charge_lvl) if _charge_frac > 0.02 else ""
	_pad_poll_t += delta
	if _pad_poll_t >= 0.5:
		_pad_poll_t = 0.0
		var pads := Input.get_connected_joypads()
		_pad_txt = "PAD: %s" % Input.get_joy_name(pads[0]).left(18) if not pads.is_empty() else "PAD: NONE"
	_stats_lbl.text = "NOMADZ-0   HP %.0f/%.0f   MANA %.0f/%.0f   %s   %s%s%s%s   |   %s" % [hp, mhp, mana, max_mana, pips, st_name, hb, sh_txt, depth, _pad_txt]
	_status_lbl.text = "WEAPON: %s%s   |   SPELL: %s%s" % [wp, chg, sp, ("   |   " + _combo_txt) if _combo_txt != "" else ""]
	_prompt_lbl.text = _prompt_txt

	# Depth-driven underwater caustic atmosphere overlay
	var want_int := clampf((-y - 0.15) * 0.06, 0.24, 0.68) if (in_w and y < -0.15) else 0.0
	var cur_int := float(_water_mat.get_shader_parameter("intensity"))
	_water_mat.set_shader_parameter("intensity", lerpf(cur_int, want_int, minf(1.0, delta * 6.0)))
	_water_mat.set_shader_parameter("depth_norm", clampf((-y) / 60.0, 0.0, 1.0))
