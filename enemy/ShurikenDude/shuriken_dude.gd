extends CharacterBody2D
class_name ShurikenDude

@export var throw_interval: float = 2.0
var timer: float = 0.0

func _physics_process(delta: float) -> void:
	timer += delta
	if timer >= throw_interval:
		timer = 0.0
		# throw shuriken logic
