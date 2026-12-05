extends CharacterBody3D
# Sol (FORGE-7), third-person, driven by PlayerCharacter's REAL state machine.
#
# WHAT WAS DONE (plainly): the original PlayerCharacter script
# (addons/PlayerCharacter/StateMachine/player_character_script.gd) was NOT
# attached. It cannot be: it hard-requires a first-person tree --
# $Model as a MeshInstance3D, $HUD as a CanvasLayer with ~20 unique-name
# labels, a mouse-captured CameraObject, and %CeilingCheck-style raycasts.
# Sol's $Model is a GLB scene instance (Node3D, 106-joint skeleton), not a
# MeshInstance3D, and this scene is a third-person follow camera, so the
# original script's @onready bindings fail on this tree.
#
# WHAT DRIVES SOL INSTEAD: this adapter declares every field the addon's
# state scripts read, and the scene runs the addon's VERBATIM state
# scripts -- IdleState, WalkState, RunState, JumpState, InairState,
# FlyState -- plus its VERBATIM StateMachine script
# (addons/PlayerCharacter/StateMachine/). No state script was edited.
# Movement, accel/decel, gravity curves, jump height/time-to-peak,
# coyote time and jump buffering are the addon's logic; this file only
# adapts the tree (GLB model, follow camera holder, raycasts) and owns
# move_and_slide() ordering. Excluded addon states (Crouch/Dash/Slide/
# Wallrun) are NOT in the scene: their transitions are no-ops in the
# state machine (unknown state names are ignored), dash count is 0, so
# they can never trigger. can_wallrun is true but WallrunState is not
# in the scene, so wall_check transitions are ignored the same way.
# The addon's first-person camera script and HUD script are NOT used;
# a one-line DebugLabel shows state/speed.
#
# FLY VERTICAL (adapter seam, 2026-11-28): the addon FlyState never
# touches velocity.y — it lerps velocity toward a horizontal-only
# target, so fly would hover at entry height forever. The climb/sink
# lives HERE (_fly_vertical, called after the state tick): sol_jump
# rises, sol_crouch sinks, neither holds altitude. The addon script
# itself is untouched and still verbatim.
#
# TUNING, stated not hidden: walk 5 m/s / run 9 m/s (the previous
# scene's tuned feel, NOT the addon's 9/12 defaults), walk accel 11 /
# decel 10 and run accel 10 / decel 9 from the addon, jump height 2.0 m
# with time-to-peak 0.4 s (jump velocity 10.0) and time-to-fall 0.35 s
# from the addon. Character is Sol FORGE-7 (assets/sketchfab/
# sol_x_forge7_v2.glb, 106 bones, native idle + run_fwd clips — see
# _setup_animation_player). No walk clip ships, so Walk reuses run_fwd
# (stated plainly); no jump clip exists, so JumpState/InairState reuse
# run_fwd too. The old Cooper model (cooper_1_vgg5.glb, static, no
# skeleton, no clips) was the Player/Model until 2026-11-28 and is out:
# it slid around as a rigid statue. The Mixamo astronaut merge is kept
# ONLY for models with no native clips (see _setup_animation_player).

# --- Uridium Flip (2026-11-20): gravity inversion + corruption throttle ---
# Implemented in this adapter ONLY. The addon's state scripts are verbatim
# and untouched: they call gravity_apply() and read move_speed /
# walk_speed / run_speed, so the flip hooks in through those exact seams.
# Default state is OFF / 0.0 — normal play is unchanged.
signal uridium_flipped(flipped: bool, corruption_level: float)

@export var uridium_inverted: bool = false
@export var corruption: float = 0.0

var _base_jump_velocity: float = 10.0  # set in _ready from the computed jump_velocity

# --- Model fit (rig scale) ---
# The scene declares its rig's base scale; the adapter scales the model
# to it in _ready. Default is the astronaut fit (Nov 3 stocky correction).
# A scene with the Sol FORGE-7 GLB sets model_base_scale 0.6. Measured
# by probe 2026-11-28 (Godot import): the GLB is ~1.83 m tall at scale
# 1.0 with feet at local y 0 (mesh AABB y 0..1.83, toe bones y 0.02),
# so at 0.6 the rig is ~1.10 m tall and the Model node offset -0.6 puts
# the feet exactly at the capsule bottom (-0.6 once the addon tweens
# the hitbox to base_hitbox_height 1.2). The old header claim (1.94 m,
# feet at -1.0) was wrong — it read the raw FBX-space numbers, not the
# Godot import.
@export var model_base_scale: Vector3 = Vector3(0.0115, 0.0092, 0.0115)
var _base_model_scale_y: float = 0.0092  # set in _ready from model_base_scale

# --- Swimming + boarding (ocean scene, build-queue 5c, 2026-11-22) ---# Same seam as Nomad3D (swim proof 5a, boat proof 5b): the scene that
# owns the water (ocean.gd) decides what counts as water and sets the
# `swimming` flag every physics frame via set_swimming(), handing over
# swim_float_y. While swimming the addon's state machine is NOT ticked
# — its JumpState would fire velocity.y = jump_velocity (10.0) on a
# sol_jump press and gravity_apply would pull the body back to the
# sand — so _physics_process drives swim movement directly in
# _swim_drive(): sol_jump swims up, sol_crouch swims down, no input
# drifts back to swim_float_y, horizontal speed 3.0 (~60% of walk
# 5.0). The addon state scripts are untouched; the bypass lives in
# this adapter only, exactly like the Uridium Flip hook above.
# `boarded` is the same flag Nomad3D carries: while aboard the boat
# the body must not self-propel. `deck_offset` is this body's
# deck-rest origin offset: the deck top is boat.y + 0.47, and this
# capsule's half-height is 0.6 once the addon states tween the hitbox
# to base_hitbox_height 1.2 (measured rest on sand: y 0.60, not the
# 0.5 the 1.0-tall tscn capsule suggests), so the rest origin is
# boat.y + 1.07 (a nomad's capsule centre sits at +1.0 with half-height
# 0.5, so its offset is boat.y - 0.03 — see ocean.gd _deck_origin_y()).
var swimming: bool = false
var swim_speed: float = 3.0
var swim_vertical_speed: float = 3.0
var swim_float_y: float = 0.15
var boarded: bool = false
var deck_offset: float = 1.07

