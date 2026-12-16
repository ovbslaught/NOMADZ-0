# Restored from APRIL-ML/nomadz_machine_pack.json (nomadz-v2-recovered-full).
# Autoload "ShadowProfile". Tracks player-style aggression (0..1); NPCInferenceClient reads it to scale NPC speed.
extends Node

var aggression: float = 0.5


func record_metric(val: float) -> void:
	aggression = clampf(aggression + val, 0.0, 1.0)
