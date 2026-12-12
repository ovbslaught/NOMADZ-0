extends Control
# GRATEFALL — one original playable retro room (2026-12-10). Generic
# mechanics only (ability gate + keys); no franchise names/assets/ROM.
# Collect 3 valve keys, grab the dash coil, jump the sludge,
# reach the exit gate. Coins on pipes are bonus. Manual AABB physics so
# the autotest can step it deterministically via step().
signal finished(points: int)
signal closed

const W := 960.0
const H := 540.0
const GRAV := 1500.0
const RUN := 250.0
const JUMP := 650.0
var platforms: Array[Rect2] = [
	Rect2(0, 470, 960, 70), Rect2(100, 380, 140, 18), Rect2(230, 295, 120, 18),
	Rect2(610, 360, 140, 18), Rect2(740, 280, 130, 18), Rect2(50, 230, 110, 18)]
var hazard := Rect2(440, 446, 92, 24)   # sludge on the floor
var exit_rect := Rect2(884, 386, 56, 84)
var key_spots: Array[Vector2] = [Vector2(200, 436), Vector2(610, 436), Vector2(790, 436)]
var coin_spots: Array[Vector2] = [Vector2(170, 344), Vector2(290, 259), Vector2(680, 324), Vector2(805, 244), Vector2(105, 194)]
var pos := Vector2(40, 400)   # top-left of 28x56 figure
var vel := Vector2.ZERO
var on_floor := false
var keys: Array = []
var coins: Array = []
var deaths := 0
var won := false
var manual := false
var _prev_jump := false
var has_dash := false
var _dash_t := 0.0
var _dash_cd := 0.0
var dash_spot := Vector2(320, 436)
var grate := Rect2(660, 386, 14, 84)  # opens at 2 keys

func _ready() -> void:
	set_anchors_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	visible = false

func open_game() -> void:
	pos = Vector2(40, 400); vel = Vector2.ZERO; deaths = 0; won = false
	keys = key_spots.duplicate(); coins = coin_spots.duplicate(); has_dash = false; _dash_t = 0.0; _dash_cd = 0.0
	set_anchors_preset(Control.PRESET_FULL_RECT)
	size = get_viewport_rect().size
	visible = true; queue_redraw()

func score() -> int:
	return maxi(100, 500 + (coin_spots.size() - coins.size()) * 50 - deaths * 100)

func _process(delta: float) -> void:
	if not visible or manual: return
	var mv := 0.0
	if Input.is_key_pressed(KEY_A) or Input.is_key_pressed(KEY_LEFT): mv -= 1.0
	if Input.is_key_pressed(KEY_D) or Input.is_key_pressed(KEY_RIGHT): mv += 1.0
	var ax := Input.get_joy_axis(0, JOY_AXIS_LEFT_X)
	if absf(ax) > 0.25: mv = signf(ax)
	if Input.is_joy_button_pressed(0, JOY_BUTTON_DPAD_LEFT): mv = -1.0
	if Input.is_joy_button_pressed(0, JOY_BUTTON_DPAD_RIGHT): mv = 1.0
	var j := Input.is_key_pressed(KEY_SPACE) or Input.is_key_pressed(KEY_W) \
		or Input.is_joy_button_pressed(0, JOY_BUTTON_A)
	step(minf(delta, 0.033), mv, j and not _prev_jump, Input.is_key_pressed(KEY_SHIFT) or Input.is_joy_button_pressed(0, JOY_BUTTON_X))
	_prev_jump = j
	if Input.is_key_pressed(KEY_ESCAPE) or Input.is_joy_button_pressed(0, JOY_BUTTON_B):
		visible = false; closed.emit()

func step(delta: float, mv: float, jump: bool, dash: bool = false) -> void:
	if won: return
	_dash_cd = maxf(0.0, _dash_cd - delta); _dash_t = maxf(0.0, _dash_t - delta)
	if dash and has_dash and _dash_cd <= 0.0 and mv != 0.0:
		_dash_t = 0.18; _dash_cd = 0.7
	vel.x = mv * (RUN * 2.2 if _dash_t > 0.0 else RUN)
	if jump and on_floor: vel.y = -JUMP; on_floor = false
	vel.y = minf(vel.y + GRAV * delta, 900.0)
	pos.x = clampf(pos.x + vel.x * delta, 4.0, W - 32.0)
	_resolve(true)
	pos.y += vel.y * delta
	on_floor = false
	_resolve(false)
	if 3 - keys.size() < 2 and Rect2(pos, Vector2(28, 56)).intersects(grate):
		pos.x = grate.position.x - 28.0 if vel.x > 0.0 else grate.end.x
	var r := Rect2(pos, Vector2(28, 56))
	if not has_dash and r.grow(6).has_point(dash_spot): has_dash = true
	if r.intersects(hazard):
		deaths += 1; pos = Vector2(40, 400); vel = Vector2.ZERO
	for arr in [keys, coins]:
		for i in range(arr.size() - 1, -1, -1):
			if r.grow(6).has_point(arr[i]): arr.remove_at(i)
	if keys.is_empty() and r.intersects(exit_rect):
		won = true; visible = false; finished.emit(score())
	queue_redraw()

