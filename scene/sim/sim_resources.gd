class_name SimResources
extends Node
# NOMADZ-0 sim-game resources (2026-11-23). Four stocks, all numbers:
# supplies (food/fuel — HQ upkeep eats them), signal (intel from
# missions), salvage (materials from missions), morale (crew mood).
# Starting stocks and rates are SIM TUNING, not lore — the sources
# name no quantities. Caps keep the numbers honest.

const CAP_SUPPLIES := 500.0
const CAP_SIGNAL := 999.0
const CAP_SALVAGE := 999.0
const CAP_MORALE := 100.0

var supplies: float = 200.0
var intel: float = 0.0
var salvage: float = 0.0
var morale: float = 70.0


func get_res(kind: String) -> float:
	match kind:
		"supplies":
			return supplies
		"signal":
			return intel
		"salvage":
			return salvage
		"morale":
			return morale
	return 0.0


func add(kind: String, amount: float) -> void:
	match kind:
		"supplies":
			supplies = clampf(supplies + amount, 0.0, CAP_SUPPLIES)
		"signal":
			intel = clampf(intel + amount, 0.0, CAP_SIGNAL)
		"salvage":
			salvage = clampf(salvage + amount, 0.0, CAP_SALVAGE)
		"morale":
			morale = clampf(morale + amount, 0.0, CAP_MORALE)


func spend(kind: String, amount: float) -> bool:
	if get_res(kind) < amount:
		return false
	add(kind, -amount)
	return true


func summary() -> Dictionary:
	return {"supplies": supplies, "signal": intel,
		"salvage": salvage, "morale": morale}
