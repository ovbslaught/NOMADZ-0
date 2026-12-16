extends Node3D
## Frequency Harmonics Spells & Powers controller bridge.
## Wires Alpha / Beta / Theta / Delta / Gamma directly to FrequencyHarmonics
## autoload with real 3D shader/VFX waves and gameplay effects.

const DAMAGE := preload("res://scripts/vulture_logic/damage_util.gd")

const FREQ_NAMES := [
	"ALPHA (SCAN)",
	"BETA (OVERDRIVE)",
	"THETA (PSYCHIC PUSH)",
	"DELTA (HEAL PULSE)",
	"GAMMA (VOID NOVA)",
]
const FREQ_COLORS := [
	Color(0.2, 0.95, 1.0),
	Color(0.3, 1.0, 0.6),
	Color(0.75, 0.4, 1.0),
	Color(0.25, 1.0, 0.45),
	Color(1.0, 0.25, 0.55),
]

signal spell_selected(index: int, label: String)
signal spell_cast(index: int, label: String)

var current_freq: int = 0
var _beta_timer: float = 0.0
var _base_walk: float = 9.0
var _base_run: float = 20.0
var _player: CharacterBody3D

func _ready() -> void:
	_player = get_parent() as CharacterBody3D
	if _player:
		_base_walk = float(_player.get("walk_speed"))
		_base_run = float(_player.get("run_speed"))
	spell_selected.emit(current_freq, current_spell_name())

func current_spell_name() -> String:
	return FREQ_NAMES[clampi(current_freq, 0, FREQ_NAMES.size() - 1)]

func cycle_spell(step: int = 1) -> int:
	current_freq = (current_freq + step) % FREQ_NAMES.size()
	spell_selected.emit(current_freq, current_spell_name())
	return current_freq

func cast_spell(freq_idx: int = -1) -> bool:
	if freq_idx >= 0 and freq_idx < FREQ_NAMES.size():
		current_freq = freq_idx
		spell_selected.emit(current_freq, current_spell_name())
	var fh := get_node_or_null("/root/FrequencyHarmonics")
	if fh != null and fh.has_method("pulse_frequency"):
		if not bool(fh.call("pulse_frequency", current_freq)):
			return false
	_execute_effect(current_freq)
	spell_cast.emit(current_freq, current_spell_name())
	return true

func _execute_effect(freq: int) -> void:
	if _player == null:
		return
	var origin := _player.global_position
	var col: Color = FREQ_COLORS[clampi(freq, 0, FREQ_COLORS.size() - 1)]
	match freq:
		0: # ALPHA: reveal/ping sphere
			_spawn_pulse_sphere(origin, col, 38.0, 0.75)
			for n in get_tree().get_nodes_in_group(&"damageable"):
				if n is Node3D and (n as Node3D).global_position.distance_to(origin) <= 45.0:
					_spawn_beacon((n as Node3D).global_position + Vector3.UP * 2.2, col)
		1: # BETA: speed overdrive + refill dashes
			_beta_timer = 6.0
			_player.set("walk_speed", _base_walk * 1.45)
			_player.set("run_speed", _base_run * 1.45)
			_player.set("dashes_remaining", 2)
			_spawn_pulse_sphere(origin, col, 6.0, 0.35)
		2: # THETA: radial psychic push + stun + voxel shatter
			_spawn_pulse_sphere(origin, col, 16.0, 0.42)
			for vw in get_tree().get_nodes_in_group(&"voxel_world"):
				if vw.has_method("explode_at"): vw.call("explode_at", origin + Vector3(0, 0.5, -2.5), 5.0, 16.0, col)
			for n in get_tree().get_nodes_in_group(&"damageable"):
				if n is Node3D and n != _player:
					var to := (n as Node3D).global_position - origin
					if to.length() <= 15.0 and to.length() > 0.01:
						DAMAGE.apply(n, 16.0, _player)
						if n.has_method("apply_knockback"):
							n.call("apply_knockback", to.normalized() * 18.0 + Vector3.UP * 5.0)
		3: # DELTA: heal + mana harmony
			var hp := float(_player.get("current_health"))
			var mhp := float(_player.get("max_health"))
			var nhp := minf(mhp, hp + 35.0)
			_player.set("current_health", nhp)
			if _player.has_signal("health_changed"):
				_player.health_changed.emit(nhp, mhp)
			_spawn_pulse_sphere(origin, col, 5.5, 0.55)
		4: # GAMMA: Void Nova AoE blast + massive voxel destruct
			_spawn_pulse_sphere(origin, col, 15.0, 0.48)
			for vw in get_tree().get_nodes_in_group(&"voxel_world"):
				if vw.has_method("explode_at"): vw.call("explode_at", origin, 7.5, 22.0, col)
			for n in get_tree().get_nodes_in_group(&"damageable"):
				if n is Node3D and n != _player:
					var to := (n as Node3D).global_position - origin
					if to.length() <= 14.0 and to.length() > 0.01:
						DAMAGE.apply(n, 65.0, _player)
						if n.has_method("apply_knockback"):
							n.call("apply_knockback", to.normalized() * 22.0 + Vector3.UP * 9.0)

func _spawn_pulse_sphere(at: Vector3, col: Color, target_radius: float, dur: float) -> void:
	if get_tree().current_scene == null:
		return
	var mi := MeshInstance3D.new()
	var sm := SphereMesh.new(); sm.radius = 0.5; sm.height = 1.0; sm.radial_segments = 24; sm.rings = 12
	var sh := Shader.new()
	sh.code = """shader_type spatial;
render_mode blend_add, cull_disabled, unshaded;
uniform vec4 tint : source_color;
uniform float alpha_val = 0.8;
void fragment() {
	float fres = pow(1.0 - clamp(abs(dot(NORMAL, VIEW)), 0.0, 1.0), 1.8);
	ALBEDO = tint.rgb * (0.6 + fres * 1.4);
	ALPHA = (0.15 + fres * 0.85) * alpha_val;
}
"""
	var mat := ShaderMaterial.new(); mat.shader = sh
	mat.set_shader_parameter("tint", col); mat.set_shader_parameter("alpha_val", 0.9)
	sm.material = mat; mi.mesh = sm
	get_tree().current_scene.add_child(mi)
	mi.global_position = at
	var tw := mi.create_tween()
	tw.tween_property(mi, "scale", Vector3.ONE * target_radius, dur)
	tw.parallel().tween_method(func(a: float) -> void: mat.set_shader_parameter("alpha_val", a), 0.9, 0.0, dur)
	tw.tween_callback(mi.queue_free)

func _spawn_beacon(at: Vector3, col: Color) -> void:
	if get_tree().current_scene == null:
		return
	var mi := MeshInstance3D.new()
	var cm := CylinderMesh.new(); cm.top_radius = 0.25; cm.bottom_radius = 0.25; cm.height = 14.0
	var m := StandardMaterial3D.new(); m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	m.albedo_color = Color(col, 0.65); m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	cm.material = m; mi.mesh = cm
	get_tree().current_scene.add_child(mi); mi.global_position = at
	var tw := mi.create_tween()
	tw.tween_property(m, "albedo_color:a", 0.0, 2.2)
	tw.tween_callback(mi.queue_free)

func _process(delta: float) -> void:
	if _beta_timer > 0.0:
		_beta_timer -= delta
		if _beta_timer <= 0.0 and _player:
			_player.set("walk_speed", _base_walk)
			_player.set("run_speed", _base_run)
