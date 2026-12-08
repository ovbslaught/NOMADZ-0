extends Node3D

## WORLD SEED (2026-11-30, Brett: "just do it").
## Static core + procedural growth — the first area of the planet world.
##
## Static core (hand-built, in world_seed.tscn — layout/markers/rules
## only): sand beach + ocean floor + water (ocean_water.gdshader) +
## rocks/pebbles + the Drive structures (ccity_building_set_1,
## Atlanta office building). Norfolk is area one.
##
## Procedural growth (terrain.gd, seed 1337 from world_config.tres):
## 15 m chunks generate around the player as they travel away from
## the core. The core sits INSIDE terrain.gd's existing city exclusion
## rect (x -36..36, z -72..16), so no voxel column grows through the
## beach — the world grows outward from the static core, not over it.
##
## The Player here is the sketchpad Player: player_3d.gd + the
## ModelSwapper (every rigged model swappable) + hoverboard/bicycle.
## Vehicles/weapons roster (Brett): spaceship, hoverboard, muscle car,
## blaster, blade, grappling hook. Hoverboard + bicycle already ride
## on player_3d.gd; the car mode lives on the PC PlayerController;
## spaceship / blaster / blade / grappling hook are NOT built yet —
## roster, not wired. Do not claim them in-game.
##
## Planet-world shape (Brett, 2026-11-30): a small globe you travel
## on, parallel universe to parallel universe, all stitched together
## — NOT the whole planet. Like Minecraft the build STICKS (persistent,
## so he can watch his SIVs grow) but the characters are real cool
## rigged models, not blocks. Norfolk first, next areas generate
## procedurally as you travel city to city.

const CORE_MIN := Vector2(-36.0, -72.0)
const CORE_MAX := Vector2(36.0, 16.0)

var _t := 0.0
var _reported := false


func _ready() -> void:
	var cfg = load("res://scene/world_config.tres") as WorldConfig
	var seed := 1337
	if cfg != null:
		seed = cfg.world_seed
	print("WORLD_SEED ready seed=", seed,
		" core_rect x[", CORE_MIN.x, "..", CORE_MAX.x,
		"] z[", CORE_MIN.y, "..", CORE_MAX.y, "]",
		" player=", _player_pos(),
		" terrain=", get_node_or_null("Terrain") != null)


func _process(delta: float) -> void:
	_t += delta
	if not _reported and _t > 1.0:
		_reported = true
		print("WORLD_SEED running t=", snappedf(_t, 0.1),
			" player=", _player_pos(),
			" chunks=", _chunk_count())


func _player_pos() -> Vector3:
	var p := get_node_or_null("Player") as Node3D
	if p == null:
		return Vector3.ZERO
	return p.global_position


func _chunk_count() -> int:
	var terrain := get_node_or_null("Terrain")
	if terrain == null or not ("chunks" in terrain):
		return -1
	return (terrain as Node).get("chunks").size()
