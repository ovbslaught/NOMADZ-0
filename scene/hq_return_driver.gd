extends Node
# HQ_RETURN_DRIVER — headless proof for hq_return (H key / joypad 9).
# Additive test only; gameplay never touches it.
# Route: hub -> desert stub -> inject H -> expect hub
#        hub -> city       -> inject H -> expect hub
# Method A: Input.parse_input_event(InputEventKey KEY_H, pressed).
# Method B: Input.action_press("hq_return").
# Method C: Input.parse_input_event(InputEventAction hq_return, pressed).
# The InputMap wiring (H key bound to hq_return) is verified first in
# phase 0, so a B/C pass still proves the HQBus return path; the
# method used is printed honestly in every HQ_RETURN_CHECK line.
# Prints HQ_RETURN_CHECK lines + HQ_RETURN_RESULT PASS/FAIL, then
# quits with exit code 0 on pass, 1 on fail.

const HUB := "res://scene/hq_hub.tscn"
const STUB := "res://scene/hq_stub.tscn"
const CITY := "res://scene/nomadz_3d.tscn"

var _phase := 0
var _t := 0.0
var _total := 0.0
var _stub_ok := false
var _city_ok := false
var _stub_method := "none"
var _city_method := "none"
var _saw_just_pressed := false
var _frames := 0
var _jp_seen := 0
var _pr_seen := 0
var _diag_t := 0.0


func _cur() -> String:
	var cur := get_tree().current_scene
	return cur.scene_file_path if cur != null else ""


func _map_ok() -> bool:
	if not InputMap.has_action("hq_return"):
		return false
	for e in InputMap.action_get_events("hq_return"):
		if e is InputEventKey and (e as InputEventKey).keycode == KEY_H:
			return true
	return false


func _inject_a() -> void:
	var ev := InputEventKey.new()
	ev.keycode = KEY_H
	ev.pressed = true
	ev.echo = false
	Input.parse_input_event(ev)


func _inject_b() -> void:
	Input.action_press("hq_return")


func _inject_c() -> void:
	var ev := InputEventAction.new()
	ev.action = "hq_return"
	ev.pressed = true
	Input.parse_input_event(ev)


func _inject_d() -> void:
	var ev := InputEventKey.new()
	ev.keycode = KEY_H
	ev.pressed = true
	ev.echo = false
	get_viewport().push_input(ev)


func _release_all() -> void:
	# KEY FIX (run 3): the H action must be RELEASED between taps.
	# The driver held it pressed from the stub phase, so in the city
	# every new press was a no-op edge-wise: is_action_pressed was
	# true on all frames while is_action_just_pressed never fired.
	# A real key tap is press + release; the test must do the same.
	var ev := InputEventKey.new()
	ev.keycode = KEY_H
	ev.pressed = false
	ev.echo = false
	Input.parse_input_event(ev)
	Input.action_release("hq_return")


# Diagnostic sampler: called right after each injection. Records
# whether the injected press is visible to THIS node, and how many
# frames the window actually spans. Prints a 1 s summary.
func _sample_diag(method: String) -> void:
	_frames += 1
	if Input.is_action_just_pressed("hq_return"):
		_jp_seen += 1
	if Input.is_action_pressed("hq_return"):
		_pr_seen += 1
	if _diag_t >= 1.0:
		print("HQ_RETURN_DIAG method=", method, " frames=", _frames,
			" jp_seen=", _jp_seen, " pr_seen=", _pr_seen,
			" fps=", Engine.get_frames_per_second(),
			" hqbus_processing=", HQBus.is_processing(),
			" tree_paused=", get_tree().paused,
			" time_scale=", Engine.time_scale)
		_diag_t = 0.0
		_frames = 0
		_jp_seen = 0
		_pr_seen = 0


