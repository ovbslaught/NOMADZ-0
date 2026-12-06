extends SceneTree
# Headless regression check for the 2026-12-06 dedupe regression:
# commit d992b76 removed addons/PlayerCharacter/** from this worktree
# as "exact duplicates" (surviving copies live in a different project),
# but scene/nomadz_3d.tscn and scene/sketchpad.tscn load those scripts
# as the player's state machine. Without them the StateMachine node is
# a plain Node: player_3d.gd:1007 called _physics_process() on it every
# frame (58 SCRIPT ERRORs in a 120-frame main-scene boot) and Sol could
# not move. This check loads the sketchpad scene (one driven Sol body)
# and proves: every state node carries a real script and the state
# machine has a current state (IdleState) after ticking.
# Run: godot --headless --path . -s test/check_playercharacter_restore.gd
# Prints PLAYERCHARACTER_CHECK lines; quit code 0 = PASS, 1 = FAIL.

var _player: CharacterBody3D = null
var _frames := 0
var _start := Vector3.ZERO
var _fails: Array[String] = []

func _init() -> void:
	var packed := load("res://scene/sketchpad.tscn") as PackedScene
	if packed == null:
		print("PLAYERCHARACTER_CHECK result=FAIL reason=sketchpad_load")
		quit(1)
		return
	var scene := packed.instantiate()
	root.add_child(scene)
	_player = scene.get_node_or_null("Player") as CharacterBody3D
	if _player == null:
		print("PLAYERCHARACTER_CHECK result=FAIL reason=no_player")
		quit(1)
		return
	var sm := _player.get_node_or_null("StateMachine")
	if sm == null:
		_fails.append("Player has no StateMachine node")
	else:
		if sm.get_script() == null:
			_fails.append("StateMachine node has no script (plain Node)")
		for state_name in ["IdleState", "WalkState", "RunState",
				"JumpState", "InairState", "FlyState"]:
			var st := sm.get_node_or_null(state_name)
			if st == null:
				_fails.append("missing state node %s" % state_name)
			elif st.get_script() == null:
				_fails.append("state node %s has no script" % state_name)

func _process(_delta: float) -> bool:
	if _player == null:
		return true
	_frames += 1
	if _frames == 5:
		_start = _player.global_position
	if _frames >= 90:
		var sm := _player.get_node_or_null("StateMachine")
		var curr := ""
		if sm != null:
			curr = str(sm.get("curr_state_name"))
		if curr == "":
			_fails.append("state machine has no current state after 90 frames")
		var moved := _player.global_position.distance_to(_start)
		print("PLAYERCHARACTER_CHECK state=", curr,
			" moved=", snapped(moved, 0.01), " pos=", _player.global_position)
		if _fails.is_empty():
			print("PLAYERCHARACTER_CHECK result=PASS")
			quit(0)
		else:
			for f in _fails:
				print("PLAYERCHARACTER_CHECK FAIL: ", f)
			print("PLAYERCHARACTER_CHECK result=FAIL")
			quit(1)
		return true
	return false
