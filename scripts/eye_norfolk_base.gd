extends Node3D
## NORFOLK BASE + TUNNELS + THE EYE (2026-12-10 evening).
## Brett: "Get the base built. In Norfolk"; "subterranean... underground
## tunnels... You got the maps"; the corrupted Helix Nebula Eye "deep deep
## far off... menacing staring at you but you can't get to it."
##
## NOTHING REBUILT. This scene instances what already exists on disk:
## - naval_base.tscn: USGS DEM terrain (5960x4873 m, heights x5) + public
##   OSM city (227 buildings, 617 streets, 1200 m around the recorded
##   spawn, uniform 5 m heights). Its static camera/sun/district-travel
##   player are removed at runtime only; the file is untouched.
## - underground.tscn: the Dec 10 compressed hub (sewers/steam y-35,
##   tunnels y-70: Downtown I-264 E-W, Midtown US-58 NW-SE, HRBT I-64 N,
##   true headings, compressed distances - the real bores are kilometres
##   outside this tile, see UNDERGROUND-DESIGN.md) + its DepthFog, which
##   finds this scene's Player/WorldEnvironment by its own paths. Shafts/
##   deep-ocean/crater layers are off here (wrong tile / own scenes), and
##   its Bayview-coordinate portals are replaced at runtime by base ones.
## - shaders/star_sky.gdshader, tonight's Sol avatar skin.
## NEW here: THE EYE (scripts/corrupted_eye.gd, unreachable by
## construction), a NOMADZ field base on the real street at the recorded
## spawn (fiction dressing only - no real base security detail), tunnel
## entrance/return/Bayview rings, hub lights and route signs, cryptid
## shadow figures (same size as Sol, per Brett; gone if you get close),
## and camera modes 3D / SIDE / TOP on T or pad Y. Phantom Camera is
## present+enabled in the project but deliberately not wired tonight -
## it would fight this scene's camera; see PROOF strip audit.
## Controls: WASD/left stick, Q/E or right stick camera, Space/A-B jump,
## Shift/RT sprint, T/Y camera mode, Esc/Start menu.

const SPAWN := Vector3(-2555.41, 0.0, 488.25)  # recorded naval spawn, on a street
const HUB := Vector3(0.0, -74.0, 0.0)  # existing hub disc
const CRYPTIDS := ["BIGFOOT", "YETI", "CHUPACABRA", "NEPHILIM", "DRAGON",
		"GREY", "COLD WAR CORRUPTION"]

var player: CharacterBody3D
var skin: Node3D
var cam: Camera3D
var eye: Node3D
var yaw := 0.0
var cam_h := 3.4
var mode := 0  # 0 3D, 1 SIDE, 2 TOP
var placed: Array[String] = []
var _hud: Label
var _env: Environment
var _img: Image
var _figures: Array = []
var _last_portal := -10000
var _mode_btn := false
var _time := 0.0
var _phase := 0.0
var _amt := 0.0
var _rigs := {}
var _test := false
var _tf := 0
var _t := {}
var tunnel_portal_pos := Vector3.ZERO

func _ready() -> void:
	_img = Image.load_from_file("res://assets/norfolk/naval-base-heightmap.png")
	_environment()
	_make_sol(Vector3(SPAWN.x, _ground(SPAWN.x, SPAWN.z) + 0.3, SPAWN.z))
	cam = Camera3D.new()
	cam.far = 5000.0
	cam.fov = 66.0
	add_child(cam)
	cam.current = true
	_naval()
	_underground()
	_base()
	_tunnel_dressing()
	eye = (load("res://scripts/corrupted_eye.gd") as GDScript).new()
	eye.name = "TheEye"
	add_child(eye)
	placed.append("the_eye")
	var layer := CanvasLayer.new()
	add_child(layer)
	_hud = Label.new()
	_hud.position = Vector2(16, 12)
	_hud.add_theme_color_override("font_color", Color(0.65, 0.92, 1.0))
	_hud.add_theme_color_override("font_shadow_color", Color.BLACK)
	_hud.add_theme_font_size_override("font_size", 20)
	layer.add_child(_hud)
	_update_camera()
	_test = "--eye-autotest" in OS.get_cmdline_user_args()

# Same DEM math as district_terrain/city (5960x4873, step 6, -3..14 m x5).
func _ground(x: float, z: float) -> float:
	if _img == null:
		return 13.0
	var nx := _img.get_width() / 6
	var nz := _img.get_height() / 6
	var fx := clampf((x + 2980.0) / 5960.0 * nx, 0.0, nx - 1.01)
	var fz := clampf((z + 2436.5) / 4873.0 * nz, 0.0, nz - 1.01)
	var i := int(fx)
	var j := int(fz)
	var v := func(a: int, b: int) -> float:
		return lerpf(-3.0, 14.0, _img.get_pixel(
				clampi(a, 0, nx - 1) * 6, clampi(b, 0, nz - 1) * 6).r) * 5.0
	return lerpf(lerpf(v.call(i, j), v.call(i + 1, j), fx - i),
			lerpf(v.call(i, j + 1), v.call(i + 1, j + 1), fx - i), fz - j)

