extends Node
## NOMADZ-0 RetroArch Bridge + Interactive Arcade Cabinet Launcher
## Auto-detects F:\RetroArch\retroarch.exe and all installed libretro cores
## (Atari 2600 -> NES -> SNES -> GB/GBC/GBA -> Genesis -> N64 -> PS1 -> MAME -> DOOM),
## scans any user-picked ROM / Homebrew folder, persists paths in user://,
## and launches RetroArch directly via OS.create_process().

const CFG_PATH := "user://retroarch_arcade_cfg.json"
const SEWER_SCRIPT := preload("res://scripts/sewer_cabinet.gd")

const EXT_TO_SYSTEM := {
	"a26": "ATARI 2600",
	"nes": "NES", "fds": "NES",
	"sfc": "SNES", "smc": "SNES",
	"gb": "GB / GBA", "gbc": "GB / GBA", "gba": "GB / GBA",
	"md": "GENESIS", "gen": "GENESIS", "smd": "GENESIS", "sms": "GENESIS", "gg": "GENESIS",
	"z64": "N64", "n64": "N64", "v64": "N64",
	"cue": "PS1", "chd": "PS1", "pbp": "PS1", "iso": "PS1",
	"zip": "ARCADE / MAME", "7z": "ARCADE / MAME",
	"wad": "DOOM", "iwad": "DOOM",
}

const SYSTEM_TO_CORE := {
	"ATARI 2600": "stella_libretro.dll",
	"NES": "fceumm_libretro.dll",
	"SNES": "snes9x_libretro.dll",
	"GB / GBA": "mgba_libretro.dll",
	"GENESIS": "genesis_plus_gx_libretro.dll",
	"N64": "mupen64plus_next_libretro.dll",
	"PS1": "mednafen_psx_hw_libretro.dll",
	"ARCADE / MAME": "mame_libretro.dll",
	"DOOM": "prboom_libretro.dll",
	"SCUMMVM": "scummvm_libretro.dll",
}

var retroarch_exe: String = ""
var cores_dir: String = ""
var installed_cores: Array[String] = []
var rom_folders: Array[String] = []
var roms_database: Dictionary = {} # system -> Array[{"name": String, "path": String, "system": String, "ext": String}]
var active_game: String = ""

var _ui_layer: CanvasLayer = null
var _status_lbl: Label = null
var _rom_list: ItemList = null
var _sys_opt: OptionButton = null
var _core_opt: OptionButton = null
var _search_edit: LineEdit = null
var _dir_dialog: FileDialog = null
var _exe_dialog: FileDialog = null
var _title_lbl: Label = null
var _visible_roms: Array[Dictionary] = []
var _sewer_game: Control = null

signal game_started(title: String)
signal rom_scan_complete(count: int)


func _ready() -> void:
	_load_cfg()
	_detect_retroarch()
	_scan_cores()
	_scan_all_folders()


func _load_cfg() -> void:
	if not FileAccess.file_exists(CFG_PATH):
		return
	var f := FileAccess.open(CFG_PATH, FileAccess.READ)
	if f == null:
		return
	var parsed: Variant = JSON.parse_string(f.get_as_text())
	if parsed is Dictionary:
		var d: Dictionary = parsed
		retroarch_exe = String(d.get("retroarch_exe", ""))
		var saved_dirs: Variant = d.get("rom_folders", [])
		if saved_dirs is Array:
			rom_folders.clear()
			for p in saved_dirs:
				var sp := String(p)
				if not sp.is_empty() and not rom_folders.has(sp):
					rom_folders.append(sp)


func _save_cfg() -> void:
	var f := FileAccess.open(CFG_PATH, FileAccess.WRITE)
	if f == null:
		return
	f.store_string(JSON.stringify({
		"retroarch_exe": retroarch_exe,
		"rom_folders": rom_folders,
	}, "  "))


func _detect_retroarch() -> void:
	if not retroarch_exe.is_empty() and FileAccess.file_exists(retroarch_exe):
		cores_dir = retroarch_exe.get_base_dir().path_join("cores")
		return
	var candidates := [
		"F:/RetroArch/retroarch.exe",
		"C:/RetroArch-Win64/retroarch.exe",
		"C:/Program Files/RetroArch/retroarch.exe",
		"C:/Program Files (x86)/Steam/steamapps/common/RetroArch/retroarch.exe",
		OS.get_environment("APPDATA").replace("\\", "/") + "/RetroArch/retroarch.exe",
	]
	for c in candidates:
		if FileAccess.file_exists(c):
			retroarch_exe = c
			cores_dir = c.get_base_dir().path_join("cores")
			print("RETROARCH_DETECTED exe=%s" % retroarch_exe)
			return


