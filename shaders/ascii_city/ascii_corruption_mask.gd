class_name AsciiCorruptionMask
extends Node
## NOMADZ-0 ASCII city corruption mask.
##
## Renders ONLY the corrupted meshes into a mask texture (a SubViewport with
## a camera synced to the main camera) and feeds that texture into the ASCII
## post shader, so the glyph effect lands only where the mask is bright and
## the clean render stays everywhere else. Each building carries its own
## corruption strength (0.0 = clean, 1.0 = fully ASCII), so corruption can
## spread in patches and sit at partial strength.
##
## HOW BRETT PICKS BUILDINGS (two ways, both work):
##   1. In the editor: add this node to a scene, then pick meshes in the
##      "Corrupted Meshes" list (NodePath picker) and set a matching value
##      in "Corrupted Strengths" (parallel arrays, 0.0-1.0). Also drag the
##      ASCII overlay's ShaderMaterial into "Post Materials" so the mask
##      gets wired in automatically. (NodePath list, not a node list:
##      Godot 4.7 does not round-trip node arrays from scenes.)
##   2. In code, one line:  mask.corrupt($BuildingA)        # full strength
##                          mask.corrupt($BuildingB, 0.5)   # half corrupted
##                          mask.spread_to($BuildingC, 1.0, 3.0)  # grows over 3s
##                          mask.uncorrupt($BuildingA)     # back to clean
##
## HOW IT WORKS: for each corrupted mesh the manager creates a hidden proxy
## MeshInstance3D (same geometry, flat unshaded material, brightness =
## strength) as a child of the mesh, on the mask layer only. The mask
## SubViewport shares the main world's World3D and its camera only sees the
## mask layer, so the mask is a grayscale silhouette of the corrupted
## meshes and black everywhere else. Proxies are created at runtime only,
## so the editor stays clean (no white duplicates in the viewport).
## The manager also clears the mask layer bit from the main camera, so the
## proxies never show in the main view.
##
## NOTE: layer 9 is the default mask layer. It is unused by the project
## (no layer names are defined in project.godot). If layer 9 ever collides
## with something else, change "Mask Layer" on this node. Brett can name
## it "ascii_corruption_mask" in Project Settings > Layer Names > 3D Render
## if he wants it labelled.

@export var main_camera: Camera3D
## Meshes to corrupt, as NodePaths (Godot 4.7 does not round-trip node
## arrays from scenes; the paths resolve to MeshInstance3D in code).
## Strength for each comes from corrupted_strengths.
@export var corrupted_meshes: Array[NodePath] = []
## Parallel to corrupted_meshes: 0.0 = clean, 1.0 = fully ASCII.
@export var corrupted_strengths: Array[float] = []
## ASCII post materials to wire the mask into (the overlay ColorRect's
## ShaderMaterial). The manager sets corruption_mask + use_corruption_mask.
@export var post_materials: Array[ShaderMaterial] = []
## Visual layer the mask renders on. Proxies live here and nowhere else.
@export_range(1, 20) var mask_layer: int = 9
## Clear the mask layer from the main camera so proxies stay invisible.
@export var exclude_mask_layer_from_main_camera: bool = true
## Mask resolution. (0, 0) = follow the main viewport size.
@export var mask_viewport_size: Vector2i = Vector2i.ZERO

var _mask_viewport: SubViewport
var _mask_camera: Camera3D
var _auto_camera: bool = false
var _follow_viewport_size: bool = true
## MeshInstance3D -> proxy MeshInstance3D
var _proxies: Dictionary = {}
## MeshInstance3D -> active spread Tween
var _tweens: Dictionary = {}


func _ready() -> void:
	if Engine.is_editor_hint():
		return
	_create_mask_viewport()
	_resolve_main_camera()
	_apply_main_camera_cull()
	refresh()


func _process(_delta: float) -> void:
	if _mask_camera == null:
		return
	if _auto_camera:
		_resolve_main_camera()
	if main_camera == null:
		return
	_sync_mask_camera()