# --- Traversal vehicles (Ocean View greybox, build-queue 8, 2026-11-22) ---
# Same bypass seam as swimming/boarding: while vehicle_mode != "" the
# addon state machine is NOT ticked and _vehicle_drive() owns velocity
# outright. The body stays a CharacterBody3D, so move_and_slide()
# still collides with the terrain HeightMapShape and the building
# trimesh colliders — vehicles cannot drive through buildings.
# Meshes are primitives built in code, parented to the body, sized to
# the CURRENT body (capsule rest: feet at local y -0.6, ~1.2 m tall
# once the addon tweens the hitbox). SCALE DEPENDENCY: if Brett picks
# Lego-style vs Xenoblade X human proportions, the board (0.95 m) and
# the bike wheels (r 0.35 m) must be resized to the new body.
# Dismount DESPAWNS the vehicle (mesh hidden, follows the body
# invisibly) — it does NOT stay where dismounted. The rider stands
# on both vehicles: no seated bike pose and no pedal animation exist
# (no clips for them), the Walk clip keeps playing from the frozen
# state. Steering is heading-relative: left/right turns the heading,
# the follow camera is free-look and does NOT steer.
const HOVERBOARD_TOP_SPEED := 10.0 # ~2x walk 5.0
const BICYCLE_TOP_SPEED := 7.5 # between walk 5.0 and board 10.0
const BICYCLE_TURN_RADIUS := 3.0 # metres; yaw rate = speed / radius
const HOVERBOARD_HOP_VELOCITY := 3.5 # small hop, not the 10.0 jump
var vehicle_mode: String = "" # "", "hoverboard", "bicycle"
var vehicle_heading: float = 0.0 # yaw; forward = (sin h, 0, cos h)
var vehicle_top_speed: float = 0.0
var _bike_speed: float = 0.0
var _hoverboard_mesh: Node3D = null
var _bicycle_mesh: Node3D = null
var _prev_hover_down := false
var _prev_bike_down := false
var _prev_vehicle_jump_down := false

# --- Fields the PlayerCharacter state scripts read (all declared here) ---
var move_speed: float = 0.0
var move_accel: float = 0.0
var move_deccel: float = 0.0
var input_direction: Vector2 = Vector2.ZERO
var move_direction: Vector3 = Vector3.ZERO
var desired_move_speed: float = 0.0
var desired_move_speed_curve: Curve
var max_desired_move_speed: float = 30.0
var in_air_move_speed_curve: Curve
var hit_ground_cooldown: float = 0.1
var hit_ground_cooldown_ref: float = 0.1
var bunny_hop_dms_incre: float = 3.0
var auto_bunny_hop: bool = false
var last_frame_position: Vector3 = Vector3.ZERO
var last_frame_velocity: Vector3 = Vector3.ZERO
var was_on_floor: bool = false
var walk_or_run: String = "WalkState"
var continious_run: bool = false
var priority_over_crouch: bool = true
var base_hitbox_height: float = 1.2
var base_model_height: float = 1.0
var height_change_duration: float = 0.15
var walk_speed: float = 5.0
var walk_accel: float = 11.0
var walk_deccel: float = 10.0
var run_speed: float = 9.0
var run_accel: float = 10.0
var run_deccel: float = 9.0
var jump_height: float = 2.0
var jump_time_to_peak: float = 0.4
var jump_time_to_fall: float = 0.35
var jump_velocity: float = 10.0
# Fly (addon "Fly variables" group values, verbatim from
# player_character_script.gd): FlyState reads these on enter().
var fly_speed: float = 20.0
var fly_accel: float = 15.0
var fly_deccel: float = 15.0
var fly_boost_multiplier: float = 3.0
var fly_boost_on: bool = false
var jump_cooldown: float = -1.0
var jump_cooldown_ref: float = 0.25
var nb_jumps_in_air_allowed: int = 1
var nb_jumps_in_air_allowed_ref: int = 1
var coyote_jump_cooldown: float = 0.3
var coyote_jump_cooldown_ref: float = 0.3
var coyote_jump_on: bool = false
var jump_buff_on: bool = false
var buffered_jump: bool = false
var jump_gravity: float = -25.0
var fall_gravity: float = -32.65
var slide_time: float = 1.2
var time_bef_can_slide_again: float = -1.0
var slide_buff_on: bool = false
var nb_dashs_allowed: int = 0
var nb_dashs_allowed_ref: int = 0
var dash_time: float = 0.11
var time_bef_can_dash_again: float = -1.0
var time_bef_reload_dash: float = -1.0
var velocity_pre_dash: Vector3 = Vector3.ZERO
var has_dashed: bool = false
# Addon semantics (inverted from the obvious reading): can_wallrun=false
# means the character WAS wallrunning, so JumpState.enter() then calls
# walljump() (y-velocity 8.0) instead of jump() (10.0). True disables
# nothing here: wall_check can only transition to WallrunState, which
# is not in this scene, so the state machine ignores that transition.
var can_wallrun: bool = true
var side_check_raycast_collided: int = 0
var last_wallrunned_wall_out_of_time: int = 0
var wall_normal: Vector3 = Vector3.ZERO
var wall_forward_dir: Vector3 = Vector3.ZERO
var wallrun_time: float = 3.5
var wallrun_time_ref: float = 3.5
var time_bef_can_wallrun_again: float = 0.2
var time_bef_can_wallrun_again_ref: float = 0.2
var walljump_push_force: float = 14.0
var walljump_y_velocity: float = 8.0
var walljump_lock_in_air_movement_time: float = -1.0
var walljump_lock_in_air_movement_time_ref: float = 0.2
var move_forward_action: StringName = "sol_forward"
var move_backward_action: StringName = "sol_back"
var move_left_action: StringName = "sol_left"
var move_right_action: StringName = "sol_right"
var run_action: StringName = "sol_run"
var crouch_action: StringName = "sol_crouch"
var jump_action: StringName = "sol_jump"
var slide_action: StringName = "sol_slide"
var dash_action: StringName = "sol_dash"
var fly_action: StringName = "sol_fly"
var shoot_action: StringName = "sol_shoot"
var flip_action: StringName = "sol_flip"

@onready var cam_holder: Node3D = $CameraHolder
@onready var cam: Camera3D = $CameraHolder/Camera3D
@onready var model: Node3D = $Model
@onready var hitbox: CollisionShape3D = $Hitbox
@onready var state_machine: Node = $StateMachine
@onready var ceiling_check: RayCast3D = $CeilingCheck
@onready var floor_check: RayCast3D = $FloorCheck
@onready var wallrun_floor_check: RayCast3D = $WallrunFloorCheck
@onready var slide_floor_check: RayCast3D = $SlideFloorCheck
@onready var left_wall_check: RayCast3D = $LeftWallCheck
@onready var right_wall_check: RayCast3D = $RightWallCheck

# Fall recovery (daily push 2026-12-05): no scene using this body had
# any out-of-world recovery — walk off a greybox edge or through a
# terrain gap and the body fell forever, soft-locking the session.
# When the body drops FALL_RESPAWN_DISTANCE metres past its spawn,
# measured along up_direction (so a Uridium-flipped body falling
# toward the sky counts too), _check_fall_respawn() puts it back at
# spawn with zero velocity and normal gravity. Swimming bodies are
# exempt (buoyancy owns their vertical) and boarded bodies are
# exempt (the boat carries them).
const FALL_RESPAWN_DISTANCE := 40.0
var fall_respawns := 0

