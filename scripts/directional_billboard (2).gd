# duplicate global class disabled 2026-12-10 (canonical file keeps it): class_name DirectionalBillboard
extends AnimatedSprite3D
## SolOS 8-direction billboard — the 2.5D workhorse.
## Picks the sprite row matching the camera's yaw relative to the character's
## facing, every frame. SpriteFrames must hold animations named "<base>_0"
## through "<base>_7": 0 = front (facing camera), then clockwise
## (1 = front-right, 2 = right, 3 = back-right, 4 = back, 5 = back-left,
## 6 = left, 7 = front-left). Works for any base: idle, walk, run, use.
## No frames yet? It stays invisible and the capsule placeholder shows.

@export var base_animation: StringName = &"idle"
@export var body_path: NodePath

var _body: Node3D

func _ready() -> void:
	billboard = BaseMaterial3D.BILLBOARD_ENABLED
	_body = get_node_or_null(body_path) as Node3D
	if _body == null:
		_body = get_parent() as Node3D

static func direction_index(relative_yaw: float) -> int:
	return posmod(int(floor((relative_yaw + PI / 8.0) / (PI / 4.0))), 8)

func set_base_animation(base: StringName) -> void:
	base_animation = base

func set_sprite_sheet(tex: Texture2D, hframes: int, vframes: int, bases: Array[StringName] = [&"idle"]) -> void:
	## Slice a sheet laid out as: one row per direction (8 rows),
	## columns = frames. Builds "<base>_<dir>" animations.
	var sf := SpriteFrames.new()
	var fw := int(tex.get_width() / hframes)
	var fh := int(tex.get_height() / vframes)
	for b in bases:
		for dir in 8:
			var anim := StringName("%s_%d" % [b, dir])
			sf.add_animation(anim)
			sf.set_animation_speed(anim, 8.0)
			sf.set_animation_loop(anim, true)
			for f in hframes:
				var atlas := AtlasTexture.new()
				atlas.atlas = tex
				atlas.region = Rect2(f * fw, dir * fh, fw, fh)
				sf.add_frame(anim, atlas)
	sprite_frames = sf
	visible = true

func _process(_delta: float) -> void:
	var cam := get_viewport().get_camera_3d()
	if cam == null or sprite_frames == null:
		return
	var to_cam := cam.global_position - global_position
	to_cam.y = 0.0
	if to_cam.length() < 0.01:
		return
	var cam_yaw := atan2(-to_cam.x, -to_cam.z)
	var face_yaw := _body.global_rotation.y if _body else global_rotation.y
	var rel := wrapf(cam_yaw - face_yaw, -PI, PI)
	var anim := StringName("%s_%d" % [base_animation, direction_index(rel)])
	if sprite_frames.has_animation(anim) and animation != anim:
		play(anim)
