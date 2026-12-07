extends SceneTree
# Headless proof for the 2026-12-07 Nomad3D fall recovery: player_3d.gd
# got out-of-world respawn on 2026-12-05, but nomad_3d.gd never did —
# and a nomad is a playable body after a tag-off swap, so one that fell
# off a greybox edge or through a terrain gap fell forever. Loads the
# city scene (16 roster nomads), takes the first nomad, then:
#   phase 1: drop it 10 m below spawn -> NO respawn (threshold is
#            40 m; ordinary falls must never trigger it)
#   phase 2: drop it 60 m below spawn -> respawn at spawn, velocity
#            near zero, fall_respawns == 1
#   phase 3: set swimming, drop it 60 m below spawn -> NO respawn
#            (buoyancy owns a swimming body's vertical)
# Run: godot --headless --path . -s test/check_nomad_fall_respawn.gd
# Prints NOMAD_FALL_CHECK lines; quit code 0 = PASS, 1 = FAIL.

var _nomad: CharacterBody3D = null
var _spawn := Vector3.ZERO
var _phase := 0
var _frames := 0
var _fails: Array[String] = []

func _init() -> void:
	var packed := load("res://scene/nomadz_3d.tscn") as PackedScene
	if packed == null:
		print("NOMAD_FALL_CHECK result=FAIL reason=city_load")
		quit(1)
		return
	var scene := packed.instantiate()
	root.add_child(scene)

func _process(_delta: float) -> bool:
	if _nomad == null:
		var nomads := get_nodes_in_group("nomads")
		if nomads.is_empty():
			_frames += 1
			if _frames > 300:
				print("NOMAD_FALL_CHECK result=FAIL reason=no_nomads")
				quit(1)
				return true
			return false
		_nomad = nomads[0] as CharacterBody3D
		_spawn = _nomad.global_position
		print("NOMAD_FALL_CHECK nomad=", _nomad.get("agent_name"),
			" spawn=", _spawn)
		_frames = 0
		return false
	_frames += 1
	match _phase:
		0:
			if _frames >= 5:
				_nomad.velocity = Vector3.ZERO
				_nomad.global_position = _spawn + Vector3(0, -10, 0)
				_phase = 1
				_frames = 0
		1:  # a 10 m drop is a normal fall: no respawn allowed
			if _frames >= 5:
				if int(_nomad.get("fall_respawns")) != 0:
					_fails.append("10 m drop wrongly triggered a respawn")
				_nomad.velocity = Vector3.ZERO
				_nomad.global_position = _spawn + Vector3(0, -60, 0)
				_phase = 2
				_frames = 0
		2:  # a 60 m drop is out of the world: respawn at spawn
			if _frames >= 5:
				if int(_nomad.get("fall_respawns")) != 1:
					_fails.append("60 m drop did not respawn (count=%s)"
						% str(_nomad.get("fall_respawns")))
				if _nomad.global_position.distance_to(_spawn) > 2.0:
					_fails.append("respawned nomad not at spawn: pos=%s spawn=%s"
						% [str(_nomad.global_position), str(_spawn)])
				if _nomad.velocity.length() > 5.0:
					_fails.append("respawned nomad kept fall velocity %s"
						% str(_nomad.velocity))
				# phase 3: swimming bodies are exempt
				_nomad.call("set_swimming", true)
				_nomad.velocity = Vector3.ZERO
				_nomad.global_position = _spawn + Vector3(0, -60, 0)
				_phase = 3
				_frames = 0
		3:
			if _frames >= 10:
				if int(_nomad.get("fall_respawns")) != 1:
					_fails.append("swimming nomad wrongly respawned (count=%s)"
						% str(_nomad.get("fall_respawns")))
				_nomad.call("set_swimming", false)
				print("NOMAD_FALL_CHECK respawns=", _nomad.get("fall_respawns"),
					" pos=", _nomad.global_position, " spawn=", _spawn)
				if _fails.is_empty():
					print("NOMAD_FALL_CHECK result=PASS")
					quit(0)
				else:
					for f in _fails:
						print("NOMAD_FALL_CHECK FAIL: ", f)
					print("NOMAD_FALL_CHECK result=FAIL")
					quit(1)
				return true
	return false