var autotest := false
# Swap support (world.gd): when ai_controlled is true, this body is the
# PREVIOUS player body and wanders with the same corridor AI as a nomad.
# The PlayerCharacter states read Input actions directly, so AI drives
# this body by faking sol_* action presses from ai_move_dir each frame.
# When ai_controlled is false, real controller/keyboard input rules.
var ai_controlled := false
var ai_move_dir := Vector3.ZERO
var _t := 0.0
var _pass_printed := false
var _start_pos := Vector3.ZERO
var _max_height := 0.0
var _moved := 0.0
var _was_air := false
var _jump_done_cycle := false
var _prev_phase := 0.0
var _jump_held := false
# Autotest fly phase (2026-11-28): one fly on/off cycle per 12 s loop.
var _fly_on_done := false
var _fly_off_done := false
var _fly_held := false
# Autotest proof (2026-11-28): which states the run actually visited.
var _proof_frame := 0
var _saw_walk := false
var _saw_run := false
var _saw_jump := false
var _saw_fly := false
var anim_player: AnimationPlayer = null
var anim_clips: Array = []
var anim_playing: String = ""
var anim_seen_walk := false
var anim_seen_run := false
# Clip names the _process driver plays per state. Defaults are the
# Mixamo-merged names; _setup_animation_player retargets them when the
# model ships native clips (Sol: idle / run_fwd).
var anim_idle_clip: String = "Idle"
var anim_walk_clip: String = "Walk"
var anim_run_clip: String = "Run"


func _ready() -> void:
	autotest = OS.get_environment("NOMADZ_AUTOTEST") == "1"
	# Rig fit FIRST: state enter() calls tween_model_height() during this
	# _ready, and the tween target is relative to the base scale, so the
	# base must be stored before any state enters. (The old absolute
	# tween stretched the model to scale:y 1.0 at runtime — measured in
	# the main scene 2026-11-23: astronaut scale (0.0115, 1.0, 0.0115).)
	_base_model_scale_y = model_base_scale.y
	if model:
		model.scale = model_base_scale
	_add_input_actions()
	# Addon jump/gravity curves, computed exactly as the addon does.
	jump_velocity = (2.0 * jump_height) / jump_time_to_peak
	jump_gravity = (-2.0 * jump_height) / (jump_time_to_peak * jump_time_to_peak)
	fall_gravity = (-2.0 * jump_height) / (jump_time_to_fall * jump_time_to_fall)
	_base_jump_velocity = jump_velocity
	# Uridium Flip default: normal gravity. up_direction is the floor-test
	# axis; the flip sets it to DOWN (see toggle_uridium_flip).
	up_direction = Vector3.UP
	desired_move_speed_curve = Curve.new()
	desired_move_speed_curve.add_point(Vector2(0, 0))
	desired_move_speed_curve.add_point(Vector2(5, 5))
	desired_move_speed_curve.add_point(Vector2(9, 9))
	desired_move_speed_curve.add_point(Vector2(30, 30))
	in_air_move_speed_curve = Curve.new()
	in_air_move_speed_curve.add_point(Vector2(0, 3))
	in_air_move_speed_curve.add_point(Vector2(30, 3))
	# Raycasts must not hit Sol's own capsule.
	for r in [floor_check, wallrun_floor_check, slide_floor_check,
			left_wall_check, right_wall_check, ceiling_check]:
		if r:
			r.add_exception(self)
	# The state machine runs its own _physics_process; this adapter must
	# slide AFTER the states set velocity, so drive it manually and
	# disable its automatic physics tick (its _process update is a no-op
	# for these states and stays enabled).
	if state_machine:
		state_machine.set_physics_process(false)
		if state_machine.get("curr_state") == null:
			var idle = state_machine.get_node_or_null("IdleState")
			if idle:
				state_machine.set("curr_state", idle)
				state_machine.set("curr_state_name", "IdleState")
				idle.enter(self)
	_setup_animation_player()
	# Stocky, not lanky (Nov 3 look correction): wider, shorter than
	# the scene's uniform 0.01 model scale. Same scale as the nomads.
	# (The scale itself is set from model_base_scale at the top of
	# _ready, so a scene with a different rig declares its own fit.)
	_build_vehicle_meshes()
	_start_pos = global_position
	_max_height = global_position.y
	var skel := _find_skeleton(model)
	if skel:
		print("NOMADZ_3D_CHECK skeleton_found bones=", skel.get_bone_count())
	else:
		print("NOMADZ_3D_CHECK skeleton_found none")
	print("NOMADZ_3D_CHECK animation_player=", anim_player != null,
		" clips=", anim_clips, " playing=", anim_playing)
	print("NOMADZ_3D_CHECK model_loaded=", model.get_child_count() > 0)
	print("NOMADZ_3D_CHECK pc_state=",
		state_machine.get("curr_state_name") if state_machine else "none",
		" walk=", walk_speed, " run=", run_speed,
		" jump_vel=", jump_velocity)
	var parent := get_parent()
	if parent:
		var kenney := 0
		for c in parent.get_children():
			if c.name.begins_with("Kenney") and not String(c.name).contains("Collider"):
				kenney += 1
		print("NOMADZ_3D_CHECK kenney_instances=", kenney)



