extends Node3D
## Driver for the ASCII corruption-mask test scene.
##
## Scene: three box buildings in a row. A is fully corrupted (1.0),
## B is half corrupted (0.5), C stays clean. The camera slowly orbits so
## the mask camera has to keep following the main camera.
##
## At frame 30 the driver reads the mask texture back and samples it at
## each building's projected screen position:
##   A (1.0)  -> mask ~1.0   B (0.5) -> mask ~0.5   C (clean) -> mask ~0.0
## A failure prints MASK_CHECK FAIL and quits with exit code 1.
## At frame 240 it prints MASK_TEST DONE and quits with exit code 0.
##
## Note: reading the mask image back (ViewportTexture.get_image()) needs
## a real render. If the image is not readable in this run it prints
## MASK_CHECK SKIP instead of failing; the scene still has to run clean.

const CHECK_FRAME := 30
const QUIT_FRAME := 240
const ORBIT_SPEED := 0.05

var _frames := 0
var _angle := 0.0
var _checked := false
var _camera: Camera3D
var _mask: AsciiCorruptionMask
var _target := Vector3(0.0, 4.0, 0.0)


func _ready() -> void:
	_camera = $MainCamera
	_mask = $CorruptionMask
	# Register the buildings through the one-line API. The manager's
	# _ready already registered whatever the scene's NodePath lists hold;
	# corrupt() is idempotent, so this is a harmless backup.
	_mask.corrupt($BuildingA, 1.0)
	_mask.corrupt($BuildingB, 0.5)
	var overlay_mat := ($CanvasLayer / AsciiOverlay as ColorRect).material as ShaderMaterial
	if overlay_mat != null and not _mask.post_materials.has(overlay_mat):
		_mask.post_materials.append(overlay_mat)
		_mask.refresh()
	_update_camera(0.0)
	print("MASK_TEST start: A=1.0 B=0.5 C=clean, orbit %.2f rad/s" % ORBIT_SPEED)


func _process(delta: float) -> void:
	_frames += 1
	_angle += ORBIT_SPEED * delta
	_update_camera(_angle)
	if _frames == CHECK_FRAME and not _checked:
		_checked = true
		_run_mask_check()
	if _frames >= QUIT_FRAME:
		print("MASK_TEST DONE frames=%d" % _frames)
		get_tree().quit()


func _update_camera(angle: float) -> void:
	_camera.global_position = _target + Vector3(sin(angle) * 18.0, 2.0, cos(angle) * 18.0)
	_camera.look_at(_target, Vector3.UP)


func _run_mask_check() -> void:
	var tex: Texture2D = _mask.get_mask_texture()
	if tex == null:
		push_error("MASK_CHECK FAIL: mask texture is null")
		get_tree().quit(1)
		return
	var w := tex.get_width()
	var h := tex.get_height()
	print("MASK_CHECK texture=%dx%d proxies=%d" % [w, h, _mask.proxy_count()])
	if w <= 0 or h <= 0:
		push_error("MASK_CHECK FAIL: mask texture has no size")
		get_tree().quit(1)
		return
	var img := tex.get_image()
	if img == null or img.is_empty():
		print("MASK_CHECK SKIP: mask image not readable in this run")
		return
	var failed := false
	# name, node, expected min, expected max
	var cases := [
		["BuildingA", $BuildingA, 0.8, 1.01],
		["BuildingB", $BuildingB, 0.3, 0.7],
		["BuildingC", $BuildingC, 0.0, 0.1],
	]
	for c in cases:
		var node: MeshInstance3D = c[1]
		var v := _sample_world(img, node.global_position)
		var ok: bool = v >= c[2] and v <= c[3]
		print("MASK_CHECK %s sampled=%.2f expected %.2f..%.2f %s" % [c[0], v, c[2], c[3], "PASS" if ok else "FAIL"])
		if not ok:
			failed = true
	var corner := _sample_pixel(img, 10, 10)
	var corner_ok: bool = corner < 0.1
	print("MASK_CHECK background corner=%.2f expected <0.10 %s" % [corner, "PASS" if corner_ok else "FAIL"])
	if not corner_ok:
		failed = true
	var bright := _count_bright(img)
	print("MASK_CHECK bright pixels (stride 16) = %d" % bright)
	if bright < 10:
		print("MASK_CHECK FAIL: almost nothing rendered into the mask")
		failed = true
	if failed:
		push_error("MASK_CHECK FAIL: one or more mask samples out of range")
		get_tree().quit(1)
	else:
		print("MASK_CHECK ALL PASS")


## Sample the mask at a world position's screen projection. Tries both
## vertical orientations: viewport textures can come back Y-flipped
## depending on the renderer, so accept whichever matches.
func _sample_world(img: Image, world_pos: Vector3) -> float:
	var sp: Vector2 = _camera.unproject_position(world_pos)
	var x := clampi(int(sp.x), 0, img.get_width() - 1)
	var y := clampi(int(sp.y), 0, img.get_height() - 1)
	var a := img.get_pixel(x, y).r
	var b := img.get_pixel(x, img.get_height() - 1 - y).r
	return maxf(a, b)


func _sample_pixel(img: Image, x: int, y: int) -> float:
	x = clampi(x, 0, img.get_width() - 1)
	y = clampi(y, 0, img.get_height() - 1)
	return img.get_pixel(x, y).r


func _count_bright(img: Image) -> int:
	var count := 0
	var stride := 16
	for y in range(0, img.get_height(), stride):
		for x in range(0, img.get_width(), stride):
			if img.get_pixel(x, y).r > 0.5:
				count += 1
	return count