func _resolve(horizontal: bool) -> void:
	for p in platforms:
		var r := Rect2(pos, Vector2(28, 56))
		if not r.intersects(p): continue
		if horizontal:
			# Only block side hits when the figure is mostly beside the slab.
			if pos.y + 56 > p.position.y + 8 and pos.y < p.end.y - 4:
				pos.x = p.position.x - 28.0 if vel.x > 0.0 else p.end.x
		else:
			if vel.y >= 0.0 and pos.y + 56 - p.position.y < 34.0:
				pos.y = p.position.y - 56.0; vel.y = 0.0; on_floor = true
			elif vel.y < 0.0:
				pos.y = p.end.y; vel.y = 0.0

func _draw() -> void:
	var s := minf(size.x / W, size.y / H)
	draw_set_transform((size - Vector2(W, H) * s) * 0.5, 0.0, Vector2(s, s))
	draw_rect(Rect2(-400, -300, W + 800, H + 600), Color(0.01, 0.02, 0.03))
	draw_rect(Rect2(0, 0, W, H), Color(0.04, 0.09, 0.08))
	for x in range(0, 961, 64):  # brick seams + arch pipes
		draw_line(Vector2(x, 0), Vector2(x, H), Color(0.07, 0.14, 0.12), 3)
	for y in range(0, 541, 48):
		draw_line(Vector2(0, y), Vector2(W, y), Color(0.06, 0.12, 0.10), 2)
	draw_circle(Vector2(480, 120), 90, Color(0.03, 0.05, 0.06))
	draw_arc(Vector2(480, 120), 90, 0, TAU, 48, Color(0.15, 0.45, 0.35), 8)
	for p in platforms:
		draw_rect(p, Color(0.13, 0.20, 0.17))
		draw_rect(Rect2(p.position, Vector2(p.size.x, 6)), Color(0.25, 0.65, 0.45))
	if 3 - keys.size() < 2:
		for i in 5: draw_line(grate.position + Vector2(i * 3, 0), grate.position + Vector2(i * 3, 84), Color(0.7, 0.75, 0.8), 2)
	if not has_dash:
		draw_circle(dash_spot, 12, Color(0.9, 0.3, 1.0)); draw_circle(dash_spot, 6, Color(0.1, 0.05, 0.2))
	draw_rect(hazard, Color(0.15, 0.95, 0.35))
	for i in 6: draw_circle(hazard.position + Vector2(10 + i * 15, 2), 6, Color(0.4, 1.0, 0.5))
	var ec := Color(0.2, 1.0, 0.9) if keys.is_empty() else Color(0.45, 0.2, 0.2)
	draw_rect(exit_rect, Color(0.05, 0.12, 0.12)); draw_rect(exit_rect, ec, false, 5)
	for k in keys:
		draw_circle(k, 11, Color(1.0, 0.8, 0.15)); draw_circle(k, 5, Color(0.04, 0.09, 0.08))
		draw_line(k + Vector2(9, 0), k + Vector2(26, 0), Color(1.0, 0.8, 0.15), 5)
	for c in coins: draw_circle(c, 8, Color(0.3, 0.95, 1.0))
	# Taller original figure: coat, legs, head, visor.
	draw_rect(Rect2(pos + Vector2(3, 34), Vector2(8, 22)), Color(0.08, 0.09, 0.16))
	draw_rect(Rect2(pos + Vector2(17, 34), Vector2(8, 22)), Color(0.08, 0.09, 0.16))
	draw_rect(Rect2(pos + Vector2(1, 13), Vector2(26, 26)), Color(0.10, 0.45, 0.55))
	draw_circle(pos + Vector2(14, 8), 9, Color(0.82, 0.66, 0.52))
	draw_rect(Rect2(pos + Vector2(12, 5), Vector2(13, 5)), Color(0.2, 1.0, 0.95))
	var f := ThemeDB.fallback_font
	draw_string(f, Vector2(24, 40), "GRATEFALL  keys %d/3   coins %d   falls %d" % [
		3 - keys.size(), coin_spots.size() - coins.size(), deaths],
		HORIZONTAL_ALIGNMENT_LEFT, -1, 28, Color(0.6, 1.0, 0.8))
	draw_string(f, Vector2(24, 72), "A/D or stick  Space/A jump  Shift/X dash (coil first)  Esc/B leave   grate=2 keys, exit=3",
		HORIZONTAL_ALIGNMENT_LEFT, -1, 18, Color(0.65, 0.8, 0.75))
	draw_string(f, exit_rect.position + Vector2(-2, -12), "EXIT",
		HORIZONTAL_ALIGNMENT_LEFT, -1, 22, ec)