func _scan_cores() -> void:
	installed_cores.clear()
	if cores_dir.is_empty() or not DirAccess.dir_exists_absolute(cores_dir):
		return
	var da := DirAccess.open(cores_dir)
	if da == null:
		return
	for fn in da.get_files():
		if fn.to_lower().ends_with(".dll") or fn.to_lower().ends_with(".so"):
			installed_cores.append(fn)
	installed_cores.sort()


func add_rom_folder(dir_path: String) -> int:
	var norm := dir_path.replace("\\", "/")
	if norm.is_empty() or not DirAccess.dir_exists_absolute(norm):
		return 0
	if not rom_folders.has(norm):
		rom_folders.append(norm)
		_save_cfg()
	return _scan_all_folders()


func _scan_all_folders() -> int:
	roms_database.clear()
	var total := 0
	for root_dir in rom_folders:
		total += _scan_dir_recursive(root_dir, 0)
	rom_scan_complete.emit(total)
	return total


func _scan_dir_recursive(dir_path: String, depth: int) -> int:
	if depth > 4 or not DirAccess.dir_exists_absolute(dir_path):
		return 0
	var da := DirAccess.open(dir_path)
	if da == null:
		return 0
	var found := 0
	for fn in da.get_files():
		var ext := fn.get_extension().to_lower()
		if EXT_TO_SYSTEM.has(ext):
			var sys := String(EXT_TO_SYSTEM[ext])
			if not roms_database.has(sys):
				roms_database[sys] = []
			(roms_database[sys] as Array).append({
				"name": fn.get_basename(),
				"file": fn,
				"path": dir_path.path_join(fn),
				"system": sys,
				"ext": ext,
			})
			found += 1
	for sub in da.get_directories():
		if not sub.begins_with("."):
			found += _scan_dir_recursive(dir_path.path_join(sub), depth + 1)
	return found


func get_total_roms() -> int:
	var n := 0
	for arr in roms_database.values():
		n += (arr as Array).size()
	return n


func get_games_for_system(system: String) -> Array:
	return roms_database.get(system, [])


func launch_rom(rom_path: String, core_dll: String = "") -> Dictionary:
	if retroarch_exe.is_empty() or not FileAccess.file_exists(retroarch_exe):
		return {"ok": false, "msg": "RetroArch exe not found. Click [Set RetroArch] to select retroarch.exe."}
	if not FileAccess.file_exists(rom_path):
		return {"ok": false, "msg": "ROM file missing: %s" % rom_path}
	var chosen_core := core_dll
	if chosen_core.is_empty() or chosen_core == "AUTO":
		var ext := rom_path.get_extension().to_lower()
		var sys := String(EXT_TO_SYSTEM.get(ext, ""))
		chosen_core = String(SYSTEM_TO_CORE.get(sys, ""))
	var args := PackedStringArray()
	if not chosen_core.is_empty():
		var full_core := cores_dir.path_join(chosen_core)
		if FileAccess.file_exists(full_core):
			args.append("-L")
			args.append(full_core)
	args.append(rom_path)
	var pid := OS.create_process(retroarch_exe, args, false)
	if pid <= 0:
		return {"ok": false, "msg": "Failed to launch RetroArch (pid=%d)." % pid}
	active_game = rom_path.get_file()
	game_started.emit(active_game)
	print("RETROARCH_LAUNCHED pid=%d core=%s rom=%s" % [pid, chosen_core, rom_path])
	return {"ok": true, "msg": "Launched %s in RetroArch (PID %d)" % [active_game, pid]}


func launch_game(system: String, rom_name: String) -> void:
	for entry in get_games_for_system(system):
		if String(entry.get("name", "")) == rom_name:
			launch_rom(String(entry.get("path", "")))
			return
	active_game = "%s/%s" % [system, rom_name]
	game_started.emit(active_game)


# --- Interactive Arcade Cabinet Launcher UI ---------------------------------

func is_ui_open() -> bool:
	return _ui_layer != null and _ui_layer.visible


func open_cabinet_ui(cabinet_name: String = "ARCADE CABINET", preferred_sys: String = "ALL") -> void:
	_ensure_ui()
	_title_lbl.text = "NOMADZ ARCADE CABINET  —  %s" % cabinet_name
	_ui_layer.visible = true
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
	_select_system_filter(preferred_sys)
	_refresh_ui()


func close_cabinet_ui() -> void:
	if _ui_layer != null:
		_ui_layer.visible = false
	if _sewer_game != null and _sewer_game.visible:
		_sewer_game.visible = false


