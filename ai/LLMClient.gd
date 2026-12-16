class_name NomadzLLMClient
extends Node

## NOMADZ LLM transport sentinel.
## This node owns HTTP transport and JSON parsing.
## It does not execute model-requested game actions.

signal response_received(request_id: String, text: String)
signal request_failed(request_id: String, error: String)

@export var endpoint: String = "http://127.0.0.1:11434/api/chat"
@export var model: String = "qwen2.5:3b"
@export var timeout_seconds: float = 20.0

@onready var http: HTTPRequest = $HTTPRequest

var _request_counter: int = 0
var _active_request_id: String = ""
## Fallback lanes, tried in order on any failure: [{"endpoint":..,"model":..}]
## NOMADZ chain: S23 LAN -> PC localhost qwen3:0.6b -> offline message.
## Cloud/API is NOT auto-burned here; GDLLM dock is the manual last resort.
var fallbacks: Array = []
var _lane: int = 0
var _last_prompt: String = ""
var _primary_endpoint: String = ""
var _primary_model: String = ""


func _ready() -> void:
	if http == null:
		push_error("[LLM] SENTINEL: missing child node 'HTTPRequest'")
		return

	http.timeout = timeout_seconds

	if not http.request_completed.is_connected(_on_request_completed):
		http.request_completed.connect(_on_request_completed)

	print("[LLM] READY endpoint=%s model=%s" % [endpoint, model])


func send_prompt(prompt: String, is_fallback: bool = false) -> String:
	if not is_fallback:
		_lane = 0
		if _primary_endpoint.is_empty():
			_primary_endpoint = endpoint
			_primary_model = model
		endpoint = _primary_endpoint
		model = _primary_model
	_last_prompt = prompt
	if http == null:
		request_failed.emit("", "HTTPRequest child is missing")
		return ""

	if http.get_http_client_status() != HTTPClient.STATUS_DISCONNECTED:
		var busy_id := _active_request_id
		request_failed.emit(busy_id, "HTTPRequest is already active")
		return ""

	_request_counter += 1
	_active_request_id = "ai-%06d" % _request_counter

	var request_id := _active_request_id

	var payload := {
		"model": model,
		"messages": [
			{
				"role": "user",
				"content": prompt
			}
		],
		"stream": false
	}

	var body := JSON.stringify(payload)

	print("[LLM] SEND %s" % request_id)
	print("[LLM] POST %s" % endpoint)
	print("[LLM] model=%s" % model)

	var err := http.request(
		endpoint,
		PackedStringArray(["Content-Type: application/json"]),
		HTTPClient.METHOD_POST,
		body
	)

	print("[LLM] request() -> %s" % err)

	if err != OK:
		request_failed.emit(
			request_id,
			"HTTPRequest.request failed: %s" % err
		)

	return request_id


func _on_request_completed(
	result: int,
	response_code: int,
	headers: PackedStringArray,
	body: PackedByteArray
) -> void:
	var request_id := _active_request_id
	_active_request_id = ""

	var raw := body.get_string_from_utf8()

	print(
		"[LLM] COMPLETE %s result=%d http=%d"
		% [request_id, result, response_code]
	)

	if result != HTTPRequest.RESULT_SUCCESS:
		_fail(
			request_id,
			"Network failure result=%d body=%s"
			% [result, raw]
		)
		return

	if response_code < 200 or response_code >= 300:
		_fail(
			request_id,
			"HTTP %d: %s"
			% [response_code, raw]
		)
		return

	print("[LLM] BODY %s" % raw)

	var parsed = JSON.parse_string(raw)

	if parsed == null or typeof(parsed) != TYPE_DICTIONARY:
		_fail(
			request_id,
			"Invalid JSON response"
		)
		return

	var message = parsed.get("message", null)

	if message == null or typeof(message) != TYPE_DICTIONARY:
		_fail(
			request_id,
			"JSON response has no message object"
		)
		return

	var content := str(message.get("content", "")).strip_edges()

	if content.is_empty():
		_fail(
			request_id,
			"JSON message.content is empty"
		)
		return

	print("[LLM] RESPONSE %s: %s" % [request_id, content])

	response_received.emit(request_id, content)

func _fail(request_id: String, error: String) -> void:
	if _lane < fallbacks.size():
		var cfg: Dictionary = fallbacks[_lane]
		_lane += 1
		endpoint = str(cfg.get("endpoint", endpoint))
		model = str(cfg.get("model", model))
		print("[LLM] FALLBACK lane=%d -> %s model=%s (was: %s)" % [_lane, endpoint, model, error.left(120)])
		send_prompt(_last_prompt, true)
		return
	request_failed.emit(request_id, "OFFLINE deterministic: no local model answered (S23 LAN + PC localhost down). Console commands still work; GDLLM dock APIs are the manual last resort, never auto-burned. Last error: " + error.left(160))
