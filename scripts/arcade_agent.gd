extends Node3D
## ARCADE ISLAND ML/RL Survival Agent (Pass 8 — Tabular Q-Learning).
## Single directive: LIVE / SURVIVE — floating in space with nothing but arcade
## cabinets to learn from. Real Bellman Q-table updates + emergent peer teaching
## + JSON policy persistence (user://arcade_island_rl.json) so trained brains
## can be plucked into Norfolk, Deep Space, or external ML/RL loops.

const POLICY_SAVE_PATH := "user://arcade_island_rl.json"
const DIRECTIVE := "LIVE / SURVIVE"

const ACT_PLAY := 0
const ACT_REST := 1
const ACT_TEACH := 2
const ACT_EXPLORE := 3
const ACTION_NAMES := ["PLAY", "REST", "TEACH", "ROAM"]

var agent_index: int = -1
var display_name: String = "RL-0"
var energy: float = 80.0
var state: String = "idle"
var score: int = 0
var play_time: float = 0.0
var learned: bool = false
var taught: bool = false
var interactions: int = 0
var teach_events: int = 0
var speed: float = 3.0
var train_mult: float = 1.0
var speed_mult: float = 1.0

# Real Tabular Q-Learning brain
var generation: int = 1
var survival_seconds: float = 0.0
var total_reward: float = 0.0
var q_updates: int = 0
var epsilon: float = 0.42
var alpha: float = 0.28
var gamma: float = 0.90
var q_table: Dictionary = {} # state_key -> Array[float] (4 actions)
var mastered_systems: Dictionary = {}
var role_title: String = "SURVIVOR"

var _last_state_key: String = ""
var _last_action: int = ACT_PLAY
var _decision_timer: float = 0.0
var _score_timer: float = 0.0
var _teach_timer: float = 0.0
var _save_timer: float = 0.0
var _teach_target: Node3D = null
var _resume_state: String = "idle"
var _target_machine: Dictionary = {}
var _explore_target: Vector3 = Vector3.ZERO
var _spawn_origin: Vector3 = Vector3.ZERO
var _machines: Array = []
var _agents: Array = []
var _rng := RandomNumberGenerator.new()
var _tag: Label3D
var _visor_mat: StandardMaterial3D
var _body_root: Node3D

const LEARN_PLAY_T := 1.5
const PLAY_DRAIN := 5.2
const WALK_DRAIN := 0.65
const BASE_LIFE_DRAIN := 0.35
const REST_RECOVER := 15.0

func setup(index: int, pos: Vector3, start_energy: float, move_speed: float,
		shirt: Color, machines: Array, agents: Array) -> void:
	agent_index = index
	display_name = "RL-%d" % index
	energy = start_energy
	speed = move_speed
	_machines = machines
	_agents = agents
	_spawn_origin = pos
	_explore_target = pos
	_rng.seed = 7000 + index * 131
	position = pos
	name = display_name

	# 2.5D extruded pixel-agent silhouette (fits Animal Well HD-2D Arcade Island)
	_body_root = Node3D.new()
	_body_root.name = "AgentBody25D"
	_body_root.scale = Vector3(1.0, 1.0, 0.42)
	add_child(_body_root)

	_part(Vector3(0.14, 0.85, 0.16), Vector3(-0.11, 0.43, 0), Color(0.08, 0.10, 0.18))
	_part(Vector3(0.14, 0.85, 0.16), Vector3(0.11, 0.43, 0), Color(0.08, 0.10, 0.18))
	_part(Vector3(0.46, 0.64, 0.24), Vector3(0, 1.16, 0), shirt)
	_part(Vector3(0.11, 0.58, 0.12), Vector3(-0.32, 1.14, 0), shirt.darkened(0.25))
	_part(Vector3(0.11, 0.58, 0.12), Vector3(0.32, 1.14, 0), shirt.darkened(0.25))

	var head := MeshInstance3D.new()
	var hm := BoxMesh.new()
	hm.size = Vector3(0.30, 0.30, 0.26)
	head.mesh = hm
	var skin := StandardMaterial3D.new()
	skin.albedo_color = Color(0.16, 0.18, 0.26)
	skin.roughness = 0.55
	head.material_override = skin
	head.position = Vector3(0, 1.66, 0)
	_body_root.add_child(head)

	var visor := MeshInstance3D.new()
	var vm := BoxMesh.new()
	vm.size = Vector3(0.26, 0.08, 0.06)
	visor.mesh = vm
	_visor_mat = StandardMaterial3D.new()
	_visor_mat.albedo_color = Color(0.15, 0.98, 0.92)
	_visor_mat.emission_enabled = true
	_visor_mat.emission = Color(0.15, 0.98, 0.92)
	_visor_mat.emission_energy_multiplier = 2.4
	visor.material_override = _visor_mat
	visor.position = Vector3(0, 1.68, -0.14)
	_body_root.add_child(visor)

	_tag = Label3D.new()
	_tag.font_size = 42
	_tag.pixel_size = 0.0042
	_tag.position = Vector3(0, 2.15, 0)
	_tag.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	_tag.modulate = Color(0.55, 0.98, 1.0)
	_tag.outline_size = 8
	_tag.outline_modulate = Color(0.01, 0.02, 0.06)
	add_child(_tag)

	_load_saved_policy()
	_last_state_key = _encode_state()
	_refresh_tag()