func _setup_animation_player() -> void:
	# Animation clips: NATIVE clips first, Mixamo merge only as a
	# fallback for the astronaut FBX rig (which has no clips of its own).
	var ap := _find_anim(model)
	if ap == null:
		print("NOMADZ_3D_CHECK animation_player missing under Model")
		return
	anim_player = ap
	var skel := _find_skeleton(model)
	if skel == null:
		return
	# NATIVE CLIPS FIRST (2026-11-28): if the model ships its own clips
	# (Sol FORGE-7: idle + run_fwd on DEF-* bones), use them directly
	# and SKIP the Mixamo merge below. The merge only fits the astronaut
	# FBX rig: Mixamo tracks name bones `Hips`, `Spine`, ... and the
	# merge keeps only tracks whose bone exists in this skeleton — Sol
	# has DEF-* bones and no `Hips`, so every Mixamo track would be
	# stripped and the merge would leave EMPTY Idle/Walk/Run clips
	# hiding the native ones (verified by probe 2026-11-28: Mixamo
	# track0 = Skeleton3D:Hips; Sol bones = DEF-spine_06, ...).
	if ap.has_animation("idle") or ap.has_animation("run_fwd"):
		anim_idle_clip = "idle"
		anim_walk_clip = "run_fwd" # no walk clip ships; run_fwd is the only locomotion clip
		anim_run_clip = "run_fwd"
		anim_clips = ap.get_animation_list()
		if ap.has_animation(anim_idle_clip):
			ap.play(anim_idle_clip)
			anim_playing = anim_idle_clip
		print("NOMADZ_3D_CHECK native_clips idle/run_fwd walk=run_fwd")
		return
	# Fallback: merge the three predone Mixamo clips onto the base
	# astronaut rig. Each animation FBX ships ONE clip, all named
	# "Take 001", on a 38-bone subset skeleton; the base rig has 56
	# bones with the same names for every animated bone. Keep only
	# tracks that name a bone that exists in the base skeleton (drop
	# prop tracks like _stuff_crate_01 and BoneAttachment finger-tip
	# paths, which the base rig does not have).
	if not ap.has_animation_library(""):
		ap.add_animation_library("", AnimationLibrary.new())
	var lib := ap.get_animation_library("")
	var pairs := [
		["Idle", "res://assets/character/astronaut/animations/astronaut_MixamoIdle.fbx"],
		["Walk", "res://assets/character/astronaut/animations/astronaut_MixamoWalk.fbx"],
		["Run", "res://assets/character/astronaut/animations/astronaut_MixamoRunning.fbx"],
	]
	for pair in pairs:
		var ps := load(pair[1]) as PackedScene
		if ps == null:
			print("NOMADZ_3D_CHECK anim_load_failed ", pair[0], " ", pair[1])
			continue
		var inst := ps.instantiate()
		var src_ap := _find_anim(inst)
		if src_ap == null:
			inst.free()
			continue
		var src_lib := src_ap.get_animation_library("")
		var src_anim := src_lib.get_animation("Take 001") if src_lib else null
		if src_anim == null:
			inst.free()
			continue
		var anim := src_anim.duplicate() as Animation
		for ti in range(anim.get_track_count() - 1, -1, -1):
			var path := anim.track_get_path(ti)
			var keep := false
			if path.get_name_count() > 0 and str(path.get_name(0)) == "Skeleton3D" and path.get_subname_count() > 0:
				var bone := str(path.get_subname(0))
				keep = skel.find_bone(bone) >= 0
			if not keep:
				anim.remove_track(ti)
		lib.add_animation(pair[0], anim)
		inst.free()
	anim_clips = ap.get_animation_list()
	if ap.has_animation("Idle"):
		ap.play("Idle")
		anim_playing = "Idle"


func _find_skeleton(n: Node) -> Skeleton3D:
	if n is Skeleton3D:
		return n
	for c in n.get_children():
		var r := _find_skeleton(c)
		if r:
			return r
	return null


func _find_anim(n: Node) -> AnimationPlayer:
	if n is AnimationPlayer:
		return n
	for c in n.get_children():
		var r := _find_anim(c)
		if r:
			return r
	return null


func _add_input_actions() -> void:
	_add_action("sol_left", _joy_axis(0, -1.0), _key(KEY_A))
	_add_action("sol_right", _joy_axis(0, 1.0), _key(KEY_D))
	_add_action("sol_forward", _joy_axis(1, -1.0), _key(KEY_W))
	_add_action("sol_back", _joy_axis(1, 1.0), _key(KEY_S))
	_add_action("sol_jump", _joy_button(0), _key(KEY_SPACE))
	_add_action("sol_run", _joy_button(5), _key(KEY_SHIFT))
	_add_action("sol_crouch", _joy_button(1), _key(KEY_C))
	_add_action("sol_slide", _joy_button(1), _key(KEY_C))
	_add_action("sol_dash", _joy_button(2), _key(KEY_X))
	_add_action("sol_fly", _joy_button(3), _key(KEY_F))
	_add_action("sol_shoot", _joy_button(7), _key(KEY_E))
	# Dedicated interact (build-queue 5b hole 2, 2026-11-30): E
	# (sol_shoot) used to board the boat AND fire the arm cannon,
	# so boarding fired a voxel shot. Interact is R / left-stick
	# click (button 10): every face/shoulder/trigger button is
	# taken (0 jump, 1 crouch, 2 dash, 3 fly, 4 flip,
	# 5 run, 6 hoverboard, 7 shoot, 8 bicycle, 9 return-to-HQ,
	# 11 tag-off).
	_add_action("sol_interact", _joy_button(10), _key(KEY_R))
	# Uridium Flip: joy button 4 + U key. Button 4 is flip ONLY since
	# 2026-12-04: tag-off moved to button 11 (it double-bound here).
	_add_action("sol_flip", _joy_button(4), _key(KEY_U))
	# Traversal vehicles (build-queue 8): Q / joy button 6 = hoverboard,
	# B / joy button 8 = bicycle. Buttons 6 and 8 are free (tag-off
	# uses 4, return-to-HQ uses 9, the old instant swap on 8 is gone).
	# Registered ONLY if missing, TagOffSwap pattern — the action must
	# exist before any _physics_process reads it, and a second body
	# must never stack duplicate events on it.
	_add_vehicle_action("sol_hoverboard", _joy_button(6), _key(KEY_Q))
	_add_vehicle_action("sol_bicycle", _joy_button(8), _key(KEY_B))


func _joy_axis(axis: int, v: float) -> InputEventJoypadMotion:
	var e := InputEventJoypadMotion.new()
	e.axis = axis
	e.axis_value = v
	return e


func _joy_button(i: int) -> InputEventJoypadButton:
	var e := InputEventJoypadButton.new()
	e.button_index = i
	return e


func _key(code: Key) -> InputEventKey:
	var e := InputEventKey.new()
	e.keycode = code
	return e


func _add_action(name: String, primary: InputEvent, fallback: InputEvent) -> void:
	# Project config is the source of truth: register only if missing,
	# so a second body (or a second _ready) never stacks duplicate
	# events on an action the [input] section already defines.
	if InputMap.has_action(name):
		return
	InputMap.add_action(name)
	InputMap.action_add_event(name, primary)
	InputMap.action_add_event(name, fallback)


func _add_vehicle_action(action_name: String, primary: InputEvent, fallback: InputEvent) -> void:
	# TagOffSwap pattern: register only if missing, so a second body
	# (or a second _ready) never stacks duplicate events on the action.
	if InputMap.has_action(action_name):
		return
	InputMap.add_action(action_name)
	InputMap.action_add_event(action_name, primary)
	InputMap.action_add_event(action_name, fallback)


# --- Methods the PlayerCharacter state scripts call on the character ---
func gravity_apply(delta: float) -> void:
	# Uridium Flip: gravity pulls along -up_direction. jump_gravity and
	# fall_gravity are negative magnitudes (downward pull); multiplying
	# by the flip sign mirrors the weak-rise / strong-fall split when
	# inverted. Default (sign +1) is identical to the old code.
	if not is_on_floor():
		var gsign := _uridium_grav_sign()
		if velocity.y * gsign >= 0.0:
			velocity.y += jump_gravity * gsign * delta
		else:
			velocity.y += fall_gravity * gsign * delta


