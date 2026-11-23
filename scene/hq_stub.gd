extends Node3D
# HQ STUB — placeholder scene for unbuilt scenes (deep space, low
# orbit, desert, deep underwater ocean). Shows the chosen scene id and
# the HQ parameters, and says plainly it is NOT built yet. It never
# fakes a playable scene. Return to HQ via the button or the hq_return
# action (H key / joypad button 9, see hq_bus.gd).
# Autotest (NOMADZ_AUTOTEST=1): verifies the HQ parameters survived
# the scene change and prints HQ_STUB_RESULT.

var _t := 0.0
var _reported := false


func _ready() -> void:
	var state: HQState = HQBus.state
	if state == null:
		state = HQState.new()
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
	# Placeholder ground + marker blocks, colored from HQ parameters.
	var floor_mat := StandardMaterial3D.new()
	floor_mat.albedo_color = state.ground_color
	floor_mat.roughness = 0.95
	var floor_mesh := MeshInstance3D.new()
	floor_mesh.name = "StubFloor"
	var plane := PlaneMesh.new()
	plane.size = Vector2(60, 60)
	plane.material = floor_mat
	floor_mesh.mesh = plane
	add_child(floor_mesh)
	for i in 3:
		var box := MeshInstance3D.new()
		box.name = "StubBlock" + str(i)
		var bm := BoxMesh.new()
		bm.size = Vector3(2, 2, 2)
		var bmat := StandardMaterial3D.new()
		bmat.albedo_color = Color(0.6, 0.2 + 0.2 * float(i), 0.2, 1.0)
		bm.material = bmat
		box.mesh = bm
		box.position = Vector3(-6.0 + float(i) * 6.0, 1.0, -8.0)
		add_child(box)
	var entry := state.scene_entry(state.selected_scene)
	var label := Label3D.new()
	label.name = "StubMarker"
	label.text = "SCENE NOT BUILT YET\n" + str(entry.get("name", state.selected_scene)) \
		+ "\nseed " + str(state.world_seed) + "  npc " + str(state.npc_count) \
		+ "  time " + str(state.time_of_day) + "h\nOperative: " + state.operative_name
	label.position = Vector3(0, 4, -6)
	add_child(label)
	var layer := CanvasLayer.new()
	layer.name = "StubUI"
	add_child(layer)
	var btn := Button.new()
	btn.name = "ReturnToHQ"
	btn.text = "RETURN TO HQ"
	btn.position = Vector2(16, 16)
	btn.pressed.connect(_on_return)
	layer.add_child(btn)
	print("HQ_STUB ready scene=", state.selected_scene, " seed=", state.world_seed,
		" operative=", state.operative_name)


func _process(delta: float) -> void:
	if OS.get_environment("NOMADZ_AUTOTEST") != "1" or _reported:
		return
	_t += delta
	if _t < 0.5:
		return
	_reported = true
	var state: HQState = HQBus.state
	var ok := state.selected_scene == "desert" and state.world_seed == 4242 \
		and state.sky_color.is_equal_approx(Color(0.1, 0.2, 0.3)) \
		and state.ground_color.is_equal_approx(Color(0.4, 0.5, 0.6)) \
		and state.operative_name == "Sol" and state.npc_count == 10 \
		and is_equal_approx(state.time_of_day, 18.0)
	print("HQ_STUB_CHECK scene=", state.selected_scene, " seed=", state.world_seed,
		" sky=", state.sky_color, " ground=", state.ground_color,
		" operative=", state.operative_name, " npc=", state.npc_count,
		" time=", state.time_of_day)
	print("HQ_STUB_RESULT ", "PASS" if ok else "FAIL")
	get_tree().quit()


func _on_return() -> void:
	HQBus.return_to_hq()
