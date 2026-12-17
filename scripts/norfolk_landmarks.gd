@tool
extends Node3D
## Norfolk Coastal & Bay Landmarks:
## - Ocean View Fishing Pier + Atomic-Age Boardwalk Arcade Kiosks
## - Pilotable Deep-Sea Submersible in Ocean View surf
## - Chesapeake Bay Impact Crater (-55 m abyssal vents + basalt spires + beacon)
## - Willoughby Spit -> Hampton Roads Bridge-Tunnel (HRBT) + South Portal Island
## - Naval Station Norfolk concrete carrier piers

const SUB_SCRIPT := preload("res://scripts/nomadz_submersible.gd")
const MAX_TEX_DIM := 1024
static var _tex_cache: Dictionary = {}
var _pixel_ghosts: Array = []

func _ready() -> void:
	if not Engine.is_editor_hint() or get_child_count() == 0:
		_ocean_view_pier()
		_ocean_view_boardwalk_arcades()
		_spawn_submersible()
		if not Engine.is_editor_hint():
			_pixel_ghost_glimpses()
		_build_distant.call_deferred()

func _build_distant() -> void:
	_impact_crater_dressing()
	_willoughby_hrbt_bridge_tunnel()
	_naval_base_piers()

func _load_tex(path: String) -> Texture2D:
	if _tex_cache.has(path):
		return _tex_cache[path] as Texture2D
	var ap := ProjectSettings.globalize_path(path)
	if FileAccess.file_exists(ap):
		var img := Image.load_from_file(ap)
		if img != null and not img.is_empty():
			var w := img.get_width(); var h := img.get_height()
			if w > MAX_TEX_DIM or h > MAX_TEX_DIM:
				var sc := float(MAX_TEX_DIM) / float(maxi(w, h))
				img.resize(maxi(64, int(w * sc)), maxi(64, int(h * sc)), Image.INTERPOLATE_BILINEAR)
			img.generate_mipmaps()
			var t := ImageTexture.create_from_image(img)
			_tex_cache[path] = t
			return t
	if ResourceLoader.exists(path):
		var t := ResourceLoader.load(path) as Texture2D
		if t:
			_tex_cache[path] = t
			return t
	_tex_cache[path] = null
	return null

func _mat(col: Color, tex_path: String = "", emissive: bool = false, e_mult: float = 1.6) -> StandardMaterial3D:
	var m := StandardMaterial3D.new()
	m.albedo_color = col
	m.roughness = 0.8
	if not tex_path.is_empty():
		m.albedo_texture = _load_tex(tex_path)
	if emissive:
		m.emission_enabled = true
		m.emission = col
		m.emission_energy_multiplier = e_mult
	return m

func _box(parent: Node3D, nm: String, sz: Vector3, pos: Vector3, mat: Material, collide: bool = true) -> MeshInstance3D:
	var mi := MeshInstance3D.new(); mi.name = nm
	var bm := BoxMesh.new(); bm.size = sz; mi.mesh = bm
	mi.material_override = mat; mi.position = pos
	parent.add_child(mi)
	if collide and not Engine.is_editor_hint():
		var sb := StaticBody3D.new(); var cs := CollisionShape3D.new()
		var bs := BoxShape3D.new(); bs.size = sz; cs.shape = bs
		sb.add_child(cs); mi.add_child(sb)
	return mi

func _build_all() -> void:
	_ocean_view_pier()
	_ocean_view_boardwalk_arcades()
	_spawn_submersible()
	_impact_crater_dressing()
	_willoughby_hrbt_bridge_tunnel()
	_naval_base_piers()

