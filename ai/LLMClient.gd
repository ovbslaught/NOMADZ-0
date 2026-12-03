class_name LLMClient
extends Node

signal response_received(request_id: String, text: String)
signal request_failed(request_id: String, error: String)

@export var endpoint := "http://127.0.0.1:11434/api/chat"
@export var model := "qwen2.5:3b"
@export var timeout_seconds := 20.0

var _http: HTTPRequest
var _busy := false
var _active_request_id := ""

func _ready() -> void:
	_http = HTTPRequest.new()
	_http.name = "HTTPRequest"
	_http.timeout = timeout_seconds
	add_child(_http)
	_http.request_completed.connect(_on_request_completed)
	print("[LLM] READY endpoint=%s model=%s" % [endpoint, model])

func send_prompt(request_id: String, prompt: String) -> void:
	if _busy:
		request_failed.emit(request_id, "Transport busy; gateway serialization violated")
		return

	_busy = true
	_active_request_id = request_id

	var payload := {
		"model": model,
		"messages": [{"role": "user", "content": prompt}],
		"stream": false
	}

	var err := _http.request(endpoint,
		PackedStringArray(["Content-Type: application/json"]),
		HTTPClient.METHOD_POST,
		JSON.stringify(payload))

	if err != OK:
		_busy = false
		_active_request_id = ""
		request_failed.emit(request_id, "HTTPRequest.request failed: %s" % err)

func _on_request_completed(result: int, response_code: int,
	_headers: PackedStringArray, body: PackedByteArray) -> void:
	var request_id := _active_request_id
	_busy = false
	_active_request_id = ""

	var raw := body.get_string_from_utf8()

	if result != HTTPRequest.RESULT_SUCCESS:
		request_failed.emit(request_id, "Network failure result=%d body=%s" % [result, raw])
		return

	if response_code < 200 or response_code >= 300:
		request_failed.emit(request_id, "HTTP %d: %s" % [response_code, raw])
		return

	var parsed = JSON.parse_string(raw)
	if parsed == null or typeof(parsed) != TYPE_DICTIONARY:
		request_failed.emit(request_id, "Invalid JSON response")
		return

	var message = parsed.get("message")
	if typeof(message) != TYPE_DICTIONARY:
		request_failed.emit(request_id, "Missing JSON message object")
		return

	var content := str(message.get("content", "")).strip_edges()
	if content.is_empty():
		request_failed.emit(request_id, "Empty JSON message.content")
		return

	print("[LLM] RESPONSE %s: %s" % [request_id, content])
	response_received.emit(request_id, content)
