extends Node3D
## DEEP OCEAN (2026-12-10) - dive scene under Ocean View.
## REAL: Chesapeake Bay impact crater, 85-90 km across, 35.5 Ma, buried
## 300-500 m under sediment, annular trough + peak ring + central basin
## (crater report 2026-11-22). Scene scale: 360 m bowl stands in for the
## ~88 km crater (about 1 scene-metre = 244 real metres across); depth is
## gameplay-compressed. FICTION, labelled: open trench water, wreck,
## vents, portal. Nov 22 deep-ocean/swimming design carried over (neutral
## buoyancy, depth zones, portal loop); tonight's Sol skin + raw pad input
## from real_scenes.gd. Own procedural geometry, MultiMesh dressing,
## no downloads, no project.godot edit.
## Controls: WASD/left stick swim, right stick/QE camera, Space/A-B rise,
## C/LT-LB dive, Shift/RT boost, Esc/Start menu.
var player: CharacterBody3D
var skin: Node3D
var cam: Camera3D
var yaw := 0.0
var cam_h := 3.0
var _hud: Label
var _env: Environment
var _time := 0.0
var _phase := 0.0
var _amt := 0.0
var _rigs := {}
var _test := false
var _tf := 0
var _t := {}
var placed: Array[String] = []
const SURFACE_Y := 70.0
var sub: CharacterBody3D
var piloting := false
var _enter_btn := false
var _prop: Node3D

func _ready() -> void:
	_environment()
	_terrain()
	_wreck()
	_structure()
	_vents_and_life()
	_god_rays()
	_portal()
	_make_sub(Vector3(7, 65.5, 52))
	_make_sol(Vector3(0, 66.0, 58))
	cam = Camera3D.new(); cam.far = 600.0; cam.fov = 66.0
	add_child(cam); cam.current = true
	var layer := CanvasLayer.new(); add_child(layer)
	_hud = Label.new(); _hud.position = Vector2(16, 12)
	_hud.add_theme_color_override("font_color", Color(0.55, 0.95, 1.0))
	_hud.add_theme_color_override("font_shadow_color", Color.BLACK)
	_hud.add_theme_font_size_override("font_size", 20)
	layer.add_child(_hud)
	_test = "--deep-autotest" in OS.get_cmdline_user_args()

func _mat(c: Color, rough := 0.85, metal := 0.0) -> StandardMaterial3D:
	var m := StandardMaterial3D.new()
	m.albedo_color = c; m.roughness = rough; m.metallic = metal
	return m

func _glow(c: Color, e := 2.0) -> StandardMaterial3D:
	var m := _mat(c, 0.4)
	m.emission_enabled = true; m.emission = c; m.emission_energy_multiplier = e
	return m

func _environment() -> void:
	var we := WorldEnvironment.new(); add_child(we)
	_env = Environment.new()
	_env.background_mode = Environment.BG_COLOR
	_env.background_color = Color(0.012, 0.10, 0.16)
	_env.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	_env.ambient_light_color = Color(0.20, 0.48, 0.58)
	_env.ambient_light_energy = 0.85
	_env.fog_enabled = true
	_env.fog_light_color = Color(0.03, 0.20, 0.28)
	_env.fog_density = 0.0055
	_env.tonemap_mode = Environment.TONE_MAPPER_FILMIC
	_env.glow_enabled = true
	we.environment = _env
	var sun := DirectionalLight3D.new()
	sun.light_color = Color(0.45, 0.85, 0.95); sun.light_energy = 1.1
	sun.rotation_degrees = Vector3(-62, -28, 0)
	sun.shadow_enabled = false
	add_child(sun)
	# Water surface far above, seen when you look up.
	var mi := MeshInstance3D.new(); var pm := PlaneMesh.new()
	pm.size = Vector2(700, 700)
	var m := _mat(Color(0.10, 0.55, 0.65, 0.35), 0.2)
	m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	m.cull_mode = BaseMaterial3D.CULL_DISABLED
	m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	pm.material = m; mi.mesh = pm; mi.position.y = SURFACE_Y; add_child(mi)

# Crater profile: central basin, peak ring, annular trough, outer rim.
func _ground(x: float, z: float) -> float:
	var r := Vector2(x, z).length()
	var y := -19.0
	y += 7.0 * exp(-pow((r - 88.0) / 16.0, 2.0))      # peak ring
	y -= 3.0 * exp(-pow((r - 125.0) / 18.0, 2.0))     # annular trough
	y += 26.0 * smoothstep(130.0, 185.0, r)           # rim wall
	y += 2.5 * exp(-pow(r / 26.0, 2.0))               # central rise
	y += sin(x * 0.16) * cos(z * 0.13) * 0.9 + sin((x + z) * 0.05) * 1.1
	return y

