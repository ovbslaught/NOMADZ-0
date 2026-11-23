extends Node
# Test setup (R3-J2): writes a test NPC count into HQState and persists
# it to user://hq_state.tres, so the test scene can prove it reads the
# persisted count on entry. Value from env CIV_NPC_TEST_COUNT
# (default 7). Additive test file only — never used by the game itself.

func _ready() -> void:
	var raw := OS.get_environment("CIV_NPC_TEST_COUNT")
	var count := 7
	if raw != "":
		count = int(raw)
	count = maxi(0, count)
	var state := HQState.load_from_user()
	state.npc_count = count
	state.save_to_user()
	print("CIV_NPC_SETUP count=", count, " saved_to=", HQState.USER_PATH)
	call_deferred("_finish")


func _finish() -> void:
	get_tree().quit(0)