func _uridium_grav_sign() -> float:
	# +1.0: gravity pulls down, floor is below. -1.0: gravity pulls up,
	# floor is the ceiling.
	return -1.0 if uridium_inverted else 1.0


func _corruption_speed_mult() -> float:
	# Corruption throttle: above 0.8 the body moves at half speed.
	return 0.5 if clampf(corruption, 0.0, 1.0) > 0.8 else 1.0


func _apply_corruption_throttle() -> void:
	# States set move_speed from walk_speed/run_speed on enter(); re-apply
	# the throttle every frame BEFORE the state tick so the lerp target is
	# the throttled speed. Accel/decel ramp is untouched (no snap).
	# (A transition mid-tick can reset move_speed unscaled via enter();
	# the next frame re-applies the throttle — at most one frame.)
	var st := str(state_machine.get("curr_state_name")) if state_machine else ""
	if st == "Walk":
		move_speed = walk_speed * _corruption_speed_mult()
	elif st == "Run":
		move_speed = run_speed * _corruption_speed_mult()


func toggle_uridium_flip() -> void:
	uridium_inverted = not uridium_inverted
	var gsign := _uridium_grav_sign()
	# Core correctness (review fix #1): up_direction IS the floor-test
	# axis. Without this, is_on_floor() would still test the ceiling
	# side as floor when inverted.
	up_direction = Vector3.UP * gsign
	# Jump pushes away from the supporting surface, so its sign follows
	# the flip; otherwise jump would slam the body into its own floor.
	jump_velocity = _base_jump_velocity * gsign
	velocity.y = -velocity.y * 0.5
	uridium_flipped.emit(uridium_inverted, clampf(corruption, 0.0, 1.0))


func _check_fall_respawn() -> void:
	# See the FALL_RESPAWN_DISTANCE note at the top of the vars block.
	if swimming or boarded:
		return
	# Drop measured along up_direction: negative means the body is on
	# the gravity side of spawn, whichever way gravity currently runs.
	var drop := (global_position - _start_pos).dot(up_direction)
	if drop > -FALL_RESPAWN_DISTANCE:
		return
	var fell_from := global_position
	if vehicle_mode != "":
		dismount_vehicle("fall_respawn")
	if uridium_inverted:
		# Respawn stands on the spawn's floor, so gravity must be
		# normal again — reset the flip directly instead of toggling
		# (toggle_uridium_flip mirrors velocity, which is zeroed here
		# anyway, and the emit would claim a player-initiated flip).
		uridium_inverted = false
		up_direction = Vector3.UP
		jump_velocity = _base_jump_velocity
	velocity = Vector3.ZERO
	global_position = _start_pos
	fall_respawns += 1
	print("FALL_RESPAWN count=", fall_respawns, " from=", fell_from,
		" to_spawn=", _start_pos)


func set_swimming(v: bool) -> void:
	if swimming and not v:
		# Leaving the water: restore floor snapping, which the swim
		# drive zeroes so the body can rise off the sand. (Jump/Inair
		# set it 0.0 themselves on enter; Walk/Idle set 1.0 on enter;
		# restoring here fires only on the swim -> walk transition.)
		floor_snap_length = 1.0
	swimming = v


func is_swimming() -> bool:
	return swimming


func set_camera_current(v: bool) -> void:
	# TagOffSwap calls this when the body gains/loses control; the
	# camera's `current` flag is also set directly by TagOffSwap.
	var cam: Camera3D = null
	if cam_holder:
		cam = cam_holder.get_node_or_null("Camera3D") as Camera3D
	if cam:
		cam.current = v


func _vehicle_mat(color: Color) -> StandardMaterial3D:
	var m := StandardMaterial3D.new()
	m.albedo_color = color
	m.roughness = 0.6
	return m


func _build_vehicle_meshes() -> void:
	# Hoverboard: one primitive board under the feet (feet at local
	# y -0.6; board top at -0.53, just under the soles).
	var board := Node3D.new()
	board.name = "HoverboardMesh"
	var bmesh := MeshInstance3D.new()
	var bb := BoxMesh.new()
	bb.size = Vector3(0.35, 0.06, 0.95)
	bb.material = _vehicle_mat(Color(0.15, 0.75, 0.85))
	bmesh.mesh = bb
	board.add_child(bmesh)
	board.position = Vector3(0, -0.56, 0)
	board.visible = false
	add_child(board)
	_hoverboard_mesh = board
	# Bicycle: frame + two wheels, sized to the current body (wheel
	# radius 0.35, centres at local y -0.25 so the tyres touch the
	# ground the feet stand on). No collision of its own — the body
	# capsule is the collider, same as the board.
	var bike := Node3D.new()
	bike.name = "BicycleMesh"
	var frame := MeshInstance3D.new()
	var fb := BoxMesh.new()
	fb.size = Vector3(0.08, 0.08, 1.0)
	fb.material = _vehicle_mat(Color(0.6, 0.15, 0.15))
	frame.mesh = fb
	frame.position = Vector3(0, -0.18, 0)
	bike.add_child(frame)
	for wz in [0.45, -0.45]:
		var wheel := MeshInstance3D.new()
		var wm := CylinderMesh.new()
		wm.top_radius = 0.35
		wm.bottom_radius = 0.35
		wm.height = 0.05
		wm.material = _vehicle_mat(Color(0.12, 0.12, 0.14))
		wheel.mesh = wm
		# Cylinder axis is Y; roll it onto its side so the disc is
		# vertical and rolls along the bike's long (Z) axis.
		wheel.rotation = Vector3(0, 0, PI / 2.0)
		wheel.position = Vector3(0, -0.25, wz)
		bike.add_child(wheel)
	var seat := MeshInstance3D.new()
	var sb := BoxMesh.new()
	sb.size = Vector3(0.18, 0.05, 0.28)
	sb.material = _vehicle_mat(Color(0.1, 0.1, 0.1))
	seat.mesh = sb
	seat.position = Vector3(0, -0.02, -0.32)
	bike.add_child(seat)
	var bars := MeshInstance3D.new()
	var hb := BoxMesh.new()
	hb.size = Vector3(0.5, 0.05, 0.05)
	hb.material = _vehicle_mat(Color(0.7, 0.7, 0.72))
	bars.mesh = hb
	bars.position = Vector3(0, 0.08, 0.45)
	bike.add_child(bars)
	bike.visible = false
	add_child(bike)
	_bicycle_mesh = bike


func _show_vehicle_mesh(kind: String) -> void:
	if _hoverboard_mesh:
		_hoverboard_mesh.visible = kind == "hoverboard"
	if _bicycle_mesh:
		_bicycle_mesh.visible = kind == "bicycle"


