# NOMADZ-0 :: core/PlayerController.gd
# Enhanced controller extending NomadzCharacterController3D for unified character rigs.
extends NomadzCharacterController3D
# class_name PlayerController (deduped; canonical in scripts/core/PlayerController.gd)

# Legacy backward-compatibility aliases
@export var air_dash_force: float = 8.0
var air_dashes_remaining: int = 1

func _ready() -> void:
	super._ready()
	# Optional capture mode
	if OS.has_feature("editor") or OS.has_feature("standalone"):
		Input.mouse_mode = Input.MOUSE_MODE_CAPTURED
