extends Area3D

signal collected(value: int)

@export var value: int = 10
@export var spin_speed: float = 2.0

var collected_flag: bool = false

func _ready() -> void:
	body_entered.connect(_on_body_entered)

func _process(delta: float) -> void:
	if collected_flag:
		return
	rotate_y(spin_speed * delta)
	position.y = 1.2 + sin(Time.get_ticks_msec() * 0.003) * 0.15

func _on_body_entered(body: Node3D) -> void:
	if collected_flag or not body.is_in_group("player"):
		return
	collected_flag = true
	collected.emit(value)
	if GameCoordinator:
		GameCoordinator.emit_civ_event("uridium_collected", {"value": value, "pos": position})
	print("Uridium collected: ", value)
	queue_free()
