extends CharacterBody2D
class_name FoxEnemy

var gravity: float = 980.0
var direction: float = -1.0
@export var speed: float = 60.0

func _physics_process(delta: float) -> void:
	if not is_on_floor():
		velocity.y += gravity * delta
	velocity.x = direction * speed
	move_and_slide()
	if is_on_wall():
		direction *= -1.0
