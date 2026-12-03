class_name AIManager
extends Node

signal ai_response(request_id: String, text: String)
signal ai_error(request_id: String, error: String)

@export var model := "qwen2.5:3b"
@export var endpoint := "http://127.0.0.1:11434/api/chat"
@export var timeout_seconds := 20.0
@export var max_queue_size := 32

var _client: LLMClient
var _queue: Array[Dictionary] = []
var _active := false

func _ready() -> void:
	_client = LLMClient.new()
	_client.model = model
	_client.endpoint = endpoint
	_client.timeout_seconds = timeout_seconds
	add_child(_client)
	_client.response_received.connect(_on_response)
	_client.request_failed.connect(_on_error)
	print("[AI] GATEWAY READY")

func ask(prompt: String, source := "unknown") -> String:
	var request_id := "npc-%06d" % (Time.get_ticks_usec() % 1000000)
	if prompt.strip_edges().is_empty():
		ai_error.emit(request_id, "Rejected empty prompt")
		return request_id
	if _queue.size() >= max_queue_size:
		ai_error.emit(request_id, "AI queue full")
		return request_id
	_queue.push_back({"id": request_id, "prompt": prompt, "source": source})
	print("[AI] QUEUED %s source=%s depth=%d" % [request_id, source, _queue.size()])
	_pump()
	return request_id

func _pump() -> void:
	if _active or _queue.is_empty():
		return
	_active = true
	var job: Dictionary = _queue.pop_front()
	print("[AI] DISPATCH %s" % job.id)
	_client.send_prompt(job.id, job.prompt)

func _on_response(request_id: String, text: String) -> void:
	_active = false
	if text.strip_edges().is_empty():
		ai_error.emit(request_id, "Sentinel rejected empty output")
	else:
		ai_response.emit(request_id, text)
	_pump()

func _on_error(request_id: String, error: String) -> void:
	_active = false
	push_error("[AI] SENTINEL %s: %s" % [request_id, error])
	ai_error.emit(request_id, error)
	_pump()
