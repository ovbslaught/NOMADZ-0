extends CharacterBody3D
## NOMADZ embodied agent (AIGP, Dec 12 2026) — one agent as a real node tree.
## Root CharacterBody3D
##   Collision (capsule) / Body (extruded billboard sprite)
##   Senses (Area3D radius + RayCast3D forward)
##   Memory (append-only user:// log) / Brain (existing LLMClient, OFF by
##   default, event-driven only, never per-frame) / Action (wander)
## Identity from the existing codex card CODEX/AGENTS/probe.md:
## Probe, construct field unit built by Bytez, carries the Archon toolkit.
## No RPG stats here — those stay OPEN until Brett sets them. Existing
## agent_body.gd (RL TCP body) and arcade_agent.gd (island trainee) untouched.

var identity_name := "Probe"
var role := "Construct — field unit built by Bytez; carries the Archon toolkit"
var codex_card := "CODEX/AGENTS/probe.md"
var memory_path := "user://probe-memory.log"
var brain_enabled := false
var llm_client_path := NodePath("")
var sense_radius := 12.0
var sensed_sol := false
var memory_lines := 0
var _home := Vector3.ZERO
var _target: Node3D = null
var _waypoint := Vector3.ZERO
var _wp_index := 0
var _senses: Area3D

func setup(pos: Vector3, tex: Texture2D, target: Node3D) -> void:
	name = "Probe"
	position = pos
	_home = pos
	_target = target
	var cs := CollisionShape3D.new(); cs.name = "Collision"
	var cap := CapsuleShape3D.new(); cap.radius = 0.30; cap.height = 1.2
	cs.shape = cap; cs.position = Vector3(0, 0.65, 0); add_child(cs)
	if tex != null:
		for layer in 4:
			var sp := Sprite3D.new(); sp.name = "Body%d" % layer
			sp.texture = tex; sp.hframes = 6; sp.frame = 0
			sp.pixel_size = 1.2 / float(tex.get_height())
			sp.position = Vector3(0, 0.7, -0.03 * float(layer))
			sp.modulate = Color.WHITE.darkened(0.2 * float(layer))
			sp.texture_filter = BaseMaterial3D.TEXTURE_FILTER_NEAREST
			sp.billboard = BaseMaterial3D.BILLBOARD_FIXED_Y
			sp.shaded = false; sp.alpha_cut = SpriteBase3D.ALPHA_CUT_DISCARD
			add_child(sp)
	var tag := Label3D.new(); tag.name = "NameTag"; tag.text = identity_name
	tag.font_size = 48; tag.pixel_size = 0.004; tag.position = Vector3(0, 1.55, 0)
	tag.billboard = BaseMaterial3D.BILLBOARD_ENABLED; add_child(tag)
	_senses = Area3D.new(); _senses.name = "Senses"
	var sc := CollisionShape3D.new(); var sph := SphereShape3D.new()
	sph.radius = sense_radius; sc.shape = sph; _senses.add_child(sc)
	add_child(_senses)
	var ray := RayCast3D.new(); ray.name = "ForwardRay"
	ray.target_position = Vector3(0, 0, -6); ray.position = Vector3(0, 0.8, 0)
	add_child(ray)
	_next_waypoint()

func _next_waypoint() -> void:
	var offsets := [Vector3(5, 0, 0), Vector3(5, 0, 5), Vector3(-5, 0, 5), Vector3(-5, 0, -5)]
	_waypoint = _home + offsets[_wp_index % offsets.size()]
	_wp_index += 1

func remember(line: String) -> void:
	var f := FileAccess.open(memory_path, FileAccess.READ_WRITE)
	if f == null: f = FileAccess.open(memory_path, FileAccess.WRITE)
	if f == null: return
	f.seek_end(); f.store_line(line); f.close()
	memory_lines += 1

func think(prompt: String) -> String:
	# Brain hook: existing LLMClient only, off by default, called on events.
	if not brain_enabled or llm_client_path.is_empty(): return ""
	var client := get_node_or_null(llm_client_path)
	if client == null or not client.has_method("send_prompt"): return ""
	return client.send_prompt(prompt)

func _physics_process(delta: float) -> void:
	if _target != null and not sensed_sol:
		var near := _senses.get_overlapping_bodies().has(_target) \
			or global_position.distance_to(_target.global_position) <= sense_radius
		if near:
			sensed_sol = true
			remember("Probe sensed Sol in Bayview at %s" % str(global_position.round()))
	var to := _waypoint - global_position; to.y = 0.0
	if to.length() < 0.6: _next_waypoint(); to = _waypoint - global_position; to.y = 0.0
	var dir := to.normalized()
	velocity.x = dir.x * 2.0; velocity.z = dir.z * 2.0
	if not is_on_floor(): velocity.y -= 22.0 * delta
	else: velocity.y = 0.0
	if dir.length() > 0.01: rotation.y = atan2(-dir.x, -dir.z)
	move_and_slide()
