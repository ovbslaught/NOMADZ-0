extends Node3D

# Model-swap render probe: loads the real sketchpad, swaps through every
# swappable registry entry, captures one still per model. Proof photos
# only — the deliverable is the swap system in the scene itself.
# Run: xvfb-run -a godot --path . res://test/model_swap_render_probe.tscn --resolution 1280x720

const OUT_DIR := "/home/hatch/workspace/nomadz-0/sol-character/"

var _frames := 0
var _cam: Camera3D
var _swapper: Node = null
var _ids: Array = []
var _at := -1
var _wait_until := 0


func _ready() -> void:
	var sketchpad: PackedScene = load("res://scene/sketchpad.tscn")
	var sp: Node = sketchpad.instantiate()
	add_child(sp)
	_swapper = sp.get_node("Player/ModelSwapper")
	_ids = _swapper._swappable_ids() if _swapper else []
	_cam = Camera3D.new()
	_cam.name = "RenderProbeCamera"
	_cam.position = Vector3(0.0, 1.35, 1.2)
	_cam.fov = 55.0
	add_child(_cam)
	_cam.look_at(Vector3(0.0, 1.0, 4.0), Vector3.UP)
	_cam.current = true
	_wait_until = 30
	print("SWAP_RENDER_PROBE ready ids=", _ids)


func _process(_delta: float) -> void:
	_frames += 1
	if _frames == 2:
		_cam.current = true
	if _frames < _wait_until:
		return
	# Shoot the model that is currently up, then swap to the next one.
	# (The last model gets shot here too — the done check runs only
	# after its photo, not instead of it.)
	if _at >= 0:
		var shot_id: String = _ids[_at]
		var path := OUT_DIR + "render_drive_rig_" + shot_id + "_2026-11-30.png"
		var img: Image = get_viewport().get_texture().get_image()
		var err: Error = img.save_png(path)
		print("RENDER_SAVED id=", shot_id, " path=", path,
			" err=", err, " size=", img.get_width(), "x", img.get_height())
	if _at + 1 >= _ids.size():
		print("SWAP_RENDER_PROBE done shots=", _ids.size())
		get_tree().quit()
		return
	_at += 1
	var next_id: String = _ids[_at]
	var ok: bool = _swapper.swap_to(next_id)
	print("SWAP_RENDER_PROBE swapped to=", next_id, " ok=", ok)
	_wait_until = _frames + 30
