# NOMADZ own code (VULTURE:CODE), 2026-12-10. Clean implementation; no external code copied.
class_name VultureDamage
extends RefCounted
## One damage door: target.take_damage(), else a VultureHealth child.
static func apply(target: Node, amount: float, source: Node = null) -> float:
	if target == null: return 0.0
	if target.has_method("take_damage"): return float(target.call("take_damage", amount, source))
	for c in target.get_children():
		if c is VultureHealth: return c.take_damage(amount, source)
	return 0.0