func _mat(c: Color, rough := 0.85, metal := 0.0) -> StandardMaterial3D:
	var m := StandardMaterial3D.new()
	m.albedo_color = c
	m.roughness = rough
	m.metallic = metal
	return m

func _glow(c: Color, e := 2.0) -> StandardMaterial3D:
	var m := _mat(c, 0.4)
	m.emission_enabled = true
	m.emission = c
	m.emission_energy_multiplier = e
	return m

func _environment() -> void:
	var we := WorldEnvironment.new()
	we.name = "WorldEnvironment"
	add_child(we)
	_env = Environment.new()
	var sky_path := "res://shaders/star_sky.gdshader"
	if ResourceLoader.exists(sky_path):
		var sky := Sky.new()
		var sm := ShaderMaterial.new()
		sm.shader = load(sky_path)
		# Colder and darker than the fever dusk: the Eye owns this sky.
		sm.set_shader_parameter("horizon_color", Color(0.10, 0.05, 0.16))
		sm.set_shader_parameter("nebula_color", Color(0.16, 0.08, 0.26))
		sky.sky_material = sm
		_env.sky = sky
		_env.background_mode = Environment.BG_SKY
		placed.append("star_sky")
	else:
		_env.background_mode = Environment.BG_COLOR
		_env.background_color = Color(0.01, 0.01, 0.04)
	_env.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	_env.ambient_light_color = Color(0.30, 0.38, 0.58)
	_env.ambient_light_energy = 0.38
	_env.fog_enabled = true
	_env.fog_mode = Environment.FOG_MODE_DEPTH
	_env.fog_light_color = Color(0.05, 0.05, 0.12)
	_env.fog_depth_begin = 250.0
	_env.fog_depth_end = 2400.0
	_env.fog_sky_affect = 0.0
	_env.tonemap_mode = Environment.TONE_MAPPER_FILMIC
	_env.glow_enabled = true
	we.environment = _env
	var moon := DirectionalLight3D.new()
	moon.light_color = Color(0.55, 0.68, 0.95)
	moon.light_energy = 0.38
	moon.rotation_degrees = Vector3(-48, -30, 0)
	moon.shadow_enabled = false
	add_child(moon)

func _strip(root: Node, names: Array) -> void:
	for n in names:
		var c := root.get_node_or_null(n)
		if c:
			root.remove_child(c)
			c.queue_free()

func _naval() -> void:
	if not ResourceLoader.exists("res://naval_base.tscn"):
		return
	var s: Node = (load("res://naval_base.tscn") as PackedScene).instantiate()
	_strip(s, ["Camera3D", "Sun", "DistrictTravel"])
	add_child(s)
	placed.append("naval_dem_5960x4873_osm_227_buildings_617_streets")

func _underground() -> void:
	if not ResourceLoader.exists("res://underground.tscn"):
		return
	var s: Node = (load("res://underground.tscn") as PackedScene).instantiate()
	s.set("show_shafts", false)
	s.set("show_deep_ocean", false)
	s.set("show_crater", false)
	_strip(s, ["PortalToHub", "PortalToSurface"])
	add_child(s)  # DepthFog now finds ../Player + ../WorldEnvironment
	placed.append("underground_sewers_tunnels_hub")
	# HEAL, runtime only (existing file untouched): the tube concave
	# collision walls off the hub - every connector bore starts at the
	# centre, so their walls slice the disc and Sol walked 1.85 m before
	# an invisible wall (autotest, 2026-12-10). Drop that one collision
	# body here and lay real tunnel roadways instead: flat collidable
	# floors following each bore's own dip, hub disc included. Bore
	# walls are visual tonight; fall off a roadway and you respawn.
	var gen := s.get_node_or_null("Gen_Tunnels") as Node3D
	if gen:
		gen.visible = false  # its walls slice the hub visually too (shot)
		var body := gen.get_node_or_null("Body")
		if body:
			body.queue_free()
	_tunnel_floors()

