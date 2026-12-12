extends Node3D
# ARCADE ISLAND training agent — healed 2026-12-10 from the 2026-11-22
# arcade-mirror agent (energy/idle/approach/play/rest/teach, seeded).
# No class_name (cannot collide with an older copy), no old SceneBase deps,
# no ROMs/BIOS/emulator. Taller human-proportioned procedural figure.
# Island influence hooks: train_mult / speed_mult / resting_forced.

var agent_index: int = -1
var display_name: String = "Trainee-?"
var energy: float = 80.0
var state: String = "idle"
var score: int = 0
var play_time: float = 0.0
var learned: bool = false
var taught: bool = false
var interactions: int = 0
var teach_events: int = 0
var speed: float = 2.8
var train_mult: float = 1.0
var speed_mult: float = 1.0

var _score_timer: float = 0.0
var _teach_timer: float = 0.0
var _teach_target: Node3D = null
var _resume_state: String = "idle"
var _target_machine: Dictionary = {}
var _machines: Array = []
var _agents: Array = []
var _rng := RandomNumberGenerator.new()
var _tag: Label3D

const LEARN_PLAY_T := 1.5
const REST_BELOW := 35.0
const REST_UNTIL := 65.0
const PLAY_DRAIN := 6.0
const WALK_DRAIN := 0.5
const REST_RECOVER := 12.0

func setup(index: int, pos: Vector3, start_energy: float, move_speed: float,
		shirt: Color, machines: Array, agents: Array) -> void:
	agent_index = index
	display_name = "Trainee-%d" % index
	energy = start_energy
	speed = move_speed
	_machines = machines
	_agents = agents
	_rng.seed = 7000 + index * 131
	position = pos
	name = display_name
	_part(Vector3(0.13, 0.85, 0.15), Vector3(-0.11, 0.43, 0), Color(0.10, 0.11, 0.18))
	_part(Vector3(0.13, 0.85, 0.15), Vector3(0.11, 0.43, 0), Color(0.10, 0.11, 0.18))
	_part(Vector3(0.42, 0.62, 0.24), Vector3(0, 1.16, 0), shirt)          # torso
	_part(Vector3(0.10, 0.58, 0.12), Vector3(-0.30, 1.14, 0), shirt.darkened(0.25))
	_part(Vector3(0.10, 0.58, 0.12), Vector3(0.30, 1.14, 0), shirt.darkened(0.25))
	var head := MeshInstance3D.new()
	var sm := SphereMesh.new(); sm.radius = 0.14; sm.height = 0.32
	sm.radial_segments = 16; sm.rings = 8
	head.mesh = sm
	var skin := StandardMaterial3D.new(); skin.albedo_color = Color(0.78, 0.62, 0.50)
	head.material_override = skin; head.position = Vector3(0, 1.66, 0)
	add_child(head)
	_part(Vector3(0.24, 0.07, 0.05), Vector3(0, 1.68, -0.13), Color(0.1, 0.9, 0.9), true)
	_tag = Label3D.new()
	_tag.font_size = 48; _tag.pixel_size = 0.004
	_tag.position = Vector3(0, 2.05, 0)
	_tag.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	_tag.modulate = Color(0.75, 0.95, 1.0)
	_tag.outline_size = 8; _tag.outline_modulate = Color(0, 0, 0.05)
	add_child(_tag)
	_refresh_tag()

func _part(size: Vector3, pos: Vector3, c: Color, glow: bool = false) -> void:
	var mi := MeshInstance3D.new()
	var b := BoxMesh.new(); b.size = size; mi.mesh = b
	var m := StandardMaterial3D.new(); m.albedo_color = c; m.roughness = 0.8
	if glow:
		m.emission_enabled = true; m.emission = c; m.emission_energy_multiplier = 1.6
	mi.material_override = m; mi.position = pos
	add_child(mi)

func _refresh_tag() -> void:
	if _tag: _tag.text = "%s %d" % [state.to_upper(), score]

func _process(delta: float) -> void:
	match state:
		"rest":
			energy = minf(100.0, energy + REST_RECOVER * delta)
			if energy >= REST_UNTIL: state = "idle"
		"teach":
			_teach_timer -= delta
			if _teach_target != null: _face(_teach_target.global_position)
			if _teach_timer <= 0.0:
				if _teach_target != null:
					_teach_target.learned = true
					_teach_target.taught = true
					_teach_target.play_time = maxf(_teach_target.play_time, LEARN_PLAY_T)
					teach_events += 1
				_teach_target = null
				state = _resume_state
		"play":
			if learned:
				var pupil := _nearby_unlearned_pupil()
				if pupil != null:
					state = "teach"; _teach_timer = 1.2
					_teach_target = pupil; _resume_state = "play"
					_refresh_tag(); return
			_score_timer += delta * train_mult
			if _score_timer >= 0.5:
				_score_timer = 0.0
				score += _rng.randi_range(5, 15)
			play_time += delta * train_mult
			energy = maxf(0.0, energy - PLAY_DRAIN * delta)
			if play_time >= LEARN_PLAY_T: learned = true
			if energy <= REST_BELOW:
				_release_machine(); state = "rest"
		"approach":
			energy = maxf(0.0, energy - WALK_DRAIN * delta)
			var dest: Vector3 = _target_machine.get("front", global_position)
			if _move_toward(dest, delta):
				var occ = _target_machine.get("occupant")
				if occ == null or occ == self:
					_target_machine["occupant"] = self
					state = "play"; interactions += 1
					_face(_target_machine.get("pos", dest))
				else:
					_target_machine = {}; state = "idle"
		"idle":
			var pupil := _nearby_unlearned_pupil()
			if learned and pupil != null:
				state = "teach"; _teach_timer = 1.2
				_teach_target = pupil; _resume_state = "idle"
				_refresh_tag(); return
			var m := _nearest_free_machine()
			if not m.is_empty():
				_target_machine = m; state = "approach"
	_refresh_tag()

func _move_toward(dest: Vector3, delta: float) -> bool:
	var to := dest - global_position; to.y = 0.0
	var dist := to.length()
	if dist < 0.15: return true
	var step := speed * speed_mult * delta
	if step >= dist:
		global_position = Vector3(dest.x, global_position.y, dest.z); return true
	global_position += to.normalized() * step
	_face(dest)
	return false

func _face(target_pos: Vector3) -> void:
	var to := target_pos - global_position; to.y = 0.0
	if to.length() > 0.01: rotation.y = atan2(-to.x, -to.z)

func _nearest_free_machine() -> Dictionary:
	var best: Dictionary = {}; var best_d := INF
	for m in _machines:
		var occ = m.get("occupant")
		if occ != null and occ != self: continue
		var d := global_position.distance_to(m.get("front", Vector3.ZERO))
		if d < best_d: best_d = d; best = m
	return best

func _nearby_unlearned_pupil() -> Node3D:
	for other in _agents:
		if other == self or other.learned: continue
		if global_position.distance_to(other.global_position) <= 3.0: return other
	return null

func _release_machine() -> void:
	if not _target_machine.is_empty():
		if _target_machine.get("occupant") == self: _target_machine["occupant"] = null
		_target_machine = {}
