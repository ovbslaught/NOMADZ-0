extends Node
## NOMADZ-0 house-LAN backend client. Separate scene, not wired into live scenes.
## Host = PC running nomadz_backend.py. Change base_url to the PC LAN IP for other devices.
var base_url := "http://127.0.0.1:8765"
var player_name := "SOL"
signal backend_result(step: String, ok: bool, data: Dictionary)

func _request(step: String, method: int, path: String, payload: Dictionary = {}) -> Dictionary:
	var http := HTTPRequest.new(); add_child(http)
	var body := JSON.stringify(payload) if not payload.is_empty() else ""
	var err := http.request(base_url + path, ["Content-Type: application/json"], method, body)
	if err != OK:
		http.queue_free(); backend_result.emit(step, false, {"error": err}); return {}
	var r: Array = await http.request_completed
	http.queue_free()
	var parsed: Variant = JSON.parse_string((r[3] as PackedByteArray).get_string_from_utf8())
	var data: Dictionary = parsed if parsed is Dictionary else {}
	backend_result.emit(step, int(r[1]) == 200, data)
	return data

func health() -> Dictionary: return await _request("health", HTTPClient.METHOD_GET, "/health")
func join() -> Dictionary: return await _request("join", HTTPClient.METHOD_POST, "/join", {"name": player_name})
func lobby() -> Dictionary: return await _request("lobby", HTTPClient.METHOD_GET, "/lobby")
func save_game(data: Dictionary, slot := "main") -> Dictionary:
	return await _request("save", HTTPClient.METHOD_PUT, "/save", {"name": player_name, "slot": slot, "data": data})
func load_game(slot := "main") -> Dictionary:
	return await _request("load", HTTPClient.METHOD_GET, "/save?name=%s&slot=%s" % [player_name, slot])
func ask_llm(prompt: String, max_tokens := 256, fast := false) -> Dictionary:
	return await _request("llm", HTTPClient.METHOD_POST, "/llm", {"prompt": prompt, "max_tokens": max_tokens, "fast": fast})
