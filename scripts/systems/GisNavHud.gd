class_name GisNavHud
extends CanvasLayer

## GisNavHud.gd
## Real-time GPS Navigation, Vehicle Telemetry, and Psy-Fi Sanity Monitor for NOMADZ-0.
## Features dynamic controller glyphs for PS4 DualShock and Nintendo Switch Pro controllers.

@export var player_path: NodePath = NodePath("../BayviewExplorer")
@onready var player: CharacterBody3D = get_node_or_null(player_path)

@onready var coords_label: Label = $HudContainer/Margin/VBox/CoordsLabel
@onready var sector_label: Label = $HudContainer/Margin/VBox/CompassLabel
@onready var landmark_label: Label = $HudContainer/Margin/VBox/LandmarkLabel
@onready var mode_label: Label = $HudContainer/Margin/VBox/PerspectiveLabel
@onready var sanity_label: Label = $HudContainer/Margin/VBox/SanityLabel

# Cosmic horror anomaly coordinates
const CRATER_MONOLITH_LAT: float = 36.9750
const CRATER_MONOLITH_LON: float = -76.2650

const WILLOUGHBY_RIFT_LAT: float = 36.9744
const WILLOUGHBY_RIFT_LON: float = -76.3112

var reality_stability: float = 100.0

func _ready() -> void:
	if player:
		if player.has_signal("perspective_toggled"):
			player.connect("perspective_toggled", Callable(self, "_on_perspective_toggled"))
		if player.has_signal("traversal_mode_changed"):
			player.connect("traversal_mode_changed", Callable(self, "_on_traversal_mode_changed"))
		if player.has_signal("visual_mode_toggled"):
			player.connect("visual_mode_toggled", Callable(self, "_on_visual_mode_toggled"))
	_update_hud_status()

func _process(delta: float) -> void:
	if not player:
		return
	
	var world_pos: Vector3 = player.global_position
	var gps: Dictionary = GisProjectionService.world_to_gps(world_pos)
	
	var lat: float = gps["lat"]
	var lon: float = gps["lon"]
	var alt: float = gps["elevation"]
	
	# 1. Geodetic Coordinates Readout
	var lat_dir: String = "N" if lat >= 0.0 else "S"
	var lon_dir: String = "E" if lon >= 0.0 else "W"
	coords_label.text = "GPS: %08.5f° %s | %08.5f° %s | ALT: %04.1fm MSL" % [abs(lat), lat_dir, abs(lon), lon_dir, alt]
	
	# 2. Sector & Heading
	var sec: Vector2i = GisProjectionService.get_sector_coordinates(world_pos)
	var sec_name: String = GisProjectionService.get_sector_name(sec)
	var yaw_deg: float = wrapf(rad_to_deg(player.rotation.y), 0.0, 360.0)
	var cardinal: String = _get_cardinal(yaw_deg)
	sector_label.text = "SECTOR: [%d, %d] %s | HDG: %03d° [%s]" % [sec.x, sec.y, sec_name, int(yaw_deg), cardinal]
	
	# 3. Nearest Landmark Tracking
	var poi: Dictionary = GisProjectionService.get_nearest_poi(lat, lon)
	var d: float = poi.get("distance_meters", 0.0)
	var pname: String = poi.get("name", "Unknown")
	
	if d < 1000.0:
		landmark_label.text = "POI: %s (%.0fm)" % [pname, d]
	else:
		landmark_label.text = "POI: %s (%.2fkm)" % [pname, d / 1000.0]
		
	# 4. Psy-Fi Reality Stability & Cosmic Resonance
	var dist_monolith: float = GisProjectionService.haversine_distance_meters(lat, lon, CRATER_MONOLITH_LAT, CRATER_MONOLITH_LON)
	var dist_rift: float = GisProjectionService.haversine_distance_meters(lat, lon, WILLOUGHBY_RIFT_LAT, WILLOUGHBY_RIFT_LON)
	var nearest_anomaly_dist: float = minf(dist_monolith, dist_rift)
	
	var target_stability: float = 100.0
	if nearest_anomaly_dist < 1200.0:
		target_stability = clampf((nearest_anomaly_dist / 1200.0) * 100.0, 15.0, 100.0)
		
	reality_stability = lerpf(reality_stability, target_stability, 3.0 * delta)
	
	if sanity_label:
		var status_str: String = "NOMINAL"
		var status_color: Color = Color(0.3, 1.0, 0.7, 1.0)
		if reality_stability < 40.0:
			status_str = "CRITICAL PSYCHIC INVERSION"
			status_color = Color(1.0, 0.1, 0.3, 1.0)
		elif reality_stability < 75.0:
			status_str = "DIMENSIONAL BLEED"
			status_color = Color(1.0, 0.75, 0.2, 1.0)
			
		sanity_label.text = "PSI-INTEGRITY: %05.1f%% [%s] | 14.2 GHz RES" % [reality_stability, status_str]
		sanity_label.modulate = status_color
		
	# 5. Traversal Telemetry & Speed
	_update_hud_status()

