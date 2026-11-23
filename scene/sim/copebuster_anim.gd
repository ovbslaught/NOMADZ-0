class_name CopebusterAnim
extends Node
# Procedural animation for the Sol Copebuster metarig (2026-11-23).
# The GLB ships NO animation clips and NO AnimationPlayer, and
# retargeting Mixamo clips onto its 57-bone metarig is unproven (bone
# names differ). So the walk/idle is driven in code: bone-local swing
# quaternions composed on top of the rest pose, phase advanced by real
# horizontal speed. This is the rig's first real animation — it walks
# as a walk now, not a static pose. Verified in-run via debug_state():
# bones driven, phase advancing, thigh swing angle.

var model_path: NodePath = NodePath("../Model")
var _skel: Skeleton3D = null
var _bones: Dictionary = {} # role -> bone index
var _rest: Dictionary = {} # bone index -> rest Quaternion
var _phase := 0.0
var _time := 0.0
var _active := false

const ROLES := {
	"thigh_l": "thigh.L", "thigh_r": "thigh.R",
	"shin_l": "shin.L", "shin_r": "shin.R",
	"foot_l": "foot.L", "foot_r": "foot.R",
	"upper_arm_l": "upper_arm.L", "upper_arm_r": "upper_arm.R",
	"forearm_l": "forearm.L", "forearm_r": "forearm.R",
	"spine": "spine.002", "head": "head",
}


func _ready() -> void:
	var model := get_node_or_null(model_path) as Node3D
	if model == null:
		print("COPEBUSTER_ANIM no_model path=", model_path)
		return
	_skel = _find_skeleton(model)
	if _skel == null:
		print("COPEBUSTER_ANIM no_skeleton")
		return
	for role in ROLES.keys():
		var idx := _skel.find_bone(ROLES[role])
		if idx >= 0:
			_bones[role] = idx
			_rest[idx] = _skel.get_bone_pose_rotation(idx)
	_active = _bones.size() >= 10
	print("COPEBUSTER_ANIM bones_driven=", _bones.size(), " active=", _active)


func _find_skeleton(n: Node) -> Skeleton3D:
	if n is Skeleton3D:
		return n
	for c in n.get_children():
		var r := _find_skeleton(c)
		if r:
			return r
	return null


func _pose(role: String, axis: Vector3, angle: float) -> void:
	if not _bones.has(role):
		return
	var idx: int = _bones[role]
	var rest: Quaternion = _rest[idx]
	_skel.set_bone_pose_rotation(idx, rest * Quaternion(axis, angle))


func _process(delta: float) -> void:
	if not _active or _skel == null:
		return
	_time += delta
	var body := get_parent() as CharacterBody3D
	var hspeed := 0.0
	if body:
		hspeed = Vector2(body.velocity.x, body.velocity.z).length()
	# Phase advances with real speed: ~2 steps per metre at walk.
	_phase += delta * (0.6 + hspeed * 1.4)
	var f := clampf(hspeed / 5.0, 0.0, 1.8) # 0 idle, 1 walk, ~1.8 run
	var s := sin(_phase)
	var c := cos(_phase)
	# Legs: thighs swing opposite, shins fold on the back-swing.
	_pose("thigh_l", Vector3.RIGHT, s * 0.55 * f)
	_pose("thigh_r", Vector3.RIGHT, -s * 0.55 * f)
	_pose("shin_l", Vector3.RIGHT, maxf(0.0, -c) * 0.8 * f)
	_pose("shin_r", Vector3.RIGHT, maxf(0.0, c) * 0.8 * f)
	_pose("foot_l", Vector3.RIGHT, -s * 0.25 * f)
	_pose("foot_r", Vector3.RIGHT, s * 0.25 * f)
	# Arms counter-swing the legs.
	_pose("upper_arm_l", Vector3.RIGHT, -s * 0.4 * f)
	_pose("upper_arm_r", Vector3.RIGHT, s * 0.4 * f)
	_pose("forearm_l", Vector3.RIGHT, -0.3 * f)
	_pose("forearm_r", Vector3.RIGHT, -0.3 * f)
	# Spine: forward lean with speed + slow idle breathing.
	_pose("spine", Vector3.RIGHT, 0.08 * f + sin(_time * 1.5) * 0.02)
	_pose("head", Vector3.RIGHT, -0.05 * f + sin(_time * 1.5 + 1.0) * 0.015)


func debug_state() -> Dictionary:
	var thigh := 0.0
	if _bones.has("thigh_l") and _skel:
		var q: Quaternion = _skel.get_bone_pose_rotation(_bones["thigh_l"])
		thigh = q.get_euler().x
	return {"active": _active, "bones_driven": _bones.size(),
		"phase": _phase, "thigh_l_rad": thigh}
