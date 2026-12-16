extends CharacterBody3D
## Synapse owns WHAT state (Idle/Wander). Beehave owns HOW (movement leaf).
## Hostile NPCs also join group "damageable" with HP, hit flash, knockback, and respawn.

var brain: SynapseSequenceState
var _t := 0.0

var max_health: float = 100.0
var health: float = 100.0
var is_hostile: bool = false
var _knockback: Vector3 = Vector3.ZERO
var _respawn_t: float = 0.0
var _spawn_pos: Vector3 = Vector3.ZERO

func _ready() -> void:
	_spawn_pos = global_position
	brain = SynapseSequenceState.new(&"npc", [SynapseState.new(&"Idle"), SynapseState.new(&"Wander")])
	brain.enter()
	if "CRYPTID" in name.to_upper():
		is_hostile = true
		add_to_group(&"damageable")
	if has_node("/root/Console"):
		get_node("/root/Console").add_command("ai_state", func() -> void: print("AI state: ", current_state()), 0, 0, "Print test NPC Synapse state.")

func current_state() -> StringName:
	return brain.selected_state.name if brain else &"Idle"

func apply_knockback(impulse: Vector3) -> void:
	_knockback += impulse
	velocity += impulse

func take_damage(amount: float, _source: Node = null) -> float:
	if _respawn_t > 0.0:
		return 0.0
	var dealt := clampf(amount, 0.0, health)
	health -= dealt
	_flash_hit()
	if health <= 0.0:
		_respawn_t = 6.0
		visible = false
		set_physics_process(false)
		remove_from_group(&"damageable")
	return dealt

func _flash_hit() -> void:
	for n in find_children("*", "MeshInstance3D", true, false):
		var mi := n as MeshInstance3D
		if mi:
			var fm := StandardMaterial3D.new()
			fm.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
			fm.albedo_color = Color(1.0, 0.25, 0.2, 0.8)
			fm.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
			mi.material_overlay = fm
			get_tree().create_timer(0.14).timeout.connect(func() -> void:
				if is_instance_valid(mi): mi.material_overlay = null)

func _physics_process(delta: float) -> void:
	_t += delta
	if _t >= 3.0:
		_t = 0.0
		brain.advance()
	if _knockback.length() > 0.1:
		velocity.x += _knockback.x * delta * 8.0
		velocity.z += _knockback.z * delta * 8.0
		velocity.y = maxf(velocity.y, _knockback.y)
		_knockback = _knockback.lerp(Vector3.ZERO, minf(1.0, delta * 7.0))

func _process(delta: float) -> void:
	if _respawn_t > 0.0:
		_respawn_t -= delta
		if _respawn_t <= 0.0:
			health = max_health
			global_position = _spawn_pos
			visible = true
			set_physics_process(true)
			if is_hostile:
				add_to_group(&"damageable")