func _terrain() -> void:
	var n := 90; var size := 380.0; var step := size / float(n)
	var verts := PackedVector3Array(); var cols := PackedColorArray()
	var norms := PackedVector3Array(); var faces := PackedVector3Array()
	var deep := Color(0.05, 0.16, 0.22); var mid := Color(0.07, 0.30, 0.34)
	var sand := Color(0.24, 0.42, 0.40); var rock := Color(0.10, 0.14, 0.24)
	for i in n:
		for j in n:
			var quad: Array[Vector3] = []
			for c in [[0, 0], [1, 0], [1, 1], [0, 0], [1, 1], [0, 1]]:
				var x := -size / 2.0 + float(i + c[0]) * step
				var z := -size / 2.0 + float(j + c[1]) * step
				quad.append(Vector3(x, _ground(x, z), z))
			for k in 2:
				var a := quad[k * 3]; var b := quad[k * 3 + 1]; var d := quad[k * 3 + 2]
				var nrm := (b - a).cross(d - a).normalized()
				if nrm.y < 0.0: nrm = -nrm
				for v in [a, b, d]:
					verts.append(v); norms.append(nrm); faces.append(v)
					var t := clampf((v.y + 20.0) / 30.0, 0.0, 1.0)
					var col := deep.lerp(mid, clampf(t * 1.6, 0.0, 1.0)).lerp(sand, clampf((t - 0.55) * 1.8, 0.0, 1.0))
					if nrm.y < 0.82: col = col.lerp(rock, 0.65)
					var g := 0.92 + 0.08 * sin(v.x * 1.7 + v.z * 2.3)
					cols.append(Color(col.r * g, col.g * g, col.b * g))
	var arr := []; arr.resize(Mesh.ARRAY_MAX)
	arr[Mesh.ARRAY_VERTEX] = verts; arr[Mesh.ARRAY_NORMAL] = norms
	arr[Mesh.ARRAY_COLOR] = cols
	var mesh := ArrayMesh.new(); mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arr)
	var m := _mat(Color.WHITE, 0.95); m.vertex_color_use_as_albedo = true
	mesh.surface_set_material(0, m)
	var body := StaticBody3D.new(); body.name = "Crater"; add_child(body)
	var mi := MeshInstance3D.new(); mi.mesh = mesh; body.add_child(mi)
	var cs := CollisionShape3D.new(); var shape := ConcavePolygonShape3D.new()
	shape.set_faces(faces); cs.shape = shape; body.add_child(cs)
	placed.append("crater_%d_tris" % (verts.size() / 3))

func _box(parent: Node3D, size: Vector3, pos: Vector3, m: Material, rot := Vector3.ZERO) -> void:
	var mi := MeshInstance3D.new(); var bm := BoxMesh.new()
	bm.size = size; bm.material = m; mi.mesh = bm
	mi.position = pos; mi.rotation = rot; parent.add_child(mi)

