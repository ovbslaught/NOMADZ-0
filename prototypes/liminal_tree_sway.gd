## liminal_tree_sway.gd — wind sway for a tree canopy pivot.
## Strong-gust feel from the reel: big trees swaying violently.
class_name LiminalTreeSway
extends Node3D

var phase := 0.0
var amplitude := 0.12
var frequency := 1.7

var _t := 0.0


func _process(delta: float) -> void:
	_t += delta
	# Gusts: slow swell modulating a faster sway, so it reads as wind, not a metronome.
	var gust := 0.6 + 0.4 * sin(_t * 0.35 + phase)
	rotation.z = sin(_t * frequency + phase) * amplitude * gust
	rotation.x = sin(_t * frequency * 0.83 + phase * 1.7) * amplitude * 0.6 * gust
