## liminal_door.gd — the hand opening the wooden front door.
## Pivot sits on the hinge edge; the door swings outward toward the street
## over ~2.5s once the scene starts, then stays open. No input needed.
class_name LiminalDoor
extends Node3D

const OPEN_ANGLE := 1.9
const OPEN_SPEED := 0.85

var opened := false
var _t := 0.0


func _process(delta: float) -> void:
	if opened:
		return
	_t += delta
	# Small beat at the door, then it swings open (outward, toward the street).
	if _t < 0.8:
		return
	rotation.y = minf(OPEN_ANGLE, rotation.y + OPEN_SPEED * delta)
	if rotation.y >= OPEN_ANGLE - 0.001:
		rotation.y = OPEN_ANGLE
		opened = true