func _wreck() -> void:
	# Own procedural crashed ship, nose buried in the basin, lit windows.
	var w := Node3D.new(); w.name = "Wreck"
	w.position = Vector3(-6, _ground(-6, -28) + 3.2, -28)
	w.rotation = Vector3(0.10, 0.55, 0.16); add_child(w)
	var hull := _mat(Color(0.24, 0.34, 0.40), 0.45, 0.65)
	var dark := _mat(Color(0.06, 0.09, 0.13), 0.6, 0.4)
	var cyan := _glow(Color(0.15, 0.9, 1.0), 2.4)
	var orange := _glow(Color(1.0, 0.42, 0.08), 2.0)
	var mi := MeshInstance3D.new(); var cap := CapsuleMesh.new()
	cap.radius = 3.4; cap.height = 26.0; cap.radial_segments = 20
	cap.material = hull; mi.mesh = cap; mi.rotation.z = PI / 2.0; w.add_child(mi)
	_box(w, Vector3(7, 1.2, 5), Vector3(-2, 3.2, 0), dark)                 # bridge
	_box(w, Vector3(6.4, 0.5, 0.3), Vector3(-2, 3.4, 2.6), cyan)           # bridge glass
	_box(w, Vector3(9, 0.45, 13), Vector3(-10, 0.5, -7), hull, Vector3(0.25, 0, -0.12))  # wing
	_box(w, Vector3(9, 0.45, 9), Vector3(-10, -1.6, 6), dark, Vector3(-0.5, 0.3, 0.2))   # broken wing
	_box(w, Vector3(0.5, 6, 4), Vector3(-12.5, 3.5, 0), hull, Vector3(0, 0, 0.25))       # tail fin
	for i in 9:  # lit portholes along the hull
		var s := MeshInstance3D.new(); var sm := SphereMesh.new()
		sm.radius = 0.28; sm.height = 0.56; sm.radial_segments = 8; sm.rings = 4
		sm.material = cyan if i % 3 else orange; s.mesh = sm
		s.position = Vector3(-8.0 + i * 2.0, 1.1, 3.25); w.add_child(s)
	var core := MeshInstance3D.new(); var cm := SphereMesh.new()
	cm.radius = 1.5; cm.height = 3.0; cm.material = orange; core.mesh = cm
	core.position = Vector3(-13.5, 0, 0); w.add_child(core)
	var lamp := OmniLight3D.new(); lamp.light_color = Color(1.0, 0.5, 0.2)
	lamp.light_energy = 2.0; lamp.omni_range = 26.0
	lamp.position = Vector3(-13.5, 1, 0); w.add_child(lamp)
	placed.append("procedural_wreck")

func _structure() -> void:
	# The submerged structure (Nov 22: "a sentence mid-word"), fiction.
	var s := Node3D.new(); s.name = "Structure"
	s.position = Vector3(34, _ground(34, -62), -62); add_child(s)
	var stone := _mat(Color(0.10, 0.16, 0.20), 0.9)
	var cyan := _glow(Color(0.2, 0.95, 1.0), 2.6)
	for i in 7:
		var a := TAU * float(i) / 7.0
		_box(s, Vector3(1.6, 11.0 + sin(float(i) * 2.1) * 3.0, 1.6),
			Vector3(cos(a) * 9.0, 5.0, sin(a) * 9.0), stone, Vector3(0, -a, 0.04))
	var ring := MeshInstance3D.new(); var tm := TorusMesh.new()
	tm.inner_radius = 6.6; tm.outer_radius = 7.0; tm.rings = 40; tm.ring_segments = 8
	tm.material = cyan; ring.mesh = tm; ring.position.y = 10.0; s.add_child(ring)
	var lamp := OmniLight3D.new(); lamp.light_color = Color(0.2, 0.85, 1.0)
	lamp.light_energy = 1.8; lamp.omni_range = 30.0; lamp.position.y = 9.0; s.add_child(lamp)
	placed.append("structure")

func _multimesh(nm: String, mesh: Mesh, xforms: Array[Transform3D]) -> void:
	var mm := MultiMesh.new(); mm.transform_format = MultiMesh.TRANSFORM_3D
	mm.mesh = mesh; mm.instance_count = xforms.size()
	for i in xforms.size(): mm.set_instance_transform(i, xforms[i])
	var mmi := MultiMeshInstance3D.new(); mmi.name = nm; mmi.multimesh = mm
	add_child(mmi)

