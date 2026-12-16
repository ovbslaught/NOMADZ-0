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
			"collider": true,
			"anim": "Armature.002Action",
		},
		{
			"name": "BK_SciFiSpacecraft",
			"path": "res://assets/bk_assets/models/sci_fi_spacecraft/sci_fi_spacecraft.glb",
			"pos": Vector3(-42, 5.2, -270),
			"rot": Vector3(0, -35, 0),
			"height": 6.5,
			"collider": true,
			"anim": "",
		},
		{
			"name": "BK_ScienceSpaceship",
			"path": "res://assets/bk_assets/models/jrv042-science-spaceship/jrv042-science-spaceship_2K.blend",
			"pos": Vector3(82, 6.0, -295),
			"rot": Vector3(0, 140, 0),
			"height": 9.0,
			"collider": true,
			"anim": "",
		},
		{
			"name": "BK_SatelliteDish",
			"path": "res://assets/bk_assets/models/sci_fi_satellite_dish/sci_fi_satellite_dish.glb",
			"pos": Vector3(-28, 5.0, -325),
			"rot": Vector3(0, 20, 0),
			"height": 8.0,
			"collider": true,
			"anim": "",
		},
		{
			"name": "BK_ResidentialBuilding",
			"path": "res://assets/bk_assets/models/residential_building/residential_building.glb",
			"pos": Vector3(58, 4.8, -345),
			"rot": Vector3(0, 0, 0),
			"height": 14.0,
			"collider": true,
			"anim": "",
		},
		{
			"name": "SF_AtlantaOfficeTower",
			"path": "res://assets/free__atlanta_corperate_office_building.glb",
			"pos": Vector3(110, 4.8, -360),
			"rot": Vector3(0, -15, 0),
			"height": 34.0,
			"collider": true,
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
		{
			"name": "BK_SciFiInteriorRoom",
			"path": "res://assets/bk_assets/scenes/sci-fi-interior-room/sci-fi-interior-room_2K.blend",
			"pos": Vector3(0, -72, -38),
			"rot": Vector3(0, 0, 0),
			"height": 8.0,
			"collider": true,
			"anim": "",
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
			"path": "res://assets/bk_assets/models/sci_fi_spacecraft/sci_fi_spacecraft.glb",
			"pos": Vector3(-35, 18, -45),
			"rot": Vector3(-6, 30, 8),
			"height": 12.0,
			"collider": false,
			"anim": "",
		},
		{
			"name": "BK_ScienceSpaceship",
			"path": "res://assets/bk_assets/models/jrv042-science-spaceship/jrv042-science-spaceship_2K.blend",
			"pos": Vector3(42, 24, -65),
			"rot": Vector3(4, -140, -5),
			"height": 16.0,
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
			"path": "res://assets/bk_assets/models/sci_fi_spacecraft/sci_fi_spacecraft.glb",
			"pos": Vector3(16, 4, -22),
			"rot": Vector3(2, -25, 0),
			"height": 10.0,
			"collider": false,
			"anim": "",
		},
		{
			"name": "BK_ScienceSpaceship",
			"path": "res://assets/bk_assets/models/jrv042-science-spaceship/jrv042-science-spaceship_2K.blend",
			"pos": Vector3(-30, 8, -48),
			"rot": Vector3(5, 45, -4),
			"height": 14.0,
			"collider": false,
			"anim": "",
		},
		{
			"name": "BK_Nebula",
			"path": "res://assets/bk_assets/scenes/simple-procedural-nebulae/simple-procedural-nebulae_1K.blend",
			"pos": Vector3(0, 60, -320),
			"rot": Vector3(0, 0, 0),
			"height": 120.0,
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
			"collider": true,
			"anim": "",
		},
		{
			"name": "BK_SciFiSpacecraft",
			"path": "res://assets/bk_assets/models/sci_fi_spacecraft/sci_fi_spacecraft.glb",
			"pos": Vector3(-14, 0.0, -12),
			"rot": Vector3(0, 20, 0),
			"height": 6.0,
			"collider": true,
			"anim": "",
		},
		{
			"name": "BK_ScienceSpaceship",
			"path": "res://assets/bk_assets/models/jrv042-science-spaceship/jrv042-science-spaceship_2K.blend",
			"pos": Vector3(24, 0.0, -16),
			"rot": Vector3(0, 145, 0),
			"height": 7.5,
			"collider": true,
			"anim": "",
		},
	],
}


func _ready() -> void:
	var entries: Array = PROFILES.get(scene_profile, [])
	if entries.is_empty():
		return
	var placed := 0
	for cfg in entries:
		if _place(cfg):
			placed += 1
	print("BLENDKIT_ATTACHED profile=%s placed=%d/%d" % [scene_profile, placed, entries.size()])


func _load_model(res_path: String) -> Node3D:
	if ResourceLoader.exists(res_path):
		var res := ResourceLoader.load(res_path)
		if res is PackedScene:
			return (res as PackedScene).instantiate() as Node3D
		if res is Mesh:
			var mi := MeshInstance3D.new()
			mi.mesh = res as Mesh
			return mi
	var abs_path := ProjectSettings.globalize_path(res_path)
	if not FileAccess.file_exists(abs_path):
		return null
	var low := res_path.to_lower()
	if low.ends_with(".glb") or low.ends_with(".gltf"):
		var doc := GLTFDocument.new()
		var state := GLTFState.new()
		if doc.append_from_file(abs_path, state) == OK:
			return doc.generate_scene(state) as Node3D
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
