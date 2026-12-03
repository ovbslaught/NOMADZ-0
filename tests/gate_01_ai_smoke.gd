extends Node

func _ready() -> void:
	var manager := AIManager.new()
	add_child(manager)
	manager.ai_response.connect(_on_ai_response)
	manager.ai_error.connect(_on_ai_error)
	manager.ask("Reply with exactly: NOMADZ ONLINE", "gate-01-smoke")

func _on_ai_response(request_id: String, text: String) -> void:
	print("=== NOMADZ GATE 01 PASS ===")
	print("request_id=%s" % request_id)
	print("response=%s" % text)
	get_tree().quit(0)

func _on_ai_error(request_id: String, error: String) -> void:
	push_error("=== NOMADZ GATE 01 FAIL ===")
	push_error("request_id=%s error=%s" % [request_id, error])
	get_tree().quit(1)