func _vents_and_life() -> void:
	var rng := RandomNumberGenerator.new(); rng.seed = 13133
	var corals: Array[Transform3D] = []; var pinks: Array[Transform3D] = []
	var rocks: Array[Transform3D] = []; var snow: Array[Transform3D] = []
	var fish: Array[Transform3D] = []
	for i in 420:
		var a := rng.randf() * TAU; var r := 8.0 + pow(rng.randf(), 0.7) * 135.0
		var x := cos(a) * r; var z := sin(a) * r; var y := _ground(x, z)
		var sc := rng.randf_range(0.25, 1.1)
		var xf := Transform3D(Basis(Vector3.UP, rng.randf() * TAU).scaled(Vector3(sc, sc * rng.randf_range(1.2, 2.6), sc)), Vector3(x, y + sc, z))
		if i % 3 == 0: pinks.append(xf)
		else: corals.append(xf)
	for i in 260:
		var a := rng.randf() * TAU; var r := 6.0 + rng.randf() * 150.0
		var x := cos(a) * r; var z := sin(a) * r
		var sc := rng.randf_range(0.6, 3.2)
		rocks.append(Transform3D(Basis(Vector3(0.3, 1, 0.2).normalized(), rng.randf() * TAU).scaled(Vector3(sc, sc * 0.65, sc * 0.85)), Vector3(x, _ground(x, z) + sc * 0.2, z)))
	for i in 700:  # marine snow, static points in the water column
		snow.append(Transform3D(Basis().scaled(Vector3.ONE * rng.randf_range(0.5, 1.6)),
			Vector3(rng.randf_range(-130, 130), rng.randf_range(-16, 66), rng.randf_range(-130, 130))))
	for s in 6:  # glowing schools
		var c := Vector3(rng.randf_range(-70, 70), rng.randf_range(-10, 58), rng.randf_range(-90, 40))
		for i in 26:
			fish.append(Transform3D(Basis(Vector3.UP, 0.6).scaled(Vector3(2.4, 0.7, 0.7)),
				c + Vector3(rng.randf_range(-7, 7), rng.randf_range(-2, 2), rng.randf_range(-4, 4))))
	var cone := CylinderMesh.new(); cone.top_radius = 0.05; cone.bottom_radius = 0.42
	cone.height = 1.6; cone.radial_segments = 7
	cone.material = _glow(Color(0.10, 0.85, 0.90), 1.5)
	_multimesh("CoralCyan", cone, corals)
	var cone2 := CylinderMesh.new(); cone2.top_radius = 0.05; cone2.bottom_radius = 0.42
	cone2.height = 1.6; cone2.radial_segments = 7
	cone2.material = _glow(Color(1.0, 0.30, 0.65), 1.5)
	_multimesh("CoralPink", cone2, pinks)
	var rock := SphereMesh.new(); rock.radius = 1.0; rock.height = 2.0
	rock.radial_segments = 8; rock.rings = 5; rock.material = _mat(Color(0.09, 0.14, 0.19), 0.95)
	_multimesh("Rocks", rock, rocks)
	var dot := SphereMesh.new(); dot.radius = 0.055; dot.height = 0.11
	dot.radial_segments = 6; dot.rings = 3
	var dm := _glow(Color(0.75, 0.95, 1.0), 1.2); dm.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	dot.material = dm; _multimesh("MarineSnow", dot, snow)
	var fm := SphereMesh.new(); fm.radius = 0.14; fm.height = 0.28
	fm.radial_segments = 8; fm.rings = 4; fm.material = _glow(Color(0.3, 0.95, 1.0), 2.2)
	_multimesh("Fish", fm, fish)
	# Black-smoker vents: dark chimneys, orange mouths, 3 real lights total here.
	var dark := _mat(Color(0.05, 0.06, 0.09), 0.95)
	var orange := _glow(Color(1.0, 0.38, 0.05), 2.8)
	var spots := [Vector2(16, -12), Vector2(-34, -52), Vector2(48, 18), Vector2(-18, 26), Vector2(6, -84)]
	for i in spots.size():
		var p: Vector2 = spots[i]; var y := _ground(p.x, p.y)
		var v := Node3D.new(); v.position = Vector3(p.x, y, p.y); add_child(v)
		for k in 4:
			var mi := MeshInstance3D.new(); var cm := CylinderMesh.new()
			var h := 4.0 + float(k) * 1.7 + sin(float(i * 4 + k)) * 1.2
			cm.top_radius = 0.35; cm.bottom_radius = 1.3 - k * 0.18; cm.height = h
			cm.radial_segments = 9; cm.material = dark; mi.mesh = cm
			mi.position = Vector3(sin(float(k) * 2.4) * 2.2, h / 2.0, cos(float(k) * 2.4) * 2.2)
			mi.rotation.z = sin(float(k)) * 0.10; v.add_child(mi)
			var s := MeshInstance3D.new(); var sm := SphereMesh.new()
			sm.radius = 0.42; sm.height = 0.84; sm.material = orange; s.mesh = sm
			s.position = mi.position + Vector3(0, h / 2.0, 0); v.add_child(s)
		if i < 3:
			var lamp := OmniLight3D.new(); lamp.light_color = Color(1.0, 0.45, 0.15)
			lamp.light_energy = 1.6; lamp.omni_range = 20.0; lamp.position.y = 6.0; v.add_child(lamp)
	placed.append("coral_420_rocks_260_snow_700_fish_156_vents_5")