func _tunnel_floors() -> void:
	var g := Node3D.new()
	g.name = "TunnelRoadways"
	add_child(g)
	var road := _mat(Color(0.13, 0.14, 0.19), 0.9)
	# Hub floor.
	var hub := _cyl(g, 45.0, 1.0, Vector3(0, -74.5, 0), road)
	var hb := StaticBody3D.new()
	var hcs := CollisionShape3D.new()
	var hsh := CylinderShape3D.new()
	hsh.radius = 45.0
	hsh.height = 1.0
	hcs.shape = hsh
	hb.add_child(hcs)
	hub.add_child(hb)
	# [from, to, dip, radius] - the existing underground_layers numbers.
	var y := -70.0
	var bores := [
		[Vector3(-750, y, 700), Vector3(250, y, 700), 26.0, 7.0],
		[Vector3(-850, y, 100), Vector3(-150, y, 380), 24.0, 7.0],
		[Vector3(-650, y, -250), Vector3(-650, y, -1150), 30.0, 7.5],
		[Vector3(0, y, 0), Vector3(60, y, -300), 4.0, 4.0],
		[Vector3(0, y, 0), Vector3(250, y, 700), 4.0, 4.0],
		[Vector3(0, y, 0), Vector3(-650, y, -250), 4.0, 4.0],
		[Vector3(0, y, 0), Vector3(-150, y, 380), 4.0, 4.0],
	]
	var segs := 0
	for b in bores:
		var a: Vector3 = b[0]
		var c: Vector3 = b[1]
		var n := maxi(2, int(a.distance_to(c) / 16.0))
		for i in n:
			var pts: Array[Vector3] = []
			for t in [float(i) / n, float(i + 1) / n]:
				var p := a.lerp(c, t)
				p.y -= float(b[2]) * sin(PI * t) + float(b[3]) - 0.3
				pts.append(p)
			var dir := (pts[1] - pts[0])
			var mi := MeshInstance3D.new()
			var bm := BoxMesh.new()
			bm.size = Vector3(float(b[3]) * 1.35, 0.6, dir.length() + 0.4)
			bm.material = road
			mi.mesh = bm
			mi.transform = Transform3D(
					Basis.looking_at(dir.normalized(), Vector3.UP),
					(pts[0] + pts[1]) / 2.0 - Vector3(0, 0.3, 0))
			g.add_child(mi)
			var sb := StaticBody3D.new()
			var cs := CollisionShape3D.new()
			var sh := BoxShape3D.new()
			sh.size = bm.size
			cs.shape = sh
			sb.add_child(cs)
			mi.add_child(sb)
			segs += 1
	placed.append("tunnel_roadways_%d_segments" % segs)
	_bore_visuals(g, bores)

# Same alignments/dips/radii as underground_layers, one merged mesh, but
# connector bores start at the hub edge (38 m out) instead of the centre,
# so the hub is a room you can see across. Sewers above stay the existing
# mesh; only this scene hides the sliced tunnel mesh.
func _bore_visuals(g: Node3D, bores: Array) -> void:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var cols := [Color(0.20, 0.22, 0.30), Color(0.17, 0.24, 0.27),
			Color(0.15, 0.19, 0.32), Color(0.26, 0.16, 0.32),
			Color(0.26, 0.16, 0.32), Color(0.26, 0.16, 0.32),
			Color(0.26, 0.16, 0.32)]
	for bi in bores.size():
		var b: Array = bores[bi]
		var a: Vector3 = b[0]
		var c: Vector3 = b[1]
		var t0 := 0.0
		if a == Vector3(0, -70, 0):
			t0 = 38.0 / a.distance_to(c)
		var n := 28
		var rings: Array = []
		for i in n + 1:
			var t := lerpf(t0, 1.0, float(i) / n)
			var p := a.lerp(c, t)
			p.y -= float(b[2]) * sin(PI * t)
			var tan := (c - a).normalized()
			var side := tan.cross(Vector3.UP).normalized()
			var up := side.cross(tan).normalized()
			var ring: Array = []
			for k in 13:
				var ang := TAU * float(k) / 12.0
				ring.append(p + (side * cos(ang) + up * sin(ang)) * float(b[3]))
			rings.append(ring)
		for i in n:
			var col: Color = cols[bi] * (0.75 if i % 4 == 0 else 1.0)
			for k in 12:
				for v in [rings[i][k], rings[i][k + 1], rings[i + 1][k + 1],
						rings[i][k], rings[i + 1][k + 1], rings[i + 1][k]]:
					st.set_color(col)
					st.add_vertex(v)
	st.generate_normals()
	var mi := MeshInstance3D.new()
	mi.name = "BoresTrimmed"
	mi.mesh = st.commit()
	var m := StandardMaterial3D.new()
	m.vertex_color_use_as_albedo = true
	m.roughness = 0.95
	m.cull_mode = BaseMaterial3D.CULL_DISABLED
	mi.material_override = m
	g.add_child(mi)
	# Hub ceiling + a cold ring of light, so the room reads underground
	# (the DEM terrain is one-sided and invisible from below).
	_cyl(g, 62.0, 0.6, Vector3(0, -57.5, 0), _mat(Color(0.05, 0.05, 0.09), 1.0))
	var ring := MeshInstance3D.new()
	var t := TorusMesh.new()
	t.inner_radius = 19.6
	t.outer_radius = 20.0
	t.rings = 48
	t.ring_segments = 6
	ring.mesh = t
	ring.material_override = _glow(Color(0.15, 0.75, 0.95), 1.8)
	ring.position = Vector3(0, -60.0, 0)
	g.add_child(ring)
	for i in 8:
		var a := TAU * float(i) / 8.0 + 0.2
		_cyl(g, 0.7, 16.0, Vector3(cos(a) * 42.0, -66.0, sin(a) * 42.0),
				_mat(Color(0.14, 0.15, 0.22), 0.8, 0.2))

