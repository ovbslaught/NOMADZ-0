extends Node

signal scene_change_started(scene_path: String)
signal scene_change_finished(scene_path: String)
signal scene_change_failed(scene_path: String, error_code: Error)

var changing := false

func go_to(scene_path: String) -> void:
	if changing:
		push_warning("NOMADZ-0: Scene request ignored; a transition is already running.")
		return

	if not ResourceLoader.exists(scene_path):
		push_error("NOMADZ-0: Missing scene: " + scene_path)
		scene_change_failed.emit(scene_path, ERR_FILE_NOT_FOUND)
		return

	changing = true
	scene_change_started.emit(scene_path)
	await get_tree().process_frame

	var result := get_tree().change_scene_to_file(scene_path)
	if result != OK:
		push_error(
			"NOMADZ-0: Scene load failed: %s | error code: %d"
			% [scene_path, result]
		)
		scene_change_failed.emit(scene_path, result)
	else:
		scene_change_finished.emit(scene_path)

	changing = false
