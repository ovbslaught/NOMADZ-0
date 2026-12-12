# NOMADZ own code (VULTURE:CODE), 2026-12-10. Clean implementation; no external code copied.
class_name VultureCryptidBrain
extends Node
## Small deterministic enemy brain (idle/patrol/chase/attack/flee/stalk).
## Structure-only addons already on disk (Beehave/StateCharts) still need
## leaf behavior; this is that leaf logic, testable without a scene.
signal state_changed(from: int, to: int)
enum State { IDLE, PATROL, STALK, CHASE, ATTACK, FLEE, DEAD }
@export var sense_range: float = 26.0
@export var stalk_range: float = 12.0
@export var attack_range: float = 2.2
@export var flee_below_fraction: float = 0.18
@export var brave: bool = false  # bosses never flee
var state: int = State.IDLE
func decide(distance: float, hp_fraction: float, has_target := true, patrol_enabled := true) -> int:
	var next := State.IDLE
	if hp_fraction <= 0.0: next = State.DEAD
	elif not brave and hp_fraction < flee_below_fraction and has_target and distance < sense_range: next = State.FLEE
	elif has_target and distance <= attack_range: next = State.ATTACK
	elif has_target and distance <= stalk_range: next = State.CHASE
	elif has_target and distance <= sense_range: next = State.STALK
	elif patrol_enabled: next = State.PATROL
	if next != state: var old := state; state = next; state_changed.emit(old, next)
	return state
func desired_velocity(from: Vector3, target: Vector3, speed: float) -> Vector3:
	var d := target - from; d.y = 0.0
	if d.length() < 0.001: return Vector3.ZERO
	match state:
		State.CHASE: return d.normalized() * speed
		State.STALK: return d.normalized() * speed * 0.45
		State.FLEE: return -d.normalized() * speed * 1.15
		_: return Vector3.ZERO