func _box(parent: Node3D, size: Vector3, pos: Vector3, m: Material,
		collide := false, rot_y := 0.0) -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	var b := BoxMesh.new()
	b.size = size
	b.material = m
	mi.mesh = b
	mi.position = pos
	mi.rotation.y = rot_y
	parent.add_child(mi)
	if collide:
		var body := StaticBody3D.new()
		var cs := CollisionShape3D.new()
		var sh := BoxShape3D.new()
		sh.size = size
		cs.shape = sh
		body.add_child(cs)
		mi.add_child(body)
	return mi

func _cyl(parent: Node3D, r: float, h: float, pos: Vector3, m: Material) -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	var c := CylinderMesh.new()
	c.top_radius = r
	c.bottom_radius = r
	c.height = h
	c.radial_segments = 24
	c.material = m
	mi.mesh = c
	mi.position = pos
	parent.add_child(mi)
	return mi

func _label(parent: Node3D, text: String, pos: Vector3, col: Color,
		px := 0.02) -> Label3D:
	var l := Label3D.new()
	l.text = text
	l.position = pos
	l.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	l.font_size = 128
	l.pixel_size = px
	l.modulate = col
	l.outline_size = 16
	parent.add_child(l)
	return l

func _omni(pos: Vector3, col: Color, energy := 1.6, range_m := 26.0) -> void:
	var o := OmniLight3D.new()
	o.position = pos
	o.light_color = col
	o.light_energy = energy
	o.omni_range = range_m
	o.shadow_enabled = false
	add_child(o)

func _portal(nm: String, pos: Vector3, col: Color, text: String,
		dest: Vector3, scene := "") -> void:
	var area := Area3D.new()
	area.name = nm
	area.position = pos
	var cs := CollisionShape3D.new()
	var sph := SphereShape3D.new()
	sph.radius = 3.5
	cs.shape = sph
	area.add_child(cs)
	var mi := MeshInstance3D.new()
	var t := TorusMesh.new()
	t.inner_radius = 2.82
	t.outer_radius = 3.0
	t.rings = 32
	t.ring_segments = 8
	mi.mesh = t
	mi.material_override = _glow(col, 2.2)
	mi.rotation.x = PI / 2.0  # upright ring, not a flat disc
	area.add_child(mi)
	_label(area, text, Vector3(0, 4.0, 0), col, 0.010)
	area.body_entered.connect(_on_portal.bind(dest, scene))
	add_child(area)

func _on_portal(body: Node3D, dest: Vector3, scene: String) -> void:
	if body != player:
		return
	var now := Time.get_ticks_msec()
	if now - _last_portal < 1500:
		return
	_last_portal = now
	if scene != "" and ResourceLoader.exists(scene):
		get_tree().change_scene_to_file.call_deferred(scene)
		return
	player.velocity = Vector3.ZERO
	player.global_position = dest

