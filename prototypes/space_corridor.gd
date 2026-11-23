## space_corridor.gd — SPACE CORRIDOR obstacle spawner.
## Obstacles spawn ahead on the -Z axis and drift toward the player
## (+Z) at corridor speed, so the CORRIDOR_SHOOTER mode's constant
## forward thrust reads as flight through a field. Obstacles recycle
## once they pass behind the player. The controller banks the camera
## on turns (see nomadz_mode_controller.gd _corridor()).
class_name SpaceCorridor
extends Node3D

const SPAWN_INTERVAL := 0.5
const SPAWN_AHEAD := 70.0
const RECYCLE_BEHIND := 12.0
const DRIFT_SPEED := 12.0
const LANE_X := 7.0
const MIN_Y := 0.5
const MAX_Y := 8.0

var spawned_total := 0
var recycled_total := 0
var live_count := 0

var _timer := 0.0
var _rng := RandomNumberGenerator.new()
var _obstacles: Array[Node3D] = []


func _ready() -> void:
	_rng.seed = 20261123
	_build_tunnel_rings()


func _process(delta: float) -> void:
	_timer += delta
	while _timer >= SPAWN_INTERVAL:
		_timer -= SPAWN_INTERVAL
		_spawn_obstacle()
	for ob in _obstacles.duplicate():
		ob.position.z += DRIFT_SPEED * delta
		if ob.position.z > RECYCLE_BEHIND:
			_recycle(ob)
	live_count = _obstacles.size()


func obstacle_count() -> int:
	return _obstacles.size()


func _spawn_obstacle() -> void:
	var ob := Node3D.new()
	ob.name = "Obstacle_%d" % spawned_total
	var mi := MeshInstance3D.new()
	var mesh := BoxMesh.new()
	var sx := _rng.randf_range(0.8, 2.4)
	var sy := _rng.randf_range(0.8, 2.4)
	var sz := _rng.randf_range(0.8, 2.4)
	mesh.size = Vector3(sx, sy, sz)
	var mat := StandardMaterial3D.new()
	# Rock grey with a neon-orange edge population for readability.
	mat.albedo_color = Color(1.0, 0.55, 0.10) if _rng.randf() < 0.25 else Color(0.55, 0.55, 0.58)
	mesh.material = mat
	mi.mesh = mesh
	ob.add_child(mi)
	var body := StaticBody3D.new()
	body.collision_layer = 2
	var cs := CollisionShape3D.new()
	var shape := BoxShape3D.new()
	shape.size = Vector3(sx, sy, sz)
	cs.shape = shape
	body.add_child(cs)
	ob.add_child(body)
	ob.position = Vector3(
		_rng.randf_range(-LANE_X, LANE_X),
		_rng.randf_range(MIN_Y, MAX_Y),
		-SPAWN_AHEAD)
	add_child(ob)
	_obstacles.append(ob)
	spawned_total += 1


func _recycle(ob: Node3D) -> void:
	_obstacles.erase(ob)
	ob.queue_free()
	recycled_total += 1


func _build_tunnel_rings() -> void:
	# Guide rings every 10 m so the corridor reads as a tunnel.
	var mat := StandardMaterial3D.new()
	mat.albedo_color = Color(0.20, 1.0, 0.40)
	mat.emission_enabled = true
	mat.emission = Color(0.20, 1.0, 0.40)
	mat.emission_energy_multiplier = 0.6
	for i in range(8):
		var ring := MeshInstance3D.new()
		var torus := TorusMesh.new()
		torus.inner_radius = 8.0
		torus.outer_radius = 8.6
		torus.rings = 8
		torus.ring_segments = 24
		torus.material = mat
		ring.mesh = torus
		ring.position = Vector3(0, 4.0, -float(i) * 10.0)
		add_child(ring)
