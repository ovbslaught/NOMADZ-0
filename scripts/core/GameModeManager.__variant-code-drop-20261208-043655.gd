extends Node
class_name GameModeManager

signal mode_changed(previous_mode: StringName, new_mode: StringName)
signal scene_load_failed(scene_path: String)

const MODE_SCENES: Dictionary = {
	&"MAIN_MENU": "res://GameModeManager.tscn",
	&"SKETCHPAD": "res://SCENES/sketchpad.tscn",
	&"RL_ARENA": "res://rl/rl_arena.tscn",
	&"ARCADE_ISLAND": "res://SCENES/arcade_island.tscn",
	&"NORFOLK_CRASH": "res://SCENES/norfolk_crash.tscn",
}

var current_mode: StringName = &"MAIN_MENU"
var _active_scene: Node = null


func _ready() -> void:
	if DisplayServer.get_name() == "headless":
		print("[GameModeManager] Ready in headless mode.")


func switch_mode(target_mode: StringName) -> bool:
	if not MODE_SCENES.has(target_mode):
		push_warning("Unknown NOMADZ-0 mode: %s" % String(target_mode))
		return false
	var scene_path: String = MODE_SCENES[target_mode]
	if not ResourceLoader.exists(scene_path):
		scene_load_failed.emit(scene_path)
		push_warning("Scene not found for mode %s: %s" % [String(target_mode), scene_path])
		return false
	var packed: PackedScene = load(scene_path) as PackedScene
	if packed == null:
		scene_load_failed.emit(scene_path)
		return false
	if _active_scene != null and is_instance_valid(_active_scene):
		_active_scene.queue_free()
	_active_scene = packed.instantiate()
	add_child(_active_scene)
	var prev: StringName = current_mode
	current_mode = target_mode
	mode_changed.emit(prev, current_mode)
	return true


func get_available_modes() -> Array[StringName]:
	var modes: Array[StringName] = []
	for key in MODE_SCENES.keys():
		modes.append(key)
	return modes