func mount_vehicle(kind: String) -> bool:
	if vehicle_mode != "" or swimming or boarded or ai_controlled:
		return false
	if kind != "hoverboard" and kind != "bicycle":
		return false
	vehicle_mode = kind
	vehicle_top_speed = HOVERBOARD_TOP_SPEED if kind == "hoverboard" else BICYCLE_TOP_SPEED
	_bike_speed = 0.0
	_prev_vehicle_jump_down = false
	# Heading from the follow camera: forward is where the camera looks.
	if cam_holder:
		var f := -cam_holder.global_transform.basis.z
		vehicle_heading = atan2(f.x, f.z)
	elif model:
		vehicle_heading = model.rotation.y
	move_direction = Vector3(sin(vehicle_heading), 0.0, cos(vehicle_heading))
	velocity.x = 0.0
	velocity.z = 0.0
	velocity.y = 0.0
	# Floor snap keeps the ride glued to DEM slopes on the way down.
	floor_snap_length = 0.5
	_show_vehicle_mesh(kind)
	print("VEHICLE mount kind=", kind, " top_speed=", vehicle_top_speed,
		" heading=", snapped(vehicle_heading, 0.01))
	return true


func dismount_vehicle(reason: String = "manual") -> bool:
	if vehicle_mode == "":
		return false
	var kind := vehicle_mode
	vehicle_mode = ""
	_bike_speed = 0.0
	_prev_vehicle_jump_down = false
	velocity.x = 0.0
	velocity.z = 0.0
	floor_snap_length = 1.0
	_show_vehicle_mesh("")
	print("VEHICLE dismount kind=", kind, " reason=", reason)
	return true


func _fly_vertical(delta: float) -> void:
	# Fly vertical (adapter seam, 2026-11-28): the addon FlyState lerps
	# velocity toward a horizontal-only target and never touches
	# velocity.y, so without this fly hovers at entry height forever.
	# Called AFTER the state tick, BEFORE move_and_slide(), so the
	# value set here survives to the slide. sol_jump rises, sol_crouch
	# sinks, neither holds altitude (target 0 eases back to hover).
	var up := Input.is_action_pressed(jump_action)
	var down := Input.is_action_pressed(crouch_action)
	# While climbing/sinking, set the speed outright: FlyState.move()
	# lerps the whole velocity vector toward a horizontal target every
	# tick (including velocity.y toward 0), so easing here would fight
	# that lerp and cap the climb at ~half rate. On release, ease back
	# to 0 for a smooth return to hover.
	if up and not down:
		velocity.y = fly_speed * 0.5
	elif down and not up:
		velocity.y = -fly_speed * 0.5
	else:
		velocity.y = lerpf(velocity.y, 0.0, clampf(fly_accel * delta, 0.0, 1.0))


func _vehicle_drive(delta: float) -> void:
	# Owns velocity outright while riding (state machine not ticked).
	# Gravity still applies off the ground, so the ride follows the
	# DEM height instead of flying; move_and_slide() in
	# _physics_process still collides with terrain + buildings.
	var fwd := Input.get_action_strength(move_forward_action) \
		- Input.get_action_strength(move_backward_action)
	var steer := Input.get_action_strength(move_right_action) \
		- Input.get_action_strength(move_left_action)
	if vehicle_mode == "hoverboard":
		# Steer the heading; glide: velocity eases toward the target
		# — quick to speed up, slow to stop (low friction).
		vehicle_heading -= steer * 1.8 * delta
		var fwd_vec := Vector3(sin(vehicle_heading), 0.0, cos(vehicle_heading))
		move_direction = fwd_vec
		var target := fwd_vec * fwd * vehicle_top_speed
		var rate := 3.0 if absf(fwd) > 0.01 else 1.2
		var ease := 1.0 - exp(-rate * delta)
		velocity.x = lerp(velocity.x, target.x, ease)
		velocity.z = lerp(velocity.z, target.z, ease)
		# Small hop instead of the full jump (jump_velocity 10.0).
		var jump_down := Input.is_action_pressed(jump_action)
		if jump_down and not _prev_vehicle_jump_down and is_on_floor():
			velocity.y = HOVERBOARD_HOP_VELOCITY
		_prev_vehicle_jump_down = jump_down
		gravity_apply(delta)
	elif vehicle_mode == "bicycle":
		# Pedal speed scalar + turning radius: yaw rate = speed / radius,
		# so the bike cannot turn on the spot — it carves an arc.
		var target_speed := fwd * vehicle_top_speed
		var rate := 2.5 if absf(fwd) > 0.01 else 1.0
		_bike_speed = lerp(_bike_speed, target_speed, 1.0 - exp(-rate * delta))
		if absf(_bike_speed) > 0.05:
			vehicle_heading -= steer * (_bike_speed / BICYCLE_TURN_RADIUS) * delta
		var fwd_vec := Vector3(sin(vehicle_heading), 0.0, cos(vehicle_heading))
		move_direction = fwd_vec
		velocity.x = fwd_vec.x * _bike_speed
		velocity.z = fwd_vec.z * _bike_speed
		gravity_apply(delta)


func _swim_drive(delta: float) -> void:
	# Swim movement, mirroring Nomad3D._player_move's swim branch.
	# The state machine is not ticked while swimming (see the header
	# note), so this owns velocity outright: horizontal from the sol_*
	# input vector through the camera-holder basis at swim_speed,
	# vertical from held sol_jump / sol_crouch, otherwise a buoyancy
	# drift back to swim_float_y. Upward travel is capped just above
	# the float level so the body cannot climb out of the water by
	# jumping; resting on the sand, swimming down never pushes the
	# body through the floor.
	floor_snap_length = 0.0
	input_direction = Input.get_vector(move_left_action, move_right_action,
		move_forward_action, move_backward_action)
	if cam_holder:
		move_direction = (cam_holder.global_basis \
			* Vector3(input_direction.x, 0.0, input_direction.y)).normalized()
	else:
		move_direction = Vector3.ZERO
	var up := Input.is_action_pressed(jump_action)
	var down := Input.is_action_pressed(crouch_action)
	var target_y := 0.0
	# Up-stroke cap is swim_float_y + 0.8 (0.95), NOT the nomad's
	# +0.5: this body rests on the sand at y 0.60 (capsule half-height
	# 0.6 after the hitbox tween), so a +0.5 cap would cut the drive
	# 0.05 above its rest and the stroke would be momentum-only. The
	# real ceiling is the scene's water test (y < 0.8): above it the
	# flag clears and gravity brakes the rise, so the cap just has to
	# clear 0.8 so the drive does not cut early. The body still falls
	# straight back to the water — it cannot climb out and walk away.
	if up and not down:
		target_y = swim_vertical_speed if global_position.y < swim_float_y + 0.8 else 0.0
	elif down and not up:
		target_y = -swim_vertical_speed
	else:
		target_y = clampf((swim_float_y - global_position.y) * 2.0, -1.0, 1.0)
	if is_on_floor() and target_y < 0.0:
		target_y = 0.0
	var ease_y := 1.0 - exp(-8.0 * delta)
	velocity.y = lerp(velocity.y, target_y, ease_y)
	if move_direction.length() > 0.01:
		var ease := 1.0 - exp(-10.0 * delta)
		velocity.x = lerp(velocity.x, move_direction.x * swim_speed, ease)
		velocity.z = lerp(velocity.z, move_direction.z * swim_speed, ease)
	else:
		velocity.x = move_toward(velocity.x, 0.0, 20.0 * delta)
		velocity.z = move_toward(velocity.z, 0.0, 20.0 * delta)


