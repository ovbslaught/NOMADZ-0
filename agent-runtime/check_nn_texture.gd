extends SceneTree
# One-shot texture check: loads res://avatars/nn.png and prints its size.
# Run: Godot --headless --path <canon-worktree> --script res://agent-runtime/check_nn_texture.gd

func _init():
	var tex = load("res://avatars/nn.png")
	if tex == null:
		print("NN_TEXTURE_CHECK FAIL: load returned null")
	else:
		print("NN_TEXTURE_CHECK OK: size=%s" % tex.get_size())
	quit()
