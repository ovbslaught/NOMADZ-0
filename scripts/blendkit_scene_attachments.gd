class_name BlendKitSceneAttachments
extends Node3D
## Attaches promoted BlendKit (.glb/.blend) and Sketchfab (.glb/.obj) assets
## directly to project scenes. Handles PackedScene, Mesh (.obj), and runtime
## GLTFDocument fallback when a promoted .glb has not been imported yet.

@export var scene_profile: String = "norfolk"

const PROFILES := {
	"norfolk": [
		{
			"name": "BK_FuturisticSpeeder",
			"path": "res://assets/bk_assets/models/futuristic_speeder/futuristic_speeder.glb",
			"pos": Vector3(18, 4.9, -285),
			"rot": Vector3(0, 25, 0),
			"height": 1.6,
			"collider": false,
			"anim": "Armature.002Action",
		},
		{
			"name": "BK_SatelliteDish",
			"path": "res://assets/bk_assets/models/sci_fi_satellite_dish/sci_fi_satellite_dish.glb",
			"pos": Vector3(-28, 5.0, -325),
			"rot": Vector3(0, 20, 0),
			"height": 8.0,
			"collider": false,
			"anim": "",
		},
		{
			"name": "SF_AtlantaOfficeTower",
			"path": "res://assets/free__atlanta_corperate_office_building.glb",
			"pos": Vector3(110, 4.8, -360),
			"rot": Vector3(0, -15, 0),
			"height": 34.0,
			"collider": false,
			"anim": "",
		},
		{
			"name": "SF_GargoyleStatueL",
			"path": "res://assets/gargoyle_statue.glb",
			"pos": Vector3(56, 21.5, -296),
			"rot": Vector3(0, 180, 0),
			"height": 3.0,
			"collider": true,
			"anim": "",
		},
		{
			"name": "SF_GargoyleStatueR",
			"path": "res://assets/gargoyle.glb",
			"pos": Vector3(64, 21.5, -296),
			"rot": Vector3(0, 180, 0),
			"height": 2.8,
			"collider": true,
			"anim": "",
		},
		{
			"name": "SF_IntergalacticOfficer",
			"path": "res://assets/intergalactic_police_officer_animated.glb",
			"pos": Vector3(-12, 4.9, -292),
			"rot": Vector3(0, 15, 0),
			"height": 1.9,
			"collider": false,
			"anim": "4474836110848_TempMotion",
		},
		{
			"name": "SF_SciFiDroid",
			"path": "res://assets/PLAYER-1/models/SciFiDroid.obj",
			"pos": Vector3(10, 4.9, -290),
			"rot": Vector3(0, -30, 0),
			"height": 1.6,
			"collider": true,
			"anim": "",
		},
		{
			"name": "SF_AlienFishBay",
			"path": "res://assets/PLAYER-1/models/alien_fish_animated.glb",
			"pos": Vector3(120, -1.5, -620),
			"rot": Vector3(0, 45, 0),
			"height": 2.2,
			"collider": false,
			"anim": "Armature|ArmatureAction",
		},
		{
			"name": "BK_Bloodfang",
			"path": "res://assets/bk_assets/models/bloodfang_monster/bloodfang.glb",
			"pos": Vector3(-24, 4.9, -340),
			"rot": Vector3(0, 45, 0),
			"height": 2.6,
			"collider": false,
			"anim": "Idle 1(1_120)",
		},
		{
			"name": "BK_StoneGolem",
			"path": "res://assets/bk_assets/models/stone_golem/stone_golem.glb",
			"pos": Vector3(36, 4.9, -350),
			"rot": Vector3(0, -30, 0),
			"height": 3.2,
			"collider": false,
			"anim": "Start Rest (1_35)",
		},
	],
	"underground": [
		{
			"name": "BK_StoneGolem",
			"path": "res://assets/bk_assets/models/stone_golem/stone_golem.glb",
			"pos": Vector3(-12, -72, -14),
			"rot": Vector3(0, 35, 0),
			"height": 3.4,
			"collider": false,
			"anim": "Start Rest (1_35)",
		},
		{
			"name": "SF_MacabreGargoyle",
			"path": "res://assets/macabre_gargoyle_statue.glb",
			"pos": Vector3(12, -72, -14),
			"rot": Vector3(0, -40, 0),
			"height": 3.2,
			"collider": true,
			"anim": "",
		},
		{
			"name": "SF_CraterGargoyle",
			"path": "res://assets/gargoyle.glb",
			"pos": Vector3(-8, -330, -492),
			"rot": Vector3(0, 20, 0),
			"height": 3.0,
			"collider": true,
			"anim": "",
		},
		{
			"name": "BK_Bloodfang",
			"path": "res://assets/bk_assets/models/bloodfang_monster/bloodfang.glb",
			"pos": Vector3(14, -330, -490),
			"rot": Vector3(0, -120, 0),
			"height": 2.8,
			"collider": false,
			"anim": "Idle 1(1_120)",
		},
		{
			"name": "BK_Cockroach",
			"path": "res://assets/bk_assets/models/cockroach/cockroach.glb",
			"pos": Vector3(6, -72, 8),
			"rot": Vector3(0, -60, 0),
			"height": 0.6,
			"collider": false,
			"anim": "2.Walk",
		},
	],
	"low_orbit": [
		{
			"name": "BK_Earth",
			"path": "res://assets/bk_assets/models/earth/earth.glb",
			"pos": Vector3(0, -140, -180),
			"rot": Vector3(12, -25, 0),
			"height": 180.0,
			"collider": false,
			"anim": "",
		},
		{
			"name": "SF_TheiaPrimeB",
			"path": "res://assets/theia_prime_b.glb",
			"pos": Vector3(-180, 40, -260),
			"rot": Vector3(0, 15, 0),
			"height": 70.0,
			"collider": false,
			"anim": "Animation",
		},
		{
			"name": "SF_CityWithinStars",
			"path": "res://assets/the_city_within_the_stars.glb",
			"pos": Vector3(60, 28, -90),
			"rot": Vector3(0, -35, 0),
			"height": 48.0,
			"collider": false,
			"anim": "",
		},
		{
			"name": "BK_SciFiSpacecraft",
			"path": "res://assets/vehicles/BattleSpaceship.obj",
			"pos": Vector3(-35, 18, -45),
			"rot": Vector3(-6, 30, 8),
			"height": 12.0,
			"collider": false,
			"anim": "",
		},
	],
	"deep_space": [
		{
			"name": "BK_YellowSpacePlanet",
			"path": "res://assets/bk_assets/models/yellow_space_planet/yellow_space_planet.glb",
			"pos": Vector3(140, 25, -220),
			"rot": Vector3(10, 20, 0),
			"height": 95.0,
			"collider": false,
			"anim": "",
		},
		{
			"name": "SF_TheiaPrimeB",
			"path": "res://assets/theia_prime_b.glb",
			"pos": Vector3(-110, 18, -190),
			"rot": Vector3(0, -30, 0),
			"height": 65.0,
			"collider": false,
			"anim": "Animation",
		},
		{
			"name": "BK_SciFiSpacecraft",
			"path": "res://assets/vehicles/BattleSpaceship.obj",
			"pos": Vector3(16, 4, -22),
			"rot": Vector3(2, -25, 0),
			"height": 10.0,
			"collider": false,
			"anim": "",
		},
		{
			"name": "SF_MilkyWayGalaxy",
			"path": "res://player/milky_way_spiral_galaxy.glb",
			"pos": Vector3(0, 60, -290),
			"rot": Vector3(22, -15, 0),
			"height": 85.0,
			"collider": false,
			"anim": "",
		},
	],
	"vehicles": [
		{
			"name": "BK_FuturisticSpeeder",
			"path": "res://assets/bk_assets/models/futuristic_speeder/futuristic_speeder.glb",
			"pos": Vector3(10, 0.0, -8),
			"rot": Vector3(0, -25, 0),
			"height": 1.6,
			"collider": false,
			"anim": "",
		},
	],
}


