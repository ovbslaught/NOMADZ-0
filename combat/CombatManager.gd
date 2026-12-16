# NOMADZ-0 :: CombatManager.gd
# Game 2 — Interstellar X-Men / Proton Blade Combat
# VCN-3.1 | Sol [GEO-LOGOS-AGI]
extends Node

signal combo_executed(combo_name: String, damage: float)
signal enemy_hit(target: Node3D, damage: float)
signal player_death()

@export var base_damage: float = 25.0
@export var combo_multiplier: float = 1.618  # φ

var combo_chain: Array[String] = []
var combo_timer: float = 0.0
const COMBO_WINDOW: float = 0.8
var is_attacking: bool = false
var current_weapon: String = "proton_blade"

# Combo definitions — LMB=light, RMB=heavy, LT=thrust, RT=blast
const COMBOS := {
	"solar_flare":    ["light", "light", "heavy"],
	"cosmic_slash":   ["light", "heavy", "light"],
	"proton_burst":   ["thrust", "thrust", "blast"],
	"omega_strike":   ["light", "light", "thrust", "blast"],
	"kaela_sync":     ["heavy", "heavy", "heavy"],  # Kaela sonar-triggered
}

func _process(delta: float) -> void:
	if combo_chain.size() > 0:
		combo_timer -= delta
		if combo_timer <= 0.0:
			combo_chain.clear()

func register_input(action: String) -> void:
	combo_chain.append(action)
	combo_timer = COMBO_WINDOW
	_check_combos()

func _check_combos() -> void:
	for combo_name in COMBOS:
		var seq: Array = COMBOS[combo_name]
		if combo_chain.size() >= seq.size():
			var tail := combo_chain.slice(combo_chain.size() - seq.size())
			if tail == seq:
				_execute_combo(combo_name)
				combo_chain.clear()
				return

func _execute_combo(combo_name: String) -> void:
	var dmg := base_damage * combo_multiplier * _get_combo_rank(combo_name)
	emit_signal("combo_executed", combo_name, dmg)
	_play_combo_vfx(combo_name)
	is_attacking = true
	await get_tree().create_timer(0.4).timeout
	is_attacking = false

func _get_combo_rank(name: String) -> float:
	match name:
		"solar_flare":   return 1.0
		"cosmic_slash":  return 1.2
		"proton_burst":  return 1.5
		"omega_strike":  return 2.0
		"kaela_sync":    return 2.618  # φ²
	return 1.0

func _play_combo_vfx(name: String) -> void:
	# Hook to LightingManager for palette flash
	var lighting := get_node_or_null("/root/MainScene/WorldLighting")
	if not lighting:
		return
	match name:
		"solar_flare":   lighting.pulse_color("yellow")
		"cosmic_slash":  lighting.pulse_color("cyan")
		"proton_burst":  lighting.pulse_color("magenta")
		"omega_strike":  lighting.pulse_color("green")
		"kaela_sync":    lighting.pulse_color("cyan")

func apply_hit(target: Node3D, damage: float) -> void:
	if target.has_method("take_damage"):
		target.take_damage(damage)
		emit_signal("enemy_hit", target, damage)
