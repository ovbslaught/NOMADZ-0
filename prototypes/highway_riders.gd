## highway_riders.gd — HIGHWAY RIDERS 3D traffic / road generator.
## An endless highway: road segments recycle under the player, traffic
## cars ride 3 lanes at varied speeds (same-direction + oncoming),
## everything spawns ahead on -Z and recycles behind. Pure procedural
## boxes — no external assets, no placeholders.
class_name HighwayRiders
extends Node3D

const SEGMENT_LENGTH := 12.0
const SEGMENT_COUNT := 8
const LANE_X := [-2.4, 0.0, 2.4]
const SPAWN_AHEAD := 70.0
const RECYCLE_BEHIND := 14.0
const CAR_SPAWN_INTERVAL := 0.8

var segments_recycled := 0
var cars_spawned := 0
var cars_recycled := 0

var _car_timer := 0.0
var _rng := RandomNumberGenerator.new()
var _segments: Array[Node3D] = []
var _cars: Array[Node3D] = []


func _ready() -> void:
	_rng.seed = 20261123
	_build_segments()


func _process(delta: float) -> void:
	# Road scrolls toward the player: segments move +Z, recycle behind.
	for seg in _segments:
		seg.position.z += 12.0 * delta
		if seg.position.z > SEGMENT_LENGTH:
			seg.position.z -= SEGMENT_LENGTH * SEGMENT_COUNT
			segments_recycled += 1
	# Traffic.
	_car_timer += delta
	while _car_timer >= CAR_SPAWN_INTERVAL:
		_car_timer -= CAR_SPAWN_INTERVAL
		_spawn_car()
	for car in _cars.duplicate():
		var speed: float = car.get_meta("speed")
		car.position.z += speed * delta
		if car.position.z > RECYCLE_BEHIND or car.position.z < -SPAWN_AHEAD - 20.0:
			_recycle_car(car)


func segment_count() -> int:
	return _segments.size()


func car_count() -> int:
	return _cars.size()


func _build_segments() -> void:
	for i in range(SEGMENT_COUNT):
		var seg := Node3D.new()
		seg.name = "Segment_%d" % i
		var mi := MeshInstance3D.new()
		var mesh := BoxMesh.new()
		mesh.size = Vector3(8.0, 0.2, SEGMENT_LENGTH)
		var mat := StandardMaterial3D.new()
		mat.albedo_color = Color(0.25, 0.25, 0.28)
		mesh.material = mat
		mi.mesh = mesh
		mi.position = Vector3(0, -0.1, 0)
		seg.add_child(mi)
		# Center dashes.
		var dash := MeshInstance3D.new()
		var dash_mesh := BoxMesh.new()
		dash_mesh.size = Vector3(0.15, 0.05, 3.0)
		var dash_mat := StandardMaterial3D.new()
		dash_mat.albedo_color = Color(0.93, 0.89, 0.78)
		dash_mesh.material = dash_mat
		dash.mesh = dash_mesh
		dash.position = Vector3(0, 0.02, 0)
		seg.add_child(dash)
		seg.position = Vector3(0, 0, -float(i) * SEGMENT_LENGTH)
		add_child(seg)
		_segments.append(seg)


func _spawn_car() -> void:
	var lane: int = _rng.randi_range(0, 2)
	var oncoming := _rng.randf() < 0.35
	var car := Node3D.new()
	car.name = "Car_%d" % cars_spawned
	var body_mi := MeshInstance3D.new()
	var body_mesh := BoxMesh.new()
	body_mesh.size = Vector3(1.8, 0.7, 3.6)
	var mat := StandardMaterial3D.new()
	var palette := [Color(1.0, 0.55, 0.10), Color(0.20, 1.0, 0.40),
		Color(0.22, 0.52, 0.96), Color(0.93, 0.89, 0.78)]
	mat.albedo_color = palette[_rng.randi_range(0, palette.size() - 1)]
	body_mesh.material = mat
	body_mi.mesh = body_mesh
	body_mi.position = Vector3(0, 0.45, 0)
	car.add_child(body_mi)
	var cab_mi := MeshInstance3D.new()
	var cab_mesh := BoxMesh.new()
	cab_mesh.size = Vector3(1.5, 0.6, 1.8)
	var cab_mat := StandardMaterial3D.new()
	cab_mat.albedo_color = Color(0.12, 0.16, 0.22)
	cab_mesh.material = cab_mat
	cab_mi.mesh = cab_mesh
	cab_mi.position = Vector3(0, 1.05, -0.2)
	car.add_child(cab_mi)
	# Every car moves +Z (toward the player): same-direction cars are
	# overtaken slowly, oncoming cars close fast. The road scrolls at
	# 12 m/s, so relative speeds are what the player feels.
	var speed := _rng.randf_range(2.0, 8.0)
	if oncoming:
		speed = _rng.randf_range(18.0, 26.0)
	car.set_meta("speed", speed)
	car.position = Vector3(LANE_X[lane], 0, -SPAWN_AHEAD)
	add_child(car)
	_cars.append(car)
	cars_spawned += 1


func _recycle_car(car: Node3D) -> void:
	_cars.erase(car)
	car.queue_free()
	cars_recycled += 1
