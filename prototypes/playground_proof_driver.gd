## playground_proof_driver.gd — headless proof driver for the
## playground hub prototype. Runs the whole bridge end to end:
##   0 settle (controller, spring, camera, shader, 4 kiosk triggers)
##   1 mode cycle L1/R1 through all 5 modes + camera preset lerp
##   2 ARCADE kiosk -> CORRIDOR_SHOOTER + threaded corridor load + swap
##   3 corridor spawner (spawns, drifts, recycles) + camera bank
##   4 highway riders (segments recycle, traffic moves)
##   5 flight sim (throttle moves the ship, pitch/roll stay clamped)
##   6 remaining kiosks (EMULATORS / SOLARUS / RETRO) mode + load + swap
##   7 retro grit shader (material live, params round-trip)
## Any failure prints PG_PROOF FAIL <reason> and quits 1. All pass
## prints PG_PROOF RESULT PASS and quits 0.
extends Node3D

const WAIT_LOAD_FRAMES := 1800

var player: NomadzModeController
var switcher: HubPortalSwitcher
var grit_rect: ColorRect

var _phase := 0
var _phase_t := 0.0
var _frame := 0
var _wait := 0
var _start_pos := Vector3.ZERO
var _fail_reason := ""


func _ready() -> void:
	player = get_node_or_null("Player") as NomadzModeController
	switcher = get_node_or_null("HubSwitcher") as HubPortalSwitcher
	grit_rect = get_node_or_null("RetroGrit/ColorRect") as ColorRect
	_start_pos = player.global_position if player != null else Vector3.ZERO


func _physics_process(_delta: float) -> void:
	_frame += 1
	match _phase:
		0:
			_phase_settle()
		1:
			_phase_modes()
		2:
			_phase_arcade()
		3:
			_phase_corridor()
		4:
			_phase_highway()
		5:
			_phase_flight()
		6:
			_phase_kiosks()
		7:
			_phase_shader()


func _log(msg: String) -> void:
	print("PG_PROOF ", msg, " phase=", _phase, " frame=", _frame,
		" mode=", player.mode_name() if player != null else "?",
		" pos=", str(player.global_position) if player != null else "?")


func _fail(reason: String) -> void:
	_fail_reason = reason
	_log("FAIL " + reason)
	print("PG_PROOF RESULT FAIL " + reason)
	get_tree().quit(1)


func _pass() -> void:
	_log("RESULT PASS")
	print("PG_PROOF RESULT PASS")
	get_tree().quit(0)


func _enter(phase: int) -> void:
	_phase = phase
	_phase_t = 0.0
	_wait = 0
	_log("phase_enter phase=" + str(phase))


# --- phase 0: settle -------------------------------------------------------

func _phase_settle() -> void:
	if _frame < 60:
		return
	if player == null:
		_fail("settle: Player node missing or not a NomadzModeController")
		return
	if player.spring == null or player.cam == null:
		_fail("settle: SpringArm3D/Camera3D missing")
		return
	if player.current_mode != NomadzModeController.GameMode.FREE_ROAM_3D:
		_fail("settle: start mode is not FREE_ROAM_3D")
		return
	if grit_rect == null or grit_rect.material == null:
		_fail("settle: RetroGrit ColorRect/material missing")
		return
	var kiosks := switcher.list_kiosks() if switcher != null else []
	if kiosks.size() != 4:
		_fail("settle: expected 4 kiosks, got " + str(kiosks.size()))
		return
	for k in kiosks:
		var area := switcher.kiosk_trigger(k)
		if area == null:
			_fail("settle: no trigger Area3D for kiosk " + k)
			return
		if area.collision_mask != 8:
			_fail("settle: kiosk " + k + " trigger mask != 8 (hero only)")
			return
		if not area.is_connected("body_entered", Callable(switcher, "_on_kiosk_body_entered")):
			_fail("settle: kiosk " + k + " trigger has no body_entered connection")
			return
	_log("settled kiosks=" + str(kiosks) + " spring=" +
		str(snapped(player.spring.spring_length, 0.01)) + " fov=" +
		str(snapped(player.cam.fov, 0.1)))
	_enter(1)


# --- phase 1: mode cycling -------------------------------------------------

var _cycle_step := 0
var _cycle_wait := 0
var _cycle_pressed := false