func _ocean_view_pier() -> void:
	var root := Node3D.new(); root.name = "OceanViewPier"; root.position = Vector3(-40, 0, -610); add_child(root)
	var wood := _mat(Color(0.9, 0.85, 0.8), "res://Texture/T_WoodTrim_BaseColor.png")
	var dark := _mat(Color(0.15, 0.16, 0.2))
	var neon_pink := _mat(Color(1.0, 0.28, 0.72), "", true, 2.2)
	var neon_cyan := _mat(Color(0.18, 0.95, 1.0), "", true, 2.2)
	_box(root, "PierDeck", Vector3(11.0, 0.45, 180.0), Vector3(0, 2.4, -90.0), wood, true)
	_box(root, "PierEndPlatform", Vector3(24.0, 0.55, 22.0), Vector3(0, 2.45, -184.0), wood, true)
	# Pier house at the end
	_box(root, "BaitHouse", Vector3(12.0, 4.8, 10.0), Vector3(0, 5.1, -186.0), _mat(Color(0.9, 0.75, 0.7), "res://Texture/T_Plaster_BaseColor.png"), true)
	_box(root, "BaitSign", Vector3(10.0, 1.2, 0.2), Vector3(0, 8.2, -180.8), neon_pink, false)
	var lbl := Label3D.new(); lbl.text = "OCEAN VIEW PIER"; lbl.position = Vector3(0, 9.6, -180.8)
	lbl.pixel_size = 0.025; lbl.modulate = Color(0.2, 0.95, 1.0); root.add_child(lbl)
	for i in 19:
		var z := -float(i) * 10.0
		for sx in [-4.8, 4.8]:
			_box(root, "Piling_%d_%d" % [i, int(sx)], Vector3(0.45, 14.0, 0.45), Vector3(sx, -4.0, z), dark, false)
		if i % 3 == 0:
			for sx in [-5.1, 5.1]:
				_box(root, "LampPost_%d_%d" % [i, int(sx)], Vector3(0.15, 3.2, 0.15), Vector3(sx, 4.0, z), dark, false)
				_box(root, "LampHead_%d_%d" % [i, int(sx)], Vector3(0.4, 0.35, 0.4), Vector3(sx, 5.7, z), neon_cyan if i % 2 == 0 else neon_pink, false)

func _ocean_view_boardwalk_arcades() -> void:
	var root := Node3D.new(); root.name = "OceanViewBoardwalk"; root.position = Vector3(14, 0, -592); add_child(root)
	var conc := _mat(Color(0.85, 0.8, 0.85), "res://Texture/T_Plaster_BaseColor.png")
	_box(root, "BoardwalkDeck", Vector3(68.0, 0.5, 10.0), Vector3(0, 2.2, 0), conc, true)
	var arts := ["res://assets/textures/bg_island_cosmic_key.png", "res://assets/textures/bg_spiral_starforge.png",
		"res://assets/textures/bg_fritz_cosmic_glow.png", "res://assets/textures/gothicvania-background.png",
		"res://assets/textures/glitch-cavern-bg1.png", "res://assets/textures/bg_norfolk_nomadz_diagram.png"]
	for i in 6:
		var c := Node3D.new(); c.position = Vector3(-22.0 + float(i) * 8.8, 2.45, 0)
		root.add_child(c)
		_box(c, "Cab", Vector3(1.5, 2.3, 1.0), Vector3(0, 1.15, 0), _mat(Color(0.15, 0.14, 0.25)), true)
		_box(c, "Art", Vector3(1.15, 0.9, 0.1), Vector3(0, 1.55, 0.52), _mat(Color(1.0, 1.0, 1.0), arts[i], true, 1.1), false)

func _spawn_submersible() -> void:
	if Engine.is_editor_hint():
		return
	var sub := CharacterBody3D.new()
	sub.name = "NomadzSubmersible"
	sub.set_script(SUB_SCRIPT)
	sub.position = Vector3(18.0, -0.5, -665.0)
	add_child(sub)

