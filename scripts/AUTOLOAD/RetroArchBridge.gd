extends Node
class_name RetroArchBridge

const ROM_BASE = "/storage/emulated/0/Roms"
var roms_database: Dictionary = {}
var active_game: String = ""

signal game_started(title: String)
signal rom_scan_complete(count: int)

func _ready() -> void:
	_scan_roms()

func _scan_roms() -> void:
	var total_found := 0
	var dir := DirAccess.open(ROM_BASE)
	if dir:
		dir.list_dir_begin()
		var file_name = dir.get_next()
		while file_name != "":
			if dir.current_is_dir() and not file_name.begins_with("."):
				roms_database[file_name] = []
			file_name = dir.get_next()
		dir.list_dir_end()
	rom_scan_complete.emit(total_found)

func launch_game(system: String, rom_name: String) -> void:
	active_game = "%s/%s" % [system, rom_name]
	game_started.emit(active_game)

func get_games_for_system(system: String) -> Array:
	return roms_database.get(system, [])
