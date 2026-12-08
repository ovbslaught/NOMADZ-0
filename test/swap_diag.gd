extends Node3D

# Swap diagnostic: prints Player's children + which node "Model" resolves
# to after each swap. Run: xvfb-run -a godot --path . res://test/swap_diag.tscn --resolution 1280x720

var _frames := 0
var _player: Node = null
var _swapper: Node = null
var _step := 0


func _ready() -> void:
	var sketchpad: PackedScene = load("res://scene/sketchpad.tscn")
	var sp: Node = sketchpad.instantiate()
	add_child(sp)
	_player = sp.get_node("Player")
	_swapper = sp.get_node("Player/ModelSwapper")
	_dump("initial")


func _dump(tag: String) -> void:
	var names: Array = []
	for c in _player.get_children():
		names.append(c.name)
	var model_node := _player.get_node_or_null("Model")
	print("SWAP_DIAG ", tag, " children=", names,
		" model_node_id=", model_node.get_instance_id() if model_node else -1,
		" player.model_id=", _player.model.get_instance_id() if _player.model else -1,
		" model_scale=", _player.model.scale if _player.model else Vector3.ZERO)


func _process(_delta: float) -> void:
	_frames += 1
	if _frames == 10 and _step == 0:
		_step = 1
		_swapper.swap_to("space_survivor")
		_dump("after swap to space_survivor")
	if _frames == 20 and _step == 1:
		_step = 2
		_dump("10 frames after space_survivor swap")
	if _frames == 30 and _step == 2:
		_step = 3
		_swapper.swap_to("tantalus_pilot_02")
		_dump("after swap to tantalus")
	if _frames == 40 and _step == 3:
		_step = 4
		_dump("10 frames after tantalus swap")
		print("SWAP_DIAG done")
		get_tree().quit()
