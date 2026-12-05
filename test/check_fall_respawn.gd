extends SceneTree
# Headless proof for the 2026-12-05 fall-recovery fix: player_3d.gd
# had no out-of-world recovery, so a body that fell off a greybox edge
# or through a terrain gap fell forever and soft-locked the session.
# Loads the sketchpad scene (one driven Sol body), then:
#   phase 1: drop the body 10 m below spawn -> NO respawn (threshold
#            is 40 m; ordinary jumps/falls must never trigger it)
#   phase 2: drop the body 60 m below spawn -> respawn at spawn,
#            velocity zeroed, fall_respawns == 1
#   phase 3: flip gravity (Uridium), throw the body 60 m ABOVE spawn
#            (its fall direction while flipped) -> respawn at spawn
#            with gravity reset to normal, fall_respawns == 2
# Run: godot --headless --path . -s test/check_fall_respawn.gd
# Prints FALL_RESPAWN_CHECK lines; quit code 0 = PASS, 1 = FAIL.

var _player: CharacterBody3D = null
var _spawn := Vector3.ZERO
var _phase := 0
var _frames := 0
var _fails: Array[String] = []

func _init() -> void:
	var packed := load("res://scene/sketchpad.tscn") as PackedScene
	if packed == null:
		print("FALL_RESPAWN_CHECK result=FAIL reason=sketchpad_load")
		quit(1)
		return
	var scene := packed.instantiate()
	root.add_child(scene)
	_player = scene.get_node_or_null("Player") as CharacterBody3D
	if _player == null:
		print("FALL_RESPAWN_CHECK result=FAIL reason=no_player")
		quit(1)

func _process(_delta: float) -> bool:
	if _player == null:
		return true
	_frames += 1
	match _phase:
		0:  # let _ready() record the spawn, then start phase 1
			if _frames >= 5:
				_spawn = _player.global_position
				print("FALL_RESPAWN_CHECK spawn=", _spawn)
				_player.velocity = Vector3.ZERO
				_player.global_position = _spawn + Vector3(0, -10, 0)
				_phase = 1
				_frames = 0
		1:  # a 10 m drop is a normal fall: no respawn allowed
			if _frames >= 5:
				if int(_player.get("fall_respawns")) != 0:
					_fails.append("10 m drop wrongly triggered a respawn")
				_player.velocity = Vector3.ZERO
				_player.global_position = _spawn + Vector3(0, -60, 0)
				_phase = 2
				_frames = 0
		2:  # a 60 m drop is out of the world: respawn at spawn
			if _frames >= 5:
				if int(_player.get("fall_respawns")) != 1:
					_fails.append("60 m drop did not respawn (count=%s)"
						% str(_player.get("fall_respawns")))
				if _player.global_position.distance_to(_spawn) > 2.0:
					_fails.append("respawned body not at spawn: pos=%s spawn=%s"
						% [str(_player.global_position), str(_spawn)])
				# Checked a few frames after the respawn, so gravity
				# has re-applied a small fall speed (~0.4 m/s). A body
				# that kept its 60 m fall speed would read ~55 m/s.
				if _player.velocity.length() > 5.0:
					_fails.append("respawned body kept fall velocity %s"
						% str(_player.velocity))
				# phase 3: flipped gravity falls toward the sky
				_player.call("toggle_uridium_flip")
				_player.velocity = Vector3.ZERO
				_player.global_position = _spawn + Vector3(0, 60, 0)
				_phase = 3
				_frames = 0
		3:
			if _frames >= 5:
				if int(_player.get("fall_respawns")) != 2:
					_fails.append("flipped 60 m sky-fall did not respawn (count=%s)"
						% str(_player.get("fall_respawns")))
				if bool(_player.get("uridium_inverted")):
					_fails.append("respawn left gravity flipped")
				if _player.global_position.distance_to(_spawn) > 2.0:
					_fails.append("flipped respawn not at spawn: pos=%s"
						% str(_player.global_position))
				print("FALL_RESPAWN_CHECK respawns=", _player.get("fall_respawns"),
					" pos=", _player.global_position, " spawn=", _spawn)
				if _fails.is_empty():
					print("FALL_RESPAWN_CHECK result=PASS")
					quit(0)
				else:
					for f in _fails:
						print("FALL_RESPAWN_CHECK FAIL: ", f)
					print("FALL_RESPAWN_CHECK result=FAIL")
					quit(1)
				return true
	return false
