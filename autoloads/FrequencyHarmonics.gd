extends Node
## NOMADZ-0 Frequency Harmonics System
## Governs psychic frequencies: Alpha, Beta, Theta, Delta, Gamma

enum Frequency {
	ALPHA,  # 8-12 Hz: Reveal hidden Signalverse entities
	BETA,   # 12-30 Hz: Speed boost + phase-shift
	THETA,  # 4-8 Hz: Mind control / calm entities
	DELTA,  # <4 Hz: Deep meditation / heal + memory
	GAMMA   # >30 Hz: Destabilize reality / create voids
}

signal frequency_pulsed(freq_type: Frequency, mana_spent: int, corruption_delta: float)
signal mana_changed(current: float, maximum: float)

var mana: float = 100.0
var max_mana: float = 100.0
var mana_regen_rate: float = 6.5
var world_corruption: float = 0.0  # 0.0 (pure order) to 1.0 (pure chaos)

func _process(delta: float) -> void:
	if mana < max_mana:
		mana = minf(max_mana, mana + mana_regen_rate * delta)
		mana_changed.emit(mana, max_mana)

func pulse_frequency(freq: Frequency) -> bool:
	var cost := 10.0
	var c_delta := 0.02
	match freq:
		Frequency.ALPHA: cost = 10.0; c_delta = 0.02
		Frequency.BETA: cost = 20.0; c_delta = 0.04
		Frequency.THETA: cost = 15.0; c_delta = 0.03
		Frequency.DELTA: cost = 25.0; c_delta = 0.05
		Frequency.GAMMA: cost = 30.0; c_delta = 0.10
	
	if mana < cost:
		return false
	
	mana -= cost
	world_corruption = clamp(world_corruption + c_delta, 0.0, 1.0)
	frequency_pulsed.emit(freq, int(cost), c_delta)
	print("[NOMADZ-0] Frequency pulsed: %d | Mana: %.1f | Corruption: %.2f" % [freq, mana, world_corruption])
	return true
