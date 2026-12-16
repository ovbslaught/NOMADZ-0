# MorphogenesisClient.gd
# Godot 4.x Autoload Singleton bridging game logic to local Python Morphogenesis APIs
extends Node

const API_BASE := "http://127.0.0.1:8000"
const ENDPOINT_GEN := "/api/v1/morphogenesis/generate"
const ENDPOINT_HEALTH := "/health"
const TIMEOUT_SEC := 10.0

signal morphogenesis_complete(result: Dictionary)
signal morphogenesis_failed(error: String)
signal api_health_changed(online: bool)

var _session_counter: int = 0
var _api_online: bool = false
var _last_tree: Dictionary = {}

func _ready() -> void:
	var t := Timer.new()
	t.wait_time = 30.0
	t.autostart = true
	t.timeout.connect(_ping_health)
	add_child(t)

func generate(params: Dictionary = {}) -> void:
	_session_counter += 1
	var session_id := "NOMADZ-%04d" % _session_counter
	var body := JSON.stringify({
		"session_id": session_id,
		"depth": params.get("depth", 3),
		"w_score": params.get("w_score", 0.75),
		"w_novelty": params.get("w_novelty", 0.60),
		"w_cost": params.get("w_cost", 0.25)
	})
	
	var http := HTTPRequest.new()
	add_child(http)
	http.timeout = TIMEOUT_SEC
	http.request_completed.connect(
		func(result, code, _headers, raw):
			http.queue_free()
			if result != HTTPRequest.RESULT_SUCCESS or code != 200:
				emit_signal("morphogenesis_failed", "HTTP Error: %d" % code)
				return
			var parsed = JSON.parse_string(raw.get_string_from_utf8())
			if parsed is Dictionary:
				_last_tree = parsed
				emit_signal("morphogenesis_complete", parsed)
	)
	http.request(API_BASE + ENDPOINT_GEN, ["Content-Type: application/json"], HTTPClient.METHOD_POST, body)

func _ping_health() -> void:
	var http := HTTPRequest.new()
	add_child(http)
	http.timeout = 3.0
	http.request_completed.connect(
		func(result, code, _h, _b):
			http.queue_free()
			var online = (result == HTTPRequest.RESULT_SUCCESS and code == 200)
			if online != _api_online:
				_api_online = online
				emit_signal("api_health_changed", online)
	)
	http.request(API_BASE + ENDPOINT_HEALTH, [], HTTPClient.METHOD_GET)
