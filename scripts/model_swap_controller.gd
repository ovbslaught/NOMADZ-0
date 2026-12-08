class_name ModelSwapController
extends Node

# Model-swap controller system (2026-11-30).
# One controller — scene/player_3d.gd — every rigged model swappable.
# Registry: res://data/model_registry.json (single list of all Drive-pulled
# rigged models). The swap replaces the Player/Model child in place and
# re-points player_3d.gd at the new rig (model ref, base scale, clips),
# so the visible + animated model actually changes — not just a list.
#
# Runtime use: [ previous model, ] next model. Or call swap_to("id"),
# swap_next(), swap_prev() from any script / the debug console.
#
# NOMAD TREATMENT (Brett, 2026-11-30): every roster model loads
# through the same unifying pass — res://scene/sim/sketchfab_voxel.gdshader
# (pixelation + banded light + voxel snap over the model's OWN albedo,
# same mechanism as scene/sim/sketchfab_link.gd) — so a Vader or
# Spider-Man reads as a Nomad, not as Marvel. Source GLBs untouched:
# the treatment is a per-surface override material at load, in memory.

const NOMAD_SHADER := "res://scene/sim/sketchfab_voxel.gdshader"
#
# Agent + weights attach points (INTERFACE ONLY — Brett, 2026-11-30):
# attach_agent(agent) hands the active body to an RL agent (the agent
# drives through player_3d.gd's ai_controlled / ai_move_dir path).
# set_weights(path) stores a weights path; NOTHING is loaded here — the
# weights source is ON HOLD / undecided. Known sources when he picks one:
#   - ONNX actor: models/rl/nomadz_actor_latest.onnx (PC copy; not in
#     this worktree — verify parity 5.96e-08 before any use)
#   - WS infer server: nomadz_ppo_infer.py (ws 9086), the live fallback
# Do not wire weights in without his word.

@export var registry_path: String = "res://data/model_registry.json"
@export var default_model: String = "sol_x"

var player: CharacterBody3D = null
var registry: Array = []
var clip_overrides: Dictionary = {}
var current_id: String = ""
var current_index: int = -1
var _current_model: Node3D = null

var _agent: Node = null
var _weights_path: String = ""
var _nomad_shader: Shader = null
var _frame := 0
var _autotest := false
var _swap_at_120_done := false
var _swap_at_240_done := false


func _ready() -> void:
	_register_actions()
	_load_registry()
	_nomad_shader = load(NOMAD_SHADER) as Shader
	if _nomad_shader == null:
		print("MODEL_SWAP WARN Nomad treatment shader missing: ", NOMAD_SHADER)
	_autotest = OS.get_environment("NOMADZ_AUTOTEST") == "1"
	# player_3d.gd's _ready (model ref, anim setup) runs after this
	# node's _ready — children ready first — so finish setup deferred.
	call_deferred("_late_ready")


func _late_ready() -> void:
	player = get_parent() as CharacterBody3D
	if player == null:
		print("MODEL_SWAP ERROR parent is not the player body")
		return
	current_id = default_model
	current_index = _index_of(default_model)
	_current_model = player.get_node_or_null("Model") as Node3D
	var entry := _entry_of(default_model)
	var bones := _bone_count(player.get_node_or_null("Model"))
	print("MODEL_SWAP ready default=", default_model,
		" bones=", bones, " roster=", _swappable_ids(),
		" clips=", _entry_clips(entry))


func _process(delta: float) -> void:
	_frame += 1
	if player == null:
		return
	if Input.is_action_just_pressed("model_swap_next"):
		swap_next()
	elif Input.is_action_just_pressed("model_swap_prev"):
		swap_prev()
	if _agent != null and _agent.has_method("get_move_dir"):
		player.ai_move_dir = _agent.get_move_dir()
	if _autotest:
		# Two real swaps inside the headless proof run, frame-based so
		# the log shows them regardless of wall-clock speed.
		if _frame == 120 and not _swap_at_120_done:
			_swap_at_120_done = true
			swap_next()
		elif _frame == 240 and not _swap_at_240_done:
			_swap_at_240_done = true
			swap_next()


