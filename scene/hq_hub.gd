extends Node3D
# HQ HUB — central hub scene shell (2026-11-05). Avengers-style:
# pick operative, set loadout, adjust parameters, pick a scene, enter it.
# Shell only — no experiment scenes yet (Arcade Island / Ancient
# Civilization are designed, not built).
# Reads nomads_roster.json — the 16 currently spawned in the Kenney
# scene, a SLICE, not the total roster. Parameters live in HQState and
# travel via the HQBus autoload; entering the city writes them into
# scene/world_config.tres first, so world.gd reads the HQ values.
# run/main_scene stays nomadz_3d.tscn; HQ is reached from the city
# with the hq_return action (H key / joypad button 9, see hq_bus.gd).
# Autotest (NOMADZ_AUTOTEST=1): checks the panels, sets test values,
# verifies the round-trip, then enters the desert stub (HQ_STUB_RESULT
# printed there). With HQ_AUTOTEST_ENTER_CITY=1 it enters the city
# instead, and the city autotest takes over from there.

var state: HQState
var _roster: Array = []
var _autotest := false
var _enter_city := false
var _enter_ocean := false
var _enter_scene_id := ""
var _t := 0.0
var _phase := 0

var _op_select: OptionButton
var _op_role: Label
var _cb_cannon: CheckButton
var _cb_blade: CheckButton
var _cb_board: CheckButton
var _sky_btn: ColorPickerButton
var _ground_btn: ColorPickerButton
var _seed_spin: SpinBox
var _npc_spin: SpinBox
var _time_slider: HSlider
var _time_label: Label
var _scene_select: OptionButton
var _scene_status: Label
var _mission_select: OptionButton
var _mission_status: Label
var _status: Label
var _enter_btn: Button


func _ready() -> void:
	_autotest = OS.get_environment("NOMADZ_AUTOTEST") == "1"
	_enter_city = OS.get_environment("HQ_AUTOTEST_ENTER_CITY") == "1"
	_enter_ocean = OS.get_environment("HQ_AUTOTEST_ENTER_OCEAN") == "1"
	_enter_scene_id = OS.get_environment("HQ_AUTOTEST_ENTER_SCENE")
	state = HQBus.state
	if state == null:
		state = HQState.new()
	_load_roster()
	_build_ui()
	_apply_env()
	_refresh_from_state()
	print("HQ_HUB ready roster=", _roster.size(), " operative=", state.operative_name,
		" scene=", state.selected_scene, " seed=", state.world_seed)


func _process(delta: float) -> void:
	if not _autotest or _phase >= 99:
		return
	_t += delta
	if _phase == 0 and _t >= 0.3:
		_phase = 1
		_autotest_checks()
	elif _phase == 1 and _t >= 0.6:
		_phase = 99
		if _enter_scene_id != "":
			print("HQ_HUB_CHECK entering_scene id=", _enter_scene_id, " seed=", state.world_seed)
			HQBus.enter_scene(_enter_scene_id)
		elif _enter_ocean:
			print("HQ_HUB_CHECK entering_ocean seed=", state.world_seed, " sky=", state.sky_color)
			HQBus.enter_scene("ocean")
		elif _enter_city:
			print("HQ_HUB_CHECK entering_city seed=", state.world_seed, " sky=", state.sky_color)
			HQBus.enter_scene("city")
		else:
			print("HQ_HUB_CHECK entering_stub scene=desert")
			HQBus.enter_scene("desert")


func _load_roster() -> void:
	var file := FileAccess.open("res://scene/nomads_roster.json", FileAccess.READ)
	if file == null:
		print("HQ_HUB_CHECK roster_missing")
		return
	var data: Dictionary = JSON.parse_string(file.get_buffer(file.get_length()).get_string_from_utf8())
	file.close()
	_roster = data.get("agents", [])


func _add_label(parent: Control, node_name: String, text: String) -> Label:
	var l := Label.new()
	l.name = node_name
	l.text = text
	l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	parent.add_child(l)
	return l


func _add_check(parent: Control, node_name: String, text: String, pressed: bool) -> CheckButton:
	var c := CheckButton.new()
	c.name = node_name
	c.text = text
	c.button_pressed = pressed
	parent.add_child(c)
	return c


func _add_spin(parent: Control, node_name: String, min_v: float, max_v: float, value: float) -> SpinBox:
	var s := SpinBox.new()
	s.name = node_name
	s.min_value = min_v
	s.max_value = max_v
	s.step = 1.0
	s.value = value
	parent.add_child(s)
	return s