static var _res_cache: Dictionary = {}

var _queue: Array = []
var _placed: int = 0
var _total: int = 0
var _tick_t: float = 0.0
var _waiting_underground: bool = false
var _loading_path: String = ""
var _loading_cfg: Dictionary = {}

func _ready() -> void:
	var entries: Array = PROFILES.get(scene_profile, [])
	if entries.is_empty():
		return
	_total = entries.size()
	if scene_profile == "underground" and not Engine.is_editor_hint():
		_queue = entries.duplicate()
		_waiting_underground = true
		return
	if entries.size() <= 4 or Engine.is_editor_hint():
		for cfg in entries:
			if _place(cfg):
				_placed += 1
		print("BLENDKIT_ATTACHED profile=%s placed=%d/%d" % [scene_profile, _placed, _total])
	else:
		# Zero sync blocking on boot: background-stream all heavy BlendKit GLBs via load_threaded_request!
		_queue = entries.duplicate()

func _process(delta: float) -> void:
	if _queue.is_empty() and _loading_path.is_empty():
		return
	if _waiting_underground:
		_tick_t += delta
		if _tick_t < 0.6:
			return
		_tick_t = 0.0
		var sc := get_tree().current_scene if get_tree() else null
		var pl := sc.get_node_or_null("Player") as Node3D if sc else null
		if pl != null and pl.global_position.y < -35.0:
			_waiting_underground = false
		else:
			return
	if _loading_path.is_empty():
		var cfg: Dictionary = _queue.pop_front()
		var rp := String(cfg.get("path", ""))
		if rp.is_empty():
			return
		if _res_cache.has(rp):
			if _place(cfg):
				_placed += 1
			_check_done()
			return
		if ResourceLoader.exists(rp) and ResourceLoader.load_threaded_request(rp) == OK:
			_loading_path = rp
			_loading_cfg = cfg
		else:
			if _place(cfg):
				_placed += 1
			_check_done()
		return
	var st := ResourceLoader.load_threaded_get_status(_loading_path)
	if st == ResourceLoader.THREAD_LOAD_IN_PROGRESS:
		return
	var lp := _loading_path
	var lcfg := _loading_cfg
	_loading_path = ""
	_loading_cfg = {}
	if st == ResourceLoader.THREAD_LOAD_LOADED:
		_res_cache[lp] = ResourceLoader.load_threaded_get(lp)
		if _place(lcfg):
			_placed += 1
	else:
		_res_cache[lp] = null
	_check_done()

