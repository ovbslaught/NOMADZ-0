extends Node
## NOMADZ soundtrack: Brett's full songs + instrumentals, streamed from PC
## folders (no GBs copied into the project). Two decks through his existing
## equal-power FlowMusicCrossfadeBus.
## Drop res://stages/soundtrack.tscn into any scene, or F6 it alone.
## Pad: D-Pad Right = next, D-Pad Left = previous, D-Pad Down = pause/resume.
## (Buttons 0-8 and 10 are already the player stack; D-Pad was free.)
## More songs: put them in a folder listed in soundtrack_manifest.json
## "external_folders" and they are picked up on next launch.

const CrossfadeBus := preload("res://scripts/flow_music_crossfade_bus.gd")
const MANIFEST := "res://scripts/soundtrack_manifest.json"
const EXTS := ["mp3", "ogg", "wav"]

@export var autoplay: bool = true
@export var crossfade_seconds: float = 2.5
@export var volume_db: float = -6.0
@export var shuffle: bool = false

var tracks: Array[Dictionary] = []
var index: int = -1
var paused: bool = false

var _decks: Array[AudioStreamPlayer] = []
var _bus: Node
var _active: int = 0
var _fading: bool = false


func _ready() -> void:
	_bus = CrossfadeBus.new()
	_bus.name = "FlowMusicCrossfadeBus"
	_bus.ramp_speed = 1.0 / maxf(crossfade_seconds, 0.1)
	add_child(_bus)
	for i in 2:
		var p := AudioStreamPlayer.new()
		p.name = "Deck" + ("A" if i == 0 else "B")
		p.volume_db = -80.0
		p.finished.connect(_on_deck_finished.bind(i))
		add_child(p)
		_decks.append(p)
	_load_playlist()
	if OS.get_environment("NOMADZ_SOUNDTRACK_AUTOTEST") == "1":
		_autotest()
		return
	if autoplay and not tracks.is_empty():
		play_index(randi() % tracks.size() if shuffle else 0, true)


func _manifest_path() -> String:
	var o := OS.get_environment("NOMADZ_SOUNDTRACK_MANIFEST")
	return o if o != "" else MANIFEST


func _norm(p: String) -> String:
	return p.replace("\\", "/").to_lower()


func _add_track(path: String, title: String, category: String, seen: Dictionary) -> void:
	var key := _norm(path)
	if seen.has(key) or not FileAccess.file_exists(path):
		return
	seen[key] = true
	tracks.append({"path": path, "title": title, "category": category})


func _load_playlist() -> void:
	tracks.clear()
	var seen := {}
	var text := FileAccess.get_file_as_string(_manifest_path())
	var data: Variant = JSON.parse_string(text) if text != "" else null
	if typeof(data) != TYPE_DICTIONARY:
		push_warning("Soundtrack: manifest unreadable: " + _manifest_path())
		return
	for t in data.get("tracks", []):
		if typeof(t) == TYPE_DICTIONARY:
			_add_track(str(t.get("path", "")), str(t.get("title", "")),
					str(t.get("category", "full_song")), seen)
	# Anything Brett drops into a configured folder joins the playlist.
	for folder in data.get("external_folders", []):
		var dir := DirAccess.open(str(folder))
		if dir == null:
			continue
		var names: Array[String] = []
		dir.list_dir_begin()
		var n := dir.get_next()
		while n != "":
			if not dir.current_is_dir() and n.get_extension().to_lower() in EXTS:
				names.append(n)
			n = dir.get_next()
		dir.list_dir_end()
		names.sort()
		for n2 in names:
			_add_track(str(folder).rstrip("/") + "/" + n2, n2.get_basename(),
					"external_folder", seen)


func load_stream(path: String) -> AudioStream:
	match path.get_extension().to_lower():
		"mp3":
			var s := AudioStreamMP3.new()
			s.data = FileAccess.get_file_as_bytes(path)
			s.loop = false
			return s if s.get_length() > 0.0 else null
		"ogg":
			return AudioStreamOggVorbis.load_from_file(path)
		"wav":
			return AudioStreamWAV.load_from_file(path)
	return null


