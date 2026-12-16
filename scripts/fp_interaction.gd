extends Node3D
## Tight own first-person interaction (Cogito is on disk but disabled;
## enabling it adds 6 autoloads, so this uses none of it).
## Works in FP (V / R3, camera_mode.gd) and third person: a camera
## RayCast3D finds NOMADZ NPCs (layer 2), portal Area3Ds, and anything
## in group "interactable". L / T (F is fly, Y is crouch, E is dash) shows a caption. Terrain and
## city never prompt. Captions are text, always (deaf-friendly).
@export var reach: float = 6.0

var _ray: RayCast3D
var _prompt: Label
var _caption: Label
var _caption_t := 0.0
var _target: Object

func _ready() -> void:
	if Engine.is_editor_hint():
		return
	if not InputMap.has_action("interact"):
		InputMap.add_action("interact")
		var k := InputEventKey.new()
		k.physical_keycode = KEY_T
		InputMap.action_add_event("interact", k)
		var b := InputEventJoypadButton.new()
		b.button_index = JOY_BUTTON_LEFT_SHOULDER
		InputMap.action_add_event("interact", b)
	var cam := get_node_or_null("../CameraPivot/SpringArm3D/Camera3D") as Camera3D
	if cam == null:
		return
	_ray = RayCast3D.new()
	_ray.name = "InteractRay"
	_ray.target_position = Vector3(0, 0, -reach - 6.0) # + spring arm in TP
	_ray.collision_mask = 3
	_ray.collide_with_areas = true
	_ray.collide_with_bodies = true
	_ray.exclude_parent = true
	cam.add_child(_ray)
	_ray.add_exception(get_parent() as CollisionObject3D)
	var layer := CanvasLayer.new()
	layer.layer = 5
	add_child(layer)
	_prompt = _make_label(layer, 24, 0.58)
	_caption = _make_label(layer, 26, 0.86)

func _make_label(layer: CanvasLayer, size: int, y: float) -> Label:
	var l := Label.new()
	l.set_anchors_preset(Control.PRESET_CENTER_BOTTOM)
	l.anchor_top = y
	l.anchor_bottom = y
	l.offset_left = -500
	l.offset_right = 500
	l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	l.add_theme_font_size_override("font_size", size)
	l.add_theme_color_override("font_color", Color(1.0, 0.92, 0.8))
	l.add_theme_color_override("font_shadow_color", Color(0, 0, 0, 0.95))
	l.add_theme_constant_override("shadow_offset_x", 2)
	l.add_theme_constant_override("shadow_offset_y", 2)
	layer.add_child(l)
	return l

func _describe(o: Object) -> String:
	if o == null:
		return ""
	var n := o as Node
	if n == null:
		return ""
	if n.get_parent() and n.get_parent().name == "NomadzNPCs":
		var s := String(n.current_state()) if n.has_method("current_state") else ""
		return "%s  [%s]" % [n.name, s]
	if n is Area3D:
		return "Portal: %s" % n.name
	if n.is_in_group("interactable"):
		return String(n.get_meta("interact_label", n.name))
	return ""

func _process(delta: float) -> void:
	if _ray == null:
		return
	_target = _ray.get_collider() if _ray.is_colliding() else null
	var text := _describe(_target)
	if text == "":
		_target = null
	_prompt.text = ("[L]  " + text) if text != "" else ""
	if _caption_t > 0.0:
		_caption_t -= delta
		if _caption_t <= 0.0:
			_caption.text = ""
	if _target != null and Input.is_action_just_pressed("interact"):
		_caption.text = "[%s]" % text
		_caption_t = 4.0
		if (_target as Node).has_method("interact"):
			(_target as Node).interact()