func swap_next() -> bool:
	var ids := _swappable_ids()
	if ids.is_empty():
		return false
	var at := ids.find(current_id)
	var nxt: String = ids[(at + 1) % ids.size()]
	return swap_to(nxt)


func swap_prev() -> bool:
	var ids := _swappable_ids()
	if ids.is_empty():
		return false
	var at := ids.find(current_id)
	var prv: String = ids[(at - 1 + ids.size()) % ids.size()]
	return swap_to(prv)


func swap_to(model_id: String) -> bool:
	if player == null:
		print("MODEL_SWAP FAIL player not ready id=", model_id)
		return false
	var entry := _entry_of(model_id)
	if entry.is_empty():
		print("MODEL_SWAP FAIL unknown model id=", model_id)
		return false
	if String(entry.get("status", "")) == "incompatible":
		print("MODEL_SWAP FAIL incompatible id=", model_id,
			" reason=", entry.get("note", ""))
		return false
	if model_id == current_id:
		return true
	var ps := load(String(entry["path"])) as PackedScene
	if ps == null:
		print("MODEL_SWAP FAIL scene load failed id=", model_id,
			" path=", entry["path"])
		return false
	var new_model := ps.instantiate() as Node3D
	if new_model == null:
		print("MODEL_SWAP FAIL instantiate failed id=", model_id)
		return false
	# Fit the rig to its registry target height from its REAL mesh
	# bounds (import-time AABBs lie for FBX — deadpool rendered
	# giant, male_base tiny, Vader enormous at registry scales).
	var target_height: float = float(entry.get("target_height", 0.87))
	if target_height <= 0.0:
		target_height = 0.87
	var s: float = _fit_scale(new_model, target_height)
	var y_off: float = float(entry.get("y_offset", -0.6))
	# Recenter the rig horizontally on the player origin: many FBX/GLB
	# files carry their meshes offset from the model origin, so after
	# the fit scale the rig can sit metres off-axis (empty frame) or
	# straddle the camera (giant legs). Y is left to y_offset alone.
	var _aabb := _local_mesh_aabb(new_model)
	var _cx: float = _aabb.get_center().x * s
	var _cz: float = _aabb.get_center().z * s
	# Free the old rig FIRST, then add the new one as "Model".
	# (Adding first lets Godot rename the newcomer "@Node3D@N", and
	# the next lookup by name then misses it — old rigs pile up.)
	var old_model: Node3D = _current_model
	if old_model == null:
		old_model = player.get_node_or_null("Model") as Node3D
	if old_model != null:
		player.remove_child(old_model)
		old_model.free()
	new_model.name = "Model"
	new_model.position = Vector3(-_cx, y_off, -_cz)
	player.add_child(new_model)
	_current_model = new_model
	# Re-point the controller at the new rig.
	player.model = new_model
	player.model_base_scale = Vector3(s, s, s)
	player._base_model_scale_y = s
	new_model.scale = Vector3(s, s, s)
	# Nomad treatment: same voxel pass for every model in the roster.
	var treated := _apply_nomad_treatment(new_model)
	# Models with no AnimationPlayer in the file (astronaut, deadpool,
	# male_base_mesh, Vader, Dragon) get one so player_3d.gd's Mixamo
	# merge fallback can run on them at all.
	if _find_anim(new_model) == null:
		var ap := AnimationPlayer.new()
		ap.name = "AnimationPlayer"
		new_model.add_child(ap)
		print("MODEL_SWAP added AnimationPlayer id=", model_id)
	player.anim_seen_walk = false
	player.anim_seen_run = false
	player._setup_animation_player()
	_apply_clip_overrides(model_id)
	current_id = model_id
	current_index = _index_of(model_id)
	var bones := _bone_count(new_model)
	print("MODEL_SWAP id=", model_id, " name=", entry.get("name", ""),
		" bones=", bones, " clips=", player.anim_clips,
		" playing=", player.anim_playing,
		" fit_scale=", snappedf(s, 0.001), " target_height=", target_height,
		" nomad_surfaces=", treated,
		" aabb_center=(", snappedf(_aabb.get_center().x, 0.01), ", ",
		snappedf(_aabb.get_center().y, 0.01), ", ",
		snappedf(_aabb.get_center().z, 0.01), ")",
		" aabb_size=(", snappedf(_aabb.size.x, 0.01), ", ",
		snappedf(_aabb.size.y, 0.01), ", ",
		snappedf(_aabb.size.z, 0.01), ")")
	print("SWAP_PROOF id=", model_id, " bones=", bones,
		" clips=", player.anim_clips, " frame=", _frame)
	return true