func tween_hitbox_height(v: float) -> void:
	var hb: CollisionShape3D = hitbox
	if hb == null:
		hb = get_node_or_null("Hitbox")
	if hb != null and hb.shape is CapsuleShape3D:
		var tw := create_tween()
		tw.tween_method(func(val): (hb.shape as CapsuleShape3D).height = val,
			(hb.shape as CapsuleShape3D).height, v, height_change_duration)


func set_hitbox_height(value: float) -> void:
	var hb: CollisionShape3D = hitbox
	if hb == null:
		hb = get_node_or_null("Hitbox")
	if hb != null and hb.shape is CapsuleShape3D:
		(hb.shape as CapsuleShape3D).height = value


func tween_model_height(v: float) -> void:
	# v is a HEIGHT FACTOR (1.0 normal / 0.6 crouch / 0.5 slide), not an
	# absolute scale: the target is the base scale.y times v. The old
	# code tweened scale:y to v outright, which stretched every model
	# to scale:y 1.0 at runtime (astronaut measured (0.0115, 1.0, 0.0115)
	# in the main scene, 2026-11-23) — correct in the editor, stretched
	# in the run. This keeps the rig's fit at every state change.
	var m: Node3D = model
	if m == null:
		m = get_node_or_null("Model")
	if m != null:
		var tw := create_tween()
		tw.tween_property(m, "scale:y", _base_model_scale_y * v, height_change_duration)


func _process(delta: float) -> void:
	# Face the model along the addon's move direction (states don't turn it).
	if move_direction.length() > 0.01:
		var target_angle := atan2(move_direction.x, move_direction.z)
		var m: Node3D = model
		if m == null:
			m = get_node_or_null("Model")
		if m:
			m.rotation.y = lerp_angle(m.rotation.y, target_angle, delta * 10.0)
	# Uridium Flip visual (sim-game, 2026-11-23): roll the model
	# upside-down when inverted. The body already lands and walks on
	# the ceiling, but the model stayed world-upright (gap #2 in the
	# Nov 23 flip proof). Roll is about the facing axis (local Z after
	# the yaw above), so facing is untouched; it eases at 4 rad/s.
	var mm: Node3D = model
	if mm == null:
		mm = get_node_or_null("Model")
	if mm:
		var roll_target := PI if uridium_inverted else 0.0
		mm.rotation.z = lerp_angle(mm.rotation.z, roll_target, delta * 4.0)
	# Drive the clips from the addon's state (no jump clip exists).
	if anim_player:
		var want := anim_idle_clip
		var st := str(state_machine.get("curr_state_name")) if state_machine else ""
		# NOTE: curr_state_name is the addon's state_name ("Walk"), NOT the
		# node name ("WalkState") — transitions use node names, state_name
		# is what the machine reports. Checking "WalkState" here silently
		# never matched, which is why clips stayed on Idle.
		if st == "Walk":
			want = anim_walk_clip
		elif st == "Run":
			want = anim_run_clip
		elif st == "Jump" or st == "Inair":
			want = anim_walk_clip
		if anim_player.has_animation(want) and anim_player.current_animation != want:
			# 0.25 s crossfade: no hard animation pops on state change
			# or on swap (Nov 3 no-jank correction).
			anim_player.play(want, 0.25)
		anim_playing = anim_player.current_animation
		if anim_playing == anim_walk_clip:
			anim_seen_walk = true
		elif anim_playing == anim_run_clip:
			anim_seen_run = true
	var label := get_node_or_null("DebugHUD/DebugLabel") as Label
	if label and state_machine:
		label.text = "PC: %s veh=%s speed %.1f floor %s" % [
			str(state_machine.get("curr_state_name")),
			vehicle_mode if vehicle_mode != "" else "-",
			velocity.length(), str(is_on_floor())]


func _physics_process(delta: float) -> void:
	_t += delta
	# Uridium Flip toggle: real input only, never for an AI-driven body,
	# and never mid-swim (the flip re-aims up_direction, the floor-test
	# axis the swim drive's on-floor guard reads; flip + swim together
	# is unproven — see the ocean PlayerCharacter proof). Never while
	# riding either: the vehicle drive owns velocity and the flip
	# would re-aim its floor test mid-ride.
	if not ai_controlled and not swimming and vehicle_mode == "" and Input.is_action_just_pressed(flip_action):
		toggle_uridium_flip()
	# Vehicle mount/dismount (build-queue 8): edge-triggered on the
	# held action, same pattern ocean.gd uses for E boarding — a
	# scripted Input.action_press (autotest) and a real key/button
	# press both fire exactly once per press. Q toggles the board,
	# B toggles the bike; mounting one while riding the other is a
	# no-op (dismount first).
	if not ai_controlled and not swimming and not boarded:
		var hov_down := Input.is_action_pressed("sol_hoverboard")
		if hov_down and not _prev_hover_down:
			if vehicle_mode == "hoverboard":
				dismount_vehicle("manual")
			elif vehicle_mode == "":
				mount_vehicle("hoverboard")
		_prev_hover_down = hov_down
		var bik_down := Input.is_action_pressed("sol_bicycle")
		if bik_down and not _prev_bike_down:
			if vehicle_mode == "bicycle":
				dismount_vehicle("manual")
			elif vehicle_mode == "":
				mount_vehicle("bicycle")
		_prev_bike_down = bik_down
	if ai_controlled:
		_ai_fake_input(delta)
	elif autotest:
		_autotest_input()
	else:
		# Right stick turns the follow camera; the addon's states read
		# movement through cam_holder's basis, so this steers movement too.
		var cam_x := Input.get_joy_axis(0, 2)
		if abs(cam_x) > 0.15 and cam_holder:
			cam_holder.rotation.y -= cam_x * delta * 2.5
	if boarded:
		# Riding the boat: the scene carries this body on the deck.
		# No self-propulsion (the state machine would walk it off the
		# deck) and no gravity settle fighting the deck carry.
		velocity.x = move_toward(velocity.x, 0.0, 20.0 * delta)
		velocity.z = move_toward(velocity.z, 0.0, 20.0 * delta)
		velocity.y = 0.0
	elif swimming:
		# Swim drive (see the header note): the state machine is not
		# ticked while swimming.
		_swim_drive(delta)
	elif vehicle_mode != "":
		# Vehicle drive (build-queue 8): the state machine is not
		# ticked while riding, same bypass as swimming.
		_vehicle_drive(delta)
	else:
		# Corruption throttle BEFORE the state tick (see _apply_corruption_throttle).
		_apply_corruption_throttle()
		# Drive the addon's state machine FIRST, then slide with its velocity.
		if state_machine:
			state_machine._physics_process(delta)
		# Fly vertical AFTER the state tick (see _fly_vertical): the
		# addon FlyState never sets velocity.y.
		if state_machine and str(state_machine.get("curr_state_name")) == "Fly":
			_fly_vertical(delta)
	last_frame_position = global_position
	last_frame_velocity = velocity
	was_on_floor = is_on_floor()
	move_and_slide()
	# Review fix #3: zero vertical velocity resting into the supporting
	# surface, so a leftover fall speed cannot carry into the next frame.
	# velocity.y * grav_sign <= 0.0 means "moving into the floor" in both
	# orientations (down into the floor, up into the ceiling).
	if is_on_floor() and velocity.y * _uridium_grav_sign() <= 0.0:
		velocity.y = 0.0
	_check_fall_respawn()
	if not is_on_floor():
		_was_air = true
	if global_position.y > _max_height:
		_max_height = global_position.y
	_moved = max(_moved, global_position.distance_to(_start_pos))
	# Autotest proof (2026-11-28): one line per second while the
	# scripted run drives the body — state visited, distance from
	# spawn, peak height. Read it back from the headless log; a run
	# with no input (plain --quit-after) prints nothing here.
	if autotest:
		_proof_frame += 1
		var st_now := str(state_machine.get("curr_state_name")) if state_machine else ""
		if st_now == "Walk":
			_saw_walk = true
		elif st_now == "Run":
			_saw_run = true
		elif st_now == "Jump":
			_saw_jump = true
		elif st_now == "Fly":
			_saw_fly = true
		if _proof_frame % 60 == 0:
			print("SKETCHPAD_PROOF t=", snapped(_t, 0.1), " pos=", global_position,
				" state=", st_now, " speed=", snapped(velocity.length(), 0.1),
				" moved=", snapped(_moved, 0.1), " max_h=", snapped(_max_height, 0.1),
				" walk=", _saw_walk, " run=", _saw_run, " jump=", _saw_jump,
				" fly=", _saw_fly, " clip=", anim_playing)
	if Input.is_action_just_pressed("sol_shoot"):
		_shoot_voxel()



