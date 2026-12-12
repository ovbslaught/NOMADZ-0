extends Node3D
## NOMADZ-0 depth mood: fog colour/distance follow the player's Y.
## Paths default to ../../Player + ../../WorldEnvironment when instanced
## under the main scene; standalone they resolve to nothing and it stays inert.
## Surface = the scene's own fog, captured at ready and restored above
## y=-12 (2026-12-10: Norfolk pink fever fog 350-2200 m, no longer forced
## off); sewers green-dark; tunnels blue; deep ocean near-black blue;
## crater violet. No lights spawned.

@export var player_path: NodePath
@export var world_environment_path: NodePath

var _player: Node3D
var _env: Environment
var _surface := {}

func _ready() -> void:
	_player = get_node_or_null(player_path) as Node3D
	if _player == null:
		_player = get_node_or_null("../../Player") as Node3D
	var we := get_node_or_null(world_environment_path) as WorldEnvironment
	if we == null:
		we = get_node_or_null("../../WorldEnvironment") as WorldEnvironment
	if we:
		_env = we.environment
	if _env:
		_surface = {"on": _env.fog_enabled, "mode": _env.fog_mode,
			"col": _env.fog_light_color, "begin": _env.fog_depth_begin,
			"end": _env.fog_depth_end, "sky": _env.fog_sky_affect}
	set_process(_player != null and _env != null)

func _process(_delta: float) -> void:
	var y := _player.global_position.y
	if y > -12.0:
		_env.fog_enabled = _surface.on
		_env.fog_mode = _surface.mode
		_env.fog_sky_affect = _surface.sky
		_apply_fog(_surface.col, _surface.begin, _surface.end)
		return
	_env.fog_enabled = true
	_env.fog_mode = Environment.FOG_MODE_DEPTH
	# [y_top, colour, depth_begin, depth_end] per band, lerped by band only
	# (hard bands are fine: shafts are the transitions).
	if y > -55.0:        # sewers / steam
		_apply_fog(Color(0.03, 0.06, 0.04), 8.0, 120.0)
	elif y > -130.0:     # tunnels
		_apply_fog(Color(0.03, 0.05, 0.10), 15.0, 260.0)
	elif y > -260.0:     # deep ocean / trenches
		_apply_fog(Color(0.01, 0.03, 0.08), 10.0, 200.0)
	else:                # crater, Kaela's domain
		_apply_fog(Color(0.07, 0.03, 0.12), 40.0, 700.0)

func _apply_fog(col: Color, begin: float, end: float) -> void:
	_env.fog_light_color = col
	_env.fog_depth_begin = begin
	_env.fog_depth_end = end
