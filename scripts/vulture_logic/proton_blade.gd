# NOMADZ own code (VULTURE:CODE), 2026-12-10. Clean implementation; no external code copied.
class_name VultureProtonBlade
extends Node3D
## Blade exists only during the swing window. Hits group members inside
## range + arc once per swing (no multi-hit per frame).
const DAMAGE := preload("res://scripts/vulture_logic/damage_util.gd")
# 2026-12-16: preload, not global class - scripts/.gdignore keeps Vulture* unregistered (proven headless parse error).
signal swing_started
signal hit(target: Node, damage: float)
@export var damage: float = 26.0
@export var reach: float = 2.4
@export var arc_degrees: float = 110.0
@export var swing_seconds: float = 0.28
@export var cooldown: float = 0.42
@export var target_group: StringName = &"damageable"
var _t := 0.0; var _cool := 0.0; var _hit: Dictionary = {}; var _mesh: MeshInstance3D
func _ready() -> void:
	_mesh = MeshInstance3D.new(); var b := BoxMesh.new(); b.size = Vector3(0.035, 0.09, 1.25)
	var m := StandardMaterial3D.new(); m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED; m.albedo_color = Color(0.35, 0.95, 1.0)
	b.material = m; _mesh.mesh = b; _mesh.position.z = -0.7; _mesh.visible = false; add_child(_mesh)
func is_active() -> bool: return _t > 0.0
func swing() -> bool:
	if _cool > 0.0 or is_active(): return false
	_t = swing_seconds; _cool = cooldown; _hit.clear(); _mesh.visible = true; swing_started.emit(); _sweep(); return true
func _sweep() -> void:
	var fwd := -global_transform.basis.z
	for n in get_tree().get_nodes_in_group(target_group):
		if not (n is Node3D) or _hit.has(n.get_instance_id()): continue
		var to: Vector3 = n.global_position - global_position
		if to.length() > reach or to.length() < 0.001: continue
		if rad_to_deg(fwd.angle_to(to.normalized())) > arc_degrees * 0.5: continue
		_hit[n.get_instance_id()] = true
		var dealt := DAMAGE.apply(n, damage, get_parent())
		if dealt > 0.0: hit.emit(n, dealt)
func _process(delta: float) -> void:
	_cool = maxf(0.0, _cool - delta)
	if is_active():
		_t -= delta; rotation.y += delta * 14.0; _sweep()
		if _t <= 0.0: _mesh.visible = false; rotation.y = 0.0
