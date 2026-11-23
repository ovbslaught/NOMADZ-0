extends GdUnitTestSuite
# Uridium Flip proof (adapter-only) — GdUnit suite, additive only.
# Run:
#   <godot> --headless --path . -s res://addons/gdUnit4/bin/GdUnitCmdTool.gd -a res://test/test_uridium_flip.gd --ignoreHeadlessMode -rd res://reports/
# Proves on a bare player_3d.gd instance (no scene tree): defaults,
# toggle flips up_direction + inverts/halves velocity.y + flips gravity
# sign + flips jump sign + emits the signal, and the corruption
# throttle halves Walk/Run move_speed above 0.8 and restores it below.
# The full main-scene run (gate 2) separately proves no regression in
# the real scene. No state script was edited (verbatim addon code).

const PlayerScript := preload("res://scene/player_3d.gd")
const StateMachineScript := preload("res://addons/PlayerCharacter/StateMachine/state_machine_script.gd")


func _new_player() -> CharacterBody3D:
	# Bare instance: _ready never runs (not in the tree), so the
	# declared defaults apply (jump_velocity 10.0, flip off, corruption 0).
	return PlayerScript.new()


func test_defaults_unchanged() -> void:
	var p := _new_player()
	assert_bool(p.uridium_inverted).is_false()
	assert_float(p.corruption).is_equal(0.0)
	assert_vector(p.up_direction).is_equal(Vector3.UP)
	assert_float(p.jump_velocity).is_equal(10.0)
	assert_float(p.move_speed).is_equal(0.0)
	assert_float(p._corruption_speed_mult()).is_equal(1.0)
	print("URIDIUM_CHECK defaults flip=false corruption=0 up=UP jump_vel=10 move_speed=0 mult=1.0")
	print("URIDIUM_RESULT defaults PASS")
	p.free()


func test_toggle_flips_up_direction_and_halves_velocity() -> void:
	var p := _new_player()
	p.velocity = Vector3(0.0, 4.0, 0.0)
	p.toggle_uridium_flip()
	assert_bool(p.uridium_inverted).is_true()
	assert_vector(p.up_direction).is_equal(Vector3.DOWN)
	assert_float(p.velocity.y).is_equal_approx(-2.0, 0.001)
	assert_float(p.jump_velocity).is_equal_approx(-10.0, 0.001)
	p.toggle_uridium_flip()
	assert_bool(p.uridium_inverted).is_false()
	assert_vector(p.up_direction).is_equal(Vector3.UP)
	assert_float(p.velocity.y).is_equal_approx(1.0, 0.001)
	assert_float(p.jump_velocity).is_equal_approx(10.0, 0.001)
	print("URIDIUM_CHECK toggle up=DOWN vel_y=-2 jump_vel=-10 then up=UP vel_y=1 jump_vel=10")
	print("URIDIUM_RESULT toggle PASS")
	p.free()


func test_toggle_emits_signal_with_state() -> void:
	var p := _new_player()
	var received := []
	p.uridium_flipped.connect(func(flipped, level): received.append([flipped, level]))
	p.toggle_uridium_flip()
	assert_int(received.size()).is_equal(1)
	assert_bool(bool(received[0][0])).is_true()
	assert_float(float(received[0][1])).is_equal(0.0)
	p.corruption = 0.5
	p.toggle_uridium_flip()
	assert_int(received.size()).is_equal(2)
	assert_bool(bool(received[1][0])).is_false()
	assert_float(float(received[1][1])).is_equal(0.5)
	print("URIDIUM_CHECK signal emits (true, 0.0) then (false, 0.5)")
	print("URIDIUM_RESULT signal PASS")
	p.free()


func test_gravity_sign_inverts() -> void:
	var p := _new_player()
	# Normal: rising gets the weak gravity (-25), falling the strong (-32.65).
	p.velocity = Vector3.ZERO
	p.gravity_apply(0.1)
	assert_float(p.velocity.y).is_equal_approx(-2.5, 0.001)
	p.velocity = Vector3(0.0, -1.0, 0.0)
	p.gravity_apply(0.1)
	assert_float(p.velocity.y).is_equal_approx(-4.265, 0.001)
	# Flipped: mirrored — rising (away from ceiling) weak +25, falling
	# (toward ceiling) strong +32.65.
	p.toggle_uridium_flip()
	p.velocity = Vector3.ZERO
	p.gravity_apply(0.1)
	assert_float(p.velocity.y).is_equal_approx(2.5, 0.001)
	p.velocity = Vector3(0.0, 1.0, 0.0)
	p.gravity_apply(0.1)
	assert_float(p.velocity.y).is_equal_approx(4.265, 0.001)
	print("URIDIUM_CHECK gravity normal -2.5/-4.265 flipped +2.5/+4.265")
	print("URIDIUM_RESULT gravity PASS")
	p.free()


func test_corruption_throttle_halves_and_restores() -> void:
	var p := _new_player()
	var sm := StateMachineScript.new()
	p.state_machine = sm
	sm.set("curr_state_name", "Walk")
	p.corruption = 0.9
	p._apply_corruption_throttle()
	assert_float(p.move_speed).is_equal_approx(2.5, 0.001)
	p.corruption = 0.0
	p._apply_corruption_throttle()
	assert_float(p.move_speed).is_equal_approx(5.0, 0.001)
	# Boundary: exactly 0.8 is NOT throttled; just above is.
	p.corruption = 0.8
	p._apply_corruption_throttle()
	assert_float(p.move_speed).is_equal_approx(5.0, 0.001)
	p.corruption = 0.81
	p._apply_corruption_throttle()
	assert_float(p.move_speed).is_equal_approx(2.5, 0.001)
	# Run state: 9.0 -> 4.5. Over-range corruption clamps to 1.0.
	sm.set("curr_state_name", "Run")
	p.corruption = 1.5
	p._apply_corruption_throttle()
	assert_float(p.move_speed).is_equal_approx(4.5, 0.001)
	p.corruption = 0.0
	p._apply_corruption_throttle()
	assert_float(p.move_speed).is_equal_approx(9.0, 0.001)
	print("URIDIUM_CHECK throttle walk 5.0->2.5 run 9.0->4.5 boundary 0.8 off / 0.81 on")
	print("URIDIUM_RESULT throttle PASS")
	p.free()
	sm.free()