## Rebuild proxies + material wiring from the current export lists.
## Safe to call again; already-registered meshes are left alone.
func refresh() -> void:
	_register_meshes()
	_wire_post_materials()


## Corrupt one mesh. One line, that is the whole API.
func corrupt(mesh: MeshInstance3D, strength: float = 1.0) -> void:
	if mesh == null:
		return
	strength = clampf(strength, 0.0, 1.0)
	if _proxies.has(mesh):
		set_strength(mesh, strength)
		return
	var proxy := MeshInstance3D.new()
	proxy.name = "CorruptionMaskProxy_%s" % mesh.name
	proxy.mesh = mesh.mesh
	proxy.layers = 1 << (mask_layer - 1)
	proxy.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	proxy.material_override = _make_mask_material(strength)
	mesh.add_child(proxy)
	_proxies[mesh] = proxy
	if _index_for(mesh) < 0:
		corrupted_meshes.append(get_path_to(mesh))
		corrupted_strengths.append(strength)


## Back to clean. Removes the proxy and the list entries.
func uncorrupt(mesh: MeshInstance3D) -> void:
	if mesh == null or not _proxies.has(mesh):
		return
	var proxy: MeshInstance3D = _proxies[mesh]
	_proxies.erase(mesh)
	if _tweens.has(mesh):
		(_tweens[mesh] as Tween).kill()
		_tweens.erase(mesh)
	proxy.queue_free()
	var idx := _index_for(mesh)
	if idx >= 0:
		corrupted_meshes.remove_at(idx)
		if idx < corrupted_strengths.size():
			corrupted_strengths.remove_at(idx)


## Set a building's corruption strength (0.0-1.0) right now.
func set_strength(mesh: MeshInstance3D, strength: float) -> void:
	if mesh == null or not _proxies.has(mesh):
		return
	strength = clampf(strength, 0.0, 1.0)
	var proxy: MeshInstance3D = _proxies[mesh]
	var mat := proxy.material_override as StandardMaterial3D
	if mat != null:
		mat.albedo_color = Color(strength, strength, strength, 1.0)
	var idx := _index_for(mesh)
	if idx >= 0 and idx < corrupted_strengths.size():
		corrupted_strengths[idx] = strength


## Current strength of a building (0.0 if it is not corrupted).
func get_strength(mesh: MeshInstance3D) -> float:
	if mesh == null:
		return 0.0
	var idx := _index_for(mesh)
	if idx >= 0 and idx < corrupted_strengths.size():
		return corrupted_strengths[idx]
	return 0.0


func is_corrupted(mesh: MeshInstance3D) -> bool:
	return mesh != null and _proxies.has(mesh)


## How many mask proxies are live (one per corrupted mesh).
func proxy_count() -> int:
	return _proxies.size()


## Grow (or shrink) a building's corruption over time. Corruption spreads.
func spread_to(mesh: MeshInstance3D, strength: float, seconds: float = 2.0) -> void:
	if mesh == null:
		return
	if not _proxies.has(mesh):
		corrupt(mesh, 0.0)
	if _tweens.has(mesh):
		(_tweens[mesh] as Tween).kill()
	var tw := create_tween()
	tw.tween_method(Callable(self, "set_strength").bind(mesh), get_strength(mesh), clampf(strength, 0.0, 1.0), maxf(seconds, 0.01))
	_tweens[mesh] = tw


func corrupt_all(strength: float = 1.0) -> void:
	for path in corrupted_meshes:
		var mesh := _resolve(path)
		if mesh != null:
			set_strength(mesh, strength)


func clear_all() -> void:
	for path in corrupted_meshes.duplicate():
		var mesh := _resolve(path)
		if mesh != null:
			uncorrupt(mesh)


## The mask texture. Hand it to any ASCII post material yourself if you
## are not using post_materials.
func get_mask_texture() -> Texture2D:
	if _mask_viewport == null:
		return null
	return _mask_viewport.get_texture()


