extends CharacterBody3D
# Nomad agent: Animal Crossing-style living NPC in the Kenney city.
# BODY (Nov 3 model direction): the in-project predone Mixamo astronaut
# (res://assets/character/astronaut/astronaut.fbx, 56 bones) with its
# Idle/Walk/Run clips merged at runtime — the same merge player_3d.gd
# uses for Sol. The merged clips are built ONCE (static _shared_clips)
# and shared by all 15 nomads, so 15 bodies do not pay 15 merges.
# This is the "animate his existing models" route: no new model was
# downloaded in this session, no Quaternius/Asset Store fetch was made
# (it needs a manual $0 itch checkout — see README), no Marvel/IP part
# is used (no Ironman_Chassis, no Cope head as a character), and the
# Mixamo astronaut's own licence is UNCONFIRMED (no licence file beside
# the FBXs) — it is used because Brett explicitly allowed the
# in-project model, NOT shipped as a clean public base.
# NOMADZ look, not IP: suit tinted per nomad (roster hue), plus a plain
# CORRECTION (Brett 2026-11-03): the N emblem is NOT a Latin N. It is
# the Japanese kana for N (hiragana ん / katakana ン), which looks like
# an h and is pronounced nn / hnn. The procedural Latin-N emblem below
# (two bars + diagonal) is therefore WRONG and is flagged for replacement
# with a proper kana texture — do not ship it as the NOMADZ mark.
# Proportions (Brett: NOT lanky): model scale (0.0115, 0.0092, 0.0115)
# — wider, shorter than the uniform 0.01 — and a stocky capsule
# (radius 0.5, height 1.0, centre y 1.0, bottom exactly on the floor).
# Smoothness: velocity eases toward target, facing turns with
# lerp_angle, clips crossfade 0.25 s (no animation pops), walk-bob on
# the model. If the model/clips fail to load, the nomad falls back to
# the stocky capsule + label so the agent still spawns and swaps.
# AI: wander the street corridor only (x -5..5, z -56..4), where the
# Kenney houses (x +-12) and their colliders do not reach, so nomads do
# not walk through buildings. Pause on arrival, then pick a new target.
# If blocked for >1 s, pick a new target. Physics colliders still stop
# a nomad that reaches a building/tank/tree collider.
# Player mode: when player_controlled, this body reads the sol_* actions
# (controller-first, keyboard fallback) and its follow camera is current.

class_name Nomad3D

var agent_name: String = "Nomad"
var agent_role: String = "nomad"
var agent_faction: String = "missing"
var agent_world: String = "missing"
var agent_source: String = ""
var agent_hue: float = 0.5
var player_controlled: bool = false
var ai_enabled: bool = true
var walk_speed: float = 2.2
# Patrol bounds (sim-game, 2026-11-23): the corridor the AI wanders in.
# DEFAULT is the old Kenney-city corridor (x -5..5, z -56..4) so every
# existing scene behaves exactly as before; the Norfolk sim scene sets
# bounds around its own spawn. Without this the sim's NPCs would walk
# across the whole Ocean View map toward the Kenney corridor.
var patrol_min := Vector2(-5.0, -56.0)
var patrol_max := Vector2(5.0, 4.0)
# SWIMMING (build-queue 5a, 2026-11-22). The body never decides what
# counts as water: the scene that owns the water (ocean.gd) sets
# `swimming` every physics frame via set_swimming(), and hands the
# float level over as swim_float_y. While swimming there is no gravity
# pull to the floor; sol_jump swims up, sol_crouch swims down, no
# vertical input drifts back to swim_float_y, and horizontal speed is
# ~60% of the 5.0 walk speed. Clearing the flag restores walk physics
# (gravity) immediately. This is the seam for the later PlayerCharacter
# swap (queue 5c): the new body only has to re-implement this same
# small interface — swimming flag + set_swimming() + swim_float_y.
var swimming: bool = false
var swim_speed: float = 3.0
var swim_vertical_speed: float = 2.0
var swim_float_y: float = 0.15
# BOARDED (build-queue 5b, 2026-11-22). Set by the scene that owns the
# boat (ocean.gd) when this body boards it. While aboard, the scene
# drives the boat and carries this body on the deck; the body must not
# self-propel (walk or swim) or the scripted autotest input would
# fight the boat. Cleared on disembark.
var boarded: bool = false
# Fall recovery (daily push 2026-12-07): player_3d.gd got this on
# 2026-12-05, but Nomad3D bodies never did — and a nomad IS a playable
# body after a tag-off swap, so walking one off a greybox edge (or an
# AI nomad slipping through a terrain gap; deep-ocean proof noted AI
# nomads falling off the deck to the trench floor) fell forever and
# soft-locked that body. Same rule as the player body: dropping
# FALL_RESPAWN_DISTANCE metres below the spawn recorded in _ready()
# puts the body back at spawn with zero velocity. Swimming bodies are
# exempt (buoyancy owns their vertical) and boarded bodies are exempt
# (the boat carries them). Nomads have no gravity flip, so the drop
# is plain -Y, not player_3d's up_direction dot product.
const FALL_RESPAWN_DISTANCE := 40.0
var fall_respawns := 0
var _spawn_pos := Vector3.ZERO
var _target := Vector3.ZERO
var _pause := 0.0
var _blocked := 0.0
var _cam_holder: Node3D = null
var _camera: Camera3D = null
var _label: Label3D = null
var _model: Node3D = null
var _anim_player: AnimationPlayer = null
var _anim_playing := ""
var _fallback_mesh: MeshInstance3D = null
var _orig_mats: Array = []
var _tinted := false
var _autotest := false
var _t := 0.0

