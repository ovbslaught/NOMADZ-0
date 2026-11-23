extends Node3D
class_name CivVillager
# ANCIENT CIVILIZATION villager (2026-11-22, build-queue 4b) — an
# autonomous civilization NPC, NOT an operative, NOT in
# nomads_roster.json. Real behavior, no faked numbers: a role
# (farmer / builder / trader / guard), needs (food is the scene's
# shared stock; rest is personal energy), states (walk / work /
# rest), walks to its work station, works there while its energy
# lasts, rests in place below 35 energy until 65, then walks back.
# The scene reads these states every sim tick to compute food
# production, tech, building and trade — the villager never invents
# a number, it only reports what it did (work_time, trades).

var agent_index: int = -1
var display_name: String = "Villager-?"
var role: String = "farmer"
var energy: float = 80.0
var state: String = "walk"
var speed: float = 2.2
var work_time: float = 0.0
var trades_completed: int = 0

var _station: Vector3 = Vector3.ZERO
var _trade_timer: float = 0.0

const REST_BELOW := 35.0
const REST_UNTIL := 65.0
const WORK_DRAIN := 4.0
const WALK_DRAIN := 0.5
const REST_RECOVER := 12.0
const TRADE_WORK_T := 2.0


func setup(index: int, pos: Vector3, villager_role: String, station: Vector3,
		start_energy: float, move_speed: float, shirt: Color) -> void:
	agent_index = index
	role = villager_role
	_station = station
	display_name = "Villager-%d-%s" % [index, role]
	energy = start_energy
	speed = move_speed
	position = pos
	name = "Villager%d" % index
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
	skin.albedo_color = Color(0.8, 0.62, 0.45)
	head.material_override = skin
	head.name = "Head"
	head.position = Vector3(0, 1.35, 0)
	add_child(head)
	# Role marker: a small colored cap so a role is visible at a glance.
	var cap := MeshInstance3D.new()
	var cb := BoxMesh.new()
	cb.size = Vector3(0.4, 0.12, 0.4)
	cap.mesh = cb
	var cm := StandardMaterial3D.new()
	cm.albedo_color = _role_color()
	cm.emission_enabled = true
	cm.emission = _role_color()
	cm.emission_energy_multiplier = 0.8
	cap.material_override = cm
	cap.name = "RoleCap"
	cap.position = Vector3(0, 1.62, 0)
	add_child(cap)


func _role_color() -> Color:
	match role:
		"farmer":
			return Color(0.9, 0.75, 0.2)
		"builder":
			return Color(0.85, 0.35, 0.15)
		"trader":
			return Color(0.2, 0.7, 0.9)
		"guard":
			return Color(0.6, 0.6, 0.65)
	return Color(0.5, 0.5, 0.5)


func _process(delta: float) -> void:
	match state:
		"rest":
			energy = minf(100.0, energy + REST_RECOVER * delta)
			if energy >= REST_UNTIL:
				state = "walk"
		"work":
			work_time += delta
			energy = maxf(0.0, energy - WORK_DRAIN * delta)
			if role == "trader":
				_trade_timer += delta
				if _trade_timer >= TRADE_WORK_T:
					_trade_timer = 0.0
					trades_completed += 1
			if energy <= REST_BELOW:
				state = "rest"
		"walk":
			energy = maxf(0.0, energy - WALK_DRAIN * delta)
			if _move_toward(_station, delta):
				state = "work"
			if energy <= REST_BELOW:
				state = "rest"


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
