extends Node3D
## Original NOMADZ planetoid route (2026-12-14). Spherical gravity adapter
## for THIS scene only: player_3d.gd physics/process are disabled here (its
## state machine is world-Y), the body, capsule, orbital camera holder,
## Cooper model and sol_* input actions are the existing player_cooper stack.
## Walk the whole sphere (gravity = nearest planet centre), jump, and press
## sol_interact (R / left-stick click) on an orange launch ring to fly to
## the next planet. Planet textures: Screaming Brain Studios CC0 cubemaps
## (assets/planet-surface-skyboxes/License.txt), bottom ground face cropped.

const GRAVITY := 20.0
const FLIGHT_GRAVITY := 12.0
const WALK := 5.0
const RUN := 9.0
const JUMP := 7.5

var planets: Array = []  # {node, center, radius, pad}
var player: CharacterBody3D
var model: Node3D
var cam_holder: Node3D
var anim: AnimationPlayer
var flight_target := -1
var flight_time := 0.0
var flight_airborne := false
var current := 0

func _ready() -> void:
	player = get_node_or_null("Player") as CharacterBody3D
	if player == null:
		push_warning("PLANETOID missing Player node; disabled.")
		set_physics_process(false)
		return
	model = player.get_node_or_null("Model") as Node3D
	cam_holder = player.get_node_or_null("CameraHolder") as Node3D
	anim = player.get_node_or_null("Model/Astronaut/AnimationPlayer") as AnimationPlayer
	for n in ["Planet1", "Planet2", "Planet3"]:
		var p := get_node_or_null(n) as Node3D
		if p == null:
			continue
		var cs := p.get_node_or_null("CollisionShape3D") as CollisionShape3D
		var pad := p.get_node_or_null("LaunchPad") as Node3D
		if cs != null and cs.shape is SphereShape3D and pad != null:
			planets.append({"node": p, "center": p.global_position,
				"radius": (cs.shape as SphereShape3D).radius,
				"pad": pad})
	if planets.is_empty():
		push_warning("PLANETOID no valid Planet nodes; disabled.")
		set_physics_process(false)
		return
	player.set_physics_process(false)
	player.set_process(false)
	var sm := player.get_node_or_null("StateMachine")
	if sm:
		sm.set_process(false)
		sm.set_physics_process(false)
	player.floor_snap_length = 0.6
	print("PLANETOID ready planets=", planets.size())

func nearest_planet() -> int:
	var best := 0
	var best_d := 1e9
	for i in planets.size():
		var d = player.global_position.distance_to(planets[i].center) - planets[i].radius
		if d < best_d: best_d = d; best = i
	return best

func launch_to(idx: int) -> void:
	var t = planets[idx]
	var up = (player.global_position - planets[current].center).normalized()
	var target_point = t.center + (player.global_position - t.center).normalized() * t.radius
	flight_target = idx
	flight_time = 0.0
	flight_airborne = false
	player.floor_snap_length = 0.0
	player.velocity = (target_point - player.global_position).normalized() * 15.0 + up * 5.0
	print("PLANETOID launch to=", idx, " vel=", player.velocity.length())

func _physics_process(delta: float) -> void:
	if player == null or planets.is_empty():
		return
	var cam_x := Input.get_joy_axis(0, 2)
	if abs(cam_x) > 0.15 and cam_holder:
		cam_holder.rotation.y -= cam_x * delta * 2.5
	current = flight_target if flight_target >= 0 and flight_target < planets.size() else nearest_planet()
	var center: Vector3 = planets[current].center
	var up := (player.global_position - center).normalized()
	if up.length() < 0.5: up = Vector3.UP
	player.up_direction = up
	_align(up)
	if flight_target >= 0:
		flight_time += delta
		player.velocity -= up * FLIGHT_GRAVITY * delta
		if not player.is_on_floor(): flight_airborne = true
	else:
		var input := Input.get_vector("sol_left", "sol_right", "sol_forward", "sol_back")
		var cam := cam_holder.get_node_or_null("Camera3D") as Camera3D if cam_holder else null
		var fwd := -cam.global_basis.z if cam else -player.global_basis.z
		fwd = (fwd - up * fwd.dot(up))
		if fwd.length() < 0.05: fwd = -player.global_basis.z
		fwd = fwd.normalized()
		var right := up.cross(-fwd).normalized()
		var wish := (right * input.x - fwd * input.y)
		if wish.length() > 1.0: wish = wish.normalized()
		var speed := RUN if Input.is_action_pressed("sol_run") else WALK
		var tangent := player.velocity - up * player.velocity.dot(up)
		if player.is_on_floor() or wish.length() > 0.05:
			tangent = wish * speed
		var vertical: Vector3
		if player.is_on_floor():
			player.floor_snap_length = 0.6
			if Input.is_action_just_pressed("sol_jump"):
				player.floor_snap_length = 0.0
				vertical = up * JUMP
			else:
				vertical = -up * 2.0
			if Input.is_action_just_pressed("sol_interact"):
				for i in planets.size():
					if player.global_position.distance_to(planets[i].pad.global_position) < 3.5:
						launch_to((i + 1) % planets.size())
						break
		else:
			vertical = up * player.velocity.dot(up) - up * GRAVITY * delta
		if flight_target < 0:
			player.velocity = tangent + vertical
		if wish.length() > 0.05 and model != null:
			var local: Vector3 = player.global_basis.inverse() * wish
			model.rotation.y = lerp_angle(model.rotation.y, atan2(local.x, local.z), delta * 10.0)
	player.move_and_slide()
	if flight_target >= 0 and flight_airborne and flight_time > 0.5 and player.is_on_floor():
		print("PLANETOID landed planet=", flight_target, " pos=", player.global_position,
			" dist_center=", player.global_position.distance_to(planets[flight_target].center))
		flight_target = -1
		player.velocity = Vector3.ZERO
	_update_anim()

func _align(up: Vector3) -> void:
	var fwd := -player.global_basis.z
	fwd = fwd - up * fwd.dot(up)
	if fwd.length() < 0.05:
		fwd = up.cross(Vector3.RIGHT)
		if fwd.length() < 0.05: fwd = up.cross(Vector3.FORWARD)
	fwd = fwd.normalized()
	var z := -fwd
	var x := up.cross(z).normalized()
	player.global_transform.basis = Basis(x, up, z).orthonormalized()

func _update_anim() -> void:
	if anim == null: return
	var want := "Idle"
	if not player.is_on_floor():
		want = "Walk"
	elif player.velocity.length() > 6.5:
		want = "Run"
	elif player.velocity.length() > 2.5:
		want = "Walk"
	if anim.has_animation(want) and anim.current_animation != want:
		anim.play(want, 0.25)
