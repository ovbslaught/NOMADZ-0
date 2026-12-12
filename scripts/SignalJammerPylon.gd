extends Node3D
class_name SignalJammerPylon

## Cyber Norfolk VULTURE ECM jammer pylon. Emits directional jam field.

signal jam_activated
signal jam_deactivated

@export var jam_radius: float = 12.0
@export var jam_strength: float = 1.0
@export var active: bool = false

var _pulse_timer: float = 0.0

func _ready() -> void:
	set_process(true)

func _process(delta: float) -> void:
	if not active:
		return
	_pulse_timer += delta
	if _pulse_timer > 2.0:
		_pulse_timer = 0.0
		jam_activated.emit()

func activate() -> void:
	active = true
	jam_activated.emit()

func deactivate() -> void:
	active = false
	jam_deactivated.emit()