# One merge for all nomads: name -> Animation, shared read-only.
static var _shared_clips: Dictionary = {}


func _ready() -> void:
	_autotest = OS.get_environment("NOMADZ_AUTOTEST") == "1"
	# Spawners set position before add_child (see tag_off_swap.gd), so
	# the position seen here IS the spawn the fall check returns to.
	_spawn_pos = global_position
	add_to_group("nomads")
	var col := CollisionShape3D.new()
	var cap := CapsuleShape3D.new()
	cap.radius = 0.5
	cap.height = 1.0
	col.shape = cap
	col.position.y = 1.0
	add_child(col)
	_model = _build_model()
	if _model == null:
		# Fallback: stocky capsule + label, agent still spawns/swaps.
		print("NOMADZ_NOMAD_CHECK model_fallback name=", agent_name)
		var mesh_inst := MeshInstance3D.new()
		var capsule := CapsuleMesh.new()
		capsule.radius = 0.5
		capsule.height = 1.0
		mesh_inst.mesh = capsule
		mesh_inst.position.y = 1.0
		var mat := StandardMaterial3D.new()
		mat.albedo_color = Color.from_hsv(agent_hue, 0.7, 0.9)
		mesh_inst.material_override = mat
		add_child(mesh_inst)
		_fallback_mesh = mesh_inst
	_tint(agent_hue)
	_add_emblem(_model != null)
	_label = Label3D.new()
	_label.text = agent_name
	_label.position.y = 2.1
	_label.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	add_child(_label)
	_cam_holder = Node3D.new()
	_cam_holder.name = "CameraHolder"
	_cam_holder.position = Vector3(0.0, 1.6, 0.0)
	add_child(_cam_holder)
	_camera = Camera3D.new()
	_camera.name = "Camera3D"
	_camera.position = Vector3(0.0, 0.4, 4.0)
	_camera.fov = 60.0
	_camera.current = false
	_cam_holder.add_child(_camera)
	_pick_target()


func _build_model() -> Node3D:
	var ps := load("res://assets/character/astronaut/astronaut.fbx") as PackedScene
	if ps == null:
		return null
	var inst := ps.instantiate() as Node3D
	if inst == null:
		return null
	inst.name = "Model"
	# Stocky, not lanky: wider, shorter than the uniform 0.01.
	inst.scale = Vector3(0.0115, 0.0092, 0.0115)
	add_child(inst)
	var skel := _find_skeleton(inst)
	var ap := _find_anim(inst)
	if skel == null or ap == null:
		return inst
	_anim_player = ap
	if not ap.has_animation_library(""):
		ap.add_animation_library("", AnimationLibrary.new())
	var lib := ap.get_animation_library("")
	if _shared_clips.is_empty():
		_build_shared_clips(skel)
	for clip_name in _shared_clips.keys():
		if not lib.has_animation(clip_name):
			lib.add_animation(clip_name, _shared_clips[clip_name])
	_anim_playing = ""
	return inst


func _build_shared_clips(skel: Skeleton3D) -> void:
	var pairs := [
		["Idle", "res://assets/character/astronaut/animations/astronaut_MixamoIdle.fbx"],
		["Walk", "res://assets/character/astronaut/animations/astronaut_MixamoWalk.fbx"],
		["Run", "res://assets/character/astronaut/animations/astronaut_MixamoRunning.fbx"],
	]
	for pair in pairs:
		var src_ps := load(pair[1]) as PackedScene
		if src_ps == null:
			print("NOMADZ_NOMAD_CHECK anim_load_failed ", pair[0])
			continue
		var src_inst := src_ps.instantiate()
		var src_ap := _find_anim(src_inst)
		var src_lib := src_ap.get_animation_library("") if src_ap else null
		var src_anim := src_lib.get_animation("Take 001") if src_lib else null
		if src_anim == null:
			src_inst.free()
			continue
		var anim := src_anim.duplicate() as Animation
		for ti in range(anim.get_track_count() - 1, -1, -1):
			var path := anim.track_get_path(ti)
			var keep := false
			if path.get_name_count() > 0 and str(path.get_name(0)) == "Skeleton3D" and path.get_subname_count() > 0:
				keep = skel.find_bone(str(path.get_subname(0))) >= 0
			if not keep:
				anim.remove_track(ti)
		_shared_clips[pair[0]] = anim
		src_inst.free()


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


