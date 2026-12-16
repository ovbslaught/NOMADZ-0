extends Node
## LLMClient — lean Ollama client. One HTTPRequest child, clean text out.
## NPCs never call this directly; they go through the Sentinel AI manager.

signal response_received(text: String)
signal request_failed(error: String)

@export var endpoint: String = "http://192.168.1.57:11434"
@export var model: String = "qwen3.5:4b"

var _http: HTTPRequest


func _ready() -> void:
	_http = HTTPRequest.new()
	add_child(_http)
	_http.request_completed.connect(_on_request_completed)
	response_received.connect(func(text: String) -> void: print(text))
	request_failed.connect(func(error: String) -> void: printerr("LLMClient: ", error))


## One-shot proof: call this and watch the output panel for NOMADZ ONLINE.
func run_test() -> void:
	ask("Reply with exactly: NOMADZ ONLINE")


func ask(prompt: String) -> void:
	var body := JSON.stringify({
		"model": model,
		"prompt": prompt,
		"stream": false,
	})
	var headers := PackedStringArray(["Content-Type: application/json"])
	var err := _http.request(endpoint + "/api/generate", headers, HTTPClient.METHOD_POST, body)
	if err != OK:
		request_failed.emit("request failed to start: %s" % err)


func _on_request_completed(result: int, response_code: int, _headers: PackedStringArray, body: PackedByteArray) -> void:
	if result != HTTPRequest.RESULT_SUCCESS or response_code != 200:
		request_failed.emit("HTTP result %d, code %d" % [result, response_code])
		return
	var parsed: Variant = JSON.parse_string(body.get_string_from_utf8())
	if typeof(parsed) != TYPE_DICTIONARY:
		request_failed.emit("unparseable response")
		return
	response_received.emit(str(parsed.get("response", "")).strip_edges())
