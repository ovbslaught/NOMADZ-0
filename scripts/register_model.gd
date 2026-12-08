extends SceneTree

# Pipeline CLI: register a new model into the swap roster without
# hand-editing the scene or the registry JSON.
#
# Run from the canon worktree:
#   godot --headless --path . -s res://scripts/register_model.gd -- \
#     --id <id> --name "<name>" --path res://assets/sketchfab/<file>
#     [--target-height <f>] --y-offset <f> [--drive-id <id>] [--size <bytes>]
#     [--author "<a>"] [--license "<l>"] [--status swappable|test-only]
#     [--note "<note>"] [--idle-clip <c>] [--walk-clip <c>] [--run-clip <c>]
#
# Scale is fitted at runtime from real mesh bounds to target_height
# (default 0.87 m) — the CLI records the target, not a measured scale.
#
# For .glb files it parses the JSON chunk for bones + clip names.
# For .fbx it records bones/clips as unknown (Godot import is the check).
# Prints REGISTER_OK <id> or REGISTER_FAIL <reason>. Exits 0 / 1.

const REGISTRY := "res://data/model_registry.json"


func _init() -> void:
	var args := OS.get_cmdline_user_args()
	var o := _parse_args(args)
	var req := ["id", "name", "path"]
	for r in req:
		if not o.has(r):
			_fail("missing --" + r)
			return
	var model_id: String = o["id"]
	var res_path: String = o["path"]
	if not res_path.begins_with("res://"):
		_fail("path must be a res:// path")
		return
	if not FileAccess.file_exists(res_path):
		_fail("model file not found in project: " + res_path)
		return
	if not FileAccess.file_exists(REGISTRY):
		_fail("registry missing: " + REGISTRY)
		return
	var data: Variant = JSON.parse_string(FileAccess.get_file_as_string(REGISTRY))
	if typeof(data) != TYPE_DICTIONARY:
		_fail("registry is not a JSON object")
		return
	var models: Array = data.get("models", [])
	for e in models:
		if String(e.get("id", "")) == model_id:
			_fail("id already in registry: " + model_id)
			return
	var target_height := float(o.get("target-height", 0.87))
	if target_height <= 0.0:
		_fail("target-height must be > 0")
		return
	var info := _inspect_model(res_path)
	var entry := {
		"id": model_id,
		"name": String(o["name"]),
		"path": res_path,
		"target_height": target_height,
		"y_offset": float(o.get("y-offset", -0.6)),
		"drive_id": o.get("drive-id", null),
		"size": int(o.get("size", 0)),
		"author": String(o.get("author", "unknown")),
		"license": String(o.get("license", "unverified — check before shipping")),
		"bones": info["bones"],
		"clips": info["clips"],
		"status": String(o.get("status", "swappable")),
		"note": String(o.get("note", "")),
		"sha256": _sha256(res_path),
	}
	models.append(entry)
	data["models"] = models
	var ov: Dictionary = data.get("clip_overrides", {})
	var new_ov := {}
	for k in ["idle_clip", "walk_clip", "run_clip"]:
		var flag: String = String(k).replace("_clip", "-clip")
		if o.has(flag):
			new_ov[k] = String(o[flag])
	if not new_ov.is_empty():
		ov[model_id] = new_ov
		data["clip_overrides"] = ov
	var f := FileAccess.open(REGISTRY, FileAccess.WRITE)
	if f == null:
		_fail("cannot write registry")
		return
	f.store_string(JSON.stringify(data, "\t"))
	f.close()
	print("REGISTER_OK id=", model_id, " bones=", info["bones"],
		" clips=", info["clips"], " target_height=", target_height)
	quit(0)


func _fail(reason: String) -> void:
	print("REGISTER_FAIL ", reason)
	quit(1)


func _parse_args(args: PackedStringArray) -> Dictionary:
	var o := {}
	var i := 0
	while i < args.size():
		var a := String(args[i])
		if a.begins_with("--") and i + 1 < args.size():
			o[a.trim_prefix("--")] = args[i + 1]
			i += 2
		else:
			i += 1
	return o


func _inspect_model(res_path: String) -> Dictionary:
	if res_path.ends_with(".glb"):
		var raw := FileAccess.get_file_as_bytes(res_path)
		if raw.size() < 20 or raw.slice(0, 4) != "glTF".to_utf8_buffer():
			return {"bones": 0, "clips": []}
		var ln: int = raw.decode_u32(12)
		var j: Variant = JSON.parse_string(raw.slice(20, 20 + ln).get_string_from_utf8())
		if typeof(j) != TYPE_DICTIONARY:
			return {"bones": 0, "clips": []}
		var bones := 0
		for s in j.get("skins", []):
			bones += (s.get("joints", []) as Array).size()
		var clips: Array = []
		for a in j.get("animations", []):
			clips.append(String(a.get("name", "?")))
		return {"bones": bones, "clips": clips}
	# .fbx: bones/clips come from the Godot import check, not the file.
	return {"bones": -1, "clips": []}


func _sha256(res_path: String) -> String:
	var raw := FileAccess.get_file_as_bytes(res_path)
	if raw.is_empty():
		return ""
	var ctx := HashingContext.new()
	ctx.start(HashingContext.HASH_SHA256)
	ctx.update(raw)
	return ctx.finish().hex_encode()