func _check_done() -> void:
	if _queue.is_empty() and _loading_path.is_empty():
		print("BLENDKIT_ATTACHED profile=%s placed=%d/%d" % [scene_profile, _placed, _total])


func _load_model(res_path: String) -> Node3D:
	if _res_cache.has(res_path):
		var c: Variant = _res_cache[res_path]
		if c is PackedScene:
			return (c as PackedScene).instantiate() as Node3D
		if c is Mesh:
			var mi := MeshInstance3D.new()
			mi.mesh = c as Mesh
			return mi
		return null
	if ResourceLoader.exists(res_path):
		var res := ResourceLoader.load(res_path)
		if res is PackedScene:
			_res_cache[res_path] = res
			return (res as PackedScene).instantiate() as Node3D
		if res is Mesh:
			_res_cache[res_path] = res
			var mi := MeshInstance3D.new()
			mi.mesh = res as Mesh
			return mi
	var abs_path := ProjectSettings.globalize_path(res_path)
	if not FileAccess.file_exists(abs_path):
		_res_cache[res_path] = null
		return null
	var low := res_path.to_lower()
	if low.ends_with(".glb") or low.ends_with(".gltf"):
		var doc := GLTFDocument.new()
		var state := GLTFState.new()
		if doc.append_from_file(abs_path, state) == OK:
			return doc.generate_scene(state) as Node3D
	_res_cache[res_path] = null
	return null


func _place(cfg: Dictionary) -> bool:
	var res_path := String(cfg.get("path", ""))
	if res_path.is_empty():
		return false
	var inst := _load_model(res_path)
	if inst == null:
		push_warning("BlendKitSceneAttachments: could not load %s" % res_path)
		return false
	inst.name = String(cfg.get("name", "BlendKitAsset"))
	add_child(inst)

	var pos: Vector3 = cfg.get("pos", Vector3.ZERO)
	var rot: Vector3 = cfg.get("rot", Vector3.ZERO)
	var target_h := float(cfg.get("height", 0.0))
	var explicit_scale := float(cfg.get("scale", 0.0))

	var s := 1.0
	var y := pos.y
	if explicit_scale > 0.0:
		s = explicit_scale
	elif target_h > 0.0:
		var box := _measure_aabb(inst)
		if box.size.y > 0.001:
			s = clampf(target_h / box.size.y, 0.005, 500.0)
			y += -box.position.y * s
	inst.scale = Vector3.ONE * s
	inst.position = Vector3(pos.x, y, pos.z)
	inst.rotation_degrees = rot

	if bool(cfg.get("collider", false)) and inst.find_children("*", "Skeleton3D", true, false).is_empty():
		if inst is MeshInstance3D and (inst as MeshInstance3D).mesh != null and (inst as MeshInstance3D).skin == null:
			(inst as MeshInstance3D).create_trimesh_collision()
		for node in inst.find_children("*", "MeshInstance3D", true, false):
			var mi := node as MeshInstance3D
			if mi.mesh != null and mi.skin == null:
				mi.create_trimesh_collision()

	var want_anim := String(cfg.get("anim", ""))
	if not want_anim.is_empty():
		_play_anim(inst, want_anim)
	return true


func _measure_aabb(root_node: Node3D) -> AABB:
	root_node.force_update_transform()
	var inv := root_node.global_transform.affine_inverse()
	var out := AABB()
	var first := true
	if root_node is MeshInstance3D and (root_node as MeshInstance3D).mesh != null:
		out = (root_node as MeshInstance3D).get_aabb()
		first = false
	for node in root_node.find_children("*", "MeshInstance3D", true, false):
		var mi := node as MeshInstance3D
		if mi.mesh == null:
			continue
		var box: AABB = (inv * mi.global_transform) * mi.get_aabb()
		out = box if first else out.merge(box)
		first = false
	return out


func _play_anim(root_node: Node3D, want_anim: String) -> void:
	var aps := root_node.find_children("*", "AnimationPlayer", true, false)
	if aps.is_empty():
		return
	var ap := aps[0] as AnimationPlayer
	var chosen := ""
	if ap.has_animation(want_anim):
		chosen = want_anim
	else:
		for n in ap.get_animation_list():
			if want_anim.to_lower() in n.to_lower():
				chosen = n
				break
		if chosen.is_empty() and not ap.get_animation_list().is_empty():
			chosen = ap.get_animation_list()[0]
	if chosen.is_empty():
		return
	var anim := ap.get_animation(chosen)
	if anim != null:
		anim.loop_mode = Animation.LOOP_LINEAR
	ap.play(chosen)
