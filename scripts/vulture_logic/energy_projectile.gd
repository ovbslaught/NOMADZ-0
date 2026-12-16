# NOMADZ own code (VULTURE:CODE), 2026-12-10. Clean implementation; no external code copied.
class_name VultureProjectile
extends Area3D
const DAMAGE := preload("res://scripts/vulture_logic/damage_util.gd")
# 2026-12-16: preload, not global class - scripts/.gdignore keeps Vulture* unregistered (proven headless parse error).
var velocity: Vector3 = Vector3.FORWARD * 40.0
var damage: float = 12.0
var life: float = 2.5
var shooter: Node = null
func setup(dir: Vector3, speed: float, dmg: float, from: Node, tint := Color(0.2, 0.9, 1.0)) -> void:
	velocity = dir.normalized() * speed; damage = dmg; shooter = from
	collision_mask = 3 # world (1) + NPC bodies (2, nomadz_npcs.gd)
	var cs := CollisionShape3D.new(); var sp := SphereShape3D.new(); sp.radius = 0.14; cs.shape = sp; add_child(cs)
	var mi := MeshInstance3D.new(); var sm := SphereMesh.new(); sm.radius = 0.13; sm.height = 0.26
	var m := StandardMaterial3D.new(); m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED; m.albedo_color = tint
	sm.material = m; mi.mesh = sm; add_child(mi)
	body_entered.connect(_on_body)
func _physics_process(delta: float) -> void:
	global_position += velocity * delta; life -= delta
	if life <= 0.0: queue_free()
func _on_body(body: Node3D) -> void:
	if body == shooter: return
	var dealt := DAMAGE.apply(body, damage, shooter)
	if dealt > 0.0 and body.has_method("apply_knockback"):
		body.call("apply_knockback", velocity.normalized() * 6.5 + Vector3.UP * 2.5)
	for vw in get_tree().get_nodes_in_group(&"voxel_world"):
		if vw.has_method("explode_at"):
			vw.call("explode_at", global_position, clampf(damage * 0.11, 2.2, 5.5), 14.0, Color(1.0, 0.45, 0.75))
	var flash := MeshInstance3D.new()
	var sm := SphereMesh.new(); sm.radius = 0.35; sm.height = 0.7
	var mat := StandardMaterial3D.new(); mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	mat.albedo_color = Color(0.35, 0.95, 1.0); mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	sm.material = mat; flash.mesh = sm
	if get_tree().current_scene:
		get_tree().current_scene.add_child(flash)
		flash.global_position = global_position
		var tw := flash.create_tween()
		tw.tween_property(flash, "scale", Vector3.ONE * 2.4, 0.14)
		tw.parallel().tween_property(mat, "albedo_color:a", 0.0, 0.14)
		tw.tween_callback(flash.queue_free)
	queue_free()
