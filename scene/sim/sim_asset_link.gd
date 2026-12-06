class_name SimAssetLink
extends Node3D
# NOMADZ-0 sim-game asset linker (2026-11-23). Every link is a real
# file on disk, loaded, instanced, measured — nothing invented, nothing
# placeholder. Sources:
#   Kenney GLBs already in the project (assets/kenney/...)
#   Library copies (assets/library/... — copied from
#     ~/workspace/nomadz-0/assets-library, see proof file)
#   The one ocean shader (res://scene/ocean_water.gdshader)
# Deliberately NOT linked: Marvel/IP parts (Ironman_Chassis), the
# adult-content models in the library, the 24 MB alien fish (too heavy
# for this build), the military-base zip (archive, not a scene).
# Each link prints ASSET_LINK and lands in report(). A failed load is
# recorded failed, never silently skipped.

const HQ_OFFSET := Vector3(13.0, 0.0, 12.0) # east of the OV spawn
const KENNEY := [
	["hq_building_a", "res://assets/kenney/suburban/building-type-a.glb", Vector3(0, 0, 0)],
	["hq_building_c", "res://assets/kenney/suburban/building-type-c.glb", Vector3(10, 0, 2)],
	["hq_building_f", "res://assets/kenney/suburban/building-type-f.glb", Vector3(-2, 0, 10)],
	["hq_tree_large", "res://assets/kenney/suburban/tree-large.glb", Vector3(14, 0, -4)],
	["hq_tree_small", "res://assets/kenney/suburban/tree-small.glb", Vector3(-8, 0, 4)],
	["hq_tank", "res://assets/kenney/industrial/detail-tank.glb", Vector3(6, 0, -8)],
]
const LIBRARY := [
	["cope_bust", "res://assets/library/cope_head.glb"],
	["training_dummy", "res://assets/library/male_base_mesh.glb"],
]

var links: Array = [] # {name, path, ok, aabb_size, position}
var water_shader_ok := false


func _ready() -> void:
	var greybox := get_parent().get_node_or_null("GreyboxBuilder")
	var hq := Vector3(-438.3, 4.56, -387.62) + HQ_OFFSET
	if greybox and greybox.has_method("ground_height_at"):
		hq.y = greybox.ground_height_at(hq.x, hq.z)
	_link_kenney(hq, greybox)
	_link_library(hq, greybox)
	_link_droid_sign(hq, greybox)
	_link_sd_plaza(hq, greybox)
	_upgrade_water()
	print("SIM_ASSETS linked=", _ok_count(), " failed=", _fail_count(),
		" water_shader=", water_shader_ok)


func _ok_count() -> int:
	var n := 0
	for l in links:
		if l["ok"]:
			n += 1
	return n


func _fail_count() -> int:
	return links.size() - _ok_count()


func report() -> Dictionary:
	return {"linked": _ok_count(), "failed": _fail_count(),
		"water_shader": water_shader_ok, "entries": links}


func _record(link_name: String, path: String, ok: bool,
		node: Node3D) -> void:
	var size := Vector3.ZERO
	if node:
		var aabb := _measure(node)
		if aabb:
			size = aabb.size
	links.append({"name": link_name, "path": path, "ok": ok,
		"aabb_size": size,
		"position": node.global_position if node else Vector3.ZERO})
	print("ASSET_LINK ", link_name, " path=", path, " ok=", ok,
		" aabb=", size.snapped(Vector3.ONE * 0.01))


func _measure(n: Node) -> AABB:
	var found := false
	var mn := Vector3(INF, INF, INF)
	var mx := Vector3(-INF, -INF, -INF)
	for mi in _mesh_instances(n):
		var a: AABB = mi.global_transform * mi.get_aabb()
		mn = mn.min(a.position)
		mx = mx.max(a.position + a.size)
		found = true
	if not found:
		return AABB()
	return AABB(mn, mx - mn)


