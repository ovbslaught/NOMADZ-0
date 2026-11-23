class_name SimClock
extends Node
# NOMADZ-0 sim-game clock (2026-11-23). Sim time drives everything:
# day/night light, crew energy, mission progress, HQ upkeep.
# One sim day = 1440 sim-minutes. time_scale is sim-minutes per real
# second (default 10: a sim day takes 144 s of real play). The director
# also fast-forwards in chunks; fast_forward() is the sim's FF button.

signal day_changed(new_day: int)
signal hour_changed(new_hour: int)

var day: int = 1
var minutes: float = 360.0 # Day 1, 06:00 — dawn over Ocean View.
var time_scale: float = 10.0
var _last_hour: int = 6
var _last_day: int = 1


func hour() -> float:
	return minutes / 60.0


func hour_int() -> int:
	return int(minutes / 60.0) % 24


func sun_factor() -> float:
	# 0 at night, 1 at noon. Sunrise 06:00, sunset 18:00.
	return clampf(sin((hour() - 6.0) / 12.0 * PI), 0.0, 1.0)


func is_day() -> bool:
	return sun_factor() > 0.05


func clock_text() -> String:
	return "Day %d %02d:%02d" % [day, hour_int(), int(minutes) % 60]


func tick(delta: float) -> void:
	advance(delta * time_scale)


func advance(sim_minutes: float) -> void:
	minutes += sim_minutes
	while minutes >= 1440.0:
		minutes -= 1440.0
		day += 1
	if day != _last_day:
		_last_day = day
		day_changed.emit(day)
	if hour_int() != _last_hour:
		_last_hour = hour_int()
		hour_changed.emit(_last_hour)


func fast_forward(sim_minutes: float) -> int:
	# Advance in 10-minute chunks so day rollovers fire per day.
	# Returns the number of whole days that passed.
	var days_before := day
	var left := sim_minutes
	while left > 0.0:
		var step := minf(left, 10.0)
		advance(step)
		left -= step
	return day - days_before