func _phase_modes() -> void:
	# Walk FREE_ROAM -> CORRIDOR -> SIDE_SCROLL -> ISOMETRIC -> FLIGHT
	# -> FREE_ROAM using the real mode_next action (R1 / E).
	var expected := [
		NomadzModeController.GameMode.CORRIDOR_SHOOTER,
		NomadzModeController.GameMode.SIDE_SCROLL_25D,
		NomadzModeController.GameMode.ISOMETRIC,
		NomadzModeController.GameMode.FLIGHT_SIM,
		NomadzModeController.GameMode.FREE_ROAM_3D,
	]
	if _cycle_step >= expected.size():
		_enter(2)
		return
	if not _cycle_pressed:
		Input.action_press("mode_next")
		_cycle_pressed = true
		_cycle_wait = 0
		return
	_cycle_wait += 1
	if _cycle_wait == 2:
		Input.action_release("mode_next")
	if _cycle_wait < 8:
		return
	_cycle_pressed = false
	var want: int = expected[_cycle_step]
	if player.current_mode != want:
		_fail("mode cycle: step " + str(_cycle_step) + " expected " +
			player.mode_name(want) + " got " + player.mode_name())
		return
	# Let the camera lerp settle, then check the preset landed.
	if _cycle_wait < 70:
		return
	var preset: Dictionary = NomadzModeController.PRESETS[want]
	if absf(player.spring.spring_length - float(preset["length"])) > 0.5:
		_fail("mode cycle: spring length " +
			str(snapped(player.spring.spring_length, 0.01)) +
			" != preset " + str(preset["length"]) + " for " + player.mode_name(want))
		return
	if absf(player.cam.fov - float(preset["fov"])) > 1.5:
		_fail("mode cycle: fov " + str(snapped(player.cam.fov, 0.1)) +
			" != preset " + str(preset["fov"]) + " for " + player.mode_name(want))
		return
	_log("mode_ok " + player.mode_name(want) + " spring=" +
		str(snapped(player.spring.spring_length, 0.01)) + " fov=" +
		str(snapped(player.cam.fov, 0.1)))
	_cycle_step += 1
	_cycle_wait = 0


# --- phase 2: ARCADE kiosk -> corridor load + swap --------------------------

var _arcade_requested := false

func _phase_arcade() -> void:
	if not _arcade_requested:
		var res := switcher.enter_kiosk("ARCADE")
		_log("kiosk ARCADE: " + res)
		_arcade_requested = true
		_wait = 0
		return
	_wait += 1
	if player.current_mode != NomadzModeController.GameMode.CORRIDOR_SHOOTER:
		_fail("arcade kiosk: mode is not CORRIDOR_SHOOTER")
		return
	var status := switcher.load_status()
	if status == ResourceLoader.THREAD_LOAD_FAILED:
		_fail("arcade kiosk: threaded load FAILED for space_corridor")
		return
	if status != ResourceLoader.THREAD_LOAD_LOADED:
		if _wait > WAIT_LOAD_FRAMES:
			_fail("arcade kiosk: threaded load timed out (status " + str(status) + ")")
		return
	# The switcher swaps the level in its _process once LOADED; give it
	# a few frames, then verify the live level is the corridor.
	if _wait < 10:
		return
	var lvl := switcher.active_level
	if lvl == null:
		_fail("arcade kiosk: load LOADED but no active level swapped in")
		return
	if not (lvl is SpaceCorridor):
		_fail("arcade kiosk: active level is not SpaceCorridor, got " + lvl.name)
		return
	_log("portal_ok ARCADE mode=CORRIDOR_SHOOTER level=" + lvl.name)
	_enter(3)


# --- phase 3: corridor spawner + camera bank -------------------------------

var _bank_checked := false

func _phase_corridor() -> void:
	var corridor := switcher.active_level as SpaceCorridor
	if corridor == null:
		_fail("corridor: active level lost (not a SpaceCorridor)")
		return
	if not _bank_checked:
		# Strafe right and watch the camera bank (spring roll < 0).
		Input.action_press("move_right")
		_wait += 1
		if _wait >= 40:
			Input.action_release("move_right")
			if player.spring.rotation.z > -0.05:
				_fail("corridor: camera did not bank on strafe (roll " +
					str(snapped(player.spring.rotation.z, 0.01)) + ")")
				return
			_log("bank_ok roll=" + str(snapped(player.spring.rotation.z, 0.01)))
			_bank_checked = true
			_wait = 0
		return
	_wait += 1
	if _wait < 600:
		return
	if corridor.spawned_total < 15:
		_fail("corridor: spawned_total=" + str(corridor.spawned_total) + " expected >= 15")
		return
	if corridor.obstacle_count() <= 0:
		_fail("corridor: no live obstacles after 10s")
		return
	if corridor.recycled_total < 1:
		_fail("corridor: recycled_total=0, obstacles never recycled")
		return
	_log("corridor_ok spawned=" + str(corridor.spawned_total) + " live=" +
		str(corridor.obstacle_count()) + " recycled=" + str(corridor.recycled_total))
	_enter(4)


# --- phase 4: highway riders ------------------------------------------------

var _highway: HighwayRiders
var _highway_started := false

