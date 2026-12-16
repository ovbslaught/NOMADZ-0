extends Node

## SceneManager Autoload Singleton (Godot 4)
## Inspired by Bacon and Games: Single-line threaded loading, Zelda slide & screen transitions.

signal transition_started(transition_name: StringName)
signal midpoint_reached()
signal transition_completed(new_scene_path: String)
signal load_failed(scene_path: String, error_code: Error)

const SCREEN_SIZE := Vector2(256.0, 176.0) # Classic Zelda internal render resolution
const LOADING_SCREEN_SCENE := "res://scenes/ui/LoadingScreen.tscn"

var current_handoff_data: LevelDataHandoff = null
var current_transition: int = 0
var is_transitioning: bool = false

var _loading_screen_instance: Node = null
var _threaded_target_path: String = ""
var _load_timer: Timer = null

func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	_setup_poll_timer()

func _setup_poll_timer() -> void:
	_load_timer = Timer.new()
	_load_timer.wait_time = 0.05
	_load_timer.one_shot = false
	_load_timer.timeout.connect(_poll_threaded_load)
	add_child(_load_timer)

## Main API: Single-line call to load any level with handoff data and transition
func load_level(scene_path: String, handoff: LevelDataHandoff = null, transition_type: int = 0) -> void:
	if is_transitioning:
		push_warning("SceneManager: Transition already in progress.")
		return

	if not ResourceLoader.exists(scene_path):
		push_error("SceneManager: Scene file not found: " + scene_path)
		load_failed.emit(scene_path, ERR_FILE_NOT_FOUND)
		return

	is_transitioning = true
	current_handoff_data = handoff
	current_transition = transition_type
	_threaded_target_path = scene_path

	if transition_type == 0: # ZELDA_SLIDE
		_execute_zelda_slide_load(scene_path, handoff)
	else:
		_execute_standard_transition_load(scene_path, transition_type)

## Zelda Sliding Screen Transition
func _execute_zelda_slide_load(target_path: String, handoff: LevelDataHandoff) -> void:
	transition_started.emit(&"ZELDA_SLIDE")
	
	# Background asynchronous load
	var err := ResourceLoader.load_threaded_request(target_path)
	if err != OK:
		push_error("SceneManager: Threaded load request failed.")
		is_transitioning = false
		return
	
	# Wait until resource finishes loading
	while ResourceLoader.load_threaded_get_status(target_path) == ResourceLoader.THREAD_LOAD_IN_PROGRESS:
		await get_tree().process_frame

	var packed_scene: PackedScene = ResourceLoader.load_threaded_get(target_path) as PackedScene
	if not packed_scene:
		push_error("SceneManager: Failed to cast loaded scene.")
		is_transitioning = false
		return

	var old_scene := get_tree().current_scene
	var new_scene := packed_scene.instantiate()

	# Directional offset vector for sliding
	var slide_dir := handoff.entry_direction if handoff else Vector2.RIGHT
	var offset := slide_dir * SCREEN_SIZE

	# Position new scene just off screen
	if new_scene is Node2D:
		(new_scene as Node2D).position = offset

	get_tree().root.add_child(new_scene)

	# Tween old scene out and new scene in
	var tween := create_tween()
	tween.set_parallel(true)
	tween.set_trans(Tween.TRANS_QUAD)
	tween.set_ease(Tween.EASE_IN_OUT)

	if old_scene is Node2D:
		tween.tween_property(old_scene, "position", -offset, 0.45)
	if new_scene is Node2D:
		tween.tween_property(new_scene, "position", Vector2.ZERO, 0.45)

	await tween.finished

	# Complete transition
	get_tree().current_scene = new_scene
	if is_instance_valid(old_scene):
		old_scene.queue_free()

	_position_player_at_target_door(new_scene, handoff)
	is_transitioning = false
	transition_completed.emit(target_path)

## Standard Fading / Wiping Transition
func _execute_standard_transition_load(target_path: String, transition_type: int) -> void:
	transition_started.emit(&"STANDARD_TRANSITION")
	
	# Instantiate loading screen overlay
	if ResourceLoader.exists(LOADING_SCREEN_SCENE):
		var ls_scene: PackedScene = load(LOADING_SCREEN_SCENE)
		_loading_screen_instance = ls_scene.instantiate()
		get_tree().root.add_child(_loading_screen_instance)
		if _loading_screen_instance.has_method("start_transition"):
			_loading_screen_instance.start_transition(transition_type)
			await _loading_screen_instance.midpoint_reached
	else:
		# Fallback delay if no screen asset
		await get_tree().create_timer(0.2).timeout

	# Start background threaded loading
	ResourceLoader.load_threaded_request(target_path)
	_load_timer.start()

func _poll_threaded_load() -> void:
	var progress_arr: Array = []
	var status := ResourceLoader.load_threaded_get_status(_threaded_target_path, progress_arr)

	match status:
		ResourceLoader.THREAD_LOAD_IN_PROGRESS:
			if _loading_screen_instance and _loading_screen_instance.has_method("update_progress"):
				_loading_screen_instance.update_progress(progress_arr[0] if progress_arr.size() > 0 else 0.0)
		ResourceLoader.THREAD_LOAD_LOADED:
			_load_timer.stop()
			_on_threaded_load_completed()
		ResourceLoader.THREAD_LOAD_FAILED, ResourceLoader.THREAD_LOAD_INVALID_RESOURCE:
			_load_timer.stop()
			push_error("SceneManager: Threaded load failed for " + _threaded_target_path)
			is_transitioning = false
			if _loading_screen_instance:
				_loading_screen_instance.queue_free()

func _on_threaded_load_completed() -> void:
	var packed: PackedScene = ResourceLoader.load_threaded_get(_threaded_target_path) as PackedScene
	var old_scene := get_tree().current_scene
	var new_scene := packed.instantiate()

	get_tree().root.add_child(new_scene)
	get_tree().current_scene = new_scene

	if is_instance_valid(old_scene):
		old_scene.queue_free()

	_position_player_at_target_door(new_scene, current_handoff_data)

	if _loading_screen_instance and _loading_screen_instance.has_method("finish_transition"):
		_loading_screen_instance.finish_transition()
		await _loading_screen_instance.transition_finished
		_loading_screen_instance.queue_free()
		_loading_screen_instance = null

	is_transitioning = false
	transition_completed.emit(_threaded_target_path)

func _position_player_at_target_door(scene: Node, handoff: LevelDataHandoff) -> void:
	if not handoff or handoff.target_door_name == &"":
		return

	var door_node := scene.find_child(str(handoff.target_door_name), true, false)
	var player_node := scene.find_child("Player", true, false)
	if not player_node:
		player_node = scene.find_child("Hero", true, false)

	if door_node and player_node and door_node is Node2D and player_node is Node2D:
		var target_pos: Vector2 = (door_node as Node2D).global_position + (handoff.entry_direction * handoff.spawn_offset)
		(player_node as Node2D).global_position = target_pos
		if player_node.has_method("set_facing"):
			player_node.set_facing(handoff.entry_facing)
