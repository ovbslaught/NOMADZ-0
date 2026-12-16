extends Node
## Equal-power (cos/sin) two-deck crossfade controller.
## Brett's existing FlowMusicCrossfadeBus (drive-fix-2026-12-10/pull-tree/SCRIPTS),
## global class_name dropped here only to avoid a project class collision.

signal crossfade_updated(gain_a: float, gain_b: float)

@export_range(0.0, 1.0, 0.01) var xfade: float = 0.0
@export var ramp_speed: float = 0.5

var _target_xfade: float = 0.0


func set_target_xfade(target: float, immediate: bool = false) -> Dictionary:
	_target_xfade = clampf(target, 0.0, 1.0)
	if immediate:
		xfade = _target_xfade
	return compute_equal_power_gains()


func step_xfade(delta: float) -> Dictionary:
	if delta > 0.0 and not is_equal_approx(xfade, _target_xfade):
		xfade = move_toward(xfade, _target_xfade, maxf(ramp_speed, 0.05) * delta)
	return compute_equal_power_gains()


func compute_equal_power_gains() -> Dictionary:
	var angle: float = xfade * PI * 0.5
	var gain_a: float = cos(angle)
	var gain_b: float = sin(angle)
	emit_signal("crossfade_updated", gain_a, gain_b)
	return {"gain_a": gain_a, "gain_b": gain_b}
