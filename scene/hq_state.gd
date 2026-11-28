extends Resource
class_name HQState
# HQ state: the operative, loadout, parameters, and scene choice the
# player makes in the HQ hub. Travels between scenes via the HQBus
# autoload and persists to user://hq_state.tres.
# The 16 operatives in nomads_roster.json are the CURRENTLY SPAWNED
# slice in the Kenney scene — a slice, not the total roster. HQ lets
# Brett pick one of them for now; the codex (models/weights) grows later.

const SCENES: Array = [
	{"id": "city", "name": "City — Kenney City", "scene": "res://scene/nomadz_3d.tscn", "built": true},
	{"id": "ocean", "name": "Ocean — Shoreline", "scene": "res://scene/ocean_3d.tscn", "built": true},
	{"id": "deep_space", "name": "Deep Space", "scene": "res://scene/deep_space_3d.tscn", "built": true},
	{"id": "low_orbit", "name": "Low Orbit", "scene": "res://scene/low_orbit_3d.tscn", "built": true},
	{"id": "desert", "name": "Desert", "scene": "res://scene/hq_stub.tscn", "built": false},
	{"id": "deep_ocean", "name": "Deep Underwater Ocean", "scene": "res://scene/deep_ocean_3d.tscn", "built": true},
	{"id": "cyber_jungle", "name": "Cyber Jungle", "scene": "res://scene/cyber_jungle_3d.tscn", "built": true},
	{"id": "history_timeline", "name": "History — Timeline", "scene": "res://scene/history_timeline_3d.tscn", "built": true},
	{"id": "arcade_island", "name": "Arcade Island", "scene": "res://scene/arcade_island_3d.tscn", "built": true},
	{"id": "ancient_civilization", "name": "Ancient Civilization", "scene": "res://scene/ancient_civilization_3d.tscn", "built": true},
	{"id": "ocean_view", "name": "Ocean View — Greybox", "scene": "res://scene/ocean_view_greybox.tscn", "built": true},
	{"id": "naval_station", "name": "Naval Station — Greybox", "scene": "res://scene/naval_station_greybox.tscn", "built": true},
	{"id": "bayview", "name": "Bayview — Greybox", "scene": "res://scene/bayview_greybox.tscn", "built": true},
]
# Registration pattern for the next scenes (low orbit, deep space,
# cyber jungle, history timelines, ...): one line here — id, name,
# scene file, built flag — and the HQ picker, the stub status label
# and HQBus.enter_scene all follow it. No second registry anywhere.
const LOADOUT_ITEMS: Array = ["arm_cannon", "proton_blade", "hoverboard"]
const USER_PATH := "user://hq_state.tres"

@export var operative_index: int = 3
@export var operative_name: String = "Sol"
@export var operative_role: String = "operative; player"
@export var loadout_arm_cannon: bool = true
@export var loadout_proton_blade: bool = true
@export var loadout_hoverboard: bool = true
@export var sky_color: Color = Color(0.55, 0.75, 0.95, 1.0)
@export var ground_color: Color = Color(0.42, 0.52, 0.38, 1.0)
@export var world_seed: int = 1337
@export var npc_count: int = 16
@export var time_of_day: float = 12.0
@export var selected_scene: String = "city"
@export var active_mission: String = ""
@export var mission_step: int = 0


func scene_entry(scene_id: String) -> Dictionary:
	for s in SCENES:
		if str(s.get("id", "")) == scene_id:
			return s
	return {}


func scene_index(scene_id: String) -> int:
	for i in SCENES.size():
		if str(SCENES[i].get("id", "")) == scene_id:
			return i
	return 0


func is_built(scene_id: String) -> bool:
	var entry := scene_entry(scene_id)
	return bool(entry.get("built", false))


func loadout() -> Dictionary:
	return {
		"arm_cannon": loadout_arm_cannon,
		"proton_blade": loadout_proton_blade,
		"hoverboard": loadout_hoverboard,
	}


func save_to_user() -> void:
	ResourceSaver.save(self, USER_PATH)


static func load_from_user() -> HQState:
	var loaded := load(USER_PATH) as HQState
	if loaded != null:
		return loaded
	return HQState.new()


# Entering the built city scene: write the HQ parameters into
# scene/world_config.tres first, so world.gd reads the HQ values at
# _ready. This is the same file Brett edits himself — HQ is just the
# panel that edits it. Stub scenes never touch it.
func apply_to_world_config() -> void:
	var cfg := load("res://scene/world_config.tres") as WorldConfig
	if cfg == null:
		print("HQ_STATE_CHECK apply_failed world_config_missing")
		return
	cfg.sky_color = sky_color
	cfg.ground_color = ground_color
	cfg.world_seed = world_seed
	var err := ResourceSaver.save(cfg, "res://scene/world_config.tres")
	print("HQ_STATE_CHECK apply_to_world_config seed=", world_seed,
		" sky=", sky_color, " ground=", ground_color, " save_err=", err)
