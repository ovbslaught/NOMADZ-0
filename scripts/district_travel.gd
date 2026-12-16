extends Node3D
## District portals + return-to-menu (2026-12-10). Runtime only, one node
## per scene, keyed by scene root name. Norfolk is the hub: rings to Ocean
## View and Naval Base, each district has a ring back. Touch a ring =
## change_scene (districts are separate DEM tiles, not stitched geometry).
## Districts shipped with no player, so if none exists this spawns the
## canon PlayerController3D + coat-guy skin at the scene's Spawn marker.
## M = back to entry menu anywhere this node lives (Esc already toggles
## mouse capture, Start/Plus is the hoverboard, so neither is reused).
## Rings sit 20-30 m from spawn so arrival never chain-triggers.

const MENU := "res://entry.tscn"
const COAT := "res://assets/bk_assets/models/cyberpunk-rigged-character/cyberpunk-rigged-character_gltf_godot.glb"
# root name -> [label, scene, ring position, colour]
const PORTALS := {
	"NorfolkGraybox": [
		["OCEAN VIEW", "res://ocean_view.tscn", Vector3(-28, 20, -300), Color(0.1, 0.85, 1.0)],
		["NAVAL BASE", "res://naval_base.tscn", Vector3(0, 20, -272), Color(1.0, 0.55, 0.15)],
	],
	"OceanView": [
		["NORFOLK", "res://norfolk_graybox.tscn", Vector3(-414, 21, -388), Color(1.0, 0.4, 0.7)],
	],
	"NavalBase": [
		["NORFOLK", "res://norfolk_graybox.tscn", Vector3(-2531, 17, 488), Color(1.0, 0.4, 0.7)],
	],
}

func _ready() -> void:
	if Engine.is_editor_hint():
		return
	var root := get_tree().current_scene
	if root == null:
		return
	if root.get_node_or_null("Player") == null:
		_spawn_player(root)
	for p in PORTALS.get(root.name, []):
		_make_ring(p[0], p[1], p[2], p[3])
	_hint()

func _unhandled_input(event: InputEvent) -> void:
	if event is InputEventKey and event.pressed and not event.echo \
			and (event as InputEventKey).physical_keycode == KEY_M:
		Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
		get_tree().change_scene_to_file(MENU)

func _make_ring(label: String, scene: String, pos: Vector3, col: Color) -> void:
	if not ResourceLoader.exists(scene):
		return
	var area := Area3D.new()
	area.name = "Portal_" + label.replace(" ", "_")
	area.position = pos
	var cs := CollisionShape3D.new()
	var sphere := SphereShape3D.new()
	sphere.radius = 3.5
	cs.shape = sphere
	area.add_child(cs)
	var mi := MeshInstance3D.new()
	var torus := TorusMesh.new()
	torus.inner_radius = 2.82
	torus.outer_radius = 3.0
	torus.rings = 32
	torus.ring_segments = 8
	mi.mesh = torus
	var m := StandardMaterial3D.new()
	m.albedo_color = col
	m.emission_enabled = true
	m.emission = col
	m.emission_energy_multiplier = 2.0
	m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	mi.material_override = m
	area.add_child(mi)
	var l := Label3D.new()
	l.text = label
	l.position = Vector3(0, 4.2, 0)
	l.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	l.font_size = 128
	l.pixel_size = 0.02
	l.modulate = col
	l.outline_size = 16
	area.add_child(l)
	area.body_entered.connect(_on_portal.bind(scene))
	add_child(area)

func _on_portal(body: Node3D, scene: String) -> void:
	if body is CharacterBody3D and body.name == "Player":
		get_tree().change_scene_to_file.call_deferred(scene)

func _spawn_player(root: Node) -> void:
	var marker := root.get_node_or_null("Spawn") as Node3D
	var player := CharacterBody3D.new()
	player.name = "Player"
	player.set_script(load("res://scripts/player_controller.gd"))
	player.position = (marker.position if marker else Vector3(0, 25, 0)) + Vector3(0, 2, 0)
	var cs := CollisionShape3D.new()
	cs.name = "Collision"
	var cap := CapsuleShape3D.new()
	cap.radius = 0.35
	cap.height = 1.8
	cs.shape = cap
	player.add_child(cs)
	var model := Node3D.new()
	model.name = "Model"
	player.add_child(model)
	if ResourceLoader.exists(COAT):
		var skin: Node3D = (load(COAT) as PackedScene).instantiate()
		skin.name = "CyberpunkSkin"
		skin.position = Vector3(0, -0.9, 0)
		model.add_child(skin)
	var pivot := Node3D.new()
	pivot.name = "CameraPivot"
	pivot.position = Vector3(0, 0.7, 0)
	pivot.rotation.x = -0.18
	player.add_child(pivot)
	var arm := SpringArm3D.new()
	arm.name = "SpringArm3D"
	arm.spring_length = 6.0
	arm.margin = 0.3
	pivot.add_child(arm)
	var cam := Camera3D.new()
	cam.name = "Camera3D"
	cam.far = 8000.0
	arm.add_child(cam)
	root.add_child.call_deferred(player)
	cam.current = true
	print("DistrictTravel: player spawned at ", player.position)

func _hint() -> void:
	var layer := CanvasLayer.new()
	layer.layer = 5
	add_child(layer)
	var l := Label.new()
	l.text = "[M = menu]"
	l.set_anchors_preset(Control.PRESET_BOTTOM_LEFT)
	l.offset_left = 16
	l.offset_top = -40
	l.add_theme_font_size_override("font_size", 18)
	l.add_theme_color_override("font_color", Color(0.75, 0.85, 1.0))
	l.add_theme_color_override("font_shadow_color", Color(0, 0, 0, 0.95))
	layer.add_child(l)
