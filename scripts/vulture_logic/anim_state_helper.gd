# NOMADZ own code (VULTURE:CODE), 2026-12-10. Clean implementation; no external code copied.
class_name VultureAnimState
extends RefCounted
## Speed/ground -> animation state name; drives AnimationTree if present,
## degrades to a plain string for sprite/billboard characters.
static func state_for(speed: float, grounded: bool, vertical: float, dead := false, attacking := false) -> StringName:
	if dead: return &"dead"
	if attacking: return &"attack"
	if not grounded: return &"jump" if vertical > 0.5 else &"fall"
	if speed < 0.15: return &"idle"
	if speed < 3.0: return &"walk"
	return &"run"
static func travel(tree: AnimationTree, state: StringName) -> bool:
	if tree == null: return false
	var pb = tree.get("parameters/playback")
	if pb == null or not pb.has_method("travel"): return false
	pb.call("travel", state); return true
