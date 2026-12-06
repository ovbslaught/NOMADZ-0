extends Node3D
# NOMADZ-0 sim-game proof driver (2026-11-23). Plays the sim headless
# and proves it is a game, not a backdrop: the clock advances and the
# sun moves, a real mission launches/runs/completes and pays out, the
# player walks and Uridium-flips in the open world, crew energy drains
# and restores, NPC operatives patrol, and the linked assets are all
# real. Prints SIM_PROOF markers; quits 0 on PASS, 1 on FAIL.

@onready var director: SimDirector = $SimDirector
@onready var player: CharacterBody3D = $Player
@onready var anim: CopebusterAnim = $Player/CopebusterAnim

var _phase := 0
var _frame := 0
var _phase_t := 0.0
var _phase_start := Vector3.ZERO
var _sub := 0
var _flip_frames := 0
var _done := false
var _walk_dist := 0.0
var _walk_back_dist := 0.0
var _max_thigh := 0.0
var _roll_at_flip := 0.0
var _sun0 := 0.0
var _hour0 := 0.0
var _supplies_after_launch := 0.0
var _energy_after_mission := 0.0
var _npc_start: Dictionary = {}


func _ready() -> void:
	print("SIM_PROOF boot snapshot=", director.snapshot())
	_phase_start = player.global_position


func _log(tag: String) -> void:
	print("SIM_PROOF ", tag, " phase=", _phase, " frame=", _frame,
		" clock=", director.clock.clock_text(),
		" sun=", snapped(director.clock.sun_factor(), 0.01),
		" y=", snapped(player.global_position.y, 0.01),
		" inverted=", player.uridium_inverted,
		" on_floor=", player.is_on_floor())


func _fail(reason: String) -> void:
	if _done:
		return
	_done = true
	_log("FAIL " + reason)
	print("SIM_PROOF RESULT FAIL ", reason)
	get_tree().quit(1)


func _pass() -> void:
	if _done:
		return
	_done = true
	_log("PASS")
	print("SIM_PROOF RESULT PASS walk=", snapped(_walk_dist, 0.01),
		" walk_back=", snapped(_walk_back_dist, 0.01),
		" max_thigh_rad=", snapped(_max_thigh, 0.01),
		" roll_at_flip=", snapped(_roll_at_flip, 0.01),
		" snapshot=", director.snapshot())
	get_tree().quit(0)


func _enter(n: int) -> void:
	_phase = n
	_phase_t = 0.0
	_sub = 0
	_flip_frames = 0
	_phase_start = player.global_position
	_log("phase_enter")
	match n:
		1: # Advance 6 sim-hours: dawn -> noon.
			_sun0 = director.clock.sun_factor()
			_hour0 = director.clock.hour()
			director.fast_forward(360.0)
		2: # Launch the Signal Leak Hunts with Commander Spiff.
			var ok := director.missions.start("prime-signal-hunts",
				"Commander Spiff", director.crew, director.res)
			if not ok:
				_fail("mission launch failed")
				return
			_supplies_after_launch = director.res.supplies
			director.fast_forward(200.0)
		4: # A full day passes: upkeep fires, Spiff rests and regens.
			director.fast_forward(1080.0)


func _horiz_dist(a: Vector3, b: Vector3) -> float:
	return Vector2(a.x - b.x, a.z - b.z).length()


func _npc_positions() -> Dictionary:
	var out := {}
	for n in get_tree().get_nodes_in_group("nomads"):
		out[n.agent_name] = (n as Node3D).global_position
	return out


