extends CanvasLayer
## Visible work proof (original, 2026-12-10). F9 or L toggles a dark,
## high-contrast panel: scene / FPS / RAM, the tail of res://BLACK-BOX.log
## and res://WORKLOG.md, and an Ollama status line.
## Network rule: Ollama is checked ON DEMAND only, once per panel open,
## with a 2 s timeout. Nothing polls, nothing blocks a frame.
## Captions-friendly: large text, plain words, no audio-only information.
@export var start_visible: bool = false
@export var ollama_tags_url: String = "http://127.0.0.1:11434/api/tags"
@export var lines_per_file: int = 6

var _panel: PanelContainer
var _label: Label
var _hint: Label
var _http: HTTPRequest
var _ollama := "Ollama: not checked yet (open this panel to check)"
var _t := 0.0

func _ready() -> void:
	if Engine.is_editor_hint():
		return
	layer = 90
	_hint = Label.new()
	_hint.text = "F9 / L  WORKLOG"
	_hint.position = Vector2(16, 40)
	_hint.add_theme_font_size_override("font_size", 18)
	_hint.add_theme_color_override("font_color", Color(0.65, 0.95, 1.0))
	_hint.add_theme_color_override("font_shadow_color", Color(0, 0, 0, 0.95))
	_hint.add_theme_constant_override("shadow_offset_x", 2)
	_hint.add_theme_constant_override("shadow_offset_y", 2)
	add_child(_hint)

	_panel = PanelContainer.new()
	_panel.anchor_left = 0.03
	_panel.anchor_top = 0.08
	_panel.anchor_right = 0.97
	_panel.anchor_bottom = 0.94
	var box := StyleBoxFlat.new()
	box.bg_color = Color(0.02, 0.02, 0.06, 0.94)
	box.border_color = Color(0.35, 0.9, 1.0)
	box.set_border_width_all(2)
	box.set_corner_radius_all(8)
	box.set_content_margin_all(20)
	_panel.add_theme_stylebox_override("panel", box)
	_label = Label.new()
	_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_label.vertical_alignment = VERTICAL_ALIGNMENT_TOP
	_label.add_theme_font_size_override("font_size", 20)
	_label.add_theme_color_override("font_color", Color(0.94, 0.97, 1.0))
	_panel.add_child(_label)
	_panel.visible = false
	add_child(_panel)

	_http = HTTPRequest.new()
	_http.timeout = 2.0
	add_child(_http)
	_http.request_completed.connect(_on_ollama_tags)
	if start_visible:
		_open()

func _unhandled_input(event: InputEvent) -> void:
	if event is InputEventKey:
		var k := event as InputEventKey
		if k.pressed and not k.echo and (k.keycode == KEY_F9 or k.physical_keycode == KEY_L):
			if _panel.visible:
				_panel.visible = false
			else:
				_open()
			get_viewport().set_input_as_handled()

func _process(delta: float) -> void:
	if _panel == null or not _panel.visible:
		return
	_t += delta
	if _t >= 1.0:
		_t = 0.0
		_refresh()

func _open() -> void:
	_panel.visible = true
	_refresh()
	# On demand only: one small local request, hard timeout above.
	if _http.get_http_client_status() == HTTPClient.STATUS_DISCONNECTED:
		_ollama = "Ollama: checking 127.0.0.1:11434 ..."
		_refresh()
		_http.request(ollama_tags_url)

func _on_ollama_tags(result: int, code: int, _h: PackedStringArray, body: PackedByteArray) -> void:
	if result != HTTPRequest.RESULT_SUCCESS or code != 200:
		_ollama = "Ollama: NOT answering (result %d, HTTP %d)" % [result, code]
		_refresh()
		return
	var names: Array[String] = []
	var data: Variant = JSON.parse_string(body.get_string_from_utf8())
	if data is Dictionary:
		for m: Variant in (data as Dictionary).get("models", []):
			if m is Dictionary:
				names.append(str((m as Dictionary).get("name", "?")))
	_ollama = "Ollama: UP, HTTP 200, models: " + (", ".join(names) if not names.is_empty() else "none listed")
	_refresh()

func _tail(path: String, count: int) -> String:
	if not FileAccess.file_exists(path):
		return "(missing: %s)" % path
	var f := FileAccess.open(path, FileAccess.READ)
	if f == null:
		return "(unreadable: %s)" % path
	var kept: Array[String] = []
	for line: String in f.get_as_text().split("\n"):
		var s := line.strip_edges()
		if s != "":
			kept.append(s.left(220) + (" ..." if s.length() > 220 else ""))
	var start := maxi(0, kept.size() - count)
	return "\n".join(kept.slice(start))

func _refresh() -> void:
	if _label == null:
		return
	var scene := get_tree().current_scene
	var scene_name: String = str(scene.name) if scene else "(no current scene)"
	var ram_mb := float(OS.get_static_memory_usage()) / 1048576.0
	_label.text = "NOMADZ WORKLOG   [F9 / L closes]\n" \
		+ "Scene: %s    FPS: %d    Game RAM: %.0f MB\n" % [scene_name, Engine.get_frames_per_second(), ram_mb] \
		+ _ollama + "\n\n-- BLACK-BOX.log (last %d) --\n" % lines_per_file \
		+ _tail("res://BLACK-BOX.log", lines_per_file) \
		+ "\n\n-- WORKLOG.md (last %d) --\n" % lines_per_file \
		+ _tail("res://WORKLOG.md", lines_per_file)