func _ensure_ui() -> void:
	if _ui_layer != null:
		return
	_ui_layer = CanvasLayer.new()
	_ui_layer.name = "RetroArchCabinetUI"
	_ui_layer.layer = 30
	_ui_layer.visible = false
	add_child(_ui_layer)

	var bg := ColorRect.new()
	bg.set_anchors_preset(Control.PRESET_FULL_RECT)
	bg.color = Color(0.02, 0.02, 0.06, 0.84)
	_ui_layer.add_child(bg)

	var panel := PanelContainer.new()
	panel.set_anchors_preset(Control.PRESET_CENTER)
	panel.offset_left = -420; panel.offset_right = 420
	panel.offset_top = -270; panel.offset_bottom = 270
	var sb := StyleBoxFlat.new()
	sb.bg_color = Color(0.05, 0.06, 0.11, 0.96)
	sb.border_color = Color(0.20, 0.92, 1.0, 0.9)
	sb.set_border_width_all(2)
	sb.set_corner_radius_all(8)
	sb.set_content_margin_all(16)
	panel.add_theme_stylebox_override("panel", sb)
	_ui_layer.add_child(panel)

	var vbox := VBoxContainer.new()
	vbox.add_theme_constant_override("separation", 10)
	panel.add_child(vbox)

	_title_lbl = Label.new()
	_title_lbl.add_theme_font_size_override("font_size", 22)
	_title_lbl.add_theme_color_override("font_color", Color(1.0, 0.42, 0.85))
	vbox.add_child(_title_lbl)

	_status_lbl = Label.new()
	_status_lbl.add_theme_color_override("font_color", Color(0.55, 0.92, 1.0))
	_status_lbl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	vbox.add_child(_status_lbl)

	# Row 1: Folder browse + RetroArch browse + Rescan
	var bar1 := HBoxContainer.new()
	bar1.add_theme_constant_override("separation", 8)
	vbox.add_child(bar1)
	var b_add := Button.new(); b_add.text = "+ Browse ROM / Homebrew Folder"
	b_add.pressed.connect(func() -> void: _dir_dialog.popup_centered(Vector2i(680, 440)))
	bar1.add_child(b_add)
	var b_exe := Button.new(); b_exe.text = "Set RetroArch.exe"
	b_exe.pressed.connect(func() -> void: _exe_dialog.popup_centered(Vector2i(680, 440)))
	bar1.add_child(b_exe)
	var b_scan := Button.new(); b_scan.text = "Rescan"
	b_scan.pressed.connect(func() -> void: _scan_cores(); _scan_all_folders(); _refresh_ui())
	bar1.add_child(b_scan)

	# Row 2: System filter + Core selector + Search box
	var bar2 := HBoxContainer.new()
	bar2.add_theme_constant_override("separation", 8)
	vbox.add_child(bar2)
	_sys_opt = OptionButton.new()
	for s in ["ALL", "ATARI 2600", "NES", "SNES", "GB / GBA", "GENESIS", "N64", "PS1", "ARCADE / MAME", "DOOM"]:
		_sys_opt.add_item(s)
	_sys_opt.item_selected.connect(func(_idx: int) -> void: _refresh_list())
	bar2.add_child(_sys_opt)

	_core_opt = OptionButton.new()
	_core_opt.add_item("AUTO CORE")
	for c in installed_cores:
		_core_opt.add_item(c)
	bar2.add_child(_core_opt)

	_search_edit = LineEdit.new()
	_search_edit.placeholder_text = "Filter games / homebrews..."
	_search_edit.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_search_edit.text_changed.connect(func(_t: String) -> void: _refresh_list())
	bar2.add_child(_search_edit)

	# ROM list
	_rom_list = ItemList.new()
	_rom_list.size_flags_vertical = Control.SIZE_EXPAND_FILL
	_rom_list.custom_minimum_size = Vector2(0, 260)
	_rom_list.item_activated.connect(func(_idx: int) -> void: _on_launch_selected())
	vbox.add_child(_rom_list)

	# Bottom action buttons
	var bar3 := HBoxContainer.new()
	bar3.add_theme_constant_override("separation", 10)
	vbox.add_child(bar3)
	var b_play := Button.new(); b_play.text = "PLAY IN RETROARCH"
	b_play.pressed.connect(_on_launch_selected)
	bar3.add_child(b_play)
	var b_grate := Button.new(); b_grate.text = "PLAY BUILT-IN GRATEFALL (GODOT)"
	b_grate.pressed.connect(_open_builtin_gratefall)
	bar3.add_child(b_grate)
	var b_close := Button.new(); b_close.text = "CLOSE [ESC]"
	b_close.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	b_close.pressed.connect(close_cabinet_ui)
	bar3.add_child(b_close)

	# Native folder & exe pickers
	_dir_dialog = FileDialog.new()
	_dir_dialog.file_mode = FileDialog.FILE_MODE_OPEN_DIR
	_dir_dialog.access = FileDialog.ACCESS_FILESYSTEM
	_dir_dialog.title = "Select ROMs or Homebrews Folder"
	_dir_dialog.current_dir = "F:/"
	_dir_dialog.dir_selected.connect(func(d: String) -> void:
		var cnt := add_rom_folder(d)
		_refresh_ui()
		_status_lbl.text = "Added folder %s — found %d total ROMs/homebrews." % [d, cnt])
	_ui_layer.add_child(_dir_dialog)

	_exe_dialog = FileDialog.new()
	_exe_dialog.file_mode = FileDialog.FILE_MODE_OPEN_FILE
	_exe_dialog.access = FileDialog.ACCESS_FILESYSTEM
	_exe_dialog.title = "Select retroarch.exe"
	_exe_dialog.filters = PackedStringArray(["*.exe ; RetroArch Executable"])
	_exe_dialog.current_dir = "F:/RetroArch"
	_exe_dialog.file_selected.connect(func(fp: String) -> void:
		retroarch_exe = fp.replace("\\", "/")
		cores_dir = retroarch_exe.get_base_dir().path_join("cores")
		_scan_cores()
		_save_cfg()
		_refresh_ui())
	_ui_layer.add_child(_exe_dialog)

	_sewer_game = SEWER_SCRIPT.new()
	_sewer_game.visible = false
	_ui_layer.add_child(_sewer_game)


