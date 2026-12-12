# ==============================================================================
# NOMADZ-0 // PINBALL-IN-YOUR-OWN-MINE & ATOMIC-WEST CANTINA ECONOMY
# "Crash. Dig. Gamble. Drink. The frontier never ended — it just went underground."
# Implements:
#   1. Persistent Destructible Voxel Mine Strata (4 depth layers)
#   2. Pinball-in-Your-Own-Mine Physics (Plasma Ball + Carved Wall Ricochet +
#      Uridium Bumpers + Twin Subterranean Electro-Flippers)
#   3. Poker-and-Booze Cantina Power Economy (Dead Man's Hand 8x Multiplier +
#      Frontier Tonic Overdrive Buffs)
# ==============================================================================
extends Node3D

const STRATA_NAMES: Array[String] = [
	"DEPTH_01::ATOMIC_MESA_CRUST",
	"DEPTH_02::RUST_SHALE_CAVERN",
	"DEPTH_03::URIDIUM_CRYSTAL_VEIN",
	"DEPTH_04::CANTINA_VAULT_BASALT"
]

var voxel_strata_grid: Dictionary = {}
var carved_tunnels: Array[Vector3i] = []
var uridium_chips: int = 100
var pinball_score: int = 0
var active_multiplier: int = 1
var active_poker_hand: String = "HIGH_CARD_SOLAR_ACE"
var active_tonic_buff: String = "NONE"
var bumper_hits: int = 0

var pinball_node: Node3D = null
var pinball_vel: Vector3 = Vector3.ZERO
var left_flipper: Node3D = null
var right_flipper: Node3D = null
var bumpers: Array[Vector3] = [
	Vector3(-2.0, 2.5, -3.0),
	Vector3(2.0, 2.8, -4.0),
	Vector3(0.0, 3.2, -5.5),
	Vector3(-1.5, 1.8, -6.5),
	Vector3(1.5, 1.8, -6.5)
]

func _ready() -> void:
	_build_voxel_strata()
	_build_pinball_mine_rig()
	# Execute initial tunnel carve + pinball launch + cantina poker hand
	carve_tunnel_path([
		Vector3i(0, 3, -2),
		Vector3i(0, 2, -3),
		Vector3i(-1, 2, -4),
		Vector3i(1, 2, -5),
		Vector3i(0, 1, -6)
	])
	drink_frontier_tonic("URIDIUM_CACTUS_RYE")
	launch_mine_pinball(Vector3(1.35, 0.8, -4.2))
	for step_i in range(12):
		step_pinball_physics(0.05)
	trigger_flippers()
	deal_cantina_poker_hand()
	var vh_ok := has_node("VoxelHammer")
	var pc_ok := has_node("ProtonCharge")
	var ck_ok := has_node("CosmicKeyFragment")
	if pc_ok and $ProtonCharge.has_method("activate"):
		$ProtonCharge.activate()
	print("[PinballMineCantina] Initialized Underground Frontier | CarvedVoxels=%d | BumperHits=%d | Hand=%s (%dx) | Tonic=%s | UridiumChips=%d | Score=%d | VoxelHammer=%s | ProtonCharge=%s | CosmicKeyFragment=%s" % [
		carved_tunnels.size(),
		bumper_hits,
		active_poker_hand,
		active_multiplier,
		active_tonic_buff,
		uridium_chips,
		pinball_score,
		str(vh_ok),
		str(pc_ok),
		str(ck_ok)
	])

func _build_voxel_strata() -> void:
	var strata_root := Node3D.new()
	strata_root.name = "DestructibleVoxelStrata"
	add_child(strata_root)
	for y in range(4):
		for x in range(-3, 4):
			for z in range(-8, -1):
				var coord := Vector3i(x, y, z)
				voxel_strata_grid[coord] = {
					"layer": STRATA_NAMES[y],
					"intact": true,
					"uridium_yield": (4 - y) * 15
				}

