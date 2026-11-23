extends Node
# HQBus autoload: carries HQState between scenes and owns the
# return-to-HQ path. Registered in project.godot [autoload].
# Return action: H key (keyboard fallback) / joypad button 9.
# It only fires outside the HQ hub itself, so it never bounces
# the player out of HQ. No canon scene file is touched by it.

var state: HQState


func _ready() -> void:
	state = HQState.load_from_user()
	_register_return_action()


func _register_return_action() -> void:
	if not InputMap.has_action("hq_return"):
		InputMap.add_action("hq_return")
	var has_key := false
	var has_btn := false
	for e in InputMap.action_get_events("hq_return"):
		if e is InputEventKey and (e as InputEventKey).keycode == KEY_H:
			has_key = true
		if e is InputEventJoypadButton and (e as InputEventJoypadButton).button_index == 9:
			has_btn = true
	if not has_key:
		var key := InputEventKey.new()
		key.keycode = KEY_H
		InputMap.action_add_event("hq_return", key)
	if not has_btn:
		var btn := InputEventJoypadButton.new()
		btn.button_index = 9
		InputMap.action_add_event("hq_return", btn)


func _process(_delta: float) -> void:
	if Input.is_action_just_pressed("hq_return"):
		var cur := get_tree().current_scene
		if cur != null and cur.scene_file_path != "res://scene/hq_hub.tscn":
			print("HQ_BUS return_to_hq from=", cur.scene_file_path)
			return_to_hq()


func enter_scene(scene_id: String) -> void:
	if state == null:
		state = HQState.new()
	state.selected_scene = scene_id
	state.save_to_user()
	var entry := state.scene_entry(scene_id)
	if entry.is_empty():
		print("HQ_BUS enter_scene unknown id=", scene_id)
		return
	if bool(entry.get("built", false)):
		state.apply_to_world_config()
	print("HQ_BUS enter_scene id=", scene_id, " built=", entry.get("built", false),
		" scene=", entry.get("scene", ""))
	get_tree().change_scene_to_file(str(entry.get("scene", "")))


func return_to_hq() -> void:
	get_tree().change_scene_to_file("res://scene/hq_hub.tscn")