func _part(size: Vector3, pos: Vector3, c: Color, glow: bool = false) -> void:
	var mi := MeshInstance3D.new()
	var b := BoxMesh.new()
	b.size = size
	mi.mesh = b
	var m := StandardMaterial3D.new()
	m.albedo_color = c
	m.roughness = 0.75
	if glow:
		m.emission_enabled = true
		m.emission = c
		m.emission_energy_multiplier = 1.9
	mi.material_override = m
	mi.position = pos
	_body_root.add_child(mi)

func _encode_state() -> String:
	var e_band := clampi(int(energy / 25.0), 0, 3)
	var free_cab := 1 if not _nearest_free_machine().is_empty() else 0
	var peer := 1 if _nearby_peer_for_teach() != null else 0
	var mast := 2 if mastered_systems.size() >= 2 else (1 if learned else 0)
	return "%d:%d:%d:%d" % [e_band, free_cab, peer, mast]

func _get_q(skey: String) -> Array:
	if not q_table.has(skey):
		q_table[skey] = [0.5, 0.2, 0.1, 0.05]
	return q_table[skey] as Array

func _choose_action(skey: String) -> int:
	if _rng.randf() < epsilon:
		return _rng.randi_range(0, 3)
	var qs: Array = _get_q(skey)
	var best_a := 0
	var best_v := float(qs[0])
	for a in range(1, qs.size()):
		if float(qs[a]) > best_v:
			best_v = float(qs[a])
			best_a = a
	return best_a

func _bellman_update(prev_s: String, act: int, reward: float, next_s: String) -> void:
	var q_prev: Array = _get_q(prev_s)
	var q_next: Array = _get_q(next_s)
	var max_next := float(q_next[0])
	for v in q_next:
		if float(v) > max_next:
			max_next = float(v)
	var old_v := float(q_prev[act])
	q_prev[act] = old_v + alpha * (reward + gamma * max_next - old_v)
	q_table[prev_s] = q_prev
	total_reward += reward
	q_updates += 1
	epsilon = maxf(0.08, epsilon * 0.996)

func _update_role() -> void:
	if teach_events >= 2:
		role_title = "TEACHER"
	elif mastered_systems.size() >= 2 or score >= 120:
		role_title = "ARCADE SAGE"
	elif survival_seconds >= 45.0:
		role_title = "SURVIVOR"
	else:
		role_title = "LEARNER"

func _refresh_tag() -> void:
	if _tag == null:
		return
	_tag.text = "%s [%s G%d]\n%s E:%d Q:%+.1f S:%d" % [
		display_name, role_title, generation,
		state.to_upper(), int(energy), total_reward, score
	]
	if _visor_mat != null:
		var col := Color(0.15, 0.98, 0.92)
		match state:
			"play":
				col = Color(0.25, 1.0, 0.48)
			"rest":
				col = Color(0.35, 0.55, 1.0)
			"teach":
				col = Color(1.0, 0.32, 0.85)
			"explore":
				col = Color(1.0, 0.85, 0.25)
		_visor_mat.albedo_color = col
		_visor_mat.emission = col