func _physics_process(delta: float) -> void:
	if _done:
		return
	_frame += 1
	_phase_t += delta
	if _frame > 3600:
		_fail("timeout frame=3600")
		return
	# Track the procedural walk swing while the player walks.
	if _phase == 3 and _sub == 0:
		var st := anim.debug_state()
		_max_thigh = maxf(_max_thigh, absf(float(st.get("thigh_l_rad", 0.0))))
	match _phase:
		0: # Settle on the DEM terrain, record the NPC start spots.
			if _frame >= 60:
				if not player.is_on_floor():
					_fail("settle: not on floor y=" + str(player.global_position.y))
					return
				_npc_start = _npc_positions()
				_log("settled npcs=" + str(_npc_start.keys()))
				_enter(1)
		1: # Clock check: 6 sim-hours passed, sun rose.
			var h := director.clock.hour()
			if h - _hour0 < 5.5:
				_fail("clock: advanced only " + str(h - _hour0) + "h")
				return
			if director.clock.sun_factor() < 0.8:
				_fail("sun: factor still low at noon")
				return
			if _sun0 > 0.05:
				_fail("sun: was not dawn at 06:00")
				return
			_log("clock_ok hour=" + str(snapped(h, 0.1)) +
				" sun=" + str(snapped(director.clock.sun_factor(), 0.01)))
			_enter(2)
		2: # Mission check: done, paid, operative home.
			var m := director.missions.get_mission("prime-signal-hunts")
			if m.get("state", "") != "done":
				_fail("mission: state=" + str(m.get("state", "?")) +
					" progress=" + str(m.get("progress", -1.0)))
				return
			if director.res.get_res("signal") < 30.0 or director.res.salvage < 10.0:
				_fail("mission: rewards missing signal=" +
					str(director.res.get_res("signal")) + " salvage=" + str(director.res.salvage))
				return
			if director.crew.get_operative("Commander Spiff").get("state", "?") != "hq":
				_fail("mission: Spiff not back at hq")
				return
			if _supplies_after_launch > 190.1:
				_fail("mission: launch cost not charged supplies=" +
					str(_supplies_after_launch))
				return
			_log("mission_ok supplies=" + str(snapped(director.res.supplies, 0.1)) +
				" signal=" + str(director.res.get_res("signal")) +
				" salvage=" + str(director.res.salvage))
			# Sample Spiff's energy HERE, right after the mission:
			# by phase 4 the real-time ticks have already regened him
			# to 100, so a later sample proves nothing. Mission drain
			# is 9 over 180 min, minus ~3 back in the last 20 min of
			# the fast-forward — expect ~94, strictly below 100.
			_energy_after_mission = director.crew.get_operative(
				"Commander Spiff").get("energy", -1.0)
			if _energy_after_mission >= 100.0:
				_fail("energy: mission did not drain Spiff energy=" +
					str(_energy_after_mission))
				return
			_enter(3)
		3: # Player check: walk -> flip -> rise -> flip back -> land -> walk.
			match _sub:
				0: # Walk forward 2 s.
					Input.action_press("sol_forward", 1.0)
					if _phase_t >= 2.0:
						Input.action_release("sol_forward")
						_walk_dist = _horiz_dist(player.global_position, _phase_start)
						if _walk_dist < 0.5:
							_fail("walk: moved only " + str(_walk_dist) + " m")
							return
						_log("walked dist=" + str(snapped(_walk_dist, 0.01)))
						_sub = 1
						_phase_t = 0.0
						_phase_start = player.global_position
				1: # Flip: hold sol_flip 3 frames.
					if _flip_frames < 3:
						Input.action_press("sol_flip")
						_flip_frames += 1
					else:
						Input.action_release("sol_flip")
					if player.uridium_inverted:
						_sub = 2
						_phase_t = 0.0
					elif _phase_t > 2.0:
						_fail("flip: never inverted")
						return
				2: # Rising inverted: let the model roll catch up, then check it.
					if _phase_t >= 1.0:
						var model := player.get_node_or_null("Model") as Node3D
						_roll_at_flip = model.rotation.z if model else 0.0
						# Roll eases toward PI but lerp_angle may take
						# the short way round to -PI — either sign is
						# upside-down, so the check is on magnitude.
						if absf(_roll_at_flip) < 2.5:
							_fail("flip visual: model roll=" + str(_roll_at_flip))
							return
						_log("flipped_up roll=" + str(snapped(_roll_at_flip, 0.01)) +
							" y=" + str(snapped(player.global_position.y, 0.01)))
						# The first flip may have registered before the
						# 3-frame hold finished, leaving sol_flip still
						# pressed — release it, or the flip-back press
						# below has no new edge and never toggles.
						Input.action_release("sol_flip")
						_sub = 3
						_phase_t = 0.0
						_flip_frames = 0
					elif _phase_t > 3.0:
						_fail("flip: rise timeout")
						return
				3: # Flip back: hold sol_flip 3 frames.
					if _flip_frames < 3:
						Input.action_press("sol_flip")
						_flip_frames += 1
					else:
						Input.action_release("sol_flip")
					if not player.uridium_inverted:
						Input.action_release("sol_flip")
						_sub = 4
						_phase_t = 0.0
					elif _phase_t > 2.0:
						_fail("flip back: never uninverted")
						return
				4: # Wait to land on the terrain.
					if player.is_on_floor() and not player.uridium_inverted:
						_log("landed_back")
						_sub = 5
						_phase_t = 0.0
						_phase_start = player.global_position
						Input.action_press("sol_forward", 1.0)
					elif _phase_t > 5.0:
						_fail("flip back: never landed y=" +
							str(player.global_position.y))
						return
				5: # Walk again 1.5 s — control retained after the flip.
					if _phase_t >= 1.5:
						Input.action_release("sol_forward")
						_walk_back_dist = _horiz_dist(player.global_position, _phase_start)
						if _walk_back_dist < 0.3:
							_fail("walk back: moved only " + str(_walk_back_dist) + " m")
							return
						_log("walked_back dist=" + str(snapped(_walk_back_dist, 0.01)))
						_enter(4)
		4: # Energy + day check: Spiff drained on the mission, then
			# rested a full day — energy must have risen, day is 2.
			if director.clock.day != 2:
				_fail("day: expected 2 got " + str(director.clock.day))
				return
			var e1: float = float(director.crew.get_operative("Commander Spiff").get("energy", -1.0))
			if e1 <= _energy_after_mission:
				_fail("energy: no regen after_mission=" +
					str(_energy_after_mission) + " now=" + str(e1))
				return
			_log("energy_ok after_mission=" + str(snapped(_energy_after_mission, 0.1)) +
				" now=" + str(snapped(e1, 0.1)) + " day=" + str(director.clock.day))
			_enter(5)
		5: # NPC + animation + asset checks, then PASS.
			var now := _npc_positions()
			if now.size() < 2:
				_fail("npcs: only " + str(now.size()) + " on the map")
				return
			var moved := false
			for k in now.keys():
				if _npc_start.has(k):
					if _horiz_dist(now[k], _npc_start[k]) > 0.5:
						moved = true
			if not moved:
				_fail("npcs: nobody patrolled")
				return
			var ast: Dictionary = anim.debug_state()
			if not bool(ast.get("active", false)):
				_fail("anim: copebuster procedural anim not active")
				return
			if float(ast.get("phase", 0.0)) <= 0.0:
				_fail("anim: phase never advanced")
				return
			if _max_thigh < 0.05:
				_fail("anim: thigh never swung max=" + str(_max_thigh))
				return
			var assets: Dictionary = director.snapshot().get("assets", {})
			if int(assets.get("linked", 0)) < 10:
				_fail("assets: linked=" + str(assets.get("linked", 0)) +
					" expected 10 (6 Kenney + 2 library + droid sign + street plaza)")
				return
			if not bool(assets.get("water_shader", false)):
				_fail("assets: ocean shader not on the water")
				return
			_log("npcs_ok moved=" + str(moved) + " anim=" + str(ast) +
				" assets_linked=" + str(assets.get("linked", 0)))
			_pass()
