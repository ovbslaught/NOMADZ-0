@tool
extends EditorPlugin
## VULTURE:AI In-Editor Ollama Dock (Godot 4.8).
## Talks directly to local Ollama (http://127.0.0.1:11434) or a remote Colab/Kaggle GPU endpoint
## so Brett always has an in-engine GDScript & Shader generator fallback inside Godot Editor.

var _dock: VBoxContainer
var _http_tags: HTTPRequest
var _http_gen: HTTPRequest
var _endpoint: LineEdit
var _model_opt: OptionButton
var _prompt: TextEdit
var _output: TextEdit
var _save_path: LineEdit
var _status: Label
var _models: PackedStringArray = PackedStringArray()

func _enter_tree() -> void:
	_dock = VBoxContainer.new()
	_dock.name = "VULTURE:AI"
	_dock.custom_minimum_size = Vector2(280, 320)

	var title := Label.new()
	title.text = "VULTURE:AI — OLLAMA BUILDER"
	_dock.add_child(title)

	_status = Label.new()
	_status.text = "Ollama: checking..."
	_dock.add_child(_status)

	var top := HBoxContainer.new()
	_dock.add_child(top)
	_endpoint = LineEdit.new()
	_endpoint.text = "http://127.0.0.1:11434"
	_endpoint.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	top.add_child(_endpoint)
	var ping_btn := Button.new()
	ping_btn.text = "Ping"
	ping_btn.pressed.connect(_ping)
	top.add_child(ping_btn)

	_model_opt = OptionButton.new()
	_dock.add_child(_model_opt)

	_prompt = TextEdit.new()
	_prompt.placeholder_text = "Describe a Godot 4.8 GDScript, shader, or VULTURE system..."
	_prompt.custom_minimum_size = Vector2(0, 84)
	_dock.add_child(_prompt)

	var act_row := HBoxContainer.new()
	_dock.add_child(act_row)
	var gen_gd := Button.new()
	gen_gd.text = "Gen GDScript"
	gen_gd.pressed.connect(func(): _generate("gdscript"))
	act_row.add_child(gen_gd)
	var gen_sh := Button.new()
	gen_sh.text = "Gen Shader"
	gen_sh.pressed.connect(func(): _generate("shader"))
	act_row.add_child(gen_sh)

	_output = TextEdit.new()
	_output.custom_minimum_size = Vector2(0, 150)
	_output.size_flags_vertical = Control.SIZE_EXPAND_FILL
	_dock.add_child(_output)

	var save_row := HBoxContainer.new()
	_dock.add_child(save_row)
	_save_path = LineEdit.new()
	_save_path.text = "res://scripts/vulture_logic/vulture_generated.gd"
	_save_path.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	save_row.add_child(_save_path)
	var save_btn := Button.new()
	save_btn.text = "Save"
	save_btn.pressed.connect(_save_output)
	save_row.add_child(save_btn)

	_http_tags = HTTPRequest.new()
	_http_tags.timeout = 5.0
	_http_tags.request_completed.connect(_on_tags)
	_dock.add_child(_http_tags)

	_http_gen = HTTPRequest.new()
	_http_gen.timeout = 60.0
	_http_gen.request_completed.connect(_on_gen)
	_dock.add_child(_http_gen)

	add_control_to_dock(DOCK_SLOT_RIGHT_UL, _dock)
	_ping()

func _exit_tree() -> void:
	if _dock != null:
		remove_control_from_docks(_dock)
		_dock.queue_free()
		_dock = null

func _ping() -> void:
	if _http_tags == null:
		return
	_http_tags.cancel_request()
	_http_tags.request(_endpoint.text.strip_edges().rstrip("/") + "/api/tags")

func _on_tags(result: int, code: int, _h: PackedStringArray, body: PackedByteArray) -> void:
	if result != HTTPRequest.RESULT_SUCCESS or code != 200:
		_status.text = "Ollama offline (%d)" % code
		return
	var d = JSON.parse_string(body.get_string_from_utf8())
	_models.clear()
	_model_opt.clear()
	if d is Dictionary and d.get("models") is Array:
		for m in (d["models"] as Array):
			if m is Dictionary and m.has("name"):
				var nm := String(m["name"])
				_models.append(nm)
				_model_opt.add_item(nm)
	_status.text = "Ollama LIVE (%d models)" % _models.size()

func _generate(kind: String) -> void:
	if _models.is_empty():
		_status.text = "No Ollama models loaded — click Ping."
		return
	var mdl := _models[clampi(_model_opt.selected, 0, _models.size() - 1)]
	var sys := "Output ONLY clean Godot 4.8 %s code with zero markdown fences or explanations." % ("GDScript" if kind == "gdscript" else "gdshader")
	var payload := {
		"model": mdl,
		"prompt": sys + "\n\nRequest:\n" + _prompt.text,
		"stream": false,
		"options": {"temperature": 0.25},
	}
	_status.text = "Generating (%s)..." % mdl
	var hdr := PackedStringArray(["Content-Type: application/json"])
	_http_gen.request(_endpoint.text.strip_edges().rstrip("/") + "/api/generate", hdr, HTTPClient.METHOD_POST, JSON.stringify(payload))

func _on_gen(result: int, code: int, _h: PackedStringArray, body: PackedByteArray) -> void:
	if result != HTTPRequest.RESULT_SUCCESS or code != 200:
		_status.text = "Gen error (%d)" % code
		return
	var d = JSON.parse_string(body.get_string_from_utf8())
	if d is Dictionary:
		_output.text = String(d.get("response", "")).strip_edges()
		_status.text = "Generated OK."

func _save_output() -> void:
	var rp := _save_path.text.strip_edges()
	if not rp.begins_with("res://") or _output.text.strip_edges().is_empty():
		_status.text = "Set res:// path & generate first."
		return
	var f := FileAccess.open(rp, FileAccess.WRITE)
	if f == null:
		_status.text = "Write failed: " + rp
		return
	f.store_string(_output.text)
	f.close()
	get_editor_interface().get_resource_filesystem().scan()
	_status.text = "Saved -> " + rp
