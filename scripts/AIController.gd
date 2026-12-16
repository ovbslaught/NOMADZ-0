## AIController.gd
## Node — NOMADZ: Signal Descent, ML-RL layer
## Attach as a child of Player.tscn (same pattern as EchoShield/WormholeTether).
##
## Written as a standalone Node with the same method shape as
## godot_rl_agents' AIController2D (get_obs / get_reward / get_action_space /
## set_action) so it becomes a drop-in once that addon is installed — see
## ml/README.md. It does NOT extend AIController2D directly because that
## addon isn't part of this project yet; extending a nonexistent class would
## just break parsing.
##
## Reward/observation sources are all real signals already emitted by
## GameManager/SignalverseManager elsewhere in this codebase — nothing here
## is invented state.

extends Node

# ─── CONFIG ───────────────────────────────────────────────────────────────
@export var reward_fragment: float = 1.0
@export var reward_signal_delta_scale: float = 0.01   ## per point of signal_meter gained
@export var penalty_damage_scale: float = 0.02        ## per point of HP lost
@export var reward_win: float = 10.0
@export var penalty_death: float = -5.0

# ─── STATE ────────────────────────────────────────────────────────────────
var _player: Node = null
var _reward: float = 0.0
var needs_reset: bool = false
var _last_health: int = 0
var _last_signal: float = 0.0

func _ready() -> void:
	_player = get_parent()
	_last_health = GameManager.current_health
	_last_signal = GameManager.signal_meter

	GameManager.cosmic_fragment_collected.connect(_on_fragment)
	GameManager.signal_meter_changed.connect(_on_signal_changed)
	GameManager.health_changed.connect(_on_health_changed)
	GameManager.player_died.connect(_on_player_died)
	SignalverseManager.bleed_event_triggered.connect(_on_bleed_event)

# ─── godot_rl_agents-shaped interface ─────────────────────────────────────
func get_obs() -> Dictionary:
	return {
		"obs": PackedFloat32Array([
			float(GameManager.current_health) / float(GameManager.MAX_HEALTH),
			GameManager.current_fuel / GameManager.MAX_FUEL,
			GameManager.signal_meter / GameManager.MAX_SIGNAL,
			_player.velocity.x if "velocity" in _player else 0.0,
			_player.velocity.y if "velocity" in _player else 0.0,
			1.0 if ("is_on_wall_l" in _player and _player.is_on_wall_l) else 0.0,
			1.0 if ("is_on_wall_r" in _player and _player.is_on_wall_r) else 0.0,
			1.0 if ("jetpack_on" in _player and _player.jetpack_on) else 0.0,
		])
	}

func get_reward() -> float:
	var r := _reward
	_reward = 0.0
	return r

func get_action_space() -> Dictionary:
	## move_x: continuous [-1, 1]; jump/dash/shoot/jetpack/interact: discrete on-off
	return {
		"move_x": {"size": 1, "action_type": "continuous"},
		"buttons": {"size": 5, "action_type": "discrete"},
	}

func set_action(action) -> void:
	if _player == null or not is_instance_valid(_player):
		return
	## TODO: wire into Player's actual input path. Player.gd currently reads
	## Input singleton directly (Input.get_axis/is_action_pressed), so
	## driving it from here means either (a) injecting InputEventActions,
	## or (b) adding an `external_action` override in Player.gd that
	## _handle_movement()/_handle_jump() check before Input.*. Not done yet
	## — this method is the integration point, left as a TODO rather than
	## guessing at an interface Player.gd doesn't currently expose.
	pass

func reset() -> void:
	needs_reset = false
	_reward = 0.0
	_last_health = GameManager.MAX_HEALTH
	_last_signal = 0.0

# ─── reward shaping from real signals ─────────────────────────────────────
func _on_fragment(_fragment_id: String) -> void:
	_reward += reward_fragment

func _on_signal_changed(value: float) -> void:
	var delta := value - _last_signal
	if delta > 0.0:
		_reward += delta * reward_signal_delta_scale
	_last_signal = value

func _on_health_changed(current: int, _maximum: int) -> void:
	var delta := current - _last_health
	if delta < 0:
		_reward += delta * penalty_damage_scale  ## delta already negative
	_last_health = current

func _on_player_died() -> void:
	_reward += penalty_death
	needs_reset = true

func _on_bleed_event(event_type: String, _payload: Dictionary) -> void:
	if event_type == "mother_brain_restored":
		_reward += reward_win
		needs_reset = true