func _create_mask_viewport() -> void:
	_mask_viewport = SubViewport.new()
	_mask_viewport.name = "CorruptionMaskViewport"
	_mask_viewport.transparent_bg = true
	_mask_viewport.render_target_update_mode = SubViewport.UPDATE_ALWAYS
	_mask_viewport.gui_disable_input = true
	_mask_viewport.physics_object_picking = false
	_mask_viewport.world_3d = get_viewport().world_3d
	_follow_viewport_size = mask_viewport_size == Vector2i.ZERO
	if _follow_viewport_size:
		_mask_viewport.size = get_viewport().get_visible_rect().size
		get_viewport().size_changed.connect(_on_main_viewport_resized)
	else:
		_mask_viewport.size = mask_viewport_size
	add_child(_mask_viewport)

	_mask_camera = Camera3D.new()
	_mask_camera.name = "CorruptionMaskCamera"
	_mask_camera.cull_mask = 1 << (mask_layer - 1)
	_mask_camera.current = true
	var env := Environment.new()
	env.background_mode = Environment.BG_COLOR
	env.background_color = Color.BLACK
	env.ambient_light_source = Environment.AMBIENT_SOURCE_DISABLED
	_mask_camera.environment = env
	_mask_viewport.add_child(_mask_camera)


func _on_main_viewport_resized() -> void:
	if _follow_viewport_size and _mask_viewport != null:
		_mask_viewport.size = get_viewport().get_visible_rect().size
	_update_screen_size()


func _resolve_main_camera() -> void:
	if main_camera != null:
		return
	main_camera = get_viewport().get_camera_3d()
	_auto_camera = main_camera != null


func _apply_main_camera_cull() -> void:
	if exclude_mask_layer_from_main_camera and main_camera != null:
		main_camera.cull_mask &= ~(1 << (mask_layer - 1))


func _sync_mask_camera() -> void:
	_mask_camera.global_transform = main_camera.global_transform
	_mask_camera.fov = main_camera.fov
	_mask_camera.near = main_camera.near
	_mask_camera.far = main_camera.far
	_mask_camera.projection = main_camera.projection
	_mask_camera.size = main_camera.size
	_mask_camera.keep_aspect = main_camera.keep_aspect


func _register_meshes() -> void:
	for i in corrupted_meshes.size():
		var mesh := _resolve(corrupted_meshes[i])
		if mesh == null:
			continue
		var strength := 1.0
		if i < corrupted_strengths.size():
			strength = corrupted_strengths[i]
		corrupt(mesh, strength)


func _wire_post_materials() -> void:
	var tex := get_mask_texture()
	for mat in post_materials:
		if mat == null:
			continue
		if tex != null:
			mat.set_shader_parameter("corruption_mask", tex)
		mat.set_shader_parameter("use_corruption_mask", true)
	_update_screen_size()


## The post shader has no screen-size built-in (canvas_item shaders have
## no SCREEN_PIXEL_SIZE in Godot 4.7), so the manager keeps the
## screen_size uniform in step with the real viewport.
func _update_screen_size() -> void:
	var size := get_viewport().get_visible_rect().size
	for mat in post_materials:
		if mat != null:
			mat.set_shader_parameter("screen_size", size)


func _resolve(path: NodePath) -> MeshInstance3D:
	if path.is_empty():
		return null
	return get_node_or_null(path) as MeshInstance3D


## Index of a mesh in the export lists, by resolving each stored path.
func _index_for(mesh: MeshInstance3D) -> int:
	if mesh == null:
		return -1
	for i in corrupted_meshes.size():
		if _resolve(corrupted_meshes[i]) == mesh:
			return i
	return -1


func _make_mask_material(strength: float) -> StandardMaterial3D:
	var mat := StandardMaterial3D.new()
	mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	mat.albedo_color = Color(strength, strength, strength, 1.0)
	return mat