func _open_builtin_gratefall() -> void:
	if _sewer_game != null and _sewer_game.has_method("open"):
		_sewer_game.call("open")


func _select_system_filter(sys_name: String) -> void:
	if _sys_opt == null:
		return
	for i in _sys_opt.item_count:
		if _sys_opt.get_item_text(i) == sys_name:
			_sys_opt.select(i)
			return
	_sys_opt.select(0)


func _refresh_ui() -> void:
	if _status_lbl == null:
		return
	var ra_txt := retroarch_exe if not retroarch_exe.is_empty() else "NOT FOUND (click Set RetroArch.exe)"
	var dir_txt := ", ".join(rom_folders) if not rom_folders.is_empty() else "None yet — click [+ Browse ROM / Homebrew Folder]"
	_status_lbl.text = "RetroArch: %s  |  Cores: %d  |  ROMs: %d\nFolders: %s" % [
		ra_txt, installed_cores.size(), get_total_roms(), dir_txt]
	_core_opt.clear()
	_core_opt.add_item("AUTO CORE")
	for c in installed_cores:
		_core_opt.add_item(c)
	_refresh_list()


func _refresh_list() -> void:
	if _rom_list == null:
		return
	_rom_list.clear()
	_visible_roms.clear()
	var want_sys := _sys_opt.get_item_text(_sys_opt.selected) if _sys_opt.selected >= 0 else "ALL"
	var q := _search_edit.text.strip_edges().to_lower() if _search_edit else ""
	for sys in roms_database.keys():
		if want_sys != "ALL" and String(sys) != want_sys:
			continue
		for item in (roms_database[sys] as Array):
			var d: Dictionary = item
			var nm := String(d.get("name", ""))
			if not q.is_empty() and not (q in nm.to_lower()):
				continue
			_visible_roms.append(d)
			_rom_list.add_item("[%s]  %s  (.%s)" % [String(d["system"]), nm, String(d["ext"])])
	if _visible_roms.is_empty():
		_rom_list.add_item("(No ROMs/homebrews scanned yet — click '+ Browse ROM / Homebrew Folder' or play Built-in Gratefall)")


func _on_launch_selected() -> void:
	if _rom_list == null or _visible_roms.is_empty():
		return
	var sel := _rom_list.get_selected_items()
	if sel.is_empty():
		_status_lbl.text = "Select a game from the list first."
		return
	var idx: int = sel[0]
	if idx < 0 or idx >= _visible_roms.size():
		return
	var item: Dictionary = _visible_roms[idx]
	var core_txt := _core_opt.get_item_text(_core_opt.selected) if _core_opt.selected > 0 else "AUTO"
	var res := launch_rom(String(item["path"]), core_txt)
	_status_lbl.text = String(res.get("msg", ""))


func _unhandled_input(event: InputEvent) -> void:
	if is_ui_open() and event.is_action_pressed("ui_cancel"):
		close_cabinet_ui()
		get_viewport().set_input_as_handled()