func _impact_crater_dressing() -> void:
	var root := Node3D.new(); root.name = "ChesapeakeImpactCrater"; root.position = Vector3(0, -48.0, -1750.0); add_child(root)
	var basalt := _mat(Color(0.28, 0.25, 0.35), "res://Texture/T_RockTrim_BaseColor.png")
	var vent_glow := _mat(Color(0.2, 0.95, 1.0), "", true, 2.6)
	var magma_glow := _mat(Color(1.0, 0.32, 0.15), "", true, 2.4)
	for i in 14:
		var a := TAU * float(i) / 14.0
		var r := 22.0 + float(i % 3) * 45.0
		var h := 8.0 + float(i % 4) * 4.5
		_box(root, "CraterSpire_%d" % i, Vector3(4.5, h, 4.5), Vector3(cos(a) * r, h * 0.25 - 6.0, sin(a) * r), basalt, false)
		_box(root, "VentCore_%d" % i, Vector3(1.6, 2.2, 1.6), Vector3(cos(a) * r, h * 0.5 - 4.0, sin(a) * r), vent_glow if i % 2 == 0 else magma_glow, false)
	var lbl := Label3D.new()
	lbl.text = "CHESAPEAKE IMPACT CRATER (-55m)"
	lbl.position = Vector3(0, 16.0, 0)
	lbl.pixel_size = 0.05
	lbl.modulate = Color(0.25, 0.95, 1.0)
	root.add_child(lbl)

func _willoughby_hrbt_bridge_tunnel() -> void:
	# Starts near Willoughby Spit (-6400, 0, -1850) heading NNW across Hampton Roads
	var root := Node3D.new(); root.name = "WilloughbyHRBT"
	root.position = Vector3(-6400.0, 0.0, -1850.0)
	root.rotation_degrees.y = 18.0
	add_child(root)
	var conc := _mat(Color(0.75, 0.72, 0.78), "res://Texture/google-photos-gamedev/wall_concrete.jpg")
	var road := _mat(Color(0.18, 0.18, 0.24), "res://Texture/T_RockTrim_BaseColor.png")
	var neon := _mat(Color(1.0, 0.65, 0.25), "", true, 2.0)
	# Bridge trestle (750m out to South Portal Island)
	_box(root, "BridgeDeck", Vector3(24.0, 1.4, 750.0), Vector3(0, 7.5, -375.0), road, true)
	for i in 16:
		var z := -float(i) * 48.0
		_box(root, "PierL_%d" % i, Vector3(2.8, 22.0, 3.2), Vector3(-7.5, -3.5, z), conc, false)
		_box(root, "PierR_%d" % i, Vector3(2.8, 22.0, 3.2), Vector3(7.5, -3.5, z), conc, false)
		_box(root, "Lamp_%d" % i, Vector3(0.4, 5.0, 0.4), Vector3(0, 10.5, z), neon, false)
	# South Portal Artificial Island + Twin Tunnel Mouths
	_box(root, "HRBT_SouthIsland", Vector3(95.0, 18.0, 140.0), Vector3(0, -1.5, -820.0), conc, true)
	_box(root, "TunnelPortal", Vector3(26.0, 11.0, 28.0), Vector3(0, 6.5, -840.0), _mat(Color(0.22, 0.2, 0.28)), true)
	_box(root, "TunnelGlow", Vector3(18.0, 5.5, 2.0), Vector3(0, 5.0, -825.5), neon, false)
	var lbl := Label3D.new(); lbl.text = "WILLOUGHBY / HRBT PORTAL"
	lbl.position = Vector3(0, 16.0, -825.0); lbl.pixel_size = 0.055; lbl.modulate = Color(1.0, 0.72, 0.3)
	root.add_child(lbl)

func _naval_base_piers() -> void:
	var root := Node3D.new(); root.name = "NavalBasePiers"; root.position = Vector3(-5400.0, 0.0, 200.0); add_child(root)
	var conc := _mat(Color(0.72, 0.74, 0.78), "res://Texture/google-photos-gamedev/wall_concrete.jpg")
	var cyan := _mat(Color(0.2, 0.9, 1.0), "", true, 1.8)
	for i in 3:
		var z := float(i) * 140.0 - 140.0
		_box(root, "NavalPier_%d" % i, Vector3(320.0, 4.0, 24.0), Vector3(-160.0, 1.8, z), conc, true)
		_box(root, "PierBeacon_%d" % i, Vector3(2.0, 6.0, 2.0), Vector3(-315.0, 6.5, z), cyan, false)