func _build_ui() -> void:
	var layer := CanvasLayer.new()
	layer.name = "HQ_UI"
	add_child(layer)
	var root := Control.new()
	root.name = "Root"
	root.set_anchors_preset(Control.PRESET_FULL_RECT)
	layer.add_child(root)
	var box := VBoxContainer.new()
	box.name = "Main"
	box.position = Vector2(16, 16)
	box.size = Vector2(460, 700)
	root.add_child(box)
	_add_label(box, "Title", "HQ HUB — NOMADZ-0")
	_add_label(box, "RosterNote", "Operative — 16 currently spawned in the Kenney scene (a slice, not the total roster)")
	_op_select = OptionButton.new()
	_op_select.name = "OperativeSelect"
	_op_select.item_selected.connect(_on_operative_selected)
	box.add_child(_op_select)
	_op_role = _add_label(box, "OperativeRole", "")
	_add_label(box, "LoadoutTitle", "LOADOUT")
	_cb_cannon = _add_check(box, "ArmCannon", "Arm cannon", state.loadout_arm_cannon)
	_cb_cannon.toggled.connect(_on_loadout_toggled)
	_cb_blade = _add_check(box, "ProtonBlade", "Proton blade", state.loadout_proton_blade)
	_cb_blade.toggled.connect(_on_loadout_toggled)
	_cb_board = _add_check(box, "Hoverboard", "Hoverboard", state.loadout_hoverboard)
	_cb_board.toggled.connect(_on_loadout_toggled)
	_add_label(box, "ParamsTitle", "PARAMETERS")
	_add_label(box, "SkyTitle", "Sky color")
	_sky_btn = ColorPickerButton.new()
	_sky_btn.name = "SkyColor"
	_sky_btn.color_changed.connect(_on_sky_changed)
	box.add_child(_sky_btn)
	_add_label(box, "GroundTitle", "Ground color")
	_ground_btn = ColorPickerButton.new()
	_ground_btn.name = "GroundColor"
	_ground_btn.color_changed.connect(_on_ground_changed)
	box.add_child(_ground_btn)
	_add_label(box, "SeedTitle", "World seed")
	_seed_spin = _add_spin(box, "Seed", 1, 999999, state.world_seed)
	_seed_spin.value_changed.connect(_on_seed_changed)
	_add_label(box, "NPCTitle", "Civilization NPC count")
	_npc_spin = _add_spin(box, "NPCCount", 0, 500, state.npc_count)
	_npc_spin.value_changed.connect(_on_npc_changed)
	_add_label(box, "TimeTitle", "Time of day (hours)")
	_time_slider = HSlider.new()
	_time_slider.name = "TimeOfDay"
	_time_slider.min_value = 0.0
	_time_slider.max_value = 24.0
	_time_slider.step = 0.5
	_time_slider.value = state.time_of_day
	_time_slider.value_changed.connect(_on_time_changed)
	box.add_child(_time_slider)
	_time_label = _add_label(box, "TimeLabel", "")
	_add_label(box, "SceneTitle", "SCENE — pick one, then ENTER")
	_scene_select = OptionButton.new()
	_scene_select.name = "SceneSelect"
	_scene_select.item_selected.connect(_on_scene_selected)
	box.add_child(_scene_select)
	_scene_status = _add_label(box, "SceneStatus", "")
	_add_label(box, "MissionTitle", "MISSION — pick a chain, then ENTER")
	_mission_select = OptionButton.new()
	_mission_select.name = "MissionSelect"
	_mission_select.item_selected.connect(_on_mission_selected)
	box.add_child(_mission_select)
	_mission_status = _add_label(box, "MissionStatus", "")
	_enter_btn = Button.new()
	_enter_btn.name = "EnterScene"
	_enter_btn.text = "ENTER SCENE"
	_enter_btn.pressed.connect(_on_enter_pressed)
	box.add_child(_enter_btn)
	_status = _add_label(box, "StatusLabel", "Ready.")


func _refresh_from_state() -> void:
	_op_select.clear()
	for agent in _roster:
		_op_select.add_item(str(agent.get("name", "Nomad")))
	var oi: int = clampi(state.operative_index, 0, maxi(_roster.size() - 1, 0))
	_op_select.select(oi)
	_update_role_label()
	_cb_cannon.button_pressed = state.loadout_arm_cannon
	_cb_blade.button_pressed = state.loadout_proton_blade
	_cb_board.button_pressed = state.loadout_hoverboard
	_sky_btn.color = state.sky_color
	_ground_btn.color = state.ground_color
	_seed_spin.value = state.world_seed
	_npc_spin.value = state.npc_count
	_time_slider.value = state.time_of_day
	_update_time_label()
	_scene_select.clear()
	for s in HQState.SCENES:
		_scene_select.add_item(str(s.get("name", s.get("id", ""))))
	_scene_select.select(state.scene_index(state.selected_scene))
	_update_scene_status()
	_refresh_mission_select()