func _mesh_instances(n: Node) -> Array:
	var out: Array = []
	if n is MeshInstance3D:
		out.append(n)
	for c in n.get_children():
		out.append_array(_mesh_instances(c))
	return out


func _ground_y(greybox: Node, x: float, z: float, fallback: float) -> float:
	if greybox and greybox.has_method("ground_height_at"):
		return greybox.ground_height_at(x, z)
	return fallback


func _stylized_mat(base: Color, accent: Color, accent_mix: float) -> ShaderMaterial:
	var mat := ShaderMaterial.new()
	mat.shader = load("res://scene/sim/stylized_prop.gdshader") as Shader
	mat.set_shader_parameter("base_color", Vector4(base.r, base.g, base.b, 1.0))
	mat.set_shader_parameter("accent_color", Vector4(accent.r, accent.g, accent.b, 1.0))
	mat.set_shader_parameter("accent_mix", accent_mix)
	return mat


func _link_kenney(hq: Vector3, greybox: Node) -> void:
	for entry in KENNEY:
		var ps := load(entry[1]) as PackedScene
		if ps == null:
			_record(entry[0], entry[1], false, null)
			continue
		var inst := ps.instantiate() as Node3D
		inst.name = entry[0]
		var p: Vector3 = hq + entry[2]
		p.y = _ground_y(greybox, p.x, p.z, hq.y)
		inst.position = p
		add_child(inst)
		_record(entry[0], entry[1], true, inst)


func _link_library(hq: Vector3, greybox: Node) -> void:
	# Cope bust: the head GLB on a code-built pedestal (stylized
	# shader) — HQ memorial for Cope, whose head is the asset.
	var cope_ps := load(LIBRARY[0][1]) as PackedScene
	if cope_ps == null:
		_record(LIBRARY[0][0], LIBRARY[0][1], false, null)
	else:
		var ped := MeshInstance3D.new()
		ped.name = "cope_pedestal"
		var box := BoxMesh.new()
		box.size = Vector3(1.2, 1.4, 1.2)
		ped.mesh = box
		ped.material_override = _stylized_mat(Color(0.85, 0.80, 0.68),
			Color(1.0, 0.45, 0.05), 0.15)
		var pp: Vector3 = hq + Vector3(-6, 0, -6)
		pp.y = _ground_y(greybox, pp.x, pp.z, hq.y) + 0.7
		ped.position = pp
		add_child(ped)
		var bust := cope_ps.instantiate() as Node3D
		bust.name = "cope_bust"
		bust.position = hq + Vector3(-6, 0, -6)
		bust.position.y = _ground_y(greybox, bust.position.x, bust.position.z, hq.y) + 1.4
		bust.scale = Vector3.ONE * 0.8
		add_child(bust)
		_record(LIBRARY[0][0], LIBRARY[0][1], true, bust)
	# Training dummy: the male base mesh standing on a stylized disc.
	var dummy_ps := load(LIBRARY[1][1]) as PackedScene
	if dummy_ps == null:
		_record(LIBRARY[1][0], LIBRARY[1][1], false, null)
	else:
		var disc := MeshInstance3D.new()
		disc.name = "dummy_disc"
		var cyl := CylinderMesh.new()
		cyl.top_radius = 1.0
		cyl.bottom_radius = 1.0
		cyl.height = 0.15
		disc.mesh = cyl
		disc.material_override = _stylized_mat(Color(0.55, 0.55, 0.58),
			Color(1.0, 0.45, 0.05), 0.0)
		var dp: Vector3 = hq + Vector3(4, 0, 8)
		dp.y = _ground_y(greybox, dp.x, dp.z, hq.y) + 0.07
		disc.position = dp
		add_child(disc)
		var dummy := dummy_ps.instantiate() as Node3D
		dummy.name = "training_dummy"
		dummy.position = hq + Vector3(4, 0, 8)
		dummy.position.y = _ground_y(greybox, dummy.position.x, dummy.position.z, hq.y) + 0.15
		add_child(dummy)
		_record(LIBRARY[1][0], LIBRARY[1][1], true, dummy)


