extends AudioStreamPlayer
## "The World Fell Silent" — haunting drone signal bed, story canon
## (Brett, 2026-12-10; see WORLD-FELL-SILENT.md). FLAC masters stay in
## the project root; Godot plays the Ogg Vorbis copy only. Until that
## copy exists this node is silent and prints one line, never errors.
@export var ogg_path: String = "res://audio/music/the_world_fell_silent_loop.ogg"
@export var bed_volume_db: float = -12.0

func _ready() -> void:
	if Engine.is_editor_hint():
		return
	volume_db = bed_volume_db
	if not ResourceLoader.exists(ogg_path):
		print("WorldFellSilent: no Ogg copy yet at ", ogg_path, " (FLAC master kept)")
		return
	var s := load(ogg_path)
	if s is AudioStreamOggVorbis:
		(s as AudioStreamOggVorbis).loop = true
	stream = s
	play()
	var layer := CanvasLayer.new()
	layer.layer = 6
	add_child(layer)
	var l := Label.new()
	l.text = "[haunting drone signal: The World Fell Silent]"
	l.set_anchors_preset(Control.PRESET_CENTER_BOTTOM)
	l.offset_left = -500
	l.offset_right = 500
	l.offset_top = -90
	l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	l.add_theme_font_size_override("font_size", 24)
	l.add_theme_color_override("font_color", Color(0.8, 0.9, 1.0))
	l.add_theme_color_override("font_shadow_color", Color(0, 0, 0, 0.95))
	layer.add_child(l)
	get_tree().create_timer(6.0).timeout.connect(layer.queue_free)
