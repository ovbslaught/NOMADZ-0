extends Node3D
class_name SceneBase
# SCENE BASE (2026-11-07, BUILD IT run) — the ocean pattern, extracted.
# Every built scene after the city/ocean extends this: environment from
# HQ state, marker + RETURN TO HQ button, TagOffSwap operatives, and
# the autotest state machine (structure -> encounter -> tag-off ->
# report). Subclasses implement _build_world() and _structure_checks()
# and override _scene_tag(), _default_encounter(), _default_third(),
# _spawn_positions(), _marker_text(). No new assets: primitives +
# shaders + Kenney models already in the project, same as the ocean.
# Return to HQ via the button or the hq_return action (H / button 9).
# Autotest (NOMADZ_AUTOTEST=1): prints <TAG>_CHECK lines and
# <TAG>_RESULT PASS/FAIL, then quits.

const ENCOUNTER_TRAVEL_T := 1.5
const SWAP_T := 3.0
const REPORT_T := 6.0

var _tag: TagOffSwap
var _autotest := false
var _t := 0.0
var _state: HQState = null
var _operative_name := "Sol"
var _encounter_name := "Zerah"
var _third_name := "Kaela"
var _checked := false
var _structure_ok := false
var _encounter_started := false
var _encounter_ok := false
var _swap_started := false
var _swap_ok := false
var _swap_pos := Vector3.ZERO
var _before := ""
var _after := ""
var _old_ai := false
var _reported := false


func _scene_tag() -> String:
	return "SCENE"


func _scene_id() -> String:
	return ""


func _default_encounter() -> String:
	return "Zerah"


func _default_third() -> String:
	return "Kaela"


func _spawn_positions() -> Array:
	return [Vector3(0, 0.05, 2), Vector3(4, 0.05, 12), Vector3(-4, 0.05, 8)]


func _marker_text() -> String:
	return _scene_tag() + "\nFirst encounter: " + _encounter_name \
		+ "\nWalk up to meet them, then tag off (G / right-stick click)"


func _ready() -> void:
	_autotest = OS.get_environment("NOMADZ_AUTOTEST") == "1"
	_state = HQBus.state
	if _state == null:
		_state = HQState.new()
	_operative_name = _state.operative_name
	_encounter_name = _default_encounter()
	_third_name = _default_third()
	if _encounter_name == _operative_name:
		_encounter_name = _third_name
	_build_environment()
	_build_world()
	_build_marker()
	_spawn_operatives()
	_activate_mission()
	print(_scene_tag(), " ready operative=", _operative_name,
		" encounter=", _encounter_name, " seed=", _state.world_seed)


func _build_environment() -> void:
	var wenv := get_node_or_null("WorldEnvironment") as WorldEnvironment
	if wenv == null:
		wenv = WorldEnvironment.new()
		wenv.name = "WorldEnvironment"
		add_child(wenv)
	var env := Environment.new()
	env.background_mode = Environment.BG_COLOR
	env.background_color = _sky_color()
	env.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	env.ambient_light_color = _sky_color().lightened(0.25)
	env.ambient_light_energy = 0.6
	wenv.environment = env
	var sun := get_node_or_null("Sun") as DirectionalLight3D
	if sun == null:
		sun = DirectionalLight3D.new()
		sun.name = "Sun"
		add_child(sun)
	sun.rotation = Vector3(deg_to_rad(-(_state.time_of_day * 15.0) + 90.0), 0.0, 0.0)
	sun.light_energy = _sun_energy()
	sun.shadow_enabled = false


func _sky_color() -> Color:
	return _state.sky_color


func _sun_energy() -> float:
	return 1.0


func _mat(color: Color, roughness: float = 0.9) -> StandardMaterial3D:
	var m := StandardMaterial3D.new()
	m.albedo_color = color
	m.roughness = roughness
	return m


