extends Node3D
## One-world merger glue (streaming edition):
## - Defers local spawn vehicles & pilotable spaceship by 1 frame for instant boot.
## - Streams heavy Arcade Island (island.glb at 600, 0, -4200) ON THE FLY when the
##   player approaches within 1650 m, and unloads cleanly beyond 2400 m to save ~500 MB RAM.

const ARCADE_POS := Vector3(600.0, 0.0, -4200.0)
const STREAM_IN_DIST := 1650.0
const STREAM_OUT_DIST := 2400.0

var _arcade_region: Node3D = null
var _beacon: Node3D = null
var _stream_t: float = 0.0
var _player: Node3D = null
var _local_queue: Array[Dictionary] = [
	{"kind": "ship", "path": "res://stages/game_spaceship.tscn"},
	{"kind": "vehicles", "path": "res://vehicles.tscn"},
]
var _local_loading: Dictionary = {}

func _ready() -> void:
	_build_arcade_beacon()
	_player = get_parent().get_node_or_null("Player") as Node3D if get_parent() else null
	_report_player_bones.call_deferred()

func _pump_local_stream() -> void:
	if _local_loading.is_empty():
		if _local_queue.is_empty():
			return
		var item: Dictionary = _local_queue.pop_front()
		var p := String(item["path"])
		if ResourceLoader.exists(p) and ResourceLoader.load_threaded_request(p, "PackedScene") == OK:
			_local_loading = item
		return
	var lp := String(_local_loading["path"])
	var st := ResourceLoader.load_threaded_get_status(lp)
	if st == ResourceLoader.THREAD_LOAD_IN_PROGRESS:
		return
	var item := _local_loading
	_local_loading = {}
	if st == ResourceLoader.THREAD_LOAD_LOADED:
		var ps := ResourceLoader.load_threaded_get(lp) as PackedScene
		if ps != null:
			var inst := ps.instantiate() as Node3D
			if String(item["kind"]) == "ship":
				_attach_spaceship(inst)
			elif String(item["kind"]) == "vehicles":
				_attach_vehicles(inst)
	if _local_queue.is_empty() and _local_loading.is_empty():
		print("ONE_WORLD merge ready (arcade_island streamed on proximity) regions=", get_child_count())

func _build_arcade_beacon() -> void:
	_beacon = Node3D.new()
	_beacon.name = "ArcadeIslandBeacon"
	_beacon.position = ARCADE_POS
	var beam := MeshInstance3D.new()
	var cm := CylinderMesh.new()
	cm.top_radius = 6.0; cm.bottom_radius = 14.0; cm.height = 260.0; cm.radial_segments = 12
	var m := StandardMaterial3D.new()
	m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	m.albedo_color = Color(0.2, 0.95, 1.0, 0.45)
	m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	cm.material = m; beam.mesh = cm; beam.position.y = 130.0
	_beacon.add_child(beam)
	var lbl := Label3D.new()
	lbl.text = "ARCADE ISLAND (FLY / SAIL NORTH)"
	lbl.position = Vector3(0.0, 275.0, 0.0)
	lbl.pixel_size = 0.35
	lbl.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	lbl.modulate = Color(1.0, 0.45, 0.92)
	_beacon.add_child(lbl)
	add_child(_beacon)

func _process(delta: float) -> void:
	_pump_local_stream()
	_stream_t += delta
	if _stream_t < 0.8:
		return
	_stream_t = 0.0
	if _player == null or not is_instance_valid(_player):
		_player = get_parent().get_node_or_null("Player") as Node3D if get_parent() else null
	if _player == null:
		return
	var dist := Vector2(_player.global_position.x - ARCADE_POS.x, _player.global_position.z - ARCADE_POS.z).length()
	if _arcade_region == null and dist <= STREAM_IN_DIST:
		_region_arcade_island()
	elif _arcade_region != null and dist >= STREAM_OUT_DIST:
		_arcade_region.queue_free()
		_arcade_region = null
		print("ONE_WORLD arcade_island unloaded (dist=%.0fm)" % dist)

func _load(path: String) -> Node3D:
	if not ResourceLoader.exists(path):
		push_warning("ONE_WORLD BLOCKED missing scene %s" % path)
		return null
	var ps := ResourceLoader.load(path) as PackedScene
	if ps == null:
		push_warning("ONE_WORLD BLOCKED load failed %s" % path)
		return null
	return ps.instantiate() as Node3D

func _strip_dupes(root: Node) -> int:
	var doomed: Array = []
	for n in root.find_children("*", "", true, false):
		if n is WorldEnvironment or n is DirectionalLight3D or n is Camera3D:
			doomed.append(n)
	for n in doomed:
		if is_instance_valid(n):
			n.free()
	return doomed.size()

func _free_named(root: Node, names: Array) -> void:
	for nm in names:
		var n := root.find_child(nm, true, false)
		if n and is_instance_valid(n):
			n.free()

func _region_arcade_island() -> void:
	var r := _load("res://arcade_island.tscn")
	if r == null:
		return
	_free_named(r, ["Player", "SpaceNebulaNursery"])
	_strip_dupes(r)
	r.position = ARCADE_POS
	add_child(r)
	_free_named(r, ["DeepSpace", "ArcadeOcean"])
	_strip_dupes(r)
	_arcade_region = r
	print("ONE_WORLD arcade_island streamed in at ", r.position, " children=", r.get_child_count())

func _attach_vehicles(r: Node3D) -> void:
	if r == null:
		return
	_strip_dupes(r)
	r.position = Vector3(40, 4, -260)
	add_child(r)
	var props := r.get_node_or_null("Props")
	var kept: Array = []
	if props:
		for c in props.get_children():
			if str(c.name) in ["CrashedShip", "MechSuit"] or c is StaticBody3D:
				kept.append(c.name)
			else:
				c.free()
	print("ONE_WORLD vehicles parked at ", r.position, " kept=", kept)

func _attach_spaceship(r: Node3D) -> void:
	if r == null:
		return
	var ship := r.get_node_or_null("Actors/Spaceship") as Node3D
	if ship == null:
		print("ONE_WORLD BLOCKED spaceship node missing")
		r.free()
		return
	var actors := r.get_node_or_null("Actors")
	if actors != null:
		r.remove_child(actors)
	if ship.get_parent() != null:
		ship.get_parent().remove_child(ship)
	ship.set("piloted", false)
	ship.position = Vector3(24, 5.2, -284)
	add_child(ship)
	r.free()
	print("ONE_WORLD pilotable spaceship ready at ", ship.position)

func _report_player_bones() -> void:
	var player := get_parent().get_node_or_null("Player") if get_parent() else null
	if player == null:
		return
	for n in player.find_children("*", "Skeleton3D", true, false):
		var sk := n as Skeleton3D
		if sk != null:
			print("ONE_WORLD skeleton bones=", sk.get_bone_count())