func _phase_highway() -> void:
	if not _highway_started:
		var packed := load("res://prototypes/levels/highway_riders.tscn") as PackedScene
		if packed == null:
			_fail("highway: could not load highway_riders.tscn")
			return
		_highway = packed.instantiate() as HighwayRiders
		add_child(_highway)
		_highway_started = true
		_wait = 0
		_log("highway started")
		return
	_wait += 1
	if _wait < 600:
		return
	if _highway.segment_count() != 8:
		_fail("highway: segment_count=" + str(_highway.segment_count()) + " expected 8")
		return
	if _highway.segments_recycled < 1:
		_fail("highway: segments never recycled")
		return
	if _highway.cars_spawned < 8:
		_fail("highway: cars_spawned=" + str(_highway.cars_spawned) + " expected >= 8")
		return
	if _highway.car_count() <= 0:
		_fail("highway: no live cars after 10s")
		return
	_log("highway_ok segments_recycled=" + str(_highway.segments_recycled) +
		" cars_spawned=" + str(_highway.cars_spawned) + " cars_live=" +
		str(_highway.car_count()))
	_enter(5)


# --- phase 5: flight sim -----------------------------------------------------

var _flight_started := false
var _flight_pos0 := Vector3.ZERO

func _phase_flight() -> void:
	if not _flight_started:
		player.set_mode(NomadzModeController.GameMode.FLIGHT_SIM)
		# Point the ship forward (-Z) and reset position for a clean run.
		player.rotation = Vector3.ZERO
		player.global_position = Vector3(0, 4, 0)
		player.velocity = Vector3.ZERO
		_flight_pos0 = player.global_position
		Input.action_press("flight_throttle")
		_flight_started = true
		_wait = 0
		return
	_wait += 1
	if _wait < 120:
		return
	Input.action_release("flight_throttle")
	var moved: float = _flight_pos0.distance_to(player.global_position)
	if moved < 5.0:
		_fail("flight: ship moved only " + str(snapped(moved, 0.01)) + "m at full throttle")
		return
	if player.global_position.z > _flight_pos0.z - 5.0:
		_fail("flight: ship did not move forward (-Z), z=" +
			str(snapped(player.global_position.z, 0.01)))
		return
	if absf(player.rotation.x) > 0.95 or absf(player.rotation.z) > 1.15:
		_fail("flight: rotation not clamped (pitch " +
			str(snapped(player.rotation.x, 0.01)) + " roll " +
			str(snapped(player.rotation.z, 0.01)) + ")")
		return
	_log("flight_ok moved=" + str(snapped(moved, 0.01)) + "m pitch=" +
		str(snapped(player.rotation.x, 0.01)) + " roll=" +
		str(snapped(player.rotation.z, 0.01)))
	_enter(6)


# --- phase 6: remaining kiosks ------------------------------------------------

var _kiosk_queue := ["EMULATORS", "SOLARUS", "RETRO"]
var _kiosk_idx := 0
var _kiosk_requested := false
var _kiosk_want_mode := 0

func _phase_kiosks() -> void:
	if _kiosk_idx >= _kiosk_queue.size():
		_enter(7)
		return
	var kiosk: String = _kiosk_queue[_kiosk_idx]
	if not _kiosk_requested:
		_kiosk_want_mode = switcher.kiosk_mode(kiosk)
		var res := switcher.enter_kiosk(kiosk)
		_log("kiosk " + kiosk + ": " + res)
		_kiosk_requested = true
		_wait = 0
		return
	_wait += 1
	if player.current_mode != _kiosk_want_mode:
		_fail("kiosk " + kiosk + ": mode is " + player.mode_name() +
			" expected " + player.mode_name(_kiosk_want_mode))
		return
	var status := switcher.load_status()
	if status == ResourceLoader.THREAD_LOAD_FAILED:
		_fail("kiosk " + kiosk + ": threaded load FAILED for " + switcher.kiosk_level(kiosk))
		return
	if status != ResourceLoader.THREAD_LOAD_LOADED:
		if _wait > WAIT_LOAD_FRAMES:
			_fail("kiosk " + kiosk + ": threaded load timed out (status " + str(status) + ")")
		return
	if _wait < 10:
		return
	var lvl := switcher.active_level
	if lvl == null:
		_fail("kiosk " + kiosk + ": load LOADED but no active level swapped in")
		return
	_log("portal_ok " + kiosk + " mode=" + player.mode_name(_kiosk_want_mode) +
		" level=" + lvl.name)
	_kiosk_idx += 1
	_kiosk_requested = false
	_wait = 0


# --- phase 7: retro grit shader ------------------------------------------------

func _phase_shader() -> void:
	var mat := grit_rect.material as ShaderMaterial
	if mat == null or mat.shader == null:
		_fail("shader: RetroGrit material/shader missing")
		return
	mat.set_shader_parameter("pixel_size", 6.0)
	var v: float = mat.get_shader_parameter("pixel_size")
	if absf(v - 6.0) > 0.001:
		_fail("shader: pixel_size param did not round-trip (got " + str(v) + ")")
		return
	var q: float = mat.get_shader_parameter("quant_levels")
	if absf(q - 16.0) > 0.001:
		_fail("shader: quant_levels is " + str(q) + ", expected 16")
		return
	_log("shader_ok pixel_size=6.0 quant_levels=16.0 amber + scanlines live")
	_pass()
