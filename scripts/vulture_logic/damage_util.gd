# NOMADZ own code (VULTURE:CODE), 2026-12-10. Clean implementation; no external code copied.
class_name VultureDamage
extends RefCounted
const HEALTH_SCRIPT := preload("res://scripts/vulture_logic/health_component.gd")
# 2026-12-16: preload, not global class - scripts/.gdignore keeps Vulture* unregistered (proven headless parse error).
## One damage door: target.take_damage(), else a VultureHealth child.
static func apply(target: Node, amount: float, source: Node = null) -> float:
	if target == null: return 0.0
	if target.has_method("take_damage"): return float(target.call("take_damage", amount, source))
	for c in target.get_children():
		if c.get_script() == HEALTH_SCRIPT: return c.take_damage(amount, source)
	return 0.0