func _glow_mat(color: Color) -> StandardMaterial3D:
	var m := StandardMaterial3D.new()
	m.albedo_color = color
	m.emission_enabled = true
	m.emission = color
	m.emission_energy_multiplier = 2.0
	m.roughness = 0.4
	return m


func _floor(size: Vector2, color: Color, floor_name: String = "Floor") -> StaticBody3D:
	var body := StaticBody3D.new()
	body.name = floor_name
	add_child(body)
	var mesh_inst := MeshInstance3D.new()
	mesh_inst.name = floor_name + "Mesh"
	var plane := PlaneMesh.new()
	plane.size = size
	plane.material = _mat(color, 0.95)
	mesh_inst.mesh = plane
	body.add_child(mesh_inst)
	var col := CollisionShape3D.new()
	col.name = floor_name + "Shape"
	var box := BoxShape3D.new()
	box.size = Vector3(size.x, 1, size.y)
	col.shape = box
	col.position.y = -0.5
	body.add_child(col)
	return body


func _box(parent: Node, box_name: String, size: Vector3, pos: Vector3,
		mat: Material) -> MeshInstance3D:
	var mesh_inst := MeshInstance3D.new()
	mesh_inst.name = box_name
	var bm := BoxMesh.new()
	bm.size = size
	bm.material = mat
	mesh_inst.mesh = bm
	mesh_inst.position = pos
	parent.add_child(mesh_inst)
	return mesh_inst


func _sphere(parent: Node, sphere_name: String, radius: float, pos: Vector3,
		mat: Material) -> MeshInstance3D:
	var mesh_inst := MeshInstance3D.new()
	mesh_inst.name = sphere_name
	var sm := SphereMesh.new()
	sm.radius = radius
	sm.height = radius * 2.0
	sm.material = mat
	mesh_inst.mesh = sm
	mesh_inst.position = pos
	parent.add_child(mesh_inst)
	return mesh_inst


func _cylinder(parent: Node, cyl_name: String, top_r: float, bottom_r: float,
		height: float, pos: Vector3, mat: Material) -> MeshInstance3D:
	var mesh_inst := MeshInstance3D.new()
	mesh_inst.name = cyl_name
	var cm := CylinderMesh.new()
	cm.top_radius = top_r
	cm.bottom_radius = bottom_r
	cm.height = height
	cm.material = mat
	mesh_inst.mesh = cm
	mesh_inst.position = pos
	parent.add_child(mesh_inst)
	return mesh_inst


func _build_marker() -> void:
	var label := Label3D.new()
	label.name = "SceneMarker"
	label.text = _marker_text()
	label.position = Vector3(0, 4, -6)
	add_child(label)
	var layer := CanvasLayer.new()
	layer.name = "SceneUI"
	add_child(layer)
	var btn := Button.new()
	btn.name = "ReturnToHQ"
	btn.text = "RETURN TO HQ"
	btn.position = Vector2(16, 16)
	btn.pressed.connect(_on_return)
	layer.add_child(btn)


func _spawn_operatives() -> void:
	_tag = TagOffSwap.new()
	_tag.name = "TagOffSwap"
	add_child(_tag)
	var names: Array = [_operative_name, _encounter_name, _third_name]
	# Squad starts at 1: only the HQ operative. The other two stand
	# in the world unmet until the player walks up to them.
	_tag.spawn_nomads(_spawn_positions(), names, [_operative_name])
	_tag.set_controlled_name(_operative_name)


func _activate_mission() -> void:
	# Test-only env: a standalone scene run can carry a mission the
	# same way the HQ hub does (HQ writes it to user://hq_state.tres).
	var test_mission := OS.get_environment("NOMADZ_AUTOTEST_MISSION")
	if test_mission != "":
		_state.active_mission = test_mission
		_state.mission_step = 0
	if _scene_id() == "":
		return
	MissionSystem.activate_for_scene(_tag, _state, _scene_id())


func _on_return() -> void:
	HQBus.return_to_hq()


