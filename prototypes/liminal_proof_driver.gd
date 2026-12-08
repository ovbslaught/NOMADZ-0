## liminal_proof_driver.gd — headless proof for the liminal street prototype.
## Phases: 0 settle (60 frames, nodes present) -> 1 run (~4s, door opens,
## trees sway, counts match, sky is orange storm, grit live) -> PASS/FAIL.
## Any failure prints LIMINAL_PROOF RESULT FAIL <reason> and quits 1.
## All pass prints LIMINAL_PROOF RESULT PASS and quits 0.
extends Node3D

var _frame := 0
var _phase := 0
var _builder: LiminalStreetBuilder
var _door: LiminalDoor
var _sky_mat: ProceduralSkyMaterial
var _grit_rect: ColorRect


func _ready() -> void:
	_builder = get_node_or_null("Street") as LiminalStreetBuilder
	_door = get_node_or_null("POVHouse/DoorPivot") as LiminalDoor
	_grit_rect = get_node_or_null("RetroGrit/ColorRect") as ColorRect
	var env := get_node_or_null("WorldEnvironment") as WorldEnvironment
	if env != null and env.environment != null and env.environment.sky != null:
		_sky_mat = env.environment.sky.sky_material as ProceduralSkyMaterial


func _physics_process(_delta: float) -> void:
	_frame += 1
	match _phase:
		0:
			_phase_settle()
		1:
			_phase_run()


func _log(msg: String) -> void:
	print("LIMINAL_PROOF ", msg, " phase=", _phase, " frame=", _frame)


func _fail(reason: String) -> void:
	_log("FAIL " + reason)
	print("LIMINAL_PROOF RESULT FAIL " + reason)
	get_tree().quit(1)


func _pass() -> void:
	_log("RESULT PASS")
	print("LIMINAL_PROOF RESULT PASS")
	get_tree().quit(0)


func _phase_settle() -> void:
	if _frame < 60:
		return
	if _builder == null:
		_fail("settle: Street builder missing")
		return
	if _door == null:
		_fail("settle: DoorPivot missing or not a LiminalDoor")
		return
	if get_node_or_null("POVCamera") == null:
		_fail("settle: POVCamera missing")
		return
	if _sky_mat == null:
		_fail("settle: ProceduralSkyMaterial missing")
		return
	if _grit_rect == null or _grit_rect.material == null:
		_fail("settle: RetroGrit ColorRect/material missing")
		return
	_log("settled houses=" + str(_builder.house_count) +
		" trees=" + str(_builder.tree_count) +
		" mailboxes=" + str(_builder.mailbox_count) +
		" poles=" + str(_builder.pole_count) +
		" cars=" + str(_builder.car_count) +
		" clouds=" + str(_builder.cloud_count))
	_phase = 1


func _phase_run() -> void:
	# ~4 seconds in: the door has had time to swing open, trees to sway.
	if _frame < 300:
		return
	if _builder.house_count != 6:
		_fail("run: houses=" + str(_builder.house_count) + " expected 6")
		return
	if _builder.tree_count != 10:
		_fail("run: trees=" + str(_builder.tree_count) + " expected 10")
		return
	if _builder.mailbox_count != 6:
		_fail("run: mailboxes=" + str(_builder.mailbox_count) + " expected 6")
		return
	if _builder.pole_count != 8:
		_fail("run: poles=" + str(_builder.pole_count) + " expected 8")
		return
	if _builder.car_count != 3:
		_fail("run: cars=" + str(_builder.car_count) + " expected 3")
		return
	if _builder.cloud_count != 5:
		_fail("run: clouds=" + str(_builder.cloud_count) + " expected 5")
		return
	if not _door.opened or _door.rotation.y < 1.5:
		_fail("run: door did not open (opened=" + str(_door.opened) +
			" angle=" + str(snapped(_door.rotation.y, 0.01)) + ")")
		return
	var angles: Array = _builder.tree_canopy_angles()
	var swaying := 0
	for a in angles:
		if float(a) > 0.01:
			swaying += 1
	if swaying < 8:
		_fail("run: only " + str(swaying) + "/10 canopies swaying")
		return
	var horizon: Color = _sky_mat.sky_horizon_color
	if horizon.r < 0.8 or horizon.g > 0.5:
		_fail("run: sky horizon is not orange-red (got " + str(horizon) + ")")
		return
	var top: Color = _sky_mat.sky_top_color
	if top.r > 0.3 or top.g > 0.3:
		_fail("run: sky top is not dark storm (got " + str(top) + ")")
		return
	var mat := _grit_rect.material as ShaderMaterial
	if mat == null or mat.shader == null:
		_fail("run: RetroGrit shader missing")
		return
	_log("run_ok door_angle=" + str(snapped(_door.rotation.y, 0.01)) +
		" swaying=" + str(swaying) + "/10 horizon=" + str(horizon))
	_pass()
