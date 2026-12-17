extends CanvasLayer
## Visible AI proof, light: one label, refreshed once a second.
## Static lane names by default (no network, no frame hitch). Turn on
## async_ollama_check in the inspector for one HTTPRequest /api/tags probe.
@export var async_ollama_check: bool = false
@export var ollama_url: String = "http://127.0.0.1:11434/api/tags"

var _label: Label
var _t := 0.0
var _lane := "Ollama Local"

func _ready() -> void:
	if Engine.is_editor_hint():
		return
	_label = Label.new()
	_label.position = Vector2(16, 12)
	_label.add_theme_font_size_override("font_size", 20)
	_label.add_theme_color_override("font_color", Color(0.65, 0.95, 1.0))
	_label.add_theme_color_override("font_shadow_color", Color(0, 0, 0, 0.9))
	_label.add_theme_constant_override("shadow_offset_x", 2)
	_label.add_theme_constant_override("shadow_offset_y", 2)
	add_child(_label)
	_refresh()
	if async_ollama_check:
		var http := HTTPRequest.new()
		http.timeout = 3.0
		add_child(http)
		http.request_completed.connect(_on_tags)
		http.request(ollama_url)

func _process(delta: float) -> void:
	_t += delta
	if _t >= 1.0:
		_t = 0.0
		_refresh()

func _refresh() -> void:
	if _label == null:
		return
	var npcs := get_node_or_null("../NomadzNPCs")
	var n := 0
	var wandering := 0
	if npcs:
		for c in npcs.get_children():
			if c is CharacterBody3D:
				n += 1
				if c.has_method("current_state") and c.current_state() == &"Wander":
					wandering += 1
	var enemies := get_tree().get_nodes_in_group("enemies").size()
	var vc := get_node_or_null("/root/VultureCopilot")
	var ai_txt := _lane
	if vc != null:
		ai_txt = "Ollama LIVE (%s)" % String(vc.get("active_model")) if bool(vc.get("ollama_online")) else "Ollama Offline (Matrix Local)"
	_label.text = "VULTURE:AI [F9]  |  NPCs %d (%d active)  |  Enemies %d  |  %s" % [n, wandering, enemies, ai_txt]

func _on_tags(_r: int, code: int, _h: PackedStringArray, _b: PackedByteArray) -> void:
	_lane += "  |  Ollama HTTP %d" % code
	_refresh()