func _pixel_ghost_glimpses() -> void:
	# Translucent retro pixel-art ghosts zipping briefly across 3D Norfolk streets/alleys
	var root := Node3D.new()
	root.name = "NorfolkPixelGhosts"
	add_child(root)
	var sprite_paths := [
		"res://assets/Sideview Sci-Fi - Patreon Collection/Sideview Sci-Fi - Patreon Collection/Sprites/mech-unit/sprites/mech-unit-export1.png",
		"res://assets/Sideview Sci-Fi - Patreon Collection/Sideview Sci-Fi - Patreon Collection/Sprites/mech-unit/sprites/mech-unit-export2.png",
		"res://assets/Sideview Sci-Fi - Patreon Collection/Sideview Sci-Fi - Patreon Collection/Sprites/spaceship-unit/PNG/ship-unit-with-thrusts.png",
		"res://assets/PIXEL_ART_25D/CHARACTERS/SCIFI_DROID_25D_SPRITESHEET.png",
		"res://assets/textures/nomadz-aegis-probe-spritesheet.png",
		"res://assets/textures/nomadz-sol-cope-spritesheet.png",
	]
	var corridors := [
		[Vector3(-18.0, 3.4, -18.0), Vector3(26.0, 3.4, -14.0), Color(0.28, 0.96, 1.0)],
		[Vector3(24.0, 3.2, 16.0), Vector3(-24.0, 3.2, 22.0), Color(1.0, 0.32, 0.85)],
		[Vector3(-42.0, 4.0, -56.0), Vector3(32.0, 4.0, -48.0), Color(0.32, 1.0, 0.65)],
		[Vector3(48.0, 3.6, -120.0), Vector3(-40.0, 3.6, -110.0), Color(0.75, 0.55, 1.0)],
		[Vector3(-32.0, 4.2, -590.0), Vector3(44.0, 4.2, -595.0), Color(0.22, 0.98, 0.92)],
		[Vector3(-60.0, 4.8, 35.0), Vector3(58.0, 4.8, -28.0), Color(1.0, 0.72, 0.35)],
	]
	for i in corridors.size():
		var tex := _load_tex(sprite_paths[i % sprite_paths.size()])
		if tex == null:
			continue
		var cinfo: Array = corridors[i]
		var sp := Sprite3D.new()
		sp.name = "PixelGhost_%d" % i
		sp.texture = tex
		sp.billboard = BaseMaterial3D.BILLBOARD_ENABLED
		sp.shaded = false
		sp.texture_filter = BaseMaterial3D.TEXTURE_FILTER_NEAREST
		sp.pixel_size = 0.018 if tex.get_height() < 256 else 0.0055
		var base_col: Color = cinfo[2]
		sp.modulate = Color(base_col.r, base_col.g, base_col.b, 0.42)
		sp.position = cinfo[0]
		root.add_child(sp)
		_pixel_ghosts.append({
			"node": sp,
			"a": cinfo[0],
			"b": cinfo[1],
			"col": base_col,
			"phase": float(i) * 1.15,
			"speed": 0.42 + float(i % 3) * 0.18,
		})

func _process(delta: float) -> void:
	if Engine.is_editor_hint() or _pixel_ghosts.is_empty():
		return
	for g in _pixel_ghosts:
		var sp := g["node"] as Sprite3D
		if sp == null or not is_instance_valid(sp):
			continue
		g["phase"] = float(g["phase"]) + delta * float(g["speed"])
		var cyc := fmod(float(g["phase"]), 4.5)
		if cyc < 1.35:
			# Swift translucent pixel zip across corridor
			var t := cyc / 1.35
			var a: Vector3 = g["a"]
			var b: Vector3 = g["b"]
			var pos := a.lerp(b, t)
			pos.y += sin(t * PI * 3.0) * 0.45
			sp.position = pos
			var col: Color = g["col"]
			var fade := sin(t * PI) * (0.44 + 0.10 * sin(cyc * 38.0))
			sp.modulate = Color(col.r, col.g, col.b, clampf(fade, 0.05, 0.52))
			sp.visible = true
		else:
			sp.visible = false
