# NOMADZ own code (VULTURE:CODE), 2026-12-10. Clean implementation; no external code copied.
class_name VultureHealth
extends Node
signal health_changed(current: float, maximum: float)
signal damaged(amount: float, source: Node)
signal died
@export var max_health: float = 100.0
@export var invulnerable_seconds: float = 0.15
var health: float
var _invuln_until_msec: int = 0
func _ready() -> void: health = max_health
func fraction() -> float: return clampf(health / maxf(max_health, 0.001), 0.0, 1.0)
func is_alive() -> bool: return health > 0.0
func take_damage(amount: float, source: Node = null) -> float:
	if amount <= 0.0 or not is_alive() or Time.get_ticks_msec() < _invuln_until_msec: return 0.0
	var dealt := minf(amount, health); health -= dealt
	_invuln_until_msec = Time.get_ticks_msec() + int(invulnerable_seconds * 1000.0)
	damaged.emit(dealt, source); health_changed.emit(health, max_health)
	if health <= 0.0: died.emit()
	return dealt
func heal(amount: float) -> float:
	if amount <= 0.0 or not is_alive(): return 0.0
	var got := minf(amount, max_health - health); health += got
	health_changed.emit(health, max_health); return got
func clear_invulnerability() -> void: _invuln_until_msec = 0