func _god_rays() -> void:
	var m := StandardMaterial3D.new()
	m.albedo_color = Color(0.35, 0.85, 0.95, 0.045)
	m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	m.blend_mode = BaseMaterial3D.BLEND_MODE_ADD
	m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	m.cull_mode = BaseMaterial3D.CULL_DISABLED
	m.no_depth_test = false
	var rng := RandomNumberGenerator.new(); rng.seed = 777
	for i in 14:
		var mi := MeshInstance3D.new(); var cm := CylinderMesh.new()
		cm.top_radius = rng.randf_range(0.8, 1.8); cm.bottom_radius = rng.randf_range(4.0, 8.0)
		cm.height = 88.0; cm.radial_segments = 12; cm.material = m; mi.mesh = cm
		mi.position = Vector3(rng.randf_range(-90, 90), 26.0, rng.randf_range(-110, 60))
		mi.rotation = Vector3(0.10, 0, 0.22)
		add_child(mi)
	placed.append("god_rays_14")

func _portal() -> void:
	var target := "res://ocean_view_real.tscn"
	if not ResourceLoader.exists(target): return
	var area := Area3D.new(); area.name = "Portal_OceanView"
	area.position = Vector3(18, 65.0, 40); add_child(area)
	var cs := CollisionShape3D.new(); var sph := SphereShape3D.new()
	sph.radius = 3.5; cs.shape = sph; area.add_child(cs)
	var mi := MeshInstance3D.new(); var torus := TorusMesh.new()
	torus.inner_radius = 2.82; torus.outer_radius = 3.0
	torus.rings = 36; torus.ring_segments = 8
	torus.material = _glow(Color(1.0, 0.4, 0.7), 2.4); mi.mesh = torus
	mi.rotation.x = PI / 2.0; area.add_child(mi)
	var l := Label3D.new(); l.text = "OCEAN VIEW"; l.position = Vector3(0, 4.2, 0)
	l.billboard = BaseMaterial3D.BILLBOARD_ENABLED; l.font_size = 128
	l.pixel_size = 0.01; l.modulate = Color(1.0, 0.5, 0.75); l.outline_size = 16
	area.add_child(l)
	area.body_entered.connect(func(body: Node3D) -> void:
		if body == player and not _test:
			get_tree().change_scene_to_file.call_deferred(target))
	placed.append("portal_oceanview")

func _make_sub(pos: Vector3) -> void:
	# Little pilotable submarine, own procedural. F / pad X near it to
	# enter or exit. Headlights, glass dome, spinning prop, skids.
	sub = CharacterBody3D.new(); sub.name = "Submarine"; sub.position = pos; add_child(sub)
	var cs := CollisionShape3D.new(); var cap := CapsuleShape3D.new()
	cap.radius = 1.15; cap.height = 2.6; cs.shape = cap; cs.position.y = 1.1; sub.add_child(cs)
	var yellow := _mat(Color(0.95, 0.62, 0.08), 0.35, 0.25)
	var dark := _mat(Color(0.07, 0.09, 0.12), 0.5, 0.5)
	var cyan := _glow(Color(0.2, 0.9, 1.0), 2.2)
	var hull := MeshInstance3D.new(); var hm := CapsuleMesh.new()
	hm.radius = 1.15; hm.height = 4.6; hm.radial_segments = 20; hm.material = yellow
	hull.mesh = hm; hull.rotation.x = PI / 2.0; hull.position.y = 1.1; sub.add_child(hull)
	var dome := MeshInstance3D.new(); var dm := SphereMesh.new()
	dm.radius = 0.92; dm.height = 1.84; dm.radial_segments = 20; dm.rings = 10
	var glass := _mat(Color(0.25, 0.85, 0.95, 0.45), 0.1)
	glass.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	glass.emission_enabled = true; glass.emission = Color(0.1, 0.5, 0.6); glass.emission_energy_multiplier = 0.8
	dm.material = glass; dome.mesh = dm; dome.position = Vector3(0, 1.25, -1.85); sub.add_child(dome)
	_box(sub, Vector3(0.9, 0.7, 1.4), Vector3(0, 2.35, 0.2), yellow)
	_box(sub, Vector3(0.12, 0.9, 0.12), Vector3(0, 3.0, 0.2), dark)
	var beacon := MeshInstance3D.new(); var bm := SphereMesh.new()
	bm.radius = 0.16; bm.height = 0.32; bm.material = _glow(Color(1.0, 0.2, 0.15), 3.0)
	beacon.mesh = bm; beacon.position = Vector3(0, 3.5, 0.2); sub.add_child(beacon)
	for x in [-0.95, 0.95]:
		_box(sub, Vector3(0.18, 0.18, 3.6), Vector3(x, 0.05, 0), dark)
		_box(sub, Vector3(1.3, 0.12, 0.8), Vector3(x * 1.35, 1.1, 1.5), yellow, Vector3(0, 0, 0.15 * signf(x)))
		var lamp := SpotLight3D.new(); lamp.light_color = Color(0.8, 0.95, 1.0)
		lamp.light_energy = 3.5; lamp.spot_range = 42.0; lamp.spot_angle = 30.0
		lamp.position = Vector3(x * 0.75, 0.8, -2.0); lamp.rotation.x = -0.08; sub.add_child(lamp)
		var eye := MeshInstance3D.new(); var em := SphereMesh.new()
		em.radius = 0.20; em.height = 0.40; em.material = cyan; eye.mesh = em
		eye.position = Vector3(x * 0.75, 0.8, -2.15); sub.add_child(eye)
	_prop = Node3D.new(); _prop.position = Vector3(0, 1.1, 2.55); sub.add_child(_prop)
	for i in 3:
		_box(_prop, Vector3(0.22, 1.7, 0.08), Vector3.ZERO, dark, Vector3(0, 0, TAU * float(i) / 3.0))
	var l := Label3D.new(); l.text = "SUB  F"; l.position = Vector3(0, 4.4, 0)
	l.billboard = BaseMaterial3D.BILLBOARD_ENABLED; l.font_size = 96; l.pixel_size = 0.01
	l.modulate = Color(1.0, 0.8, 0.3); l.outline_size = 14; sub.add_child(l)
	placed.append("submarine")

