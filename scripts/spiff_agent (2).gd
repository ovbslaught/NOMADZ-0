# duplicate global class disabled 2026-12-10 (canonical file keeps it): class_name SpiffAgent
extends CharacterBody3D
## SolOS v1 — SPIFF's in-world body. Autonomous wander + talk.
## The brain link lives in chat_console.gd; this is the legs.
## Swap the placeholder capsule for the SPIFF pixel sprite (Sprite3D) when ready.

signal dialogue_triggered(line: String)

@export var wander_radius: float = 8.0
@export var walk_speed: float = 2.5
@export var idle_time_range: Vector2 = Vector2(2.0, 5.0)
@export var talk_radius: float = 4.0

enum State { IDLE, WANDER, TALK }
var _state: int = State.IDLE
var _state_timer: float = 0.0
var _home: Vector3
var _target: Vector3
var _player: Node3D
var _model: Node3D
var _billboard  # DirectionalBillboard; untyped so headless runs don't need the class cache

const IDLE_LINES := [
	"Systems nominal. The sun's still there. Good.",
	"Xur's ghost is quiet today. I'll take it.",
	"Gray box, full heart. That's the build.",
	"Half-built beats never-built. Every time.",
]

func _ready() -> void:
	_home = global_position
	_model = get_node_or_null("Model")
	_billboard = get_node_or_null("Billboard")
	floor_snap_length = 0.2
	_set_state(State.IDLE)

func _physics_process(delta: float) -> void:
	_player = get_tree().get_first_node_in_group("player") as Node3D
	if _player and global_position.distance_to(_player.global_position) <= talk_radius:
		_set_state(State.TALK)
	else:
		_state_timer -= delta
		match _state:
			State.IDLE:
				if _state_timer <= 0.0:
					_set_state(State.WANDER)
			State.WANDER:
				_move_toward_target(delta)
				if _state_timer <= 0.0 or global_position.distance_to(_target) < 0.5:
					_set_state(State.IDLE)
			State.TALK:
				_face(_player.global_position, delta)
				velocity.x = move_toward(velocity.x, 0.0, 10.0 * delta)
				velocity.z = move_toward(velocity.z, 0.0, 10.0 * delta)

	if not is_on_floor():
		velocity.y -= ProjectSettings.get_setting("physics/3d/default_gravity") * delta
	else:
		velocity.y = -0.1
	move_and_slide()

func _set_state(s: int) -> void:
	if _state == s:
		return
	_state = s
	if _billboard:
		_billboard.set_base_animation(&"walk" if s == State.WANDER else &"idle")
	match s:
		State.IDLE:
			_state_timer = randf_range(idle_time_range.x, idle_time_range.y)
			velocity.x = 0.0
			velocity.z = 0.0
		State.WANDER:
			var a := randf() * TAU
			var d := randf_range(2.0, wander_radius)
			_target = _home + Vector3(cos(a) * d, 0, sin(a) * d)
			_state_timer = 12.0
		State.TALK:
			dialogue_triggered.emit(IDLE_LINES[randi() % IDLE_LINES.size()])

func _move_toward_target(delta: float) -> void:
	var to := _target - global_position
	to.y = 0.0
	if to.length() > 0.1:
		var dir := to.normalized()
		velocity.x = dir.x * walk_speed
		velocity.z = dir.z * walk_speed
		_face(_target, delta)
	else:
		velocity.x = 0.0
		velocity.z = 0.0

func _face(point: Vector3, delta: float) -> void:
	if _model == null:
		return
	var to := point - global_position
	to.y = 0.0
	if to.length() > 0.05:
		_model.rotation.y = lerp_angle(_model.rotation.y, atan2(-to.x, -to.z), 8.0 * delta)
