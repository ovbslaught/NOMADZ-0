class_name SketchfabLink
extends Node3D
# NOMADZ-0 Sketchfab lane (Lane H, 2026-11-23). Loads the FREE,
# CC-licensed Sketchfab GLBs from res://assets/sketchfab/ into the
# canon project, instances them, and applies the pixel/voxel shader
# (res://scene/sim/sketchfab_voxel.gdshader) per surface, over each
# surface's OWN original albedo texture — the treatment, not a
# re-texture. Every link is a real file on disk, measured with a real
# AABB. A failed load is recorded failed, never silently skipped.
#
# Licensed assets wired here (license read from the GLB's own embedded
# asset.extras — see assets/sketchfab/ATTRIBUTION.md):
#   Astronaut — IvanPetrov — CC-BY-4.0
#   space survivor — s.probka — CC-BY-4.0 (2 animation clips, static
#     pose in this lane; animation wiring is a later lane's job)
#   Cooper — Julien Honda — CC-BY-SA-4.0
#   [FREE] Atlanta, Corperate Office Building — 99.Miles — CC-BY-4.0
# Deliberately NOT wired: the 74 MB gargoyle statue (CC-BY-4.0, legit,
# but 74 MB — needs decimation before it earns a place in the build),
# the Silver Surfer Maya project (Marvel IP, .ma only, needs Maya),
# the human-mouth .blend (license unstated, no fit), the Sketchfab
# Godot-3 plugin zips (tooling, not world assets), and the pirated
# Maya 2024 ISO (never on this disk, never wired in, ever).

const VOXEL_SHADER := "res://scene/sim/sketchfab_voxel.gdshader"

# name, res path, position, scale, voxel grid (m), texture pixel steps
const ASSETS := [
	["sketchfab_astronaut", "res://assets/sketchfab/astronaut_7_tbdq.glb",
		Vector3(0, 0, 0), 1.0, 0.02, 48.0],
	["sketchfab_space_survivor", "res://assets/sketchfab/space_survivor_26_sx66.glb",
		Vector3(3, 0, 1), 1.0, 0.02, 48.0],
	["sketchfab_cooper", "res://assets/sketchfab/cooper_1_vgg5.glb",
		Vector3(-3, 0, 1), 1.0, 0.02, 48.0],
	["sketchfab_atlanta_building", "res://assets/sketchfab/free__atlanta_corperate_office_building_28_91yl.glb",
		Vector3(0, 0, -14), 1.0, 0.05, 64.0],
]

var links: Array = [] # {name, path, ok, aabb_size, position, surfaces, shader}
var _shader: Shader = null


func _ready() -> void:
	_shader = load(VOXEL_SHADER) as Shader
	if _shader == null:
		print("SKETCHFAB_LINK shader MISSING path=", VOXEL_SHADER)
	for entry in ASSETS:
		_link_one(entry)
	print("SKETCHFAB_ASSETS linked=", _ok_count(), " failed=", _fail_count(),
		" shader=", VOXEL_SHADER, " shader_ok=", _shader != null)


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
		"shader_ok": _shader != null, "entries": links}


func _link_one(entry: Array) -> void:
	var link_name: String = entry[0]
	var path: String = entry[1]
	var pos: Vector3 = entry[2]
	var scl: float = entry[3]
	var voxel: float = entry[4]
	var pixels: float = entry[5]
	var ps := load(path) as PackedScene
	if ps == null:
		_record(link_name, path, false, null, 0)
		return
	var inst := ps.instantiate() as Node3D
	inst.name = link_name
	inst.position = pos
	inst.scale = Vector3.ONE * scl
	add_child(inst)
	var surfaces := 0
	if _shader != null:
		surfaces = _apply_voxel(inst, voxel, pixels)
	_record(link_name, path, true, inst, surfaces)


func _apply_voxel(root: Node, voxel: float, pixels: float) -> int:
	var count := 0
	for mi in _mesh_instances(root):
		var mesh := mi.mesh
		if mesh == null:
			continue
		for s in range(mesh.get_surface_count()):
			var orig := mi.get_active_material(s)
			var tex: Texture2D = null
			var flat := Color(0.85, 0.80, 0.68)
			if orig is StandardMaterial3D:
				var sm := orig as StandardMaterial3D
				tex = sm.albedo_texture
				flat = sm.albedo_color
			var mat := ShaderMaterial.new()
			mat.shader = _shader
			mat.set_shader_parameter("albedo_tex", tex)
			mat.set_shader_parameter("flat_color",
				Vector4(flat.r, flat.g, flat.b, 1.0))
			mat.set_shader_parameter("use_tex", 1.0 if tex != null else 0.0)
			mat.set_shader_parameter("pixel_steps", pixels)
			mat.set_shader_parameter("band_steps", 3.0)
			mat.set_shader_parameter("voxel_size", voxel)
			mi.set_surface_override_material(s, mat)
			count += 1
	return count


func _mesh_instances(n: Node) -> Array:
	var out: Array = []
	if n is MeshInstance3D:
		out.append(n)
	for c in n.get_children():
		out.append_array(_mesh_instances(c))
	return out


func _record(link_name: String, path: String, ok: bool,
		node: Node3D, surfaces: int) -> void:
	var size := Vector3.ZERO
	if node:
		var aabb := _measure(node)
		if aabb:
			size = aabb.size
	links.append({"name": link_name, "path": path, "ok": ok,
		"aabb_size": size,
		"position": node.global_position if node else Vector3.ZERO,
		"surfaces": surfaces, "shader": VOXEL_SHADER})
	print("SKETCHFAB_LINK ", link_name, " path=", path, " ok=", ok,
		" aabb=", size.snapped(Vector3.ONE * 0.01),
		" surfaces=", surfaces, " shader=sketchfab_voxel")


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
