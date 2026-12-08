extends Node3D
# Render probe: instances the sketchpad, puts a front camera on Sol,
# captures one still of the character in-scene. Test tooling only;
# it does not modify sketchpad.tscn or player_3d.gd.
# Run: xvfb-run -a godot --path . res://test/sol_render_probe.tscn --resolution 1280x720

const OUT_PATH := "/home/hatch/workspace/nomadz-0/sol-character/render_sol_best_controller_2026-11-30.png"

var _frames := 0
var _cam: Camera3D


func _ready() -> void:
	var sketchpad: PackedScene = load("res://scene/sketchpad.tscn")
	var sp: Node = sketchpad.instantiate()
	add_child(sp)
	var player: Node3D = sp.get_node("Player") as Node3D
	_cam = Camera3D.new()
	_cam.name = "RenderProbeCamera"
	_cam.position = Vector3(0.0, 1.35, 1.2)
	_cam.fov = 55.0
	add_child(_cam)
	if player:
		_cam.look_at(Vector3(0.0, 1.0, 4.0), Vector3.UP)
	_cam.current = true
	print("RENDER_PROBE ready player=", player != null, " cam_current=", _cam.current)


func _process(_delta: float) -> void:
	_frames += 1
	# Re-assert current: the sketchpad Player camera is current=true in its scene.
	if _frames == 2:
		_cam.current = true
	if _frames == 30:
		var img: Image = get_viewport().get_texture().get_image()
		var err: Error = img.save_png(OUT_PATH)
		print("RENDER_SAVED path=", OUT_PATH, " err=", err, " size=", img.get_width(), "x", img.get_height())
		get_tree().quit()
