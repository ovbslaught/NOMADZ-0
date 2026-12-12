extends Node3D
class_name StormFloodController

signal flood_level_changed(height_m: float)
signal storm_surge_triggered(intensity: float)

@export var water_plane_path: NodePath
@export var min_water_y: float = -1.5
@export var max_water_y: float = 4.2
@export var rise_speed_mps: float = 0.08
@export_range(0.0, 1.0) var storm_intensity: float = 0.35

var current_water_y: float = -1.5
var _rising: bool = false


func _ready() -> void:
	current_water_y = min_water_y
	_apply_water_height()


func _process(delta: float) -> void:
	if not _rising:
		return
	current_water_y = minf(current_water_y + rise_speed_mps * delta, max_water_y)
	_apply_water_height()
	if current_water_y >= max_water_y:
		_rising = false
		storm_surge_triggered.emit(storm_intensity)


func start_flood_surge(intensity: float = 0.75) -> void:
	storm_intensity = clampf(intensity, 0.0, 1.0)
	_rising = true


func reset_flood() -> void:
	_rising = false
	current_water_y = min_water_y
	_apply_water_height()


func _apply_water_height() -> void:
	var plane: Node3D = get_node_or_null(water_plane_path) as Node3D
	if plane != null:
		plane.position.y = current_water_y
	flood_level_changed.emit(current_water_y)
