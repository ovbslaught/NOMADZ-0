# NOMADZ-0 :: Damageable.gd
# Interface — any node implementing this can be hit
extends Node
class_name Damageable

signal health_changed(old_hp: float, new_hp: float)
signal died(node: Node3D)

@export var max_health: float = 100.0
@export var armor: float = 0.0

var current_health: float
var is_dead: bool = false

func _ready() -> void:
	current_health = max_health

func take_damage(amount: float) -> void:
	if is_dead:
		return
	var effective: float = maxf(0.0, amount - armor)
	var old_hp: float = current_health
	current_health = maxf(0.0, current_health - effective)
	emit_signal("health_changed", old_hp, current_health)
	_on_hit_flash()
	if current_health <= 0.0:
		_die()

func heal(amount: float) -> void:
	current_health = minf(max_health, current_health + amount)

func _die() -> void:
	is_dead = true
	emit_signal("died", get_parent())
	_on_death_vfx()

func _on_hit_flash() -> void:
	var owner_mesh := get_parent().get_node_or_null("MeshInstance3D")
	if owner_mesh:
		var tween := create_tween()
		tween.tween_property(owner_mesh, "modulate", Color.RED, 0.05)
		tween.tween_property(owner_mesh, "modulate", Color.WHITE, 0.1)

func _on_death_vfx() -> void:
	var lighting := get_node_or_null("/root/MainScene/WorldLighting")
	if lighting:
		lighting.pulse_color("magenta")