func _process(delta: float) -> void:
	survival_seconds += delta
	energy = maxf(0.0, energy - BASE_LIFE_DRAIN * delta)

	# Bob gently to feel alive in 2.5D pixel world
	if _body_root != null:
		var bob := sin(survival_seconds * (7.0 if state == "approach" or state == "explore" else 3.0) + float(agent_index)) * 0.05
		_body_root.position.y = absf(bob)

	# Episode collapse check -> learn from failure and respawn generation
	if energy <= 0.1:
		var fail_s := _encode_state()
		_bellman_update(_last_state_key, _last_action, -25.0, fail_s)
		_release_machine()
		generation += 1
		energy = 75.0
		state = "rest"
		_last_state_key = _encode_state()
		_update_role()
		_refresh_tag()
		return

	# Periodic RL decision + reward tick
	_decision_timer += delta * train_mult
	if _decision_timer >= 1.1:
		_decision_timer = 0.0
		_rl_step()

	# Continuous physical execution of active RL state
	match state:
		"rest":
			energy = minf(100.0, energy + REST_RECOVER * delta)
			if energy >= 88.0:
				state = "idle"
		"teach":
			_teach_timer -= delta
			if _teach_target != null and is_instance_valid(_teach_target):
				_face(_teach_target.global_position)
			if _teach_timer <= 0.0:
				if _teach_target != null and is_instance_valid(_teach_target):
					_transfer_knowledge(_teach_target)
				_teach_target = null
				state = _resume_state
		"play":
			_score_timer += delta * train_mult
			if _score_timer >= 0.45:
				_score_timer = 0.0
				var gain := _rng.randi_range(8, 22)
				score += gain
				# Mastering the arcade game feeds survival energy back into the agent!
				if learned:
					energy = minf(100.0, energy + 1.8)
			play_time += delta * train_mult
			energy = maxf(0.0, energy - PLAY_DRAIN * delta)
			if play_time >= LEARN_PLAY_T:
				learned = true
				var sys := String(_target_machine.get("system", "arcade"))
				mastered_systems[sys] = true
		"approach":
			energy = maxf(0.0, energy - WALK_DRAIN * delta)
			var dest: Vector3 = _target_machine.get("front", global_position)
			if _move_toward(dest, delta):
				var occ = _target_machine.get("occupant")
				if occ == null or occ == self:
					_target_machine["occupant"] = self
					state = "play"
					interactions += 1
					_face(_target_machine.get("pos", dest))
				else:
					_target_machine = {}
					state = "idle"
		"explore":
			energy = maxf(0.0, energy - WALK_DRAIN * delta)
			if _move_toward(_explore_target, delta):
				state = "idle"
		"idle":
			pass

	_save_timer += delta
	if _save_timer >= 10.0 and agent_index == 0:
		_save_timer = 0.0
		save_colony_policy(_agents)

	_update_role()
	_refresh_tag()

func _rl_step() -> void:
	var cur_s := _encode_state()
	var step_reward := 0.35 # baseline reward for staying alive ("LIVE / SURVIVE")
	match state:
		"play":
			step_reward += 2.2 if learned else 1.4
			if energy < 22.0:
				step_reward -= 2.0 # over-playing near exhaustion hurts survival
		"rest":
			step_reward += 1.6 if energy < 55.0 else -0.4
		"teach":
			step_reward += 2.4
		"explore":
			step_reward += 0.45
	_bellman_update(_last_state_key, _last_action, step_reward, cur_s)

	var act := _choose_action(cur_s)
	_last_state_key = cur_s
	_last_action = act

	match act:
		ACT_PLAY:
			if state != "play":
				var m := _nearest_free_machine()
				if not m.is_empty():
					_release_machine()
					_target_machine = m
					state = "approach"
				else:
					state = "explore"
					_pick_explore_point()
		ACT_REST:
			_release_machine()
			state = "rest"
		ACT_TEACH:
			var pupil := _nearby_peer_for_teach()
			if learned and pupil != null:
				_resume_state = "play" if state == "play" else "idle"
				_teach_target = pupil
				_teach_timer = 1.1
				state = "teach"
			else:
				var m2 := _nearest_free_machine()
				if not m2.is_empty() and state != "play":
					_target_machine = m2
					state = "approach"
		ACT_EXPLORE:
			_release_machine()
			_pick_explore_point()
			state = "explore"

