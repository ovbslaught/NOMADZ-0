# duplicate global class disabled 2026-12-10 (canonical file keeps it): class_name ChatConsole
extends CanvasLayer
## SolOS v1 — in-world chat console. Type to talk to the local brain (Ollama).
## No Ollama running? It falls back to canned lines so the world never feels dead.
## Voice (STT/TTS) is a v2 sidecar — this is the text path.

@export var ollama_url: String = "http://localhost:11434"
@export var ollama_model: String = "llama3.2:1b"

var _log: RichTextLabel
var _input: LineEdit
var _http: HTTPRequest

func _ready() -> void:
	layer = 10
	var panel := PanelContainer.new()
	panel.set_anchors_preset(Control.PRESET_BOTTOM_WIDE)
	panel.custom_minimum_size = Vector2(0, 140)
	var vb := VBoxContainer.new()
	panel.add_child(vb)
	_log = RichTextLabel.new()
	_log.custom_minimum_size = Vector2(0, 100)
	_log.bbcode_enabled = true
	_log.scroll_following = true
	vb.add_child(_log)
	_input = LineEdit.new()
	_input.placeholder_text = "talk to the world… (Enter)"
	_input.text_submitted.connect(_on_submit)
	vb.add_child(_input)
	add_child(panel)
	_http = HTTPRequest.new()
	add_child(_http)
	_http.request_completed.connect(_on_reply)
	say("SPIFF", "Console live. The desert hears you.")

func say(who: String, text: String) -> void:
	_log.append_text("[b]%s:[/b] %s\n" % [who, text])

func _on_submit(text: String) -> void:
	if text.strip_edges().is_empty():
		return
	_input.clear()
	say("SOL", text)
	_ask_brain(text)

func _ask_brain(prompt: String) -> void:
	var body := JSON.stringify({
		"model": ollama_model,
		"prompt": "You are SPIFF, a rugged space commander in a desert world. Reply in one short spoken sentence. Sol says: " + prompt,
		"stream": false,
	})
	var err := _http.request(ollama_url + "/api/generate", ["Content-Type: application/json"], HTTPClient.METHOD_POST, body)
	if err != OK:
		_fallback(prompt)

func _on_reply(_result: int, code: int, _headers: PackedStringArray, body: PackedByteArray) -> void:
	if code != 200:
		_fallback("")
		return
	var data: Variant = JSON.parse_string(body.get_string_from_utf8())
	if data and data.has("response"):
		say("SPIFF", str(data["response"]).strip_edges())
	else:
		_fallback("")

func _fallback(_prompt: String) -> void:
	var lines := [
		"No brain link right now — running on instinct.",
		"Start Ollama and I'll get a lot more talkative.",
		"Copy that. The sun's still up, we're fine.",
	]
	say("SPIFF", lines[randi() % lines.size()])
