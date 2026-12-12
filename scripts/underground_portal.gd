@tool
extends Area3D
## NOMADZ-0 underground portal — the DEM terrain has no hole, so entry
## is a trigger, not a pit. Touch the ring, land at the destination.
## Destinations sit well outside the paired trigger; a shared cooldown
## stops any chain-teleport anyway. Player only (CharacterBody3D).

@export var destination := Vector3.ZERO
@export var ring_radius := 3.0
@export var ring_color := Color(0.1, 0.85, 1.0)

static var _last_teleport_msec := 0

func _ready() -> void:
	# Unowned glow ring so the trigger is visible; never bakes into .tscn.
	var mi := MeshInstance3D.new()
	mi.name = "Gen_Ring"
	var torus := TorusMesh.new()
	torus.inner_radius = ring_radius - 0.18
	torus.outer_radius = ring_radius
	torus.rings = 32
	torus.ring_segments = 8
	mi.mesh = torus
	var m := StandardMaterial3D.new()
	m.albedo_color = ring_color
	m.emission_enabled = true
	m.emission = ring_color
	m.emission_energy_multiplier = 2.0
	m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	mi.material_override = m
	add_child(mi)
	if not Engine.is_editor_hint():
		body_entered.connect(_on_body_entered)

func _on_body_entered(body: Node3D) -> void:
	if not (body is CharacterBody3D):
		return
	var now := Time.get_ticks_msec()
	if now - _last_teleport_msec < 1500:
		return
	_last_teleport_msec = now
	_teleport.call_deferred(body as CharacterBody3D)

func _teleport(body: CharacterBody3D) -> void:
	body.velocity = Vector3.ZERO
	body.global_position = destination
