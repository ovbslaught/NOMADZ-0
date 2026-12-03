class_name AISentinel
extends Node

signal failure(request_id: String, reason: String)

var total_sent := 0
var total_ok := 0
var total_failed := 0
var last_request_id := ""
var last_error := ""

func observe_request(request_id: String) -> void:
	total_sent += 1
	last_request_id = request_id
	print("[SENTINEL] SEND %s total=%d" % [request_id, total_sent])

func observe_response(request_id: String, text: String) -> void:
	if text.strip_edges().is_empty():
		observe_error(request_id, "empty response")
		return
	total_ok += 1
	last_request_id = request_id
	print("[SENTINEL] OK %s success=%d failed=%d" % [request_id, total_ok, total_failed])

func observe_error(request_id: String, error: String) -> void:
	total_failed += 1
	last_request_id = request_id
	last_error = error
	push_error("[SENTINEL] FAIL %s: %s" % [request_id, error])
	failure.emit(request_id, error)