func _collect_meshes(n: Node, out: Array) -> void:
	if n is MeshInstance3D:
		out.append(n)
	for c in n.get_children():
		_collect_meshes(c, out)


func _tint(hue: float) -> void:
	agent_hue = hue
	if _model == null and _fallback_mesh == null:
		return
	if _model != null:
		var meshes: Array = []
		_collect_meshes(_model, meshes)
		if not _tinted:
			for m in meshes:
				var mesh := (m as MeshInstance3D).mesh
				if mesh == null:
					continue
				for si in range(mesh.get_surface_count()):
					var orig := mesh.surface_get_material(si)
					if orig is StandardMaterial3D:
						_orig_mats.append([m, si, orig])
			_tinted = true
		for entry in _orig_mats:
			var dup := (entry[2] as StandardMaterial3D).duplicate() as StandardMaterial3D
			dup.albedo_color = Color.from_hsv(hue, 0.45, 1.0)
			(entry[0] as MeshInstance3D).set_surface_override_material(entry[1], dup)
	elif _fallback_mesh != null:
		var mat := _fallback_mesh.material_override as StandardMaterial3D
		if mat:
			mat.albedo_color = Color.from_hsv(hue, 0.7, 0.9)


func set_body_color(hue: float) -> void:
	_tint(hue)


func set_camera_current(v: bool) -> void:
	if _camera:
		_camera.current = v


func _check_fall_respawn() -> void:
	# See the FALL_RESPAWN_DISTANCE note at the top of the vars block.
	if swimming or boarded:
		return
	if global_position.y > _spawn_pos.y - FALL_RESPAWN_DISTANCE:
		return
	var fell_from := global_position
	velocity = Vector3.ZERO
	global_position = _spawn_pos
	_blocked = 0.0
	_pause = 0.0
	fall_respawns += 1
	print("NOMAD_FALL_RESPAWN name=", agent_name, " count=", fall_respawns,
		" from=", fell_from, " to_spawn=", _spawn_pos)


func set_swimming(v: bool) -> void:
	swimming = v


func is_swimming() -> bool:
	return swimming


func _add_emblem(on_model: bool) -> void:
	# WRONG — flagged for replacement (see header): procedural Latin N,
	# two bars + diagonal. Brett's mark is Japanese kana ん, not this.
	var img := Image.create(64, 64, false, Image.FORMAT_RGBA8)
	img.fill(Color(0, 0, 0, 0))
	for y in range(64):
		var xd := 20.0 + float(y) * 24.0 / 63.0
		for x in range(64):
			var on_bar: bool = (x >= 12 and x <= 20) or (x >= 44 and x <= 52)
			var on_diag: bool = abs(float(x) - xd) <= 3.0 and x >= 20 and x <= 44
			if on_bar or on_diag:
				img.set_pixel(x, y, Color(1, 1, 1, 1))
	var tex := ImageTexture.create_from_image(img)
	var plane := MeshInstance3D.new()
	var pm := PlaneMesh.new()
	pm.size = Vector2(0.22, 0.22)
	plane.mesh = pm
	var mat := StandardMaterial3D.new()
	mat.albedo_texture = tex
	mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	plane.material_override = mat
	plane.position = Vector3(0.0, 1.32, 0.28 if on_model else 0.53)
	add_child(plane)


func _pick_target() -> void:
	_target = Vector3(randf_range(patrol_min.x, patrol_max.x), 0.0,
		randf_range(patrol_min.y, patrol_max.y))
	_pause = 0.0
	_blocked = 0.0


func _drive_anim(delta: float) -> void:
	if _anim_player == null:
		return
	var hspeed := Vector3(velocity.x, 0.0, velocity.z).length()
	var want := "Walk" if hspeed > 0.3 else "Idle"
	if _anim_player.has_animation(want) and _anim_playing != want:
		_anim_player.play(want, 0.25)
		_anim_playing = want


