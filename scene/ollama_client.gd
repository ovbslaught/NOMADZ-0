extends Node
# Ollama link (2026-11-05): Godot-side client for the local Ollama
# server at 127.0.0.1:11434, model qwen3.5-4b-local. Local-only, no
# cloud, no credentials, no paid API.
#
# FLAG: enabled is default OFF. The client does nothing unless the
# flag is on. There is no per-frame work anywhere in this file: calls
# are async/on-demand only (ask() -> HTTPRequest -> signal). Never
# call ask() from _process or any frame loop.
#
# Headless-autotest override only: NOMADZ_OLLAMA_LINK=1 turns the
# link on for that run (mirrors NOMADZ_RUST_CORE=1 in terrain.gd).
# NOMADZ_OLLAMA_TEST=1 additionally fires one short self-test prompt
# on ready and quits the tree with the result printed to the log.
# Neither env var changes the shipped default: OFF.
#
# Registered as autoload "OllamaClient" in project.godot. No canon
# gameplay script is touched by this file.

const OLLAMA_URL := "http://127.0.0.1:11434/api/generate"
const OLLAMA_MODEL := "qwen3.5-4b-local"
const TEST_PROMPT := "Reply with exactly the words: NOMADZ LINK OK"
const REQUEST_TIMEOUT_SEC := 600.0
const WATCHDOG_SEC := 660.0

signal reply_received(reply: String)
signal request_failed(error: String)

var enabled: bool = false
var last_reply: String = ""
var last_error: String = ""
var _busy: bool = false
var _http: HTTPRequest = null
var _watchdog: SceneTreeTimer = null


func _ready() -> void:
	# Headless-autotest override only; shipped default stays OFF.
	if OS.get_environment("NOMADZ_OLLAMA_LINK") == "1":
		enabled = true
	print("OLLAMA_CLIENT ready enabled=", enabled,
		" url=", OLLAMA_URL, " model=", OLLAMA_MODEL)
	if enabled and OS.get_environment("NOMADZ_OLLAMA_TEST") == "1":
		_run_self_test()


func is_enabled() -> bool:
	return enabled


func is_busy() -> bool:
	return _busy


# Async, on-demand only. Returns false without touching the network
# when the link is OFF or a request is already in flight.
func ask(prompt: String) -> bool:
	if not enabled:
		last_error = "ollama link is OFF (use_ollama_link default false)"
		print("OLLAMA_CLIENT ask refused: ", last_error)
		return false
	if _busy:
		last_error = "a request is already in flight"
		print("OLLAMA_CLIENT ask refused: ", last_error)
		return false
	if prompt.strip_edges().is_empty():
		last_error = "empty prompt"
		print("OLLAMA_CLIENT ask refused: ", last_error)
		return false
	_http = HTTPRequest.new()
	_http.timeout = REQUEST_TIMEOUT_SEC
	add_child(_http)
	_http.request_completed.connect(_on_request_completed)
	var body := JSON.stringify({
		"model": OLLAMA_MODEL,
		"prompt": prompt,
		"stream": false,
		# think=false: this model chain-of-thoughts by default, which
		# turned a 6-word reply into a 3m25s thinking trace (measured
		# 2026-11-05). Direct answers only; no reasoning trace needed
		# for a game-side helper call.
		"think": false,
		"options": {"temperature": 0},
	})
	var err := _http.request(OLLAMA_URL,
		PackedStringArray(["Content-Type: application/json"]),
		HTTPClient.METHOD_POST, body)
	if err != OK:
		last_error = "HTTPRequest start failed, err=" + str(err)
		print("OLLAMA_CLIENT ask failed: ", last_error)
		_http.queue_free()
		_http = null
		return false
	_busy = true
	print("OLLAMA_CLIENT ask sent prompt=", prompt)
	return true


func _on_request_completed(result: int, response_code: int,
		_headers: PackedStringArray, body: PackedByteArray) -> void:
	_busy = false
	if _http != null:
		_http.queue_free()
		_http = null
	if result != HTTPRequest.RESULT_SUCCESS:
		last_error = "request failed result=" + str(result)
		print("OLLAMA_CLIENT reply_failed: ", last_error)
		request_failed.emit(last_error)
		return
	if response_code != 200:
		last_error = "HTTP " + str(response_code)
		print("OLLAMA_CLIENT reply_failed: ", last_error)
		request_failed.emit(last_error)
		return
	var parsed = JSON.parse_string(body.get_string_from_utf8())
	if parsed == null or not (parsed is Dictionary) or not parsed.has("response"):
		last_error = "unparsable Ollama reply"
		print("OLLAMA_CLIENT reply_failed: ", last_error)
		request_failed.emit(last_error)
		return
	last_reply = str(parsed["response"]).strip_edges()
	print("OLLAMA_CLIENT reply_received: ", last_reply)
	reply_received.emit(last_reply)


func _run_self_test() -> void:
	print("OLLAMA_CLIENT self-test prompt=", TEST_PROMPT)
	reply_received.connect(_on_self_test_reply)
	request_failed.connect(_on_self_test_failed)
	_watchdog = get_tree().create_timer(WATCHDOG_SEC)
	_watchdog.timeout.connect(_on_self_test_timeout)
	if not ask(TEST_PROMPT):
		print("OLLAMA_LINK_RESULT FAIL ask_refused error=", last_error)
		get_tree().quit(1)


func _on_self_test_reply(reply: String) -> void:
	# Contains-check, not exact match: the model may add brief
	# framing around the requested words even with think=false.
	if reply.contains("NOMADZ LINK OK"):
		print("OLLAMA_LINK_RESULT PASS prompt=", TEST_PROMPT,
			" reply=", reply)
		get_tree().quit(0)
	else:
		print("OLLAMA_LINK_RESULT FAIL unexpected reply=", reply)
		get_tree().quit(1)


func _on_self_test_failed(error: String) -> void:
	print("OLLAMA_LINK_RESULT FAIL error=", error)
	get_tree().quit(1)


func _on_self_test_timeout() -> void:
	if _busy:
		print("OLLAMA_LINK_RESULT FAIL watchdog timeout after ",
			WATCHDOG_SEC, "s")
		get_tree().quit(1)