func _link_droid_sign(hq: Vector3, greybox: Node) -> void:
	# SNES 2.5D droid spritesheet as an HQ sign board — the pixel-art
	# asset is the look reference made physical in the world.
	var tex := load("res://assets/library/scifi_droid_25d_spritesheet.png") as Texture2D
	if tex == null:
		_record("hq_droid_sign",
			"res://assets/library/scifi_droid_25d_spritesheet.png", false, null)
		return
	var board := MeshInstance3D.new()
	board.name = "hq_droid_sign"
	var quad := QuadMesh.new()
	quad.size = Vector2(2.4, 1.2)
	board.mesh = quad
	var mat := StandardMaterial3D.new()
	mat.albedo_texture = tex
	mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	mat.cull_mode = BaseMaterial3D.CULL_DISABLED
	board.material_override = mat
	var bp: Vector3 = hq + Vector3(0, 0, -6)
	bp.y = _ground_y(greybox, bp.x, bp.z, hq.y) + 1.6
	board.position = bp
	# QuadMesh is vertical facing +Z (south) — toward the spawn the
	# player walks in from. No rotation needed.
	add_child(board)
	_record("hq_droid_sign",
		"res://assets/library/scifi_droid_25d_spritesheet.png", true, board)


func _link_sd_plaza(hq: Vector3, greybox: Node) -> void:
	# HQ plaza ground. PROCEDURAL texture (street_plaza.png), baked
	# 2026-11-23 by proc-plaza-gen.py — NOT Stable Diffusion. The SD
	# lane is BLOCKED on disk quota: SD 1.5 fp16 needs 2,466 MB, the
	# quota let only 1,025 MB land (Errno 122), and only ~160 MB of
	# regenerable space exists without Brett's word on the duplicate
	# episode copies (space-versions/ + ts-spaces/, ~13.6 GB). When
	# the quota is freed, sd-gen.py bakes the real SD texture and
	# this link swaps back to sd_street_plaza.png. If the texture
	# is not on disk the link records failed — it never pretends
	# the texture is there.
	var tex_path := "res://assets/library/street_plaza.png"
	var tex := load(tex_path) as Texture2D
	if tex == null:
		_record("hq_street_plaza", tex_path, false, null)
		return
	var plaza := MeshInstance3D.new()
	plaza.name = "hq_street_plaza"
	var plane := PlaneMesh.new()
	plane.size = Vector2(12.0, 12.0)
	plaza.mesh = plane
	var mat := StandardMaterial3D.new()
	mat.albedo_texture = tex
	mat.roughness = 0.95
	plaza.material_override = mat
	var pp: Vector3 = hq + Vector3(4, 0, 0)
	pp.y = _ground_y(greybox, pp.x, pp.z, hq.y) + 0.05
	plaza.position = pp
	add_child(plaza)
	_record("hq_street_plaza", tex_path, true, plaza)


func _upgrade_water() -> void:
	# The greybox builds a flat water plane (StandardMaterial, no
	# subdivision). Swap its mesh for a subdivided plane running the
	# real ocean shader — the bay water becomes the shader water.
	var greybox := get_parent().get_node_or_null("GreyboxBuilder")
	if greybox == null:
		return
	var water := greybox.get_node_or_null("Water") as MeshInstance3D
	if water == null:
		return
	var plane := PlaneMesh.new()
	plane.size = Vector2(4200.0, 5000.0)
	plane.subdivide_width = 64
	plane.subdivide_depth = 64
	var mat := ShaderMaterial.new()
	mat.shader = load("res://scene/ocean_water.gdshader") as Shader
	plane.material = mat
	water.mesh = plane
	water_shader_ok = true
	print("ASSET_LINK ocean_water shader= res://scene/ocean_water.gdshader",
		" subdiv=64x64 ok=true")