func _update_hud_status() -> void:
	if not player or not mode_label:
		return
		
	var trav_name: String = "ON-FOOT"
	match player.current_traversal_mode:
		BayviewPlayerController.TraversalMode.ON_FOOT: trav_name = "ON-FOOT"
		BayviewPlayerController.TraversalMode.HOVERBOARD: trav_name = "HOVERBOARD"
		BayviewPlayerController.TraversalMode.HOVERBIKE: trav_name = "HOVERBIKE"
		
	var cam_name: String = "1ST" if player.current_perspective == BayviewPlayerController.PerspectiveMode.FIRST_PERSON else "3RD"
	var rig_name: String = "MESH" if player.current_visual_mode == BayviewPlayerController.VisualRigMode.RIGGED_3D_MESH else "SPRITE"
	
	var horizontal_speed: float = Vector2(player.velocity.x, player.velocity.z).length()
	var speed_kmh: float = horizontal_speed * 3.6
	
	# Determine active controller prompts (PS4 vs Switch Pro vs Keyboard)
	var prompts: String = _get_controller_prompts()
	
	mode_label.text = "[%s] | CAM: %s | RIG: %s | SPD: %04.1f m/s (%03.0f km/h)\n%s" % [
		trav_name, cam_name, rig_name, horizontal_speed, speed_kmh, prompts
	]

func _get_controller_prompts() -> String:
	var joypads = Input.get_connected_joypads()
	if joypads.size() == 0:
		return "[Space:Jump Shift:Boost V:Cam B:Board H:Bike M:Rig]"
		
	var jname = Input.get_joy_name(joypads[0]).to_lower()
	var guid = Input.get_joy_guid(joypads[0]).to_lower()
	
	# Nintendo Switch Pro check
	if jname.contains("switch") or jname.contains("pro controller") or jname.contains("nintendo") or guid.contains("057e"):
		return "[Switch Pro: B:Jump ZR:Boost R3:Cam X:Board L:Bike D-Up:Rig]"
		
	# PlayStation DualShock 4 / DualSense check
	if jname.contains("dualshock") or jname.contains("dualsense") or jname.contains("ps4") or jname.contains("ps5") or jname.contains("sony") or guid.contains("054c"):
		return "[PS4 DualShock: ✕:Jump R2:Boost R3:Cam △:Board L1:Bike D-Up:Rig]"
		
	# Standard Gamepad fallback
	return "[Gamepad: A:Jump RT:Boost R3:Cam Y:Board LB:Bike D-Up:Rig]"

func _get_cardinal(deg: float) -> String:
	if deg >= 337.5 or deg < 22.5: return "N"
	if deg >= 22.5 and deg < 67.5: return "NE"
	if deg >= 67.5 and deg < 112.5: return "E"
	if deg >= 112.5 and deg < 157.5: return "SE"
	if deg >= 157.5 and deg < 202.5: return "S"
	if deg >= 202.5 and deg < 247.5: return "SW"
	if deg >= 247.5 and deg < 292.5: return "W"
	return "NW"

func _on_perspective_toggled(_is_first_person: bool) -> void:
	_update_hud_status()

func _on_traversal_mode_changed(_new_mode: int) -> void:
	_update_hud_status()

func _on_visual_mode_toggled(_is_3d_mesh: bool) -> void:
	_update_hud_status()
