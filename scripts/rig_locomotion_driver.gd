class_name RigLocomotionDriver
extends Node
## Procedural humanoid skeleton driver for rigged GLBs without AnimationPlayer clips.
## Cancels static T-pose and drives idle breathing, walk/run stride, jump/fall,
## crouch, and superhero flight/dash directly from controller state and velocity.

var _skel: Skeleton3D
var _bones: Dictionary = {}  # slot -> {"idx": int, "rest_rot": Quaternion, "rest_pos": Vector3}
var _phase: float = 0.0
var _idle_t: float = 0.0


func bind(skin: Node3D) -> bool:
	var skels := skin.find_children("*", "Skeleton3D", true, false)
	if skels.is_empty():
		return false
	_skel = skels[0] as Skeleton3D
	_bones.clear()
	for i in _skel.get_bone_count():
		var raw := _skel.get_bone_name(i)
		var norm := _normalize_bone_name(raw)
		var slot := _classify_bone(norm)
		if not slot.is_empty() and not _bones.has(slot):
			var rest := _skel.get_bone_rest(i)
			_bones[slot] = {
				"idx": i,
				"rest_rot": rest.basis.get_rotation_quaternion(),
				"rest_pos": rest.origin,
			}
	return _bones.size() >= 3


func _normalize_bone_name(raw: String) -> String:
	var s := raw.to_lower()
	for prefix in ["mixamorig:", "def-", "mch-", "org-", "c_"]:
		if s.begins_with(prefix):
			s = s.substr(prefix.length())
	var re := RegEx.new()
	re.compile("(_\\d+|\\.\\d+)$")
	s = re.sub(s, "", true)
	return s


func _classify_bone(norm: String) -> String:
	if norm in ["hips", "pelvis", "root_master.x", "c_root.x"]:
		return "hips"
	if norm in ["spine", "spine1", "spine_01", "torso"]:
		return "spine"
	if norm in ["spine2", "spine_02", "spine_03", "chest"]:
		return "chest"
	if norm in ["head", "neck"]:
		return "head" if norm == "head" else ""
	if norm in ["leftarm", "upperarm_l", "upper_arm.l", "arma.l", "l_upperarm"]:
		return "upper_arm_l"
	if norm in ["rightarm", "upperarm_r", "upper_arm.r", "arma.r", "r_upperarm"]:
		return "upper_arm_r"
	if norm in ["leftforearm", "lowerarm_l", "forearm.l", "armb.l", "l_forearm"]:
		return "forearm_l"
	if norm in ["rightforearm", "lowerarm_r", "forearm.r", "armb.r", "r_forearm"]:
		return "forearm_r"
	if norm in ["leftupleg", "thigh_l", "thigh.l", "upleg_l", "thigh_fk.l"]:
		return "thigh_l"
	if norm in ["rightupleg", "thigh_r", "thigh.r", "upleg_r", "thigh_fk.r"]:
		return "thigh_r"
	if norm in ["leftleg", "calf_l", "shin_l", "shin.l", "leg.l", "leg_fk.l"]:
		return "shin_l"
	if norm in ["rightleg", "calf_r", "shin_r", "shin.r", "leg.r", "leg_fk.r"]:
		return "shin_r"
	return ""