func _base() -> void:
	# NOMADZ field base (fiction) on the real street: pad, habitat domes,
	# comms mast, crates, work lights. Ground sampled from the DEM.
	var g := Node3D.new()
	g.name = "NomadzBase"
	add_child(g)
	var hull := _mat(Color(0.32, 0.36, 0.42), 0.55, 0.35)
	var dark := _mat(Color(0.10, 0.11, 0.15), 0.8, 0.2)
	var orange := _glow(Color(1.0, 0.45, 0.10), 1.6)
	var cyan := _glow(Color(0.15, 0.85, 0.95), 1.8)
	var at := func(dx: float, dz: float) -> Vector3:
		return Vector3(SPAWN.x + dx, _ground(SPAWN.x + dx, SPAWN.z + dz), SPAWN.z + dz)
	var pad: Vector3 = at.call(-19.0, -9.0)
	_cyl(g, 8.0, 0.35, pad + Vector3(0, 0.18, 0), dark)
	var pring := MeshInstance3D.new()
	var pt := TorusMesh.new()
	pt.inner_radius = 7.4
	pt.outer_radius = 7.9
	pt.rings = 40
	pt.ring_segments = 6
	pring.mesh = pt
	pring.material_override = cyan
	pring.position = pad + Vector3(0, 0.38, 0)
	g.add_child(pring)
	_cyl(g, 1.6, 0.14, pad + Vector3(0, 0.34, 0), orange)
	for d in [[-34.0, 7.0, 5.0], [17.0, -16.0, 4.0], [-30.0, -24.0, 3.2]]:
		var p: Vector3 = at.call(d[0], d[1])
		var mi := MeshInstance3D.new()
		var s := SphereMesh.new()
		s.radius = d[2]
		s.height = d[2]
		s.is_hemisphere = true
		s.radial_segments = 24
		s.rings = 12
		s.material = hull
		mi.mesh = s
		mi.position = p
		g.add_child(mi)
		_cyl(g, d[2] + 0.15, 0.5, p + Vector3(0, 0.25, 0), dark)
		_box(g, Vector3(1.4, 2.2, 0.3), p + Vector3(0, 1.1, d[2] - 0.2), cyan)
		_box(g, Vector3(d[2] * 1.5, 2.4, d[2] * 1.5), p + Vector3(0, 1.2, 0),
				_mat(Color(0, 0, 0, 0)), true).visible = false
	var mast: Vector3 = at.call(26.0, -28.0)
	_cyl(g, 0.14, 17.0, mast + Vector3(0, 8.5, 0), hull)
	for i in 4:
		_box(g, Vector3(3.4 - i * 0.6, 0.12, 0.12), mast + Vector3(0, 11.0 + i * 1.6, 0), hull)
	var beacon := MeshInstance3D.new()
	var bs := SphereMesh.new()
	bs.radius = 0.42
	bs.height = 0.84
	bs.material = _glow(Color(1.0, 0.12, 0.15), 3.0)
	beacon.mesh = bs
	beacon.position = mast + Vector3(0, 17.4, 0)
	g.add_child(beacon)
	var rng := RandomNumberGenerator.new()
	rng.seed = 7293
	for i in 14:
		var p: Vector3 = at.call(rng.randf_range(-14.0, 14.0), rng.randf_range(-30.0, 12.0))
		if absf(p.x - SPAWN.x) < 4.0:
			p.x += 7.0
		var sz := rng.randf_range(0.8, 1.6)
		_box(g, Vector3(sz, sz, sz), p + Vector3(0, sz / 2.0, 0),
				_mat(Color(0.20, 0.23, 0.20), 0.8), true, rng.randf_range(0.0, 1.2))
	for d in [[-10.0, -18.0], [10.0, -18.0], [-10.0, 8.0]]:
		var p: Vector3 = at.call(d[0], d[1])
		_cyl(g, 0.08, 5.5, p + Vector3(0, 2.75, 0), dark)
		_box(g, Vector3(0.7, 0.3, 0.2), p + Vector3(0, 5.6, 0), cyan)
		_omni(p + Vector3(0, 5.4, 0), Color(0.45, 0.80, 1.0), 1.4, 30.0)
	_label(g, "NOMADZ BASE — NORFOLK", at.call(0.0, -20.0) + Vector3(0, 8.5, 0),
			Color(1.0, 0.62, 0.72), 0.011)
	tunnel_portal_pos = at.call(0.0, -20.0) + Vector3(0, 2.2, 0)
	_portal("Portal_Tunnels", tunnel_portal_pos, Color(0.15, 0.85, 0.95),
			"TUNNELS", Vector3(0, -72.5, 12))
	_portal("Portal_Bayview", at.call(28.0, 2.0) + Vector3(0, 2.2, 0),
			Color(1.0, 0.4, 0.7), "BAYVIEW", Vector3.ZERO,
			"res://norfolk_real_dressing.tscn")
	placed.append("nomadz_base_pad_domes_mast")