func _build_pinball_mine_rig() -> void:
	# Rich subterranean Atomic-West Cantina & Pinball Mine environment lighting
	var world_env := WorldEnvironment.new()
	world_env.name = "CantinaWorldEnvironment"
	var env := Environment.new()
	var sky := Sky.new()
	var sky_mat := ProceduralSkyMaterial.new()
	sky_mat.sky_top_color = Color(0.18, 0.12, 0.24, 1.0)
	sky_mat.sky_horizon_color = Color(0.55, 0.32, 0.18, 1.0)
	sky_mat.ground_bottom_color = Color(0.16, 0.12, 0.10, 1.0)
	sky_mat.ground_horizon_color = Color(0.42, 0.25, 0.15, 1.0)
	sky.sky_material = sky_mat
	env.background_mode = Environment.BG_SKY
	env.sky = sky
	env.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	env.ambient_light_color = Color(0.72, 0.62, 0.55, 1.0)
	env.ambient_light_energy = 1.6
	env.tonemap_mode = Environment.TONE_MAPPER_ACES
	env.glow_enabled = true
	world_env.environment = env
	add_child(world_env)

	var dir_light := DirectionalLight3D.new()
	dir_light.name = "CantinaKeyLight"
	dir_light.rotation_degrees = Vector3(-42.0, 30.0, 0.0)
	dir_light.light_color = Color(1.0, 0.92, 0.80, 1.0)
	dir_light.light_energy = 2.4
	add_child(dir_light)

	# Ground floor collision + visible basalt/copper mine floor mesh
	var floor_body := StaticBody3D.new()
	floor_body.name = "CantinaFloorBody"
	var col := CollisionShape3D.new()
	var box := BoxShape3D.new()
	box.size = Vector3(40.0, 1.0, 40.0)
	col.shape = box
	col.position = Vector3(0.0, -0.5, 0.0)
	floor_body.add_child(col)
	var floor_mesh := MeshInstance3D.new()
	var f_box := BoxMesh.new()
	f_box.size = Vector3(40.0, 1.0, 40.0)
	var f_mat := StandardMaterial3D.new()
	f_mat.albedo_color = Color(0.28, 0.22, 0.18, 1.0)
	f_mat.roughness = 0.65
	f_mat.metallic = 0.25
	f_box.material = f_mat
	floor_mesh.mesh = f_box
	floor_mesh.position = Vector3(0.0, -0.5, 0.0)
	floor_body.add_child(floor_mesh)
	add_child(floor_body)

	# Visible Uridium Bumper Towers & Cantina Neon Arch in foreground
	var bumper_mat := StandardMaterial3D.new()
	bumper_mat.albedo_color = Color(0.15, 0.88, 0.95, 1.0)
	bumper_mat.metallic = 0.8
	bumper_mat.roughness = 0.2
	bumper_mat.emission_enabled = true
	bumper_mat.emission = Color(0.1, 0.75, 0.9, 1.0)
	bumper_mat.emission_energy_multiplier = 1.4
	for b_idx in range(bumpers.size()):
		var b_cyl := MeshInstance3D.new()
		b_cyl.name = "UridiumBumper_%d" % b_idx
		var cyl := CylinderMesh.new()
		cyl.top_radius = 0.55
		cyl.bottom_radius = 0.65
		cyl.height = 1.4
		cyl.material = bumper_mat
		b_cyl.mesh = cyl
		b_cyl.position = Vector3(bumpers[b_idx].x, 0.7, bumpers[b_idx].z)
		add_child(b_cyl)

	pinball_node = MeshInstance3D.new()
	pinball_node.name = "PlasmaMinePinball"
	var sphere := SphereMesh.new()
	sphere.radius = 0.35
	sphere.height = 0.7
	var ball_mat := StandardMaterial3D.new()
	ball_mat.albedo_color = Color(1.0, 0.65, 0.15, 1.0)
	ball_mat.metallic = 0.9
	ball_mat.roughness = 0.1
	ball_mat.emission_enabled = true
	ball_mat.emission = Color(1.0, 0.45, 0.1, 1.0)
	ball_mat.emission_energy_multiplier = 1.8
	sphere.material = ball_mat
	pinball_node.mesh = sphere
	pinball_node.position = Vector3(0.0, 1.1, -2.5)
	add_child(pinball_node)

	var flip_mat := StandardMaterial3D.new()
	flip_mat.albedo_color = Color(0.92, 0.22, 0.15, 1.0)
	flip_mat.metallic = 0.7
	flip_mat.roughness = 0.25
	var flip_mesh := BoxMesh.new()
	flip_mesh.size = Vector3(1.1, 0.35, 0.3)
	flip_mesh.material = flip_mat

	left_flipper = MeshInstance3D.new()
	left_flipper.name = "LeftElectroFlipper"
	(left_flipper as MeshInstance3D).mesh = flip_mesh
	left_flipper.position = Vector3(-1.4, 0.35, -1.8)
	add_child(left_flipper)

	right_flipper = MeshInstance3D.new()
	right_flipper.name = "RightElectroFlipper"
	(right_flipper as MeshInstance3D).mesh = flip_mesh
	right_flipper.position = Vector3(1.4, 0.35, -1.8)
	add_child(right_flipper)