func update_pose(delta: float, speed: float, state_name: String, walk_spd: float, run_spd: float, on_floor: bool) -> void:
	if _skel == null or _bones.is_empty():
		return
	_idle_t += delta
	var run_ratio := clampf(speed / maxf(run_spd, 1.0), 0.0, 1.2)
	var is_moving := speed > 0.35

	var spine_pitch := 0.0
	var chest_pitch := 0.0
	var hip_bob := 0.0
	var arm_l_pitch := 0.0
	var arm_r_pitch := 0.0
	var arm_drop := 1.05  # relax T-pose arms down toward body
	var forearm_l := 0.25
	var forearm_r := 0.25
	var thigh_l := 0.0
	var thigh_r := 0.0
	var shin_l := 0.0
	var shin_r := 0.0

	if state_name in ["FLYING", "DASHING", "SWIMMING"]:
		spine_pitch = 0.35
		chest_pitch = 0.2
		arm_drop = 0.85
		arm_l_pitch = -0.35
		arm_r_pitch = -0.35
		thigh_l = -0.25 + sin(_idle_t * 4.0) * 0.12
		thigh_r = -0.25 - sin(_idle_t * 4.0) * 0.12
		shin_l = 0.2
		shin_r = 0.2
	elif not on_floor or state_name == "JUMPING":
		spine_pitch = 0.14
		arm_drop = 0.55
		arm_l_pitch = 0.55
		arm_r_pitch = -0.35
		forearm_l = 0.65
		forearm_r = 0.65
		thigh_l = 0.65
		shin_l = 0.9
		thigh_r = -0.25
		shin_r = 0.35
	elif state_name == "CROUCHING":
		hip_bob = -0.25
		spine_pitch = 0.35
		thigh_l = 0.65
		thigh_r = 0.65
		shin_l = 0.85
		shin_r = 0.85
		arm_drop = 0.95
		forearm_l = 0.7
		forearm_r = 0.7
	elif is_moving:
		var freq := lerpf(7.5, 13.5, clampf((speed - walk_spd * 0.5) / maxf(run_spd, 1.0), 0.0, 1.0))
		_phase += delta * freq
		var swing := lerpf(0.45, 0.95, run_ratio)
		var s := sin(_phase)
		thigh_l = s * swing
		thigh_r = -s * swing
		shin_l = maxf(0.0, -cos(_phase)) * swing * 1.15
		shin_r = maxf(0.0, cos(_phase)) * swing * 1.15
		arm_l_pitch = -s * swing * 0.85
		arm_r_pitch = s * swing * 0.85
		forearm_l = lerpf(0.35, 0.85, run_ratio)
		forearm_r = lerpf(0.35, 0.85, run_ratio)
		spine_pitch = lerpf(0.06, 0.24, run_ratio)
		hip_bob = absf(cos(_phase)) * 0.04 * (1.0 + run_ratio)
	else:
		var breath := sin(_idle_t * 2.1) * 0.03
		spine_pitch = breath
		chest_pitch = breath * 0.8
		arm_l_pitch = breath * 0.5
		arm_r_pitch = -breath * 0.5
		forearm_l = 0.22
		forearm_r = 0.22

	_rot("spine", Vector3(spine_pitch, 0.0, 0.0))
	_rot("chest", Vector3(chest_pitch, 0.0, 0.0))
	_rot("upper_arm_l", Vector3(arm_l_pitch, 0.0, arm_drop))
	_rot("upper_arm_r", Vector3(arm_r_pitch, 0.0, -arm_drop))
	_rot("forearm_l", Vector3(forearm_l, 0.0, 0.0))
	_rot("forearm_r", Vector3(forearm_r, 0.0, 0.0))
	_rot("thigh_l", Vector3(thigh_l, 0.0, 0.0))
	_rot("thigh_r", Vector3(thigh_r, 0.0, 0.0))
	_rot("shin_l", Vector3(shin_l, 0.0, 0.0))
	_rot("shin_r", Vector3(shin_r, 0.0, 0.0))
	if _bones.has("hips"):
		var h: Dictionary = _bones["hips"]
		_skel.set_bone_pose_position(h["idx"], (h["rest_pos"] as Vector3) + Vector3(0.0, hip_bob, 0.0))


func _rot(slot: String, euler_rad: Vector3) -> void:
	if not _bones.has(slot):
		return
	var b: Dictionary = _bones[slot]
	var q := Quaternion.from_euler(euler_rad)
	_skel.set_bone_pose_rotation(b["idx"], (b["rest_rot"] as Quaternion) * q)