func _toggle_sub() -> void:
	if piloting:
		piloting = false; player.visible = true; player.collision_layer = 1; player.collision_mask = 1
		player.global_position = sub.global_position + Basis(Vector3.UP, sub.rotation.y) * Vector3(2.6, 0.5, 0)
		player.velocity = Vector3.ZERO; sub.velocity = Vector3.ZERO
	elif player.global_position.distance_to(sub.global_position) < 6.0:
		piloting = true; player.visible = false; player.velocity = Vector3.ZERO; player.collision_layer = 0; player.collision_mask = 0


func _make_sol(pos: Vector3) -> void:
	player = CharacterBody3D.new(); player.position = pos; add_child(player)
	var cs := CollisionShape3D.new(); var cap := CapsuleShape3D.new()
	cap.radius = 0.32; cap.height = 1.75; cs.shape = cap; cs.position.y = 0.9
	player.add_child(cs)
	var glb := "res://assets/avatars/sol_x.glb"
	if FileAccess.file_exists(glb) and FileAccess.file_exists("res://scripts/avatar_skin.gd"):
		skin = (load("res://scripts/avatar_skin.gd") as GDScript).new()
		skin.set("model_path", glb)
		var card := "res://assets/avatars/sol_x_card.png"
		skin.set("card_path", card if FileAccess.file_exists(card) else "")
		skin.set("character_height_m", 1.75); skin.set("card_width_m", 0.40)
		placed.append("sol_x.glb")
	else:
		skin = Node3D.new()
	player.add_child(skin)
	var lamp := SpotLight3D.new(); lamp.name = "Headlamp"
	lamp.light_color = Color(0.75, 0.95, 1.0); lamp.light_energy = 3.0
	lamp.spot_range = 34.0; lamp.spot_angle = 34.0
	lamp.position = Vector3(0, 1.7, 0); lamp.rotation.x = -0.12
	player.add_child(lamp)

func _rig(s: Node3D) -> Array:
	if _rigs.has(s.get_instance_id()): return _rigs[s.get_instance_id()]
	var out: Array = []
	var sks := s.find_children("*", "Skeleton3D", true, false)
	if sks.size() > 0:
		var sk := sks[0] as Skeleton3D; var b := {}
		for key in ["DEF-upper_arm_L_001", "DEF-upper_arm_R_001", "DEF-thigh_L_090", "DEF-thigh_R_097"]:
			for i in sk.get_bone_count():
				if sk.get_bone_name(i).begins_with(key): b[key] = i; break
		out = [sk, b]
	_rigs[s.get_instance_id()] = out
	return out

func _rot_bone(sk: Skeleton3D, b: Dictionary, key: String, rot: Basis) -> void:
	if not b.has(key): return
	var i: int = b[key]
	sk.set_bone_pose_rotation(i, Quaternion(rot * sk.get_bone_rest(i).basis.orthonormalized()))

