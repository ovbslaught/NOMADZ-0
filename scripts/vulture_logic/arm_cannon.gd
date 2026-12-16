# NOMADZ own code (VULTURE:CODE), 2026-12-10. Clean implementation; no external code copied.
class_name VultureArmCannon
extends Node3D
## Arm cannon that manifests only while charging/firing. API-first: no
## project.godot input edits needed; call begin_charge()/release(dir) from
## any controller, or set listen_for_action to an existing InputMap action.
const PROJECTILE := preload("res://scripts/vulture_logic/energy_projectile.gd")
# 2026-12-16: preload, not global class - scripts/.gdignore keeps Vulture* unregistered (proven headless parse error).
signal fired(charge_level: int, damage: float)
signal charge_changed(level: int, fraction: float)
@export var base_damage: float = 12.0
@export var projectile_speed: float = 46.0
@export var cooldown: float = 0.18
@export var level_seconds: float = 0.55  # per charge level, max 3
@export var listen_for_action: StringName = &""
var _charging := false; var _charge := 0.0; var _cool := 0.0; var _mesh: MeshInstance3D
func _ready() -> void:
	_mesh = MeshInstance3D.new(); var b := BoxMesh.new(); b.size = Vector3(0.16, 0.16, 0.55)
	var m := StandardMaterial3D.new(); m.albedo_color = Color(0.08, 0.09, 0.12); m.metallic = 0.8; m.roughness = 0.25
	b.material = m; _mesh.mesh = b; _mesh.visible = false; add_child(_mesh)
func charge_level() -> int: return clampi(int(_charge / level_seconds), 0, 3)
func is_manifest() -> bool: return _mesh.visible
func begin_charge() -> void:
	if _cool > 0.0: return
	_charging = true; _charge = 0.0; _mesh.visible = true
func release(dir: Vector3 = Vector3.ZERO) -> Area3D:
	if not _charging: return null
	_charging = false; var lvl := charge_level(); _charge = 0.0; _cool = cooldown; _mesh.visible = false
	if dir == Vector3.ZERO: dir = -global_transform.basis.z
	var dmg: float = base_damage * [1.0, 1.8, 2.8, 4.5][lvl]
	var p: Area3D = PROJECTILE.new()
	p.setup(dir, projectile_speed * (1.0 + 0.15 * lvl), dmg, get_parent(),
		[Color(0.2,0.9,1.0), Color(0.3,1.0,0.6), Color(1.0,0.8,0.2), Color(1.0,0.35,0.9)][lvl])
	get_tree().current_scene.add_child(p); p.global_position = global_position + dir.normalized() * 0.5
	fired.emit(lvl, dmg); return p
func _process(delta: float) -> void:
	_cool = maxf(0.0, _cool - delta)
	if listen_for_action != &"" and InputMap.has_action(listen_for_action):
		if Input.is_action_just_pressed(listen_for_action): begin_charge()
		elif Input.is_action_just_released(listen_for_action): release()
	if _charging:
		_charge = minf(_charge + delta, level_seconds * 3.0)
		charge_changed.emit(charge_level(), _charge / (level_seconds * 3.0))