func _tunnel_dressing() -> void:
	var g := Node3D.new()
	g.name = "TunnelDressing"
	add_child(g)
	_omni(Vector3(0, -66, 0), Color(0.40, 0.65, 1.0), 2.0, 55.0)
	# Route signs at the real-heading connectors of the existing hub.
	var routes := [
		["HRBT  I-64  N", Vector3(-650, 0, -250), Color(0.4, 0.7, 1.0)],
		["MIDTOWN  US-58", Vector3(-150, 0, 380), Color(0.2, 0.9, 0.8)],
		["DOWNTOWN  I-264", Vector3(250, 0, 700), Color(1.0, 0.6, 0.2)],
		["BAYVIEW SHAFT", Vector3(60, 0, -300), Color(1.0, 0.4, 0.7)],
	]
	for r in routes:
		var dir: Vector3 = (r[1] as Vector3).normalized()
		var p := dir * 30.0 + Vector3(0, -68.5, 0)
		_label(g, r[0], p, r[2], 0.012)
		_omni(dir * 34.0 + Vector3(0, -67, 0), r[2], 1.2, 34.0)
	_label(g, "NORFOLK TUNNEL HUB", Vector3(0, -66.5, -8), Color(0.65, 0.9, 1.0), 0.013)
	_portal("Portal_Surface", Vector3(14, -71.5, 6), Color(1.0, 0.55, 0.1),
			"BASE", Vector3(SPAWN.x + 8.0, _ground(SPAWN.x + 8.0, SPAWN.z) + 0.5, SPAWN.z))
	# Cryptid shadow figures: Sol-sized, black, lit eyes, gone up close.
	var black := _mat(Color(0.008, 0.008, 0.014), 1.0)
	for i in CRYPTIDS.size():
		var a := TAU * float(i) / float(CRYPTIDS.size()) + 0.35
		var f := Node3D.new()
		f.name = "Cryptid_" + CRYPTIDS[i].replace(" ", "_")
		f.position = Vector3(cos(a) * 38.0, HUB.y, sin(a) * 38.0)
		g.add_child(f)
		var body := MeshInstance3D.new()
		var cap := CapsuleMesh.new()
		cap.radius = 0.30
		cap.height = 1.55
		cap.material = black
		body.mesh = cap
		body.position.y = 0.82
		f.add_child(body)
		var head := MeshInstance3D.new()
		var hs := SphereMesh.new()
		hs.radius = 0.17
		hs.height = 0.40
		hs.material = black
		head.mesh = hs
		head.position.y = 1.72
		f.add_child(head)
		for sx in [-0.07, 0.07]:
			var e := MeshInstance3D.new()
			var es := SphereMesh.new()
			es.radius = 0.028
			es.height = 0.056
			es.material = _glow(Color(1.0, 0.15, 0.10) if i % 2 == 0
					else Color(0.2, 0.95, 1.0), 3.5)
			e.mesh = es
			e.position = Vector3(sx, 1.74, -0.15)
			f.add_child(e)
		_label(f, CRYPTIDS[i], Vector3(0, 2.35, 0), Color(0.75, 0.20, 0.22), 0.011)
		f.look_at_from_position(f.position, Vector3(0, HUB.y, 0), Vector3.UP)
		_figures.append(f)
	placed.append("cryptid_shadows_%d" % CRYPTIDS.size())

func _make_sol(pos: Vector3) -> void:
	player = CharacterBody3D.new()
	player.name = "Player"
	player.position = pos
	add_child(player)
	var cs := CollisionShape3D.new()
	var cap := CapsuleShape3D.new()
	cap.radius = 0.32
	cap.height = 1.75
	cs.shape = cap
	cs.position.y = 0.9
	player.add_child(cs)
	var glb := "res://assets/avatars/sol_x.glb"
	if FileAccess.file_exists(glb) and FileAccess.file_exists("res://scripts/avatar_skin.gd"):
		skin = (load("res://scripts/avatar_skin.gd") as GDScript).new()
		skin.set("model_path", glb)
		var card := "res://assets/avatars/sol_x_card.png"
		skin.set("card_path", card if FileAccess.file_exists(card) else "")
		skin.set("character_height_m", 1.75)
		skin.set("card_width_m", 0.40)
		placed.append("sol_x.glb")
	else:
		skin = Node3D.new()
	player.add_child(skin)
	var lamp := SpotLight3D.new()
	lamp.name = "Headlamp"
	lamp.light_color = Color(0.75, 0.92, 1.0)
	lamp.light_energy = 2.6
	lamp.spot_range = 38.0
	lamp.spot_angle = 36.0
	lamp.position = Vector3(0, 1.7, 0)
	lamp.rotation.x = -0.10
	player.add_child(lamp)

func _rig(s: Node3D) -> Array:
	if _rigs.has(s.get_instance_id()):
		return _rigs[s.get_instance_id()]
	var out: Array = []
	var sks := s.find_children("*", "Skeleton3D", true, false)
	if sks.size() > 0:
		var sk := sks[0] as Skeleton3D
		var b := {}
		for key in ["DEF-upper_arm_L_001", "DEF-upper_arm_R_001",
				"DEF-thigh_L_090", "DEF-thigh_R_097"]:
			for i in sk.get_bone_count():
				if sk.get_bone_name(i).begins_with(key):
					b[key] = i
					break
		out = [sk, b]
	_rigs[s.get_instance_id()] = out
	return out

