## hub_portal_switcher.gd — HUB PORTAL SWITCHER (linchpin).
## Builds the 4 island-hub kiosks (SOLARUS / ARCADE / EMULATORS / RETRO)
## at the clone hub's positions, each with an Area3D trigger. Walking
## into a kiosk calls player.set_mode(...) for that kiosk's mode and
## swaps the active level node via ResourceLoader.load_threaded_request()
## — zero stutter, the load happens on a thread while the hub keeps
## running. The old level is freed only after the new one instantiates.
##
## Kiosk -> mode -> level:
##   SOLARUS   -> ISOMETRIC         -> res://scene/ocean_view_greybox.tscn
##   ARCADE    -> CORRIDOR_SHOOTER  -> res://prototypes/levels/space_corridor.tscn
##   EMULATORS -> SIDE_SCROLL_25D   -> res://scene/arcade_island_3d.tscn
##   RETRO     -> FREE_ROAM_3D      -> res://scene/nomadz_3d.tscn
## FLIGHT_SIM has no kiosk — reach it by cycling L1/R1 on the controller.
class_name HubPortalSwitcher
extends Node3D

const KIOSK_DEFS := {
	"SOLARUS": {
		"pos": Vector3(-8, 0, -8), "color": Color(0.20, 1.0, 0.40),
		"mode": 3, "level": "res://scene/ocean_view_greybox.tscn",
	},
	"ARCADE": {
		"pos": Vector3(8, 0, -8), "color": Color(1.0, 0.55, 0.10),
		"mode": 1, "level": "res://prototypes/levels/space_corridor.tscn",
	},
	"EMULATORS": {
		"pos": Vector3(-8, 0, 8), "color": Color(0.20, 1.0, 0.40),
		"mode": 2, "level": "res://scene/arcade_island_3d.tscn",
	},
	"RETRO": {
		"pos": Vector3(8, 0, 8), "color": Color(1.0, 0.55, 0.10),
		"mode": 0, "level": "res://scene/nomadz_3d.tscn",
	},
}

var player: NomadzModeController
var active_level: Node
var current_kiosk := ""

var _pending_path := ""
var _pending_kiosk := ""
var _triggers := {}


func _ready() -> void:
	player = _find_player()
	_build_kiosks()
	print("[HubPortalSwitcher] ready — kiosks: ", list_kiosks(),
		" player=", player != null)


func _find_player() -> NomadzModeController:
	var nodes := get_tree().get_nodes_in_group("nomadz_player")
	if not nodes.is_empty():
		return nodes[0] as NomadzModeController
	return get_node_or_null("../Player") as NomadzModeController


func list_kiosks() -> Array[String]:
	var out: Array[String] = []
	for k in KIOSK_DEFS.keys():
		out.append(k)
	return out


func kiosk_trigger(kiosk_name: String) -> Area3D:
	return _triggers.get(kiosk_name, null)


func kiosk_mode(kiosk_name: String) -> int:
	if not KIOSK_DEFS.has(kiosk_name):
		return -1
	return KIOSK_DEFS[kiosk_name]["mode"]


func kiosk_level(kiosk_name: String) -> String:
	if not KIOSK_DEFS.has(kiosk_name):
		return ""
	return KIOSK_DEFS[kiosk_name]["level"]


func load_status() -> int:
	if _pending_path == "":
		return ResourceLoader.THREAD_LOAD_INVALID_RESOURCE
	return ResourceLoader.load_threaded_get_status(_pending_path)


## Enter a kiosk: set the player's mode AND start the threaded level
## load. Returns a plain-language description of what happened.
func enter_kiosk(kiosk_name: String) -> String:
	if not KIOSK_DEFS.has(kiosk_name):
		return "no such kiosk: " + kiosk_name
	var def: Dictionary = KIOSK_DEFS[kiosk_name]
	current_kiosk = kiosk_name
	var mode: int = def["mode"]
	var level: String = def["level"]
	if player != null:
		player.set_mode(mode)
	_pending_path = level
	_pending_kiosk = kiosk_name
	ResourceLoader.load_threaded_request(level)
	print("[HubPortalSwitcher] kiosk ", kiosk_name, " -> mode ",
		player.mode_name(mode) if player != null else str(mode),
		" loading ", level, " (threaded)")
	return "kiosk " + kiosk_name + " mode=" + str(mode) + " level=" + level


