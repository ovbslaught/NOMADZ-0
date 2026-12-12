extends Node3D
## Fritz, Dec 10 2026 (Brett's correction): NO surfboard -- the silver board
## is Sol's, that's it. Fritz is the blue glitchy one and he just floats,
## relaxed and moving, never a stiff A-pose statue, with a tiny tiny bit of
## stardust around him. "Don't go nuts."
##
## Visual only: this drifts the SKIN node it is attached under. It never
## touches a collision body, a wander brain, or anyone else's transform, so
## the lineup Fritz and the wandering NPC Fritz can share it. Ten specks,
## 3 cm, slow -- if you can count them from across the street it is too much.

const HOVER_M := 0.38       # feet clear of the ground, not flying away
const BOB_M := 0.07
const DRIFT_M := 0.08
const GLITCH_EVERY := 2.8   # one brief 5 cm sideways tear, then gone
const GLITCH_LEN := 0.06
const SPECKS := 10

var _skin: Node3D
var _base_pos := Vector3.ZERO
var _base_rot := Vector3.ZERO
var _t := 0.0
var _ready_done := false

## Call AFTER the skin is positioned/fitted; that pose becomes home.
func setup(skin: Node3D) -> void:
	_skin = skin
	_base_pos = skin.position
	_base_rot = skin.rotation
	_t = randf() * 10.0 # never in lockstep with anything else
	_ready_done = true
	_stardust()

func _stardust() -> void:
	var p := GPUParticles3D.new()
	p.name = "FritzStardust"
	p.amount = SPECKS
	p.lifetime = 2.6
	p.preprocess = 2.6 # already there on the first frame, no pop-in burst
	p.local_coords = true
	p.position = Vector3(0, 1.0, 0)
	p.visibility_aabb = AABB(Vector3(-1.2, -1.2, -1.2), Vector3(2.4, 2.4, 2.4))
	var m := ParticleProcessMaterial.new()
	m.particle_flag_disable_z = false
	m.emission_shape = ParticleProcessMaterial.EMISSION_SHAPE_SPHERE
	m.emission_sphere_radius = 0.55
	m.direction = Vector3(0, 1, 0)
	m.spread = 180.0
	m.gravity = Vector3.ZERO
	m.initial_velocity_min = 0.03
	m.initial_velocity_max = 0.08
	m.scale_min = 0.7
	m.scale_max = 1.3
	m.color = Color(0.45, 0.8, 1.0, 0.8)
	p.process_material = m
	var mat := StandardMaterial3D.new()
	mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	mat.albedo_color = Color(0.45, 0.8, 1.0, 0.8)
	mat.vertex_color_use_as_albedo = true
	var mesh := SphereMesh.new()
	mesh.radius = 0.015
	mesh.height = 0.03
	mesh.radial_segments = 6
	mesh.rings = 3
	mesh.material = mat
	p.draw_pass_1 = mesh
	add_child(p)

func _process(delta: float) -> void:
	if not _ready_done or _skin == null:
		return
	_t += delta
	# Slow, uneven periods so it reads as a body hanging in the air, not a
	# sine-wave elevator. Slight recline + lazy yaw = relaxed, not at attention.
	var glitch := 0.05 if fmod(_t, GLITCH_EVERY) < GLITCH_LEN else 0.0
	_skin.position = _base_pos + Vector3(
		sin(_t * 0.43) * DRIFT_M + glitch,
		HOVER_M + sin(_t * 1.1) * BOB_M + sin(_t * 0.37) * 0.03,
		cos(_t * 0.31) * 0.05)
	_skin.rotation = _base_rot + Vector3(
		-0.07 + sin(_t * 0.9) * 0.03,
		sin(_t * 0.27) * 0.10,
		sin(_t * 0.53) * 0.04)
