extends Node
# Shield second screen, game side (spec 2026-12-10). HTTP :8791.
# OFF BY DEFAULT: no socket, no firewall prompt, until enabled here or the
# game is launched with  --  --shield-lan . Private/LAN peers only,
# fixed action allowlist, unknown actions ignored. No internet, no account.
@export var enabled := false
@export var port := 8791
var _server := TCPServer.new()
var _player: Node3D
var _spawn := Vector3(0.0, 21.5, -300.0)
var _ship: Node3D
var _caption: Label
const ACTIONS := {"hoverboard": "gear_board", "cannon": "gear_cannon",
	"blade": "gear_blade", "fly": "togglefly"}

func _ready() -> void:
	_player = get_parent().get_node_or_null("Player")
	if "--shield-lan" in OS.get_cmdline_user_args(): enabled = true
	if not enabled: set_process(false); return
	if _server.listen(port) != OK:
		push_warning("LAN second screen: port %d unavailable" % port)
		set_process(false)

func _private(ip: String) -> bool:
	var p := ip.split(".")
	if p.size() != 4: return false
	var a := int(p[0]); var b := int(p[1])
	return a == 127 or a == 10 or (a == 192 and b == 168) \
		or (a == 172 and b >= 16 and b <= 31) or (a == 100 and b >= 64 and b <= 127)

func _process(_d: float) -> void:
	while _server.is_connection_available():
		var peer := _server.take_connection()
		if peer and _private(peer.get_connected_host()):
			_handle(peer)
		elif peer:
			peer.disconnect_from_host()

func _handle(peer: StreamPeerTCP) -> void:
	peer.poll()
	var n := peer.get_available_bytes()
	if n <= 0: peer.disconnect_from_host(); return
	var req := peer.get_utf8_string(mini(n, 8192))
	var body := "{}"
	if req.begins_with("GET /state"):
		var pos := _player.global_position if _player else Vector3.ZERO
		body = JSON.stringify({"x": pos.x, "z": pos.z, "scene": "norfolk"})
	elif req.begins_with("POST /action"):
		var j = JSON.parse_string(req.get_slice("\r\n\r\n", 1))
		var act := str(j.get("action", "")) if j is Dictionary else ""
		body = JSON.stringify({"ok": _do(act), "action": act})
	var out := "HTTP/1.1 200 OK\r\nContent-Type: application/json\r\n" \
		+ "Access-Control-Allow-Origin: *\r\nContent-Length: %d\r\nConnection: close\r\n\r\n%s" \
		% [body.to_utf8_buffer().size(), body]
	peer.put_data(out.to_utf8_buffer())
	peer.disconnect_from_host()

func _do(act: String) -> bool:
	if ACTIONS.has(act) and InputMap.has_action(ACTIONS[act]):
		Input.action_press(ACTIONS[act])
		get_tree().create_timer(0.12).timeout.connect(
			func() -> void: Input.action_release(ACTIONS[act]))
		return true
	match act:
		"summon_spaceship":
			return _summon_spaceship()
		"respawn":
			if _player: _player.global_position = _spawn
			return _player != null
		"time_day", "time_night":
			var sun: DirectionalLight3D = get_parent().get_node_or_null("Sun")
			if sun: sun.light_energy = 1.0 if act == "time_day" else 0.15
			return sun != null
	return false  # map_toggle / character_swap: not built yet, honestly false

# MASTER CONTROL (2026-12-10): one reusable ship, never a pile of copies.
# Uses Brett's BattleSpaceship.obj already in assets/vehicles (same mesh as
# vehicles.tscn, .mtl missing so a dark hull material is applied); a plain
# box hull only if that mesh fails to load. Hovers ahead of the player with
# NO collider, so it can never trap or crush the player. Visual caption
# always (deaf-friendly) - no sound-only feedback.
func _summon_spaceship() -> bool:
	if not _player: return false
	if not is_instance_valid(_ship):
		_ship = get_parent().get_node_or_null("SummonedShip") as Node3D
	if not _ship:
		_ship = Node3D.new()
		_ship.name = "SummonedShip"
		var hull := MeshInstance3D.new()
		var mesh: Mesh = null
		if ResourceLoader.exists("res://assets/vehicles/BattleSpaceship.obj"):
			mesh = load("res://assets/vehicles/BattleSpaceship.obj") as Mesh
		if not mesh:
			var b := BoxMesh.new(); b.size = Vector3(6, 3, 26); mesh = b
		var m := StandardMaterial3D.new()
		m.albedo_color = Color(0.30, 0.32, 0.36)
		m.roughness = 0.55; m.metallic = 0.65
		hull.mesh = mesh; hull.material_override = m
		_ship.add_child(hull)
		var tag := Label3D.new()
		tag.text = "NOMADZ SHIP"
		tag.position = Vector3(0, 7, 0)
		tag.billboard = BaseMaterial3D.BILLBOARD_ENABLED
		tag.font_size = 96; tag.pixel_size = 0.01
		_ship.add_child(tag)
		get_parent().add_child(_ship)
	var fwd := -_player.global_transform.basis.z
	fwd.y = 0.0
	fwd = fwd.normalized() if fwd.length() > 0.01 else Vector3(0, 0, -1)
	_ship.global_position = _player.global_position + fwd * 24.0 + Vector3(0, 9, 0)
	_ship.rotation = Vector3(0, atan2(fwd.x, fwd.z), 0)
	_ship.visible = true
	_show_caption("[ SPACESHIP SUMMONED - hovering ahead of you ]")
	return true

func _show_caption(text: String) -> void:
	if not is_instance_valid(_caption):
		var layer := CanvasLayer.new()
		layer.name = "MasterControlCaption"
		_caption = Label.new()
		_caption.set_anchors_preset(Control.PRESET_CENTER_BOTTOM)
		_caption.position = Vector2(-320, -90)
		_caption.size = Vector2(640, 44)
		_caption.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		_caption.add_theme_font_size_override("font_size", 26)
		layer.add_child(_caption)
		add_child(layer)
	_caption.text = text
	_caption.visible = true
	get_tree().create_timer(4.0).timeout.connect(
		func() -> void: if is_instance_valid(_caption): _caption.visible = false)
