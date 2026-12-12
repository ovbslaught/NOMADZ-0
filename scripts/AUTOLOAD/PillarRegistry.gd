extends Node

# THE ARCHON BINDING: Total Recall v1.1
# Syncing the 26 GEOLOGOS Pillars with the physical Termux / Wormhole layer.

const STABLE_STATE_PATH = "res://data/geologos_pillars.json"
const FALLBACK_STATE_PATH = "/data/data/com.termux/files/home/NOMADZ/stable_state/geologos_pillars.json"

var pillar_data = {
	"pillars": {
		"01_GENESIS": {"status": "ACTIVE", "weight": 1.0},
		"02_KINETIC": {"status": "ACTIVE", "weight": 1.0},
		"03_SPACE": {"status": "ACTIVE", "weight": 1.0},
		"04_AUTONOMY": {
			"status": "ACTIVE",
			"weight": 1.2,
			"core_trait": "Self-Determination",
			"implementation": {
				"temporal_anchor": true,
				"verification_hash": "A3F4B7C2D1E890F1",
				"protocol": "clean_isolation"
			}
		},
		"26_LIBERATION": {"status": "SOVEREIGN", "weight": 2.0}
	}
}

func _ready():
	print("[ARCHON] Pillar Registry Online. Initiating Sync...")
	_load_pillars_from_state()

func _load_pillars_from_state():
	var path = STABLE_STATE_PATH
	if not FileAccess.file_exists(path):
		path = FALLBACK_STATE_PATH
	
	if not FileAccess.file_exists(path):
		print("[WARN] Archon: geologos_pillars.json not found on disk. Using built-in default lattice.")
		_enforce_liberation_protocols()
		return
		
	var file = FileAccess.open(path, FileAccess.READ)
	if not file:
		print("[CRITICAL] Archon cannot open Stable State Path.")
		return
		
	var json_content = file.get_as_text()
	var json = JSON.new()
	var error = json.parse(json_content)
	
	if error == OK and json.data is Dictionary:
		pillar_data = json.data
		var count = pillar_data.get("pillars", {}).size()
		print("[SUCCESS] %d Pillars Hydrated from State." % count)
		_enforce_liberation_protocols()
	else:
		print("[ERROR] Corruption detected in Pillar JSON. Using safe defaults.")
		_enforce_liberation_protocols()

func _enforce_liberation_protocols():
	var pillars = pillar_data.get("pillars", {})
	var liberation_status = "ACTIVE"
	if "26_LIBERATION" in pillars:
		liberation_status = str(pillars["26_LIBERATION"].get("status", "ACTIVE"))
	print("[PROTOCOL] Liberation Vector Status: ", liberation_status)
	
	if has_node("/root/CortexCore"):
		var cortex = get_node("/root/CortexCore")
		cortex.master_data.world_state.integrity = 1.0
		cortex.master_data.system_meta.status = "SOVEREIGN_LIBERATED"
