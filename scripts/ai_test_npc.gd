extends CharacterBody3D
## Synapse owns WHAT state (Idle/Wander/Chase/Attack). Beehave owns HOW (movement leaf).
## Hostile rigged enemies join group "damageable", aggro/chase the player, telegraph &
## melee-attack, take knockback + hit flash, display live HP tag, and respawn cleanly.

var brain: SynapseSequenceState
var _t := 0.0

var max_health: float = 100.0
var health: float = 100.0
var is_hostile: bool = false
var aggro_range: float = 24.0
var attack_range: float = 2.6
var attack_damage: float = 10.0
var _attack_cool: float = 0.0
var _knockback: Vector3 = Vector3.ZERO
var _respawn_t: float = 0.0
var _spawn_pos: Vector3 = Vector3.ZERO
var _base_label: String = ""
var _name_tag: Label3D = null

static var _hit_mat: StandardMaterial3D = null

func _ready() -> void:
	_spawn_pos = global_position
	_base_label = String(name)
	_name_tag = get_node_or_null("NameTag") as Label3D
	brain = SynapseSequenceState.new(&"npc", [SynapseState.new(&"Idle"), SynapseState.new(&"Wander")])
	brain.enter()
	var up := name.to_upper()
	if is_hostile or "CRYPTID" in up or "CYCLOPS" in up or "SENTINEL" in up or "ARACHNID" in up or "PARATROOPA" in up or "BLOODFANG" in up or "GOLEM" in up or "COCKROACH" in up:
		is_hostile = true
		add_to_group(&"damageable")
		add_to_group(&"enemies")
		_refresh_hp_tag()
	if _hit_mat == null:
		_hit_mat = StandardMaterial3D.new()
		_hit_mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		_hit_mat.albedo_color = Color(1.0, 0.22, 0.18, 0.78)
		_hit_mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	if has_node("/root/Console"):
		get_node("/root/Console").add_command("ai_state", func() -> void: print("AI state: ", current_state()), 0, 0, "Print test NPC Synapse state.")

func current_state() -> StringName:
	return brain.selected_state.name if brain else &"Idle"

func _refresh_hp_tag() -> void:
	if _name_tag == null:
		_name_tag = get_node_or_null("NameTag") as Label3D
	if _name_tag != null and is_hostile:
		_name_tag.text = "%s  [%.0f/%.0f]" % [_base_label, maxf(0.0, health), max_health]

func apply_knockback(impulse: Vector3) -> void:
	_knockback += impulse
	velocity += impulse

func take_damage(amount: float, _source: Node = null) -> float:
	if _respawn_t > 0.0:
		return 0.0
	var dealt := clampf(amount, 0.0, health)
	health -= dealt
	_flash_hit()
	_refresh_hp_tag()
	if health <= 0.0:
		_respawn_t = 8.0
		visible = false
		set_physics_process(false)
		remove_from_group(&"damageable")
	return dealt

func _flash_hit() -> void:
	if get_tree() == null:
		return
	for n in find_children("*", "MeshInstance3D", true, false):
		var mi := n as MeshInstance3D
		if mi != null:
			mi.material_overlay = _hit_mat
			get_tree().create_timer(0.14).timeout.connect(func() -> void:
				if is_instance_valid(mi):
					mi.material_overlay = null)

func _physics_process(delta: float) -> void:
	_attack_cool = maxf(0.0, _attack_cool - delta)
	_t += delta
	if _t >= 3.0:
		_t = 0.0
		brain.advance()
	if _knockback.length() > 0.1:
		velocity.x += _knockback.x * delta * 8.0
		velocity.z += _knockback.z * delta * 8.0
		velocity.y = maxf(velocity.y, _knockback.y)
		_knockback = _knockback.lerp(Vector3.ZERO, minf(1.0, delta * 7.0))

func try_melee_player(player: Node3D) -> bool:
	if not is_hostile or _attack_cool > 0.0 or player == null:
		return false
	if global_position.distance_to(player.global_position) > attack_range:
		return false
	_attack_cool = 1.45
	if player.has_method("take_damage"):
		player.call("take_damage", attack_damage, self)
	_flash_hit()
	return true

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
				_refresh_hp_tag()