func play_index(i: int, immediate: bool = false) -> bool:
	if tracks.is_empty():
		return false
	index = wrapi(i, 0, tracks.size())
	var stream := load_stream(str(tracks[index]["path"]))
	if stream == null:
		push_warning("Soundtrack: could not load " + str(tracks[index]["path"]))
		return false
	var nxt := _active if immediate else 1 - _active
	_decks[nxt].stream = stream
	_decks[nxt].stream_paused = paused
	_decks[nxt].play()
	_active = nxt
	_bus.set_target_xfade(1.0 if _active == 1 else 0.0, immediate)
	_fading = not immediate
	if immediate:
		_decks[1 - _active].stop()
	_apply_gains(_bus.compute_equal_power_gains())
	print("Soundtrack: ", tracks[index]["title"], " (", tracks[index]["category"], ")")
	return true


func next_track() -> void:
	play_index(randi() % tracks.size() if shuffle and tracks.size() > 1 else index + 1)


func previous_track() -> void:
	play_index(index - 1)


func toggle_pause() -> void:
	paused = not paused
	for d in _decks:
		d.stream_paused = paused


func _apply_gains(g: Dictionary) -> void:
	_decks[0].volume_db = volume_db + linear_to_db(maxf(float(g["gain_a"]), 0.0001))
	_decks[1].volume_db = volume_db + linear_to_db(maxf(float(g["gain_b"]), 0.0001))


func _process(delta: float) -> void:
	if _fading:
		_apply_gains(_bus.step_xfade(delta))
		if is_equal_approx(_bus.xfade, 1.0 if _active == 1 else 0.0):
			_decks[1 - _active].stop()
			_fading = false


func _on_deck_finished(deck: int) -> void:
	if deck == _active and not paused and not _fading:
		next_track()


func _unhandled_input(event: InputEvent) -> void:
	if event is InputEventJoypadButton and event.pressed:
		match event.button_index:
			JOY_BUTTON_DPAD_RIGHT:
				next_track()
			JOY_BUTTON_DPAD_LEFT:
				previous_track()
			JOY_BUTTON_DPAD_DOWN:
				toggle_pause()


func _autotest() -> void:
	var full := 0
	var instr := 0
	var first_mp3 := -1
	var first_instr := -1
	for i in tracks.size():
		var c := str(tracks[i]["category"])
		if c == "full_song":
			full += 1
			if first_mp3 < 0 and str(tracks[i]["path"]).ends_with(".mp3"):
				first_mp3 = i
		elif c == "instrumental":
			instr += 1
			if first_instr < 0:
				first_instr = i
	var d1 := 0.0
	var d2 := 0.0
	if first_mp3 >= 0:
		var s := load_stream(str(tracks[first_mp3]["path"]))
		d1 = s.get_length() if s else 0.0
	if first_instr >= 0:
		var s2 := load_stream(str(tracks[first_instr]["path"]))
		d2 = s2.get_length() if s2 else 0.0
	_bus.set_target_xfade(0.5, true)
	var g: Dictionary = _bus.compute_equal_power_gains()
	var ok := tracks.size() > 0 and full > 0 and instr > 0 and d1 > 0.0 and d2 > 0.0 \
			and absf(float(g["gain_a"]) - 0.7071) < 0.001
	print("SOUNDTRACK_AUTOTEST tracks=", tracks.size(), " full=", full,
			" instrumental=", instr, " first=", tracks[first_mp3]["title"] if first_mp3 >= 0 else "-",
			" duration=", snappedf(d1, 0.1), " instr_duration=", snappedf(d2, 0.1),
			" gain_a=", snappedf(float(g["gain_a"]), 0.0001),
			" gain_b=", snappedf(float(g["gain_b"]), 0.0001),
			" ", "PASS" if ok else "FAIL")
	get_tree().quit(0 if ok else 1)