func get_current_id() -> String:
	return current_id


func get_roster() -> Array:
	return registry.duplicate()


# --- Agent + weights hooks: interface only, nothing loaded here. ---
func attach_agent(agent: Node) -> void:
	_agent = agent
	if player != null:
		player.ai_controlled = true
	print("MODEL_SWAP agent attached: ", agent,
		" — drives via player ai_controlled/ai_move_dir")


func detach_agent() -> void:
	_agent = null
	if player != null:
		player.ai_controlled = false
	print("MODEL_SWAP agent detached")


func set_weights(path: String) -> void:
	# Stored only. Weights source is ON HOLD (Brett, 2026-11-30) —
	# do not load ONNX / do not connect the WS infer server here.
	_weights_path = path
	print("MODEL_SWAP weights stored (NOT loaded, source on hold): ", path)


func get_weights_path() -> String:
	return _weights_path


# --- Internals. ---
func _register_actions() -> void:
	_add_action("model_swap_next", KEY_BRACKETRIGHT)
	_add_action("model_swap_prev", KEY_BRACKETLEFT)


func _add_action(action_name: String, keycode: Key) -> void:
	if InputMap.has_action(action_name):
		return
	InputMap.add_action(action_name)
	var ev := InputEventKey.new()
	ev.keycode = keycode
	InputMap.action_add_event(action_name, ev)


func _load_registry() -> void:
	if not FileAccess.file_exists(registry_path):
		print("MODEL_SWAP ERROR registry missing: ", registry_path)
		return
	var text := FileAccess.get_file_as_string(registry_path)
	var parsed: Variant = JSON.parse_string(text)
	if typeof(parsed) != TYPE_DICTIONARY:
		print("MODEL_SWAP ERROR registry is not a JSON object")
		return
	registry = parsed.get("models", [])
	clip_overrides = parsed.get("clip_overrides", {})
	print("MODEL_SWAP registry loaded models=", registry.size())


func _entry_of(model_id: String) -> Dictionary:
	for e in registry:
		if String(e.get("id", "")) == model_id:
			return e
	return {}


func _entry_clips(entry: Dictionary) -> Array:
	if entry.is_empty():
		return []
	return entry.get("clips", [])


func _index_of(model_id: String) -> int:
	for i in range(registry.size()):
		if String(registry[i].get("id", "")) == model_id:
			return i
	return -1


func _swappable_ids() -> Array:
	var ids: Array = []
	for e in registry:
		if String(e.get("status", "")) != "incompatible":
			ids.append(String(e.get("id", "")))
	return ids


func _apply_clip_overrides(model_id: String) -> void:
	if not clip_overrides.has(model_id):
		return
	var ov: Dictionary = clip_overrides[model_id]
	var ap: AnimationPlayer = player.anim_player
	if ap == null:
		return
	if ov.has("idle_clip") and ap.has_animation(String(ov["idle_clip"])):
		player.anim_idle_clip = String(ov["idle_clip"])
	if ov.has("walk_clip") and ap.has_animation(String(ov["walk_clip"])):
		player.anim_walk_clip = String(ov["walk_clip"])
	if ov.has("run_clip") and ap.has_animation(String(ov["run_clip"])):
		player.anim_run_clip = String(ov["run_clip"])
	if ap.has_animation(player.anim_idle_clip):
		ap.play(player.anim_idle_clip)
		player.anim_playing = player.anim_idle_clip


