extends CanvasLayer
## Lightweight dark-theme NOMADZ-0 Action HUD:
## Displays HP, Frequency Mana, Active Weapon/Mode, Active Spell, Combo/Hit,
## Dive depth + Underwater tint overlay, Ship/Interact prompt, and Controls.

var _player: Node
var _combat: Node
var _power: Node
var _gear: Node

var _water_tint: ColorRect
var _stats_lbl: Label
var _status_lbl: Label
var _prompt_lbl: Label
var _controls_lbl: Label
var _combo_txt: String = ""
var _combo_t: float = 0.0
var _prompt_txt: String = ""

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
	add_child(_water_tint)

	var panel := PanelContainer.new()
	panel.position = Vector2(14, 14)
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
	_controls_lbl.text = "[LMB/J] Attack  [K/RMB] Heavy  [Tab/1-5] Weapon  [Q/LT] Cannon/Gun  [Z/X] Spell  [H] Hoverboard  [T/L1] Ship/Interact  [Ctrl/X] Crouch/Dive  [E/B] Dash"
	add_child(_controls_lbl)

	if _combat and _combat.has_signal("combo_changed"):
		_combat.connect("combo_changed", func(step: int, target: String, dmg: float) -> void:
			_combo_txt = "COMBO x%d -> %s (-%.0f)" % [step, target, dmg]
			_combo_t = 2.0)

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
	var mana := float(fh.get("mana")) if fh else 0.0
	var max_mana := float(fh.get("max_mana")) if fh else 100.0
	var st_idx := int(_player.get("state"))
	var st_name: String = ["IDLE", "WALK", "RUN", "CROUCH", "SWIM/DIVE", "FLY", "SHIP PILOT", "AIR", "DASH"][clampi(st_idx, 0, 8)]
	var wp := String(_combat.call("current_weapon_name")) if _combat else "MELEE"
	var sp := String(_power.call("current_spell_name")) if _power else "ALPHA"
	var hb := " | BOARD" if (_gear and _gear.call("is_board_active")) else ""
	var y: float = (_player as Node3D).global_position.y
	var depth := " | DEPTH %.1fm" % (-y) if y < -0.5 and st_idx == 4 else ""
	var pads := Input.get_connected_joypads()
	var pad_txt := "PAD: %s" % Input.get_joy_name(pads[0]).left(18) if not pads.is_empty() else "PAD: NONE"
	_stats_lbl.text = "NOMADZ-0   HP %.0f/%.0f   MANA %.0f/%.0f   %s%s%s   |   %s" % [hp, mhp, mana, max_mana, st_name, hb, depth, pad_txt]
	_status_lbl.text = "WEAPON: %s   |   SPELL: %s%s" % [wp, sp, ("   |   " + _combo_txt) if _combo_txt != "" else ""]
	_prompt_lbl.text = _prompt_txt

	# Underwater depth tint overlay
	var want_alpha := clampf((-y - 0.3) * 0.045, 0.16, 0.55) if (y < -0.3 and st_idx == 4) else 0.0
	_water_tint.color.a = lerpf(_water_tint.color.a, want_alpha, minf(1.0, delta * 6.0))
