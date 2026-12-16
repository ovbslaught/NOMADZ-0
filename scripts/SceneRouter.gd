# res://autoload/SceneRouter.gd
## Global Scene Router & Non-blocking Transition Coordinator for NOMADZ-0
## Statically typed GDScript 2.0 adhering to Godot 4.x paradigms
# class_name SceneRouterNode removed 20261212-0147: byte-identical duplicate of res://autoloads/ (canonical autoload); global class lives there.
extends Node

signal scene_change_started(scene_path: String)
signal scene_change_finished(scene_path: String)
signal scene_change_failed(scene_path: String, error_code: Error)

var is_transitioning: bool = false
var current_scene_path: String = "res://scenes/GameModeManager.tscn"

func _ready() -> void:
	name = "SceneRouter"
	process_mode = Node.PROCESS_MODE_ALWAYS
	print("[SceneRouter] Initialized. Current route: %s" % current_scene_path)

func go_to(scene_path: String) -> void:
	if is_transitioning:
		push_warning("[SceneRouter] Transition already active. Request ignored: %s" % scene_path)
		return
	
	if not ResourceLoader.exists(scene_path):
		push_error("[SceneRouter] Scene resource does not exist: %s" % scene_path)
		scene_change_failed.emit(scene_path, ERR_FILE_NOT_FOUND)
		return
	
	is_transitioning = true
	scene_change_started.emit(scene_path)
	await get_tree().process_frame
	
	var err: Error = get_tree().change_scene_to_file(scene_path)
	if err != OK:
		push_error("[SceneRouter] Failed to load scene: %s (Error code: %d)" % [scene_path, err])
		scene_change_failed.emit(scene_path, err)
		is_transitioning = false
		return
	
	current_scene_path = scene_path
	print("[SceneRouter] Successfully transitioned to: %s" % scene_path)
	scene_change_finished.emit(scene_path)
	is_transitioning = false

func reload_current() -> void:
	if current_scene_path.is_empty():
		get_tree().reload_current_scene()
	else:
		go_to(current_scene_path)