func _refresh_mission_select() -> void:
	_mission_select.clear()
	_mission_select.add_item("— No mission —")
	for title in MissionSystem.chain_titles():
		_mission_select.add_item(title)
	_mission_select.select(_mission_index_for(state.active_mission))
	_update_mission_status()


func _mission_index_for(mission_id: String) -> int:
	if mission_id == "":
		return 0
	var chains := MissionSystem.load_chains()
	for i in chains.size():
		if str(chains[i].get("id", "")) == mission_id:
			return i + 1
	return 0


func _update_mission_status() -> void:
	if state.active_mission == "":
		_mission_status.text = "No mission selected."
		return
	var chain := MissionSystem.chain_by_id(state.active_mission)
	if chain.is_empty():
		_mission_status.text = "Unknown mission: " + state.active_mission
		return
	_mission_status.text = "Mission: " + str(chain.get("title", "")) \
		+ " — " + str(chain.get("branch", "")) \
		+ " — plays in " + str(chain.get("scene", "")) \
		+ " — step " + str(state.mission_step + 1) + "/" \
		+ str((chain.get("steps", []) as Array).size())


func _on_mission_selected(idx: int) -> void:
	var chains := MissionSystem.load_chains()
	if idx <= 0 or idx - 1 >= chains.size():
		state.active_mission = ""
		state.mission_step = 0
	else:
		state.active_mission = str(chains[idx - 1].get("id", ""))
		state.mission_step = 0
	_update_mission_status()
	_save("Mission: " + state.active_mission)


func _update_role_label() -> void:
	if _roster.is_empty():
		_op_role.text = "No roster loaded."
		return
	var agent: Dictionary = _roster[clampi(state.operative_index, 0, _roster.size() - 1)]
	_op_role.text = "Role: " + str(agent.get("role", "nomad")) + " — " + str(agent.get("faction", ""))


func _update_time_label() -> void:
	_time_label.text = "Time: " + str(snappedf(state.time_of_day, 0.5)) + "h"


func _update_scene_status() -> void:
	var entry := state.scene_entry(state.selected_scene)
	if entry.is_empty():
		_scene_status.text = "Unknown scene."
		return
	if bool(entry.get("built", false)):
		_scene_status.text = "Built scene — enter to play."
	else:
		_scene_status.text = "STUB — scene not built yet. Entering shows a placeholder with your parameters."


func _apply_env() -> void:
	var wenv := get_node_or_null("WorldEnvironment") as WorldEnvironment
	if wenv == null:
		wenv = WorldEnvironment.new()
		wenv.name = "WorldEnvironment"
		add_child(wenv)
	var env := Environment.new()
	env.background_mode = Environment.BG_COLOR
	env.background_color = state.sky_color
	env.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	env.ambient_light_color = state.sky_color.lightened(0.25)
	env.ambient_light_energy = 0.6
	wenv.environment = env
	var sun := get_node_or_null("Sun") as DirectionalLight3D
	if sun != null:
		sun.rotation = Vector3(deg_to_rad(-(state.time_of_day * 15.0) + 90.0), 0.0, 0.0)
	var floor_mesh := get_node_or_null("Floor/FloorMesh") as MeshInstance3D
	if floor_mesh != null and floor_mesh.mesh is BoxMesh:
		var mat := StandardMaterial3D.new()
		mat.albedo_color = state.ground_color
		mat.roughness = 0.9
		(floor_mesh.mesh as BoxMesh).material = mat


func _save(msg: String) -> void:
	state.save_to_user()
	_status.text = msg


func _on_operative_selected(idx: int) -> void:
	if idx < 0 or idx >= _roster.size():
		return
	state.operative_index = idx
	state.operative_name = str(_roster[idx].get("name", "Nomad"))
	state.operative_role = str(_roster[idx].get("role", "nomad"))
	_update_role_label()
	_save("Operative: " + state.operative_name)


func _on_loadout_toggled(_pressed: bool) -> void:
	state.loadout_arm_cannon = _cb_cannon.button_pressed
	state.loadout_proton_blade = _cb_blade.button_pressed
	state.loadout_hoverboard = _cb_board.button_pressed
	_save("Loadout saved.")


func _on_sky_changed(color: Color) -> void:
	state.sky_color = color
	_apply_env()
	_save("Sky color set.")