func _find_anim(n: Node) -> AnimationPlayer:
	if n is AnimationPlayer:
		return n
	for c in n.get_children():
		var r := _find_anim(c)
		if r:
			return r
	return null


func _find_skeleton(n: Node) -> Skeleton3D:
	if n is Skeleton3D:
		return n
	for c in n.get_children():
		var r := _find_skeleton(c)
		if r:
			return r
	return null


func _bone_count(n: Node) -> int:
	if n == null:
		return 0
	var skel := _find_skeleton(n)
	if skel == null:
		return 0
	return skel.get_bone_count()


# --- Nomad treatment ------------------------------------------------
# One unifying pass for the whole roster (Brett, 2026-11-30): the voxel
# shader over each surface's own albedo, as a surface override — the
# source GLB/FBX is never modified. Same mechanism as
# scene/sim/sketchfab_link.gd. Returns surfaces treated.
func _apply_nomad_treatment(root: Node) -> int:
	if _nomad_shader == null:
		return 0
	var count := 0
	for mi in root.find_children("*", "MeshInstance3D", true, false):
		var mesh_instance := mi as MeshInstance3D
		var mesh := mesh_instance.mesh
		if mesh == null:
			continue
		for s in range(mesh.get_surface_count()):
			var orig := mesh_instance.get_active_material(s)
			var tex: Texture2D = null
			var flat := Color(0.85, 0.80, 0.68)
			if orig is StandardMaterial3D:
				var sm := orig as StandardMaterial3D
				tex = sm.albedo_texture
				flat = sm.albedo_color
			var mat := ShaderMaterial.new()
			mat.shader = _nomad_shader
			mat.set_shader_parameter("albedo_tex", tex)
			mat.set_shader_parameter("flat_color",
				Vector4(flat.r, flat.g, flat.b, 1.0))
			mat.set_shader_parameter("use_tex", 1.0 if tex != null else 0.0)
			mat.set_shader_parameter("pixel_steps", 48.0)
			mat.set_shader_parameter("band_steps", 3.0)
			mat.set_shader_parameter("voxel_size", 0.02)
			mesh_instance.set_surface_override_material(s, mat)
			count += 1
	return count


# --- Runtime auto-fit -------------------------------------------------
# Union AABB of every MeshInstance3D under the model, in the model's
# own local space (walks the local transform chain, so FBX/GLB root
# rotations and unit scales are accounted for). Scale so the rig's
# HEIGHT equals target_height. (Fitting by longest dimension was
# tried 2026-11-30 and reverted the same day: deadpool/mark_1
# AABBs are polluted by far-flung stray geometry, so longest-fit
# shrank them to 20 cm. Height is the character's height.)
func _fit_scale(model: Node3D, target_height: float) -> float:
	var aabb := _local_mesh_aabb(model)
	if aabb.size.y <= 0.01:
		print("MODEL_SWAP WARN no mesh bounds, scale 1.0")
		return 1.0
	return target_height / aabb.size.y


func _local_mesh_aabb(model: Node3D) -> AABB:
	var first := true
	var out := AABB()
	for mi in model.find_children("*", "MeshInstance3D", true, false):
		var mesh_instance := mi as MeshInstance3D
		if mesh_instance.mesh == null:
			continue
		var rel := _relative_transform(model, mesh_instance)
		var local_aabb: AABB = rel * mesh_instance.mesh.get_aabb()
		if first:
			out = local_aabb
			first = false
		else:
			out = out.merge(local_aabb)
	if first:
		return AABB(Vector3.ZERO, Vector3.ZERO)
	return out


func _relative_transform(root: Node3D, node: Node3D) -> Transform3D:
	var t := Transform3D.IDENTITY
	var n: Node = node
	while n != null and n != root:
		t = (n as Node3D).transform * t
		n = n.get_parent()
	return t
