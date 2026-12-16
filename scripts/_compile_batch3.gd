extends SceneTree

func _init() -> void:
	var sources := [
		["res://OCEAN/player/milky_way_spiral_galaxy.glb", "res://.godot/imported/milky_way_spiral_galaxy.glb-14228c0a8a933c6c2f582de4db9a0cc9.scn"],
		["res://OCEAN/player/procedural_moon-like_celestial_body.glb", "res://.godot/imported/procedural_moon-like_celestial_body.glb-1b6a6b5ef55cc454357da51c7c98c721.scn"],
		["res://OCEAN/player/starship_troopers_arachnid_warrior.glb", "res://.godot/imported/starship_troopers_arachnid_warrior.glb-compiled.scn"],
		["res://OCEAN/player/stylized_sci-_fi_soldier_animated.glb", "res://.godot/imported/stylized_sci-_fi_soldier_animated.glb-compiled.scn"],
		["res://OCEAN/player/paratroopa.glb", "res://.godot/imported/paratroopa.glb-efe64ed6dde2bf45521105040ea4022b.scn"],
		["res://OCEAN/assets/templateweapons.glb", "res://.godot/imported/templateweapons.glb-5d9e7eb122b445e53c44fa79b8ad844d.scn"],
		["res://level/forklift/flying_forklift.glb", "res://.godot/imported/flying_forklift.glb-5fc3f6403d54a193b6e3b14c2633d073.scn"],
		["res://env models/bridge/bridge.gltf", "res://.godot/imported/bridge.gltf-97e262d9510260f78ffa37ee3334332d.scn"],
		["res://env models/movable/butterfly.gltf", "res://.godot/imported/butterfly.gltf-1cee01989459c4cdffb341b78db0688d.scn"],
		["res://assets/models/meka.glb", "res://.godot/imported/meka.glb-49698f7abba0698b3669d01179d779a3.scn"],
		["res://assets/models/male_base_mesh.glb", "res://.godot/imported/male_base_mesh.glb-fe4b563b5d1cb2295bfa8232665fc476.scn"],
		["res://GAME-DEV/glb/swissolina_black.glb", "res://.godot/imported/swissolina_black.glb-5d84c472b8272c54870f09a906a24213.scn"]
	]
	for pair in sources:
		var src: String = pair[0]
		var dst: String = pair[1]
		var global_src := ProjectSettings.globalize_path(src)
		var doc := GLTFDocument.new()
		var state := GLTFState.new()
		var err := doc.append_from_file(global_src, state)
		if err == OK:
			var root_node := doc.generate_scene(state)
			if root_node != null:
				var ps := PackedScene.new()
				ps.pack(root_node)
				var serr := ResourceSaver.save(ps, dst)
				print("[GLTF-COMPILER] OK: ", src, " -> ", dst, " (save_err=", serr, ")")
				root_node.free()
			else:
				print("[GLTF-COMPILER] ERR generate_scene null: ", src)
		else:
			print("[GLTF-COMPILER] ERR append_from_file (", err, "): ", src)
	quit()