func _process(_delta: float) -> void:
	if _pending_path == "":
		return
	var status := ResourceLoader.load_threaded_get_status(_pending_path)
	if status == ResourceLoader.THREAD_LOAD_LOADED:
		var packed := ResourceLoader.load_threaded_get(_pending_path) as PackedScene
		var path := _pending_path
		_pending_path = ""
		if packed == null:
			print("[HubPortalSwitcher] ERROR: threaded load returned null for ", path)
			return
		_swap_level(packed, _pending_kiosk, path)
	elif status == ResourceLoader.THREAD_LOAD_FAILED:
		print("[HubPortalSwitcher] ERROR: threaded load FAILED for ", _pending_path)
		_pending_path = ""


func _swap_level(packed: PackedScene, kiosk_name: String, path: String) -> void:
	var inst := packed.instantiate()
	if active_level != null:
		active_level.queue_free()
		active_level = null
	active_level = inst
	add_child(inst)
	print("[HubPortalSwitcher] level swapped: ", kiosk_name, " -> ", path,
		" (", inst.name, ")")


func _on_kiosk_body_entered(body: Node3D, kiosk_name: String) -> void:
	if body.is_in_group("nomadz_player"):
		print("[HubPortalSwitcher] player entered kiosk: ", kiosk_name)
		enter_kiosk(kiosk_name)


func _on_kiosk_body_exited(body: Node3D, kiosk_name: String) -> void:
	if body.is_in_group("nomadz_player") and current_kiosk == kiosk_name:
		print("[HubPortalSwitcher] player left kiosk: ", kiosk_name)


# ---------------------------------------------------------------- build helpers

func _mat(color: Color) -> StandardMaterial3D:
	var m := StandardMaterial3D.new()
	m.albedo_color = color
	return m


func _box(parent: Node, size: Vector3, pos: Vector3, color: Color) -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	var mesh := BoxMesh.new()
	mesh.size = size
	mesh.material = _mat(color)
	mi.mesh = mesh
	mi.position = pos
	parent.add_child(mi)
	return mi


func _build_kiosks() -> void:
	for k in KIOSK_DEFS.keys():
		var def: Dictionary = KIOSK_DEFS[k]
		var pos: Vector3 = def["pos"]
		var color: Color = def["color"]
		var kiosk := Node3D.new()
		kiosk.name = "Kiosk_" + k
		kiosk.position = pos
		add_child(kiosk)
		# Chunky toy kiosk: plinth, neon body, cap.
		_box(kiosk, Vector3(2.4, 0.4, 1.2), Vector3(0, 0.2, 0), Color(0.45, 0.42, 0.40))
		_box(kiosk, Vector3(2.0, 2.6, 0.8), Vector3(0, 1.7, 0), color)
		_box(kiosk, Vector3(2.3, 0.5, 1.0), Vector3(0, 3.2, 0),
			Color(0.20, 1.0, 0.40) if color == Color(1.0, 0.55, 0.10) else Color(1.0, 0.55, 0.10))
		var label := Label3D.new()
		label.text = k
		label.position = Vector3(0, 4.0, 0)
		label.font_size = 128
		label.pixel_size = 0.008
		label.modulate = Color(0.93, 0.89, 0.78)
		label.outline_size = 12
		label.billboard = BaseMaterial3D.BILLBOARD_ENABLED
		kiosk.add_child(label)
		# Trigger: hero only (player collision_layer = 8, like the
		# clone hub's hero). The island body (layer 1) must NOT trip it.
		var area := Area3D.new()
		area.name = "Trigger"
		area.collision_mask = 8
		var acs := CollisionShape3D.new()
		var ashape := BoxShape3D.new()
		ashape.size = Vector3(4, 3, 4)
		acs.shape = ashape
		acs.position = Vector3(0, 1.5, 0)
		area.add_child(acs)
		kiosk.add_child(area)
		area.body_entered.connect(_on_kiosk_body_entered.bind(k))
		area.body_exited.connect(_on_kiosk_body_exited.bind(k))
		_triggers[k] = area
