# res://autoload/EventBus.gd
## Central Statically Typed Global Signal Bus for NOMADZ-0
## Decouples entities, biomes, post-processing shaders, UI, and telemetry.
# class_name EventBusNode removed 20261212-0147: byte-identical duplicate of res://autoloads/ (canonical autoload); global class lives there.
extends Node

## Player & Entity Telemetry
signal player_spawned(player_node: Node)
signal player_health_changed(current_hp: float, max_hp: float)
signal player_died()
signal anomaly_detected(anomaly_id: String, intensity: float)

## World & Biome Routing
signal mode_change_requested(mode_id: int)
signal mode_changed(mode_id: int, mode_name: String)
signal scene_change_requested(target_scene: String)

## Visual & Shader Shocks (Atomic Age Aesthetic Rigs)
signal crt_glitch_triggered(duration: float, intensity: float)
signal radiation_pulse_emitted(origin: Vector3, radius: float)
signal atomic_filter_toggled(enabled: bool)

## Hardware & Storage Telemetry
signal telemetry_heartbeat_emitted(payload: Dictionary)

func _ready() -> void:
	name = "EventBus"
	process_mode = Node.PROCESS_MODE_ALWAYS
	print("[EventBus] Global Signal Bus online and ready.")