func carve_tunnel_path(coords: Array[Vector3i]) -> void:
	for c in coords:
		if voxel_strata_grid.has(c) and voxel_strata_grid[c]["intact"]:
			voxel_strata_grid[c]["intact"] = false
			carved_tunnels.append(c)
			uridium_chips += int(voxel_strata_grid[c]["uridium_yield"])

func drink_frontier_tonic(tonic_id: String) -> void:
	active_tonic_buff = tonic_id + "::OVERDRIVE_FLIPPER_2X"
	active_multiplier = max(active_multiplier, 2)

func launch_mine_pinball(impulse: Vector3) -> void:
	if pinball_node:
		pinball_node.position = Vector3(0.0, 2.4, -2.2)
		pinball_vel = impulse

func step_pinball_physics(dt: float) -> void:
	if not pinball_node:
		return
	pinball_node.position += pinball_vel * dt
	# Ricochet off carved mine shaft walls
	if absf(pinball_node.position.x) > 2.2:
		pinball_vel.x = -pinball_vel.x * 1.05
		pinball_score += 50 * active_multiplier
	if pinball_node.position.z < -7.0 or pinball_node.position.z > -1.2:
		pinball_vel.z = -pinball_vel.z * 1.05
		pinball_score += 75 * active_multiplier
	# Check Uridium bumper collisions
	for b_pos in bumpers:
		if pinball_node.position.distance_to(b_pos) < 1.8:
			bumper_hits += 1
			var bounce_dir: Vector3 = (pinball_node.position - b_pos).normalized()
			if bounce_dir.length_squared() < 0.01:
				bounce_dir = Vector3(0.5, 0.2, 0.8).normalized()
			pinball_vel = bounce_dir * 4.5
			pinball_score += 250 * active_multiplier
			uridium_chips += 25 * active_multiplier

func trigger_flippers() -> void:
	if left_flipper and right_flipper:
		left_flipper.rotation_degrees.y = 32.0
		right_flipper.rotation_degrees.y = -32.0
	pinball_vel = Vector3(0.4, 1.2, -5.0)
	pinball_score += 500 * active_multiplier

func deal_cantina_poker_hand() -> void:
	# Dead Man's Hand (Aces & Eights) triggered when bumper_hits >= 1
	if bumper_hits >= 1:
		active_poker_hand = "DEAD_MANS_HAND_ACES_AND_EIGHTS"
		active_multiplier = 8
		var jackpot: int = 400 * active_multiplier
		uridium_chips += jackpot
		pinball_score += jackpot