func _transfer_knowledge(pupil: Node3D) -> void:
	pupil.set("learned", true)
	pupil.set("taught", true)
	pupil.set("play_time", maxf(float(pupil.get("play_time")), LEARN_PLAY_T))
	# Distill top Q-table entries into peer brain!
	var pq = pupil.get("q_table")
	if pq is Dictionary:
		for k in q_table.keys():
			if not pq.has(k):
				pq[k] = (q_table[k] as Array).duplicate()
			else:
				var mine: Array = q_table[k]
				var theirs: Array = pq[k]
				for i in mini(mine.size(), theirs.size()):
					theirs[i] = lerpf(float(theirs[i]), float(mine[i]), 0.35)
				pq[k] = theirs
	teach_events += 1

func _pick_explore_point() -> void:
	var ang := _rng.randf() * TAU
	var rad := _rng.randf_range(2.5, 9.0)
	_explore_target = _spawn_origin + Vector3(cos(ang) * rad, 0.0, sin(ang) * rad)

func _move_toward(dest: Vector3, delta: float) -> bool:
	var to := dest - global_position
	to.y = 0.0
	var dist := to.length()
	if dist < 0.25:
		return true
	var step := speed * speed_mult * delta
	if step >= dist:
		global_position = Vector3(dest.x, global_position.y, dest.z)
		return true
	global_position += to.normalized() * step
	_face(dest)
	return false

func _face(target_pos: Vector3) -> void:
	var to := target_pos - global_position
	to.y = 0.0
	if to.length() > 0.01:
		rotation.y = atan2(-to.x, -to.z)

func _nearest_free_machine() -> Dictionary:
	var best: Dictionary = {}
	var best_d := INF
	for m in _machines:
		var occ = m.get("occupant")
		if occ != null and occ != self:
			continue
		var d := global_position.distance_to(m.get("front", Vector3.ZERO))
		if d < best_d:
			best_d = d
			best = m
	return best

func _nearby_peer_for_teach() -> Node3D:
	for other in _agents:
		if other == self or not is_instance_valid(other):
			continue
		if not bool(other.get("learned")) and global_position.distance_to(other.global_position) <= 4.5:
			return other
	return null

func _release_machine() -> void:
	if not _target_machine.is_empty():
		if _target_machine.get("occupant") == self:
			_target_machine["occupant"] = null
		_target_machine = {}

func export_brain_dict() -> Dictionary:
	return {
		"name": display_name,
		"directive": DIRECTIVE,
		"role": role_title,
		"generation": generation,
		"survival_seconds": snappedf(survival_seconds, 0.1),
		"score": score,
		"total_reward": snappedf(total_reward, 0.01),
		"q_updates": q_updates,
		"epsilon": snappedf(epsilon, 0.001),
		"mastered_systems": mastered_systems.keys(),
		"q_table": q_table,
	}

func _load_saved_policy() -> void:
	if not FileAccess.file_exists(POLICY_SAVE_PATH):
		return
	var f := FileAccess.open(POLICY_SAVE_PATH, FileAccess.READ)
	if f == null:
		return
	var parsed = JSON.parse_string(f.get_as_text())
	f.close()
	if not (parsed is Dictionary):
		return
	var agents_map = parsed.get("agents", {})
	if agents_map is Dictionary and agents_map.has(display_name):
		var rec: Dictionary = agents_map[display_name]
		generation = maxi(1, int(rec.get("generation", 1)))
		epsilon = clampf(float(rec.get("epsilon", 0.42)), 0.08, 0.5)
		var qt = rec.get("q_table", {})
		if qt is Dictionary:
			q_table = qt.duplicate(true)

static func save_colony_policy(agents: Array) -> bool:
	var out := {
		"directive": DIRECTIVE,
		"saved_unix": int(Time.get_unix_time_from_system()),
		"agent_count": agents.size(),
		"agents": {},
	}
	for a in agents:
		if is_instance_valid(a) and a.has_method("export_brain_dict"):
			var d: Dictionary = a.call("export_brain_dict")
			out["agents"][String(d.get("name", "RL"))] = d
	var f := FileAccess.open(POLICY_SAVE_PATH, FileAccess.WRITE)
	if f == null:
		return false
	f.store_string(JSON.stringify(out, "\t"))
	f.close()
	return true