func _physics_process(delta: float) -> void:
	_t += delta
	if swimming:
		# Swim physics: no gravity pull to the floor. Vertical
		# velocity is driven by _player_move (jump up / crouch down /
		# buoyancy drift); AI bodies never swim, so nothing to do here.
		pass
	elif not is_on_floor():
		velocity.y -= 22.0 * delta
	else:
		velocity.y = 0.0
	if player_controlled:
		_player_move(delta)
	else:
		_ai_move(delta)
	move_and_slide()
	_check_fall_respawn()
	_drive_anim(delta)
	# Walk-bob on the model (base y 0) or the fallback mesh (base y 1.0),
	# settling back to its base at rest.
	var bob_node: Node3D = _model if _model != null else _fallback_mesh
	var bob_base := 0.0 if _model != null else 1.0
	if bob_node:
		var hspeed := Vector3(velocity.x, 0.0, velocity.z).length()
		if hspeed > 0.3:
			bob_node.position.y = bob_base + sin(_t * 11.0) * 0.03
		else:
			bob_node.position.y = lerp(bob_node.position.y, bob_base, delta * 10.0)


func _player_move(delta: float) -> void:
	if _autotest and not boarded:
		# Scripted back-and-forth, same shape as player_3d autotest input,
		# so a swapped-to nomad still moves under the scripted run.
		# Suppressed while aboard the boat: the boat phase drives its
		# own inputs (sol_forward / sol_right) and this body rides.
		var s := sin(_t * 0.4)
		if s >= 0.0:
			Input.action_press("sol_forward", s)
			Input.action_release("sol_back")
		else:
			Input.action_press("sol_back", -s)
			Input.action_release("sol_forward")
	if boarded:
		# Riding the boat: the scene carries this body on the deck.
		# No self-propulsion; horizontal velocity eases to a stop.
		velocity.x = move_toward(velocity.x, 0.0, 20.0 * delta)
		velocity.z = move_toward(velocity.z, 0.0, 20.0 * delta)
		return
	var cam_x := Input.get_joy_axis(0, 2)
	if abs(cam_x) > 0.15 and _cam_holder:
		_cam_holder.rotation.y -= cam_x * delta * 2.5
	var input := Input.get_vector("sol_left", "sol_right", "sol_forward", "sol_back")
	var dir := Vector3.ZERO
	if input.length() > 0.01 and _cam_holder:
		dir = (_cam_holder.global_basis * Vector3(input.x, 0.0, input.y)).normalized()
	if swimming:
		# Vertical: sol_jump swims up, sol_crouch swims down, neither
		# drifts back to the float level. Capped just above the float
		# level so the body cannot climb out of the water by jumping.
		var target_y := 0.0
		var up := Input.is_action_pressed("sol_jump")
		var down := Input.is_action_pressed("sol_crouch")
		if up and not down:
			target_y = swim_vertical_speed if global_position.y < swim_float_y + 0.5 else 0.0
		elif down and not up:
			target_y = -swim_vertical_speed
		else:
			target_y = clampf((swim_float_y - global_position.y) * 2.0, -1.0, 1.0)
		if is_on_floor() and target_y < 0.0:
			# Resting on the sand: swimming down must not push the
			# body through the floor (saw origin y=-0.16 without this).
			target_y = 0.0
		var ease_y := 1.0 - exp(-8.0 * delta)
		velocity.y = lerp(velocity.y, target_y, ease_y)
	if dir.length() > 0.01:
		var speed := swim_speed if swimming else 5.0
		var ease := 1.0 - exp(-10.0 * delta)
		velocity.x = lerp(velocity.x, dir.x * speed, ease)
		velocity.z = lerp(velocity.z, dir.z * speed, ease)
		rotation.y = lerp_angle(rotation.y, atan2(dir.x, dir.z), delta * 10.0)
	else:
		velocity.x = move_toward(velocity.x, 0.0, 20.0 * delta)
		velocity.z = move_toward(velocity.z, 0.0, 20.0 * delta)


func _ai_move(delta: float) -> void:
	if not ai_enabled:
		velocity.x = move_toward(velocity.x, 0.0, 20.0 * delta)
		velocity.z = move_toward(velocity.z, 0.0, 20.0 * delta)
		return
	if _pause > 0.0:
		_pause -= delta
		velocity.x = move_toward(velocity.x, 0.0, 20.0 * delta)
		velocity.z = move_toward(velocity.z, 0.0, 20.0 * delta)
		return
	var to_target := Vector3(_target.x - global_position.x, 0.0, _target.z - global_position.z)
	if to_target.length() < 0.5:
		_pause = randf_range(1.0, 3.0)
		return
	var dir := to_target.normalized()
	var speed_before := Vector3(velocity.x, 0.0, velocity.z).length()
	var ease := 1.0 - exp(-8.0 * delta)
	velocity.x = lerp(velocity.x, dir.x * walk_speed, ease)
	velocity.z = lerp(velocity.z, dir.z * walk_speed, ease)
	rotation.y = lerp_angle(rotation.y, atan2(dir.x, dir.z), delta * 8.0)
	if speed_before < 0.2 and to_target.length() > 1.0:
		_blocked += delta
		if _blocked > 1.0:
			_pick_target()
	else:
		_blocked = 0.0
