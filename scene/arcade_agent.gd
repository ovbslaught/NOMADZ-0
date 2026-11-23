extends Node3D
class_name ArcadeAgent
# ARCADE ISLAND civ agent (2026-11-22, build-queue 4a) — an autonomous
# civilization NPC, NOT an operative, NOT in nomads_roster.json.
# Real behavior, no faked numbers: energy, states (idle / approach /
# play / rest / teach), walks to the nearest free cabinet, plays
# (score increments on a timer), loses energy while playing, rests to
# recover, and can teach a nearby agent that has not learned yet.
# Cabinets are primitives + glow screens in-scene. No ROMs, no BIOS,
# no emulator/RetroArch core anywhere in this file or scene.

var agent_index: int = -1
var display_name: String = "CivNPC-?"
var energy: float = 80.0
var state: String = "idle"
var score: int = 0
var play_time: float = 0.0
var learned: bool = false
var taught: bool = false
var interactions: int = 0
var teach_events: int = 0
var first_play_time: float = -1.0
var speed: float = 2.5

var _elapsed: float = 0.0
var _score_timer: float = 0.0
var _teach_timer: float = 0.0
var _teach_target: ArcadeAgent = null
var _resume_state: String = "idle"
var _target_machine: Dictionary = {}
var _machines: Array = []
var _agents: Array = []
var _rng := RandomNumberGenerator.new()

const LEARN_PLAY_T := 1.5
const REST_BELOW := 35.0
const REST_UNTIL := 65.0
const PLAY_DRAIN := 6.0
const WALK_DRAIN := 0.5
const REST_RECOVER := 12.0


func setup(index: int, pos: Vector3, start_energy: float, move_speed: float,
		shirt: Color, machines: Array, agents: Array) -> void:
	agent_index = index
	display_name = "CivNPC-%d" % index
	energy = start_energy
	speed = move_speed
	_machines = machines
	_agents = agents
	_rng.seed = 7000 + index * 131
	position = pos
	name = display_name
	var body := MeshInstance3D.new()
	var box := BoxMesh.new()
	box.size = Vector3(0.6, 1.1, 0.6)
	body.mesh = box
	var mat := StandardMaterial3D.new()
	mat.albedo_color = shirt
	mat.roughness = 0.85
	body.material_override = mat
	body.name = "Body"
	body.position = Vector3(0, 0.55, 0)
	add_child(body)
	var head := MeshInstance3D.new()
	var sm := SphereMesh.new()
	sm.radius = 0.28
	sm.height = 0.56
	head.mesh = sm
	var skin := StandardMaterial3D.new()
	skin.albedo_color = Color(0.85, 0.65, 0.5)
	head.material_override = skin
	head.name = "Head"
	head.position = Vector3(0, 1.35, 0)
	add_child(head)
	var visor := MeshInstance3D.new()
	var vb := BoxMesh.new()
	vb.size = Vector3(0.34, 0.1, 0.1)
	visor.mesh = vb
	var vm := StandardMaterial3D.new()
	vm.albedo_color = Color(0.1, 0.9, 0.9)
	vm.emission_enabled = true
	vm.emission = Color(0.1, 0.9, 0.9)
	vm.emission_energy_multiplier = 1.5
	visor.material_override = vm
	visor.name = "Visor"
	visor.position = Vector3(0, 1.38, 0.24)
	add_child(visor)


func _process(delta: float) -> void:
	_elapsed += delta
	match state:
		"rest":
			energy = minf(100.0, energy + REST_RECOVER * delta)
			if energy >= REST_UNTIL:
				state = "idle"
		"teach":
			_teach_timer -= delta
			if _teach_target != null:
				_face(_teach_target.global_position)
			if _teach_timer <= 0.0:
				if _teach_target != null:
					_teach_target.learned = true
					_teach_target.taught = true
					_teach_target.play_time = maxf(_teach_target.play_time, LEARN_PLAY_T)
					teach_events += 1
				_teach_target = null
				state = _resume_state
		"play":
			# A learned player can pause mid-game to teach a neighbour
			# who has not learned yet — the teaching question in §5a.
			if learned:
				var pupil := _nearby_unlearned_pupil()
				if pupil != null:
					state = "teach"
					_teach_timer = 1.2
					_teach_target = pupil
					_resume_state = "play"
					return
			_score_timer += delta
			if _score_timer >= 0.5:
				_score_timer = 0.0
				score += _rng.randi_range(5, 15)
			play_time += delta
			energy = maxf(0.0, energy - PLAY_DRAIN * delta)
			if play_time >= LEARN_PLAY_T:
				learned = true
			if energy <= REST_BELOW:
				_release_machine()
				state = "rest"
		"approach":
			energy = maxf(0.0, energy - WALK_DRAIN * delta)
			var dest: Vector3 = _target_machine.get("front", global_position)
			if _move_toward(dest, delta):
				var occ = _target_machine.get("occupant")
				if occ == null or occ == self:
					_target_machine["occupant"] = self
					state = "play"
					interactions += 1
					if first_play_time < 0.0:
						first_play_time = _elapsed
				else:
					_target_machine = {}
					state = "idle"
		"idle":
			var pupil := _nearby_unlearned_pupil()
			if learned and pupil != null:
				state = "teach"
				_teach_timer = 1.2
				_teach_target = pupil
				_resume_state = "idle"
				return
			var m := _nearest_free_machine()
			if not m.is_empty():
				_target_machine = m
				state = "approach"


func _move_toward(dest: Vector3, delta: float) -> bool:
	var to := dest - global_position
	to.y = 0.0
	var dist := to.length()
	if dist < 0.15:
		return true
	var step := speed * delta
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


func _nearby_unlearned_pupil() -> ArcadeAgent:
	for other in _agents:
		if other == self:
			continue
		var o := other as ArcadeAgent
		if o == null or o.learned:
			continue
		if global_position.distance_to(o.global_position) <= 3.0:
			return o
	return null


func _release_machine() -> void:
	if not _target_machine.is_empty():
		if _target_machine.get("occupant") == self:
			_target_machine["occupant"] = null
		_target_machine = {}