func _shoot_voxel() -> void:
	# Arm-cannon hit: ray from the follow camera; a voxel block hit is
	# removed by the terrain (see terrain.gd destroy_body). Keyboard E,
	# controller button 7 — controller-first, keyboard fallback.
	var cam: Camera3D = null
	if cam_holder:
		cam = cam_holder.get_node_or_null("Camera3D") as Camera3D
	if cam == null:
		return
	var from := cam.global_position
	var dir := -cam.global_transform.basis.z
	var q := PhysicsRayQueryParameters3D.new()
	q.from = from
	q.to = from + dir * 15.0
	q.exclude = [get_rid()]
	var hit := get_world_3d().direct_space_state.intersect_ray(q)
	if hit.is_empty():
		return
	if hit["collider"] is CollisionShape3D:
		var shape: CollisionShape3D = hit["collider"] as CollisionShape3D
		var body: Node = shape.get_parent()
		if body and body.is_in_group("voxel_block"):
			var terrain := get_parent().get_node_or_null("OuterRim")
			if terrain and terrain.has_method("destroy_body"):
				terrain.call("destroy_body", body)


var _ai_target := Vector3.ZERO
var _ai_pause := 0.0


func _ai_fake_input(delta: float) -> void:
	# Corridor wander, same bounds as nomad AI. Convert a wanted world
	# direction into the sol_* actions the addon states read, via the
	# camera holder basis (same math as walk_state).
	if _ai_pause > 0.0:
		_ai_pause -= delta
		ai_move_dir = Vector3.ZERO
	else:
		var to_target := Vector3(_ai_target.x - global_position.x, 0.0, _ai_target.z - global_position.z)
		if to_target.length() < 0.5:
			_ai_pause = randf_range(1.0, 3.0)
			ai_move_dir = Vector3.ZERO
		else:
			ai_move_dir = to_target.normalized()
	if cam_holder == null:
		return
	var basis := cam_holder.global_basis
	var ix := ai_move_dir.dot(basis.x)
	var iy := ai_move_dir.dot(basis.z)
	if ix >= 0.0:
		Input.action_press("sol_right", ix)
		Input.action_release("sol_left")
	else:
		Input.action_press("sol_left", -ix)
		Input.action_release("sol_right")
	if iy >= 0.0:
		Input.action_press("sol_back", iy)
		Input.action_release("sol_forward")
	else:
		Input.action_press("sol_forward", -iy)
		Input.action_release("sol_back")


func _autotest_input() -> void:
	# Scripted street run: back and forth along the Kenney street
	# corridor (Z axis, between the house rows), jump once per cycle,
	# run in the late phase, fly once per cycle (on at 9.0, climb on
	# held sol_jump 9.6-10.0, off at 11.0). Uses real Input actions so
	# the addon's states read them exactly as a controller would.
	var phase := fmod(_t, 12.0)
	if phase < _prev_phase:
		_jump_done_cycle = false
		_fly_on_done = false
		_fly_off_done = false
	_prev_phase = phase
	var s := sin(_t * 0.4)
	if s >= 0.0:
		Input.action_press("sol_forward", s)
		Input.action_release("sol_back")
	else:
		Input.action_press("sol_back", -s)
		Input.action_release("sol_forward")
	if phase > 8.0:
		Input.action_press("sol_run", 1.0)
	else:
		Input.action_release("sol_run")
	if phase > 5.0 and phase < 5.4 and is_on_floor() and not _jump_done_cycle:
		Input.action_press("sol_jump", 1.0)
		_jump_held = true
		_jump_done_cycle = true
	elif _jump_held and not (phase > 9.6 and phase < 10.0):
		Input.action_release("sol_jump")
		_jump_held = false
	# Fly on at 9.0 (RunState -> FlyState on sol_fly), climb while
	# sol_jump is held 9.6-10.0 (see _fly_vertical), off at 11.0
	# (FlyState -> InairState, then land). Edge-triggered like jump.
	if phase > 9.0 and phase < 9.2 and not _fly_on_done:
		Input.action_press("sol_fly", 1.0)
		_fly_held = true
		_fly_on_done = true
	elif phase > 11.0 and phase < 11.2 and not _fly_off_done:
		Input.action_press("sol_fly", 1.0)
		_fly_held = true
		_fly_off_done = true
	elif _fly_held:
		Input.action_release("sol_fly")
		_fly_held = false
	if phase > 9.6 and phase < 10.0:
		Input.action_press("sol_jump", 1.0)
		_jump_held = true