func _pose(phase: float, amt: float) -> void:
	var r := _rig(skin)
	if r.is_empty(): return
	var sk: Skeleton3D = r[0]; var b: Dictionary = r[1]
	var sw := sin(phase) * amt
	_rot_bone(sk, b, "DEF-upper_arm_L_001", Basis(Vector3.RIGHT, -sw) * Basis(Vector3.BACK, 0.9))
	_rot_bone(sk, b, "DEF-upper_arm_R_001", Basis(Vector3.RIGHT, sw) * Basis(Vector3.BACK, -0.9))
	_rot_bone(sk, b, "DEF-thigh_L_090", Basis(Vector3.RIGHT, sw * 0.55))
	_rot_bone(sk, b, "DEF-thigh_R_097", Basis(Vector3.RIGHT, -sw * 0.55))

func _physics_process(delta: float) -> void:
	if player == null or cam == null: return
	var pads := Input.get_connected_joypads()
	var pad: int = pads[0] if pads.size() > 0 else -1
	var menu := Input.is_key_pressed(KEY_ESCAPE)
	var rise := Input.is_key_pressed(KEY_SPACE)
	var dive := Input.is_key_pressed(KEY_C)
	var boost := Input.is_key_pressed(KEY_SHIFT)
	var enter := Input.is_key_pressed(KEY_F)
	var iv := Vector2(float(Input.is_key_pressed(KEY_D) or Input.is_key_pressed(KEY_RIGHT)) - float(Input.is_key_pressed(KEY_A) or Input.is_key_pressed(KEY_LEFT)),
		float(Input.is_key_pressed(KEY_S) or Input.is_key_pressed(KEY_DOWN)) - float(Input.is_key_pressed(KEY_W) or Input.is_key_pressed(KEY_UP)))
	if pad >= 0:
		var stick := Vector2(Input.get_joy_axis(pad, JOY_AXIS_LEFT_X), Input.get_joy_axis(pad, JOY_AXIS_LEFT_Y))
		if stick.length() < 0.18: stick = Vector2.ZERO
		elif stick.length() > 1.0: stick = stick.normalized()
		if iv == Vector2.ZERO: iv = stick
		var rx := Input.get_joy_axis(pad, JOY_AXIS_RIGHT_X)
		var ry := Input.get_joy_axis(pad, JOY_AXIS_RIGHT_Y)
		if absf(rx) > 0.18: yaw -= rx * delta * 2.2
		if absf(ry) > 0.18: cam_h = clampf(cam_h + ry * delta * 2.5, 0.6, 7.0)
		rise = rise or Input.is_joy_button_pressed(pad, JOY_BUTTON_A) or Input.is_joy_button_pressed(pad, JOY_BUTTON_B)
		dive = dive or Input.get_joy_axis(pad, JOY_AXIS_TRIGGER_LEFT) > 0.35 or Input.is_joy_button_pressed(pad, JOY_BUTTON_LEFT_SHOULDER)
		boost = boost or Input.get_joy_axis(pad, JOY_AXIS_TRIGGER_RIGHT) > 0.35 or Input.is_joy_button_pressed(pad, JOY_BUTTON_RIGHT_SHOULDER)
		menu = menu or Input.is_joy_button_pressed(pad, JOY_BUTTON_START)
		enter = enter or Input.is_joy_button_pressed(pad, JOY_BUTTON_X)
	if _test:
		menu = false; iv = Vector2.ZERO; rise = false; dive = false; boost = false
		_tf += 1
		if _tf == 5: _t["start"] = player.global_position
		if _tf >= 5 and _tf < 65: iv = Vector2(0, -1)          # swim forward
		if _tf == 65: _t["swam"] = player.global_position
		if _tf >= 65 and _tf < 125: dive = true                 # descend
		if _tf == 125:
			_t["dived"] = player.global_position
			player.global_position = Vector3(0, _ground(0, 10) + 3.0, 10)
			player.velocity = Vector3.ZERO
		if _tf >= 125 and _tf < 215: dive = true                # into the floor
		if _tf == 215:
			_t["floor_pos"] = player.global_position
			player.global_position = sub.global_position + Vector3(3, 0, 0)
			_toggle_sub(); _t["entered"] = piloting; _t["sub_start"] = sub.global_position
		if _tf >= 215 and _tf < 305: iv = Vector2(0, -1); dive = true; boost = true
		if _tf == 305:
			var moved: float = Vector2(_t.swam.x - _t.start.x, _t.swam.z - _t.start.z).length()
			var floor_y := _ground(_t.floor_pos.x, _t.floor_pos.z)
			var ok: bool = moved > 3.0 and _t.dived.y < _t.swam.y - 3.0 \
				and _t.floor_pos.y >= floor_y - 0.6 \
				and _t.floor_pos.y <= floor_y + 1.2 \
				and _t.entered and sub.global_position.distance_to(_t.sub_start) > 8.0 \
				and sub.global_position.y < _t.sub_start.y - 4.0 \
				and has_node("Portal_OceanView")
			print("DEEP-AUTOTEST placed=", placed, " moved_m=", snappedf(moved, 0.01),
				" start=", _t.start, " swam=", _t.swam, " dived=", _t.dived,
				" floor_pos=", _t.floor_pos, " sub_start=", _t.sub_start, " sub_end=", sub.global_position, " entered=", _t.entered, " floor_y=", snappedf(floor_y, 0.01),
				" portal=", has_node("Portal_OceanView"), " ok=", ok)
			get_tree().quit(0 if ok else 1); return
	if enter and not _enter_btn and not _test: _toggle_sub()
	_enter_btn = enter
	if menu and ResourceLoader.exists("res://entry.tscn"):
		get_tree().change_scene_to_file("res://entry.tscn"); return
	if Input.is_key_pressed(KEY_Q): yaw += delta * 1.6
	if Input.is_key_pressed(KEY_E): yaw -= delta * 1.6
	# Neutral buoyancy (Nov 22): no gravity, hold depth, damped drift.
	var mag := clampf(iv.length(), 0.0, 1.0)
	var dir := Basis(Vector3.UP, yaw) * Vector3(iv.x, 0, iv.y)
	dir = dir.normalized() if dir.length() > 0.01 else Vector3.ZERO
	var body: CharacterBody3D = sub if piloting else player
	var speed := ((19.0 if boost else 10.0) if piloting else (13.0 if boost else 6.0)) * mag
	var want := dir * speed
	var vy := 8.0 if piloting else 5.5
	want.y = (vy if rise else 0.0) - (vy if dive else 0.0)
	if boost: want.y *= 1.6
	body.velocity = body.velocity.lerp(want, clampf(delta * (2.2 if piloting else 3.5), 0.0, 1.0))
	body.move_and_slide()
	body.global_position.y = minf(body.global_position.y, SURFACE_Y - 1.0)
	if piloting:
		if dir != Vector3.ZERO: sub.rotation.y = lerp_angle(sub.rotation.y, atan2(-dir.x, -dir.z), delta * 3.5)
		sub.rotation.x = lerpf(sub.rotation.x, clampf(-body.velocity.y * 0.035, -0.35, 0.35), delta * 3.0)
		_prop.rotation.z += delta * (4.0 + body.velocity.length() * 2.5)
		player.global_position = sub.global_position
	var now := dir != Vector3.ZERO or rise or dive
	if dir != Vector3.ZERO:
		skin.rotation.y = lerp_angle(skin.rotation.y, atan2(-dir.x, -dir.z), delta * 6.0)
	skin.rotation.x = lerpf(skin.rotation.x, -0.55 if dir != Vector3.ZERO else -0.12, delta * 4.0)
	var lamp := player.get_node("Headlamp") as Node3D
	lamp.rotation.y = skin.rotation.y
	_time += delta
	_amt = lerpf(_amt, 1.0 if now else 0.15, delta * 5.0)
	_phase += delta * (7.0 if now else 1.6)
	_pose(_phase, _amt)
	# Depth zones really darken the water (Nov 22), eased.
	var depth := (SURFACE_Y - body.global_position.y) * 14.0
	var t := clampf((SURFACE_Y - body.global_position.y) / 89.0, 0.0, 1.0)
	_env.fog_density = lerpf(0.004, 0.009, t)
	_env.ambient_light_energy = lerpf(1.05, 0.78, t)
	var zone := "SUNLIT" if depth < 200.0 else ("TWILIGHT" if depth < 1000.0 else "MIDNIGHT")
	_hud.text = "DEEP OCEAN  %s  %d m  %s  WASD/stick  Space/A rise  C/LT dive  Shift/RT boost  F/X sub  Esc" % [zone, int(depth), "SUB" if piloting else "SOL"]
	cam.global_position = body.global_position + Basis(Vector3.UP, yaw) * Vector3(0, cam_h + (1.5 if piloting else 0.0), 11.0 if piloting else 7.5)
	cam.look_at(body.global_position + Vector3(0, 1.4, 0))
