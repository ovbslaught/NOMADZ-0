# NOMADZ-0 :: ProtonBlade.gd
# Proton Blade weapon system — hitbox, trail, charged strike
extends Node3D
class_name ProtonBlade

signal blade_strike(position: Vector3, damage: float)
signal charge_complete()

@export var blade_length: float = 1.8
@export var base_damage: float = 40.0
@export var charge_time: float = 1.0

@onready var blade_mesh: MeshInstance3D = $BladeMesh
@onready var blade_trail: GPUParticles3D = $BladeTrail
@onready var hitbox: Area3D = $Hitbox
@onready var charge_light: OmniLight3D = $ChargeLight
@onready var audio: AudioStreamPlayer3D = $AudioStreamPlayer3D

var is_active: bool = false
var is_charging: bool = false
var charge_level: float = 0.0
var hit_bodies: Array = []

func _ready() -> void:
	hitbox.connect("body_entered", _on_hitbox_body_entered)
	_set_blade_color(Color(0.0, 1.0, 1.0))  # Cyan default

func _process(delta: float) -> void:
	if is_charging:
		charge_level = min(charge_level + delta / charge_time, 1.0)
		charge_light.light_energy = charge_level * 4.0
		charge_light.light_color = Color(
			charge_level,
			1.0 - charge_level * 0.5,
			1.0 - charge_level
		)
		if charge_level >= 1.0:
			emit_signal("charge_complete")
			_blade_pulse()

func activate() -> void:
	is_active = true
	blade_trail.emitting = true
	hitbox.monitoring = true
	hit_bodies.clear()
	_set_blade_color(Color(0.0, 1.0, 1.0))

func deactivate() -> void:
	is_active = false
	blade_trail.emitting = false
	hitbox.monitoring = false
	is_charging = false
	charge_level = 0.0
	charge_light.light_energy = 0.0

func start_charge() -> void:
	if not is_active:
		return
	is_charging = true
	charge_level = 0.0

func release_charge() -> void:
	if not is_charging:
		return
	is_charging = false
	var charged_damage := base_damage * (1.0 + charge_level * 2.618)
	_strike(charged_damage)
	charge_level = 0.0
	charge_light.light_energy = 0.0

func _strike(damage: float) -> void:
	for body in hitbox.get_overlapping_bodies():
		if body.has_method("take_damage") and body not in hit_bodies:
			body.take_damage(damage)
			hit_bodies.append(body)
			emit_signal("blade_strike", body.global_position, damage)

func _on_hitbox_body_entered(body: Node3D) -> void:
	if not is_active or body in hit_bodies:
		return
	if body.has_method("take_damage"):
		body.take_damage(base_damage)
		hit_bodies.append(body)
		emit_signal("blade_strike", body.global_position, base_damage)

func _set_blade_color(color: Color) -> void:
	if blade_mesh and blade_mesh.get_surface_override_material(0):
		var mat := blade_mesh.get_surface_override_material(0) as StandardMaterial3D
		mat.emission = color
		mat.emission_energy_multiplier = 3.0

func _blade_pulse() -> void:
	var tween := create_tween()
	tween.tween_method(_set_blade_energy, 3.0, 8.0, 0.15)
	tween.tween_method(_set_blade_energy, 8.0, 3.0, 0.15)

func _set_blade_energy(val: float) -> void:
	if blade_mesh and blade_mesh.get_surface_override_material(0):
		var mat := blade_mesh.get_surface_override_material(0) as StandardMaterial3D
		mat.emission_energy_multiplier = val