func _on_ground_changed(color: Color) -> void:
	state.ground_color = color
	_apply_env()
	_save("Ground color set.")


func _on_seed_changed(value: float) -> void:
	state.world_seed = int(value)
	_save("Seed: " + str(state.world_seed))


func _on_npc_changed(value: float) -> void:
	state.npc_count = int(value)
	_save("NPC count: " + str(state.npc_count))


func _on_time_changed(value: float) -> void:
	state.time_of_day = float(value)
	_update_time_label()
	_apply_env()
	_save("Time: " + str(snappedf(state.time_of_day, 0.5)) + "h")


func _on_scene_selected(idx: int) -> void:
	if idx < 0 or idx >= HQState.SCENES.size():
		return
	state.selected_scene = str(HQState.SCENES[idx].get("id", "city"))
	_update_scene_status()
	_save("Scene: " + state.selected_scene)


func _on_enter_pressed() -> void:
	print("HQ_HUB_CHECK entering scene=", state.selected_scene, " operative=", state.operative_name)
	HQBus.enter_scene(state.selected_scene)


func _autotest_checks() -> void:
	var panels_ok := _op_select != null and _scene_select != null and _sky_btn != null \
		and _ground_btn != null and _seed_spin != null and _npc_spin != null \
		and _time_slider != null and _enter_btn != null and _mission_select != null
	# Set test values through the same handlers a user drives.
	_op_select.select(3)
	_on_operative_selected(3)
	_cb_cannon.button_pressed = true
	_cb_blade.button_pressed = true
	_cb_board.button_pressed = true
	_on_loadout_toggled(true)
	_sky_btn.color = Color(0.1, 0.2, 0.3)
	_on_sky_changed(Color(0.1, 0.2, 0.3))
	_ground_btn.color = Color(0.4, 0.5, 0.6)
	_on_ground_changed(Color(0.4, 0.5, 0.6))
	_seed_spin.value = 4242
	_on_seed_changed(4242)
	_npc_spin.value = 10
	_on_npc_changed(10)
	_time_slider.value = 18.0
	_on_time_changed(18.0)
	var want_scene := "desert"
	if _enter_scene_id != "":
		want_scene = _enter_scene_id
	elif _enter_ocean:
		want_scene = "ocean"
	_scene_select.select(state.scene_index(want_scene))
	_on_scene_selected(state.scene_index(want_scene))
	# Mission selection (test-only env): pick a chain through the same
	# handler a user drives, then verify the state round-trips.
	var want_mission := OS.get_environment("HQ_AUTOTEST_MISSION")
	var mission_ok := true
	if want_mission != "":
		var mi := _mission_index_for(want_mission)
		_mission_select.select(mi)
		_on_mission_selected(mi)
		mission_ok = state.active_mission == want_mission \
			and state.mission_step == 0 and _mission_select.selected == mi
		print("HQ_HUB_CHECK mission selected=", state.active_mission,
			" idx=", mi, " ok=", mission_ok)
	# Round-trip: read the state AND the controls back.
	var rt_ok := _roster.size() == 16 and _op_select.item_count == 16 \
		and _scene_select.item_count == 11 and panels_ok \
		and state.operative_name == "Sol" and state.operative_index == 3 \
		and state.loadout_arm_cannon and state.loadout_proton_blade and state.loadout_hoverboard \
		and state.sky_color.is_equal_approx(Color(0.1, 0.2, 0.3)) \
		and state.ground_color.is_equal_approx(Color(0.4, 0.5, 0.6)) \
		and state.world_seed == 4242 and state.npc_count == 10 \
		and is_equal_approx(state.time_of_day, 18.0) \
		and state.selected_scene == want_scene \
		and _op_select.selected == 3 and int(_seed_spin.value) == 4242 \
		and int(_npc_spin.value) == 10 and is_equal_approx(_time_slider.value, 18.0) \
		and mission_ok
	print("HQ_HUB_CHECK roster=", _roster.size(), " operatives_in_picker=", _op_select.item_count,
		" scenes_in_picker=", _scene_select.item_count, " panels_ok=", panels_ok)
	print("HQ_HUB_CHECK roundtrip operative=", state.operative_name, " idx=", state.operative_index,
		" loadout=", state.loadout(), " sky=", state.sky_color, " ground=", state.ground_color,
		" seed=", state.world_seed, " npc=", state.npc_count, " time=", state.time_of_day,
		" scene=", state.selected_scene)
	print("HQ_HUB_RESULT ", "PASS" if rt_ok else "FAIL")
	if not rt_ok:
		_phase = 99
		get_tree().quit()