func _rot_bone(sk: Skeleton3D, b: Dictionary, key: String, rot: Basis) -> void:
	if not b.has(key):
		return
	var i: int = b[key]
	sk.set_bone_pose_rotation(i,
			Quaternion(rot * sk.get_bone_rest(i).basis.orthonormalized()))

func _pose(phase: float, amt: float) -> void:
	var r := _rig(skin)
	if r.is_empty():
		return
	var sk: Skeleton3D = r[0]
	var b: Dictionary = r[1]
	var sw := sin(phase) * amt
	_rot_bone(sk, b, "DEF-upper_arm_L_001", Basis(Vector3.RIGHT, -sw) * Basis(Vector3.BACK, 0.9))
	_rot_bone(sk, b, "DEF-upper_arm_R_001", Basis(Vector3.RIGHT, sw) * Basis(Vector3.BACK, -0.9))
	_rot_bone(sk, b, "DEF-thigh_L_090", Basis(Vector3.RIGHT, sw * 0.55))
	_rot_bone(sk, b, "DEF-thigh_R_097", Basis(Vector3.RIGHT, -sw * 0.55))

func _update_camera() -> void:
	if cam == null or player == null:
		return
	var p := player.global_position
	if mode == 1:  # SIDE scroller, looking north
		cam.global_position = p + Vector3(0, 3.0, 20.0)
		cam.look_at(p + Vector3(0, 1.6, 0))
	elif mode == 2:  # TOP down
		cam.global_position = p + Vector3(0, 38.0, 0.05)
		cam.look_at(p, Vector3(0, 0, -1))
	else:
		cam.global_position = p + Basis(Vector3.UP, yaw) * Vector3(0, cam_h, 8.0)
		cam.look_at(p + Vector3(0, 1.8, 0))