# --- Subclass hooks: override in each scene. -----------------------
func _build_world() -> void:
	pass


func _structure_checks() -> bool:
	return false


# Common structure checks every scene shares: the controlled body is
# the HQ operative standing on the floor, 3 nomads spawned, the
# encounter target present and not yet taggable. Scenes add their own
# node checks on top and print them with their tag.
func _common_checks() -> bool:
	var ctrl := _tag.controlled_body
	var ctrl_ok := ctrl != null and _tag.body_name(ctrl) == _operative_name \
		and bool(ctrl.call("is_on_floor"))
	var target := _tag.nomad_by_name(_encounter_name)
	var target_present := target != null
	var target_untaggable := target != null and not _tag.is_taggable(target)
	var ok := ctrl_ok and _tag.nomads.size() == 3 and target_present \
		and target_untaggable
	print(_scene_tag(), "_CHECK controlled=", _tag.body_name(ctrl),
		" on_floor=", ctrl_ok, " nomads=", _tag.nomads.size(),
		" encounter_target=", _encounter_name, " present=", target_present,
		" untaggable_yet=", target_untaggable)
	return ok


func _process(delta: float) -> void:
	_t += delta
	_scene_tick(delta)
	if not _autotest or _reported:
		return
	if not _checked and _t >= 0.5:
		_checked = true
		_structure_ok = _structure_checks()
	if _checked and not _encounter_started and _t >= ENCOUNTER_TRAVEL_T:
		_encounter_started = true
		var target := _tag.nomad_by_name(_encounter_name) as Node3D
		var ctrl := _tag.controlled_body
		if target != null and ctrl != null:
			ctrl.global_position = target.global_position + Vector3(2.0, 0.0, 0.0)
	if _encounter_started and not _encounter_ok:
		var target := _tag.nomad_by_name(_encounter_name)
		if target != null and _tag.is_taggable(target):
			_encounter_ok = true
			print(_scene_tag(), "_CHECK encounter met=", _encounter_name,
				" squad=", _tag.squad.size())
	if _encounter_ok and not _swap_started and _t >= SWAP_T:
		_swap_started = true
		_before = _tag.body_name(_tag.controlled_body)
		var target := _tag.nomad_by_name(_encounter_name) as Node3D
		var ctrl := _tag.controlled_body
		if target != null and ctrl != null:
			target.global_position = ctrl.global_position + Vector3(2.0, 0.0, 0.0)
			Input.action_press("tag_off")
	if _swap_started and not _swap_ok and _tag.last_swap_ok:
		_swap_ok = true
		_after = _tag.body_name(_tag.controlled_body)
		_swap_pos = _tag.controlled_body.global_position
		var old_body := _tag.nomad_by_name(_before)
		_old_ai = old_body != null and not bool(old_body.get("player_controlled")) \
			and bool(old_body.get("ai_enabled"))
		Input.action_release("tag_off")
		print(_scene_tag(), "_CHECK tag_off before=", _before, " after=", _after,
			" swap_ok=", _swap_ok, " old_body_ai=", _old_ai)
	if _t >= REPORT_T:
		_reported = true
		_report()


# Per-frame scene animation hook (boat bob, beacon pulse, ...).
func _scene_tick(_delta: float) -> void:
	pass


func _report() -> void:
	var ctrl := _tag.controlled_body
	var moved := 0.0
	if ctrl != null:
		moved = Vector2(ctrl.global_position.x - _swap_pos.x,
			ctrl.global_position.z - _swap_pos.z).length()
	var ok := _structure_ok and _encounter_ok and _swap_ok \
		and _before == _operative_name and _after == _encounter_name \
		and _old_ai and moved > 0.5
	print(_scene_tag(), "_CHECK moved_after_tagoff=", snapped(moved, 0.1),
		" controlled_now=", _tag.body_name(ctrl))
	print(_scene_tag(), "_RESULT ", "PASS" if ok else "FAIL")
	get_tree().quit()
