class_name SketchfabDriver
extends Node
# Headless proof driver for the Sketchfab lane (2026-11-23).
# Waits for the link node to settle, then prints the verdict and
# quits: exit 0 only when all 4 licensed assets linked AND the voxel
# shader loaded. Any failure quits 1 with the reason.

var _frames := 0


func _process(_delta: float) -> void:
	_frames += 1
	if _frames < 3:
		return
	set_process(false)
	var link := get_parent().get_node_or_null("SketchfabLink") as SketchfabLink
	if link == null:
		print("SKETCHFAB_PROOF RESULT FAIL no SketchfabLink node")
		get_tree().quit(1)
		return
	var rep: Dictionary = link.report()
	print("SKETCHFAB_PROOF linked=", rep["linked"], " failed=", rep["failed"],
		" shader_ok=", rep["shader_ok"])
	for e in rep["entries"]:
		print("SKETCHFAB_PROOF entry name=", e["name"], " ok=", e["ok"],
			" aabb=", (e["aabb_size"] as Vector3).snapped(Vector3.ONE * 0.01),
			" surfaces=", e["surfaces"])
	if int(rep["linked"]) == 4 and int(rep["failed"]) == 0 and bool(rep["shader_ok"]):
		print("SKETCHFAB_PROOF RESULT PASS all 4 Sketchfab assets linked with voxel shader")
		get_tree().quit(0)
	else:
		print("SKETCHFAB_PROOF RESULT FAIL linked=", rep["linked"],
			" failed=", rep["failed"], " shader_ok=", rep["shader_ok"])
		get_tree().quit(1)