func _physics_process(delta: float) -> void:
	if player == null or cam == null:
		return
	var pads := Input.get_connected_joypads()
	var pad: int = pads[0] if pads.size() > 0 else -1
	var menu := Input.is_key_pressed(KEY_ESCAPE)
	var jump := Input.is_key_pressed(KEY_SPACE)
	var boost := Input.is_key_pressed(KEY_SHIFT)
	var mode_key := Input.is_key_pressed(KEY_T)
	var iv := Vector2(
			float(Input.is_key_pressed(KEY_D) or Input.is_key_pressed(KEY_RIGHT))
			- float(Input.is_key_pressed(KEY_A) or Input.is_key_pressed(KEY_LEFT)),
			float(Input.is_key_pressed(KEY_S) or Input.is_key_pressed(KEY_DOWN))
			- float(Input.is_key_pressed(KEY_W) or Input.is_key_pressed(KEY_UP)))
	if pad >= 0:
		var stick := Vector2(Input.get_joy_axis(pad, JOY_AXIS_LEFT_X),
				Input.get_joy_axis(pad, JOY_AXIS_LEFT_Y))
		if stick.length() < 0.18:
			stick = Vector2.ZERO
		elif stick.length() > 1.0:
			stick = stick.normalized()
		if iv == Vector2.ZERO:
			iv = stick
		var rx := Input.get_joy_axis(pad, JOY_AXIS_RIGHT_X)
		var ry := Input.get_joy_axis(pad, JOY_AXIS_RIGHT_Y)
		if absf(rx) > 0.18:
			yaw -= rx * delta * 2.2
		if absf(ry) > 0.18:
			cam_h = clampf(cam_h + ry * delta * 2.5, 0.8, 8.0)
		jump = jump or Input.is_joy_button_pressed(pad, JOY_BUTTON_A) \
				or Input.is_joy_button_pressed(pad, JOY_BUTTON_B)
		boost = boost or Input.get_joy_axis(pad, JOY_AXIS_TRIGGER_RIGHT) > 0.35
		menu = menu or Input.is_joy_button_pressed(pad, JOY_BUTTON_START)
		mode_key = mode_key or Input.is_joy_button_pressed(pad, JOY_BUTTON_Y)
	if _test:
		menu = false
		iv = Vector2.ZERO
		jump = false
		boost = false
		mode_key = false
		_tf += 1
		if _tf == 5:
			_t["start"] = player.global_position
		if _tf >= 5 and _tf < 65:
			iv = Vector2(0, -1)
		if _tf == 65:
			_t["walked"] = player.global_position
			_t["eye1"] = eye.global_position.distance_to(cam.global_position)
			# Chase it 400 m east: it must be exactly as far away.
			player.global_position = Vector3(SPAWN.x + 400.0,
					_ground(SPAWN.x + 400.0, SPAWN.z) + 0.5, SPAWN.z)
			player.velocity = Vector3.ZERO
		if _tf == 80:
			_t["eye2"] = eye.global_position.distance_to(cam.global_position)
			mode = 1
			_update_camera()
			_t["side"] = cam.global_position - player.global_position
			mode = 2
			_update_camera()
			_t["top"] = cam.global_position - player.global_position
			mode = 0
			player.global_position = tunnel_portal_pos
			player.velocity = Vector3.ZERO
		if _tf == 110:
			_t["hub"] = player.global_position
		if _tf >= 110 and _tf < 170:
			iv = Vector2(0, -1)
		if _tf == 185:
			var moved: float = Vector2(_t.walked.x - _t.start.x,
					_t.walked.z - _t.start.z).length()
			var tmoved: float = Vector2(player.global_position.x - _t.hub.x,
					player.global_position.z - _t.hub.z).length()
			var ok: bool = moved > 3.0 \
					and absf(_t.walked.y - _ground(_t.walked.x, _t.walked.z)) < 1.2 \
					and absf(_t.eye1 - _t.eye2) < 2.0 and _t.eye1 > 1000.0 \
					and absf(_t.side.z - 20.0) < 0.1 and absf(_t.top.y - 38.0) < 0.1 \
					and _t.hub.y < -60.0 and tmoved > 3.0 \
					and player.global_position.y > -75.2 \
					and player.global_position.y < -72.5 \
					and not eye.visible and _figures.size() == 7 \
					and has_node("Portal_Tunnels") and has_node("Portal_Bayview")
			print("EYE-AUTOTEST placed=", placed, " moved_m=", snappedf(moved, 0.01),
					" start=", _t.start, " walked=", _t.walked,
					" eye_dist=", snappedf(_t.eye1, 0.1), "->", snappedf(_t.eye2, 0.1),
					" side=", _t.side, " top=", _t.top, " hub=", _t.hub,
					" tunnel_moved_m=", snappedf(tmoved, 0.01),
					" end=", player.global_position, " figures=", _figures.size(),
					" eye_hidden_underground=", not eye.visible, " ok=", ok)
			get_tree().quit(0 if ok else 1)
			return
	if mode_key and not _mode_btn:
		mode = (mode + 1) % 3
	_mode_btn = mode_key
	if menu and ResourceLoader.exists("res://entry.tscn"):
		get_tree().change_scene_to_file("res://entry.tscn")
		return
	if Input.is_key_pressed(KEY_Q):
		yaw += delta * 1.6
	if Input.is_key_pressed(KEY_E):
		yaw -= delta * 1.6
	var mag := clampf(iv.length(), 0.0, 1.0)
	var dir: Vector3
	if mode == 1:
		dir = Vector3(iv.x, 0, 0)
	elif mode == 2:
		dir = Vector3(iv.x, 0, iv.y)
	else:
		dir = Basis(Vector3.UP, yaw) * Vector3(iv.x, 0, iv.y)
	dir = dir.normalized() if dir.length() > 0.01 else Vector3.ZERO
	var speed := (12.0 if boost else 6.0) * mag
	player.velocity.x = dir.x * speed
	player.velocity.z = dir.z * speed
	if player.is_on_floor():
		player.velocity.y = 7.5 if jump else -1.5
	else:
		player.velocity.y -= 22.0 * delta
	player.move_and_slide()
	if player.global_position.y < -135.0:  # off a roadway: back to the hub
		player.velocity = Vector3.ZERO
		player.global_position = Vector3(0, -72.5, 12)
	_time += delta
	if dir != Vector3.ZERO:
		skin.rotation.y = lerp_angle(skin.rotation.y, atan2(-dir.x, -dir.z), delta * 6.0)
	(player.get_node("Headlamp") as Node3D).rotation.y = skin.rotation.y
	_amt = lerpf(_amt, 1.0 if dir != Vector3.ZERO else 0.12, delta * 5.0)
	_phase += delta * (8.0 if dir != Vector3.ZERO else 1.6)
	_pose(_phase, _amt)
	for i in _figures.size():
		var f: Node3D = _figures[i]
		# You never quite reach them either.
		f.visible = f.global_position.distance_to(player.global_position) > 6.0
		f.position.y = HUB.y + sin(_time * 0.8 + float(i) * 1.7) * 0.06
	# DepthFog owns fog colour/distance; the sky itself must fog out
	# underground or stars show through the hub (one-sided DEM).
	_env.fog_sky_affect = 1.0 if player.global_position.y < -12.0 else 0.0
	var where := "TUNNELS" if player.global_position.y < -12.0 else "NORFOLK BASE"
	_hud.text = "%s   THE EYE IS WATCHING   cam %s   WASD/stick  Space/A jump  Shift/RT run  T/Y camera  Esc" % [
			where, ["3D", "SIDE", "TOP"][mode]]
	_update_camera()