func _process(delta: float) -> void:
	_total += delta
	if _total > 150.0:
		print("HQ_RETURN_RESULT FAIL timeout_total_s=", _total)
		get_tree().quit(1)
		return
	_t += delta
	_diag_t += delta
	match _phase:
		0:
			if _cur() == HUB:
				var mok := _map_ok()
				print("HQ_RETURN_CHECK at_hub mapping_h_key=", mok,
					" action_exists=", InputMap.has_action("hq_return"))
				if not mok:
					print("HQ_RETURN_RESULT FAIL no_h_key_mapping")
					get_tree().quit(1)
					return
				_release_all()
				HQBus.enter_scene("desert")
				_phase = 1
				_t = 0.0
		1:
			if _cur() == STUB:
				print("HQ_RETURN_CHECK in_stub")
				_phase = 2
				_t = 0.0
		2:
			if _t >= 0.3:
				_release_all()
				_phase = 3
				_t = 0.0
		3:
			_inject_a()
			if Input.is_action_just_pressed("hq_return"):
				_saw_just_pressed = true
			if _cur() == HUB:
				_stub_ok = true
				_stub_method = "parse_input_event_key"
				print("HQ_RETURN_CHECK stub_returned method=parse_input_event_key saw_just_pressed=", _saw_just_pressed)
				_phase = 4
				_t = 0.0
			elif _t > 2.5:
				print("HQ_RETURN_CHECK stub_no_return method=parse_input_event_key saw_just_pressed=", _saw_just_pressed)
				_release_all()
				_phase = 13
				_t = 0.0
		13:
			_inject_b()
			if _cur() == HUB:
				_stub_ok = true
				_stub_method = "action_press"
				print("HQ_RETURN_CHECK stub_returned method=action_press")
				_phase = 4
				_t = 0.0
			elif _t > 2.5:
				print("HQ_RETURN_CHECK stub_no_return method=action_press")
				_release_all()
				_phase = 23
				_t = 0.0
		23:
			_inject_c()
			if _cur() == HUB:
				_stub_ok = true
				_stub_method = "input_event_action"
				print("HQ_RETURN_CHECK stub_returned method=input_event_action")
				_phase = 4
				_t = 0.0
			elif _t > 2.5:
				print("HQ_RETURN_CHECK stub_no_return method=input_event_action")
				_release_all()
				_phase = 4
				_t = 0.0
		4:
			print("HQ_RETURN_CHECK stub_phase done ok=", _stub_ok, " method=", _stub_method)
			_release_all()
			HQBus.enter_scene("city")
			_phase = 5
			_t = 0.0
		5:
			if _cur() == CITY:
				print("HQ_RETURN_CHECK in_city hqbus_processing=", HQBus.is_processing(),
					" hqbus_can_process=", HQBus.can_process(),
					" tree_paused=", get_tree().paused,
					" time_scale=", Engine.time_scale,
					" fps=", Engine.get_frames_per_second())
				_phase = 6
				_t = 0.0
			elif _t > 45.0:
				print("HQ_RETURN_CHECK city_never_loaded")
				_phase = 8
				_t = 0.0
		6:
			if _t >= 2.0:
				_release_all()
				_phase = 7
				_t = 0.0
				_diag_t = 0.0
		7:
			_inject_a()
			_sample_diag("parse_input_event_key")
			if _cur() == HUB:
				_city_ok = true
				_city_method = "parse_input_event_key"
				print("HQ_RETURN_CHECK city_returned method=parse_input_event_key")
				_phase = 8
				_t = 0.0
			elif _t > 3.0:
				print("HQ_RETURN_CHECK city_no_return method=parse_input_event_key")
				_release_all()
				_phase = 17
				_t = 0.0
				_diag_t = 0.0
		17:
			_inject_b()
			_sample_diag("action_press")
			if _cur() == HUB:
				_city_ok = true
				_city_method = "action_press"
				print("HQ_RETURN_CHECK city_returned method=action_press")
				_phase = 8
				_t = 0.0
			elif _t > 3.0:
				print("HQ_RETURN_CHECK city_no_return method=action_press")
				_release_all()
				_phase = 27
				_t = 0.0
				_diag_t = 0.0
		27:
			_inject_c()
			_sample_diag("input_event_action")
			if _cur() == HUB:
				_city_ok = true
				_city_method = "input_event_action"
				print("HQ_RETURN_CHECK city_returned method=input_event_action")
				_phase = 8
				_t = 0.0
			elif _t > 3.0:
				print("HQ_RETURN_CHECK city_no_return method=input_event_action")
				_release_all()
				_phase = 37
				_t = 0.0
				_diag_t = 0.0
		37:
			_inject_d()
			_sample_diag("viewport_push_input")
			if _cur() == HUB:
				_city_ok = true
				_city_method = "viewport_push_input"
				print("HQ_RETURN_CHECK city_returned method=viewport_push_input")
				_phase = 8
				_t = 0.0
			elif _t > 3.0:
				print("HQ_RETURN_CHECK city_no_return method=viewport_push_input")
				_phase = 8
				_t = 0.0
		8:
			var ok := _stub_ok and _city_ok
			print("HQ_RETURN_CHECK summary stub_ok=", _stub_ok, " stub_method=", _stub_method,
				" city_ok=", _city_ok, " city_method=", _city_method, " total_s=", _total)
			print("HQ_RETURN_RESULT ", "PASS" if ok else "FAIL")
			get_tree().quit(0 if ok else 1)
