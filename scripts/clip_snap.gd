extends Node3D
# CLIP SNAP (light slice) — hyperreal clip plays full-screen, then HARD-cuts
# back to live 3D terrain at a matched camera transform (the snap is the
# gag: real Norfolk -> fever-dream Norfolk, same framing).
# Reality, verified 2026-12-10: addons/godot-vlc IS in the project
# (GDExtension, compat 4.3, win/linux/android libs, classes VLCMedia /
# VLCMediaPlayer) — but its GDScript API is not documented on disk, so this
# slice does not invent calls to it. It detects VLC and emits vlc_clip_requested
# for non-.ogv files; native Godot VideoStreamPlayer (Theora .ogv only)
# plays today. No clip is bundled; clip_path empty = inert.
signal clip_finished
signal vlc_clip_requested(path: String)

@export var clip_path: String = "" ## Brett's own .ogv (or any file once VLC API is wired)
@export var snap_camera_path: NodePath
@export var snap_transform := Transform3D.IDENTITY
@export var use_snap_transform := false
@export var skip_action_key: Key = KEY_ESCAPE

var _layer: CanvasLayer
var _player: VideoStreamPlayer
var _playing := false

static func vlc_present() -> bool:
	return ClassDB.class_exists("VLCMediaPlayer")

func play_clip(path: String = "") -> bool:
	var p := path if not path.is_empty() else clip_path
	if p.is_empty() or not (FileAccess.file_exists(p) or ResourceLoader.exists(p)):
		push_warning("clip_snap: no clip at '" + p + "'")
		return false
	if not p.get_extension().to_lower() in ["ogv", "ogg"]:
		if vlc_present():
			vlc_clip_requested.emit(p) # wire VLCMediaPlayer here after API check
			return false
		push_warning("clip_snap: native player is Theora .ogv only; convert or use VLC")
		return false
	_ensure_player()
	var stream := VideoStreamTheora.new()
	stream.file = p
	_player.stream = stream
	_layer.visible = true
	_playing = true
	_player.play()
	return true

func _ensure_player() -> void:
	if is_instance_valid(_player):
		return
	_layer = CanvasLayer.new()
	_layer.layer = 90
	add_child(_layer)
	_player = VideoStreamPlayer.new()
	_player.set_anchors_preset(Control.PRESET_FULL_RECT)
	_player.expand = true
	_player.finished.connect(_snap_back)
	_layer.add_child(_player)

func _unhandled_input(event: InputEvent) -> void:
	if _playing and event is InputEventKey and event.pressed \
			and (event as InputEventKey).keycode == skip_action_key:
		_snap_back()

func _snap_back() -> void:
	if not _playing:
		return
	_playing = false
	_player.stop()
	_layer.visible = false # hard cut, no fade: terrain is just THERE
	if use_snap_transform:
		var cam := get_node_or_null(snap_camera_path) as Node3D
		if cam:
			cam.global_transform = snap_transform
	clip_finished.emit()
