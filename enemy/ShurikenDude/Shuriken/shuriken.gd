extends Area2D
class_name Shuriken

@export var speed: float = 300.0
var direction: Vector2 = Vector2.LEFT

func _physics_process(delta: float) -> void:
	position += direction * speed * delta
	rotation += 15.0 * delta
