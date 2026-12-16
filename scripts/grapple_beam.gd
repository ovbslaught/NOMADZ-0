class_name GrappleBeam3D
extends Node3D
## NOMADZ-0 / SolOS — Grapple Beam v1 (2026-10-08).
## Pillar: Brett's third-person Metroidvania traversal ("fucking grapple beam").
## Graft, don't duplicate: drop as a child of any CharacterBody3D
## (canon: PlayerController3D). No edits to the controller needed.
##
## Contract: the controller owns move_and_slide() and writes velocity in its
## _physics_process (parent runs first); this node then adds grapple accel to
## body.velocity, which the controller consumes on its next move_and_slide.
## One frame of lag, zero forks.
##
## Input: action "grapple" (project: Y airborne / G; E is dash) - fallback KEY_G if the project
## InputMap lacks it. Jump while attached releases with momentum kept
## (the fun part). Toggle grapple again to release mid-flight.

enum GrappleState { IDLE, FIRING, ATTACHED }

signal grapple_fired(from: Vector3, target: Vector3)
signal grapple_attached(anchor: Vector3)
signal grapple_released(reason: StringName)

@export_group("Grapple Tuning")
@export var max_range: float = 30.0
@export var fire_speed: float = 90.0
@export var pull_force: float = 60.0
@export var reel_accel: float = 8.0
@export var swing_damp: float = 3.0
@export var max_pull_speed: float = 24.0
@export var min_anchor_dist: float = 1.8
@export var snap_range_mult: float = 1.25

@export_group("Rope")
@export var rope_color: Color = Color(1.0, 0.45, 0.1)
@export var rope_width_note: String = "ImmediateMesh line; swap for cylinder mesh for width"

var state: int = GrappleState.IDLE

var _body: CharacterBody3D
var _hook_pos: Vector3 = Vector3.ZERO
var _hook_target: Vector3 = Vector3.ZERO
var _anchor: Vector3 = Vector3.ZERO
var _rope_mesh: ImmediateMesh
var _rope_instance: MeshInstance3D
var _rope_mat: StandardMaterial3D
var _rope_mat_applied: bool = false
var _warned_no_body: bool = false


func _ready() -> void:
	# Walk up to the owning physics body.
	var n: Node = get_parent()
	while n and not (n is CharacterBody3D):
		n = n.get_parent()
	_body = n as CharacterBody3D

	if not InputMap.has_action("grapple"):
		InputMap.add_action("grapple")
		var ev := InputEventKey.new()
		ev.physical_keycode = KEY_G
		InputMap.action_add_event("grapple", ev)

	_rope_mesh = ImmediateMesh.new()
	_rope_instance = MeshInstance3D.new()
	_rope_instance.mesh = _rope_mesh
	_rope_instance.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	var mat := StandardMaterial3D.new()
	mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	mat.albedo_color = rope_color
	_rope_mat = mat # applied when the first rope surface exists (see _draw_rope)
	_rope_instance.visible = false
	add_child(_rope_instance)


func _muzzle_pos() -> Vector3:
	var muzzle := get_node_or_null("Muzzle")
	if muzzle is Node3D:
		return (muzzle as Node3D).global_position
	return global_position


func _unhandled_input(event: InputEvent) -> void:
	# Joypad Y is crouch on the ground (MANUAL.md) and descend while
	# swimming/flying (player_controller MovementState 4/5); grapple
	# owns it only in plain air. Keyboard G is ungated.
	if event is InputEventJoypadButton and _body:
		var s = _body.get("state")
		if _body.is_on_floor() or (s != null and int(s) in [4, 5]):
			return
	if event.is_action_pressed("grapple"):
		if state == GrappleState.IDLE:
			_fire()
		else:
			_release(&"toggle")


func _fire() -> void:
	if _body == null:
		if not _warned_no_body:
			push_warning("GrappleBeam3D: no CharacterBody3D ancestor; grapple disabled.")
			_warned_no_body = true
		return
	var cam := get_viewport().get_camera_3d()
	if cam == null:
		push_warning("GrappleBeam3D: no active Camera3D; cannot aim.")
		return
	var origin := cam.global_position
	var dir := -cam.global_basis.z
	var space := get_world_3d().direct_space_state
	var query := PhysicsRayQueryParameters3D.create(origin, origin + dir * max_range)
	query.exclude = [_body.get_rid()]
	var hit := space.intersect_ray(query)
	if not hit:
		return # 2026-12-16: a miss used to anchor to empty air at max range
	_hook_pos = _muzzle_pos()
	_hook_target = hit["position"]
	state = GrappleState.FIRING
	grapple_fired.emit(_hook_pos, _hook_target)


func _physics_process(delta: float) -> void:
	if _body == null:
		return
	match state:
		GrappleState.FIRING:
			var to_target: Vector3 = _hook_target - _hook_pos
			var step: float = fire_speed * delta
			if to_target.length() <= step:
				_hook_pos = _hook_target
				_anchor = _hook_target
				state = GrappleState.ATTACHED
				grapple_attached.emit(_anchor)
			else:
				_hook_pos += to_target.normalized() * step
		GrappleState.ATTACHED:
			_pull(delta)


func _pull(delta: float) -> void:
	var to_anchor: Vector3 = _anchor - _body.global_position
	var dist := to_anchor.length()

	if dist > max_range * snap_range_mult:
		_release(&"rope_snapped")
		return
	if dist <= min_anchor_dist:
		_release(&"arrived")
		return
	if InputMap.has_action("jump") and Input.is_action_just_pressed("jump"):
		_release(&"jump_boost")
		return

	var dir := to_anchor / dist
	var v: Vector3 = _body.velocity
	var lateral := v - dir * v.dot(dir)
	# Spring toward the anchor, damp the sideways swing, reel in on top.
	var accel := dir * (pull_force + reel_accel) - lateral * swing_damp
	_body.velocity += accel * delta
	if _body.velocity.length() > max_pull_speed:
		_body.velocity = _body.velocity.normalized() * max_pull_speed


func _release(reason: StringName) -> void:
	state = GrappleState.IDLE
	_rope_instance.visible = false
	grapple_released.emit(reason)


func _process(_delta: float) -> void:
	if state == GrappleState.IDLE:
		return
	var end := _hook_pos if state == GrappleState.FIRING else _anchor
	var a := _rope_instance.to_local(_muzzle_pos())
	var b := _rope_instance.to_local(end)
	_rope_mesh.clear_surfaces()
	_rope_mesh.surface_begin(Mesh.PRIMITIVE_LINES)
	_rope_mesh.surface_add_vertex(a)
	_rope_mesh.surface_add_vertex(b)
	_rope_mesh.surface_end()
	if not _rope_mat_applied:
		_rope_instance.set_surface_override_material(0, _rope_mat)
		_rope_mat_applied = true
	_rope_instance.visible = true
