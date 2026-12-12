extends Node3D
class_name VoxelLodHysteresisDriver

## Hysteresis-driven LOD for voxel chunks. Prevents thrashing on boundary crossings.
## Distance thresholds with hysteresis bands for enter/exit LOD levels.

@export var lod_distances: Array[float] = [16.0, 32.0, 64.0, 128.0]
@export var hysteresis_ratio: float = 0.15
@export var update_interval: float = 0.1

var _player: Node3D
var _chunks: Dictionary = {}  # Vector3i -> chunk node
var _current_lods: Dictionary = {}
var _timer: float = 0.0

func _ready() -> void:
	_player = get_tree().get_first_node_in_group("player")
	if not _player:
		push_warning("VoxelLodHysteresisDriver: no player in group 'player'")

func _process(delta: float) -> void:
	_timer += delta
	if _timer < update_interval:
		return
	_timer = 0.0
	_update_lods()

func register_chunk(chunk_pos: Vector3i, chunk: Node3D) -> void:
	_chunks[chunk_pos] = chunk
	_current_lods[chunk_pos] = 0

func _update_lods() -> void:
	if not _player:
		return
	var player_pos := _player.global_position
	for pos in _chunks:
		var chunk: Node3D = _chunks[pos]
		if not is_instance_valid(chunk):
			continue
		var dist := player_pos.distance_to(chunk.global_position)
		var new_lod := _compute_lod_with_hysteresis(pos, dist)
		if new_lod != _current_lods.get(pos, 0):
			_apply_lod(chunk, new_lod)
			_current_lods[pos] = new_lod

func _compute_lod_with_hysteresis(pos: Vector3i, dist: float) -> int:
	var current := _current_lods.get(pos, 0)
	var lod := 0
	for i in lod_distances.size():
		var threshold := lod_distances[i]
		var hyst := threshold * hysteresis_ratio
		if current <= i:
			if dist > threshold + hyst:
				lod = i + 1
			else:
				break
		else:
			if dist < threshold - hyst:
				lod = i
			else:
				lod = current
				break
	return clampi(lod, 0, lod_distances.size())

func _apply_lod(chunk: Node3D, lod: int) -> void:
	if chunk.has_method("set_lod"):
		chunk.set_lod(lod)
	else:
		chunk.visible = lod < 3  # simple visibility cull for high LOD
