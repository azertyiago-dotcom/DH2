extends Node2D

const DUCK_RADIUS: float = 48.0
const GROUND_H: float = 120.0
const MAX_LEVEL: int = 100
const DUCKS_PER_ROUND_BASE: int = 5
const SPAWN_MARGIN_X: float = 150.0
const SPAWN_MARGIN_TOP: float = 80.0
const SPAWN_MARGIN_BOTTOM: float = 150.0
const BASE_SPEED: float = 260.0
const SPEED_PER_LEVEL: float = 6.0
const MAX_SPEED: float = 800.0
const FALL_SPEED: float = 550.0
const ESCAPE_SPEED: float = 450.0
const ROUND_BANNER_DURATION: float = 1.4
const MAX_ESCAPED: int = 3
const DUCK_LIFETIME: float = 8.0

const WEAPON_LEVEL_STEP: int = 5
const WEAPON_NAMES: Array = ["Fusil de chasse", "Fusil à pompe", "Carabine", "Fusil de précision", "Mitraillette", "Canon de chasse"]
const WEAPON_AMMO: Array = [6, 8, 10, 12, 14, 16]
const WEAPON_HIT_FACTOR: Array = [1.4, 1.6, 1.8, 2.0, 2.2, 2.4]

const SAVE_PATH: String = "user://save.cfg"
const SAVE_SECTION: String = "progress"

const DECOR_FOREST: int = 0
const DECOR_LAKE: int = 1
const DECOR_RIVER: int = 2
const DECOR_DESERT: int = 3
const DECOR_SNOW: int = 4
const DECOR_BEACH: int = 5
const DECOR_NIGHT: int = 6
const DECOR_COUNT: int = 7

var score: int = 0
var round_num: int = 1
var ammo: int = 6
var ducks_hit_in_round: int = 0
var ducks_spawned_in_round: int = 0
var ducks_escaped_in_round: int = 0
var ducks_per_round: int = DUCKS_PER_ROUND_BASE
var ducks_to_pass: int = 3
var current_weapon: int = 0

var game_started: bool = false
var game_over: bool = false
var game_paused: bool = false

var duck_pos: Vector2 = Vector2.ZERO
var duck_vel: Vector2 = Vector2.ZERO
var duck_alive: bool = false
var duck_falling: bool = false
var duck_escaped: bool = false
var duck_lifetime: float = 0.0
var wing_timer: float = 0.0

var flash_alpha: float = 0.0
var tap_alpha: float = 0.0
var tap_pos: Vector2 = Vector2.ZERO

var gun_recoil: float = 0.0
var gun_flash: float = 0.0
var ejected_shells: Array = []

var banner_text: String = ""
var banner_alpha: float = 0.0
var banner_color: Color = Color(0.2, 0.9, 0.3)

var current_decor: int = DECOR_FOREST
var decor_scroll: float = 0.0
var decor_scroll_speed: float = 40.0

var _best_score: int = 0
var _has_save: bool = false

var _last_tap_time: float = -100.0
var _last_frame: int = -1
var _screen: Vector2 = Vector2(1280.0, 720.0)
var _ready_done: bool = false

@onready var start_button: Button = $UILayer/StartButton
@onready var pause_button: Button = $UILayer/PauseButton
@onready var restart_button: Button = $UILayer/RestartButton
@onready var save_quit_button: Button = $UILayer/SaveQuitButton


func _ready() -> void:
	randomize()
	await get_tree().process_frame
	var s := get_viewport().get_visible_rect().size
	if s.x > 0.0 and s.y > 0.0:
		_screen = s
	_ready_done = true
	if start_button:
		start_button.pressed.connect(_on_start)
		start_button.visible = true
	if pause_button:
		pause_button.pressed.connect(_on_pause)
		pause_button.visible = false
	if restart_button:
		restart_button.pressed.connect(_on_restart)
		restart_button.visible = true
	if save_quit_button:
		save_quit_button.pressed.connect(_on_save_quit)
		save_quit_button.visible = true
	_load_save()
	queue_redraw()


func _load_save() -> void:
	var cfg := ConfigFile.new()
	var err := cfg.load(SAVE_PATH)
	if err == OK:
		_has_save = true
		_best_score = cfg.get_value(SAVE_SECTION, "best_score", 0)
		round_num = cfg.get_value(SAVE_SECTION, "round_num", 1)
		score = cfg.get_value(SAVE_SECTION, "score", 0)
		round_num = clampi(round_num, 1, MAX_LEVEL)
		score = maxi(score, 0)
	else:
		_has_save = false
		_best_score = 0
		round_num = 1
		score = 0
	current_weapon = mini((round_num - 1) / WEAPON_LEVEL_STEP, WEAPON_NAMES.size() - 1)


func _save_progress() -> void:
	var cfg := ConfigFile.new()
	cfg.load(SAVE_PATH)
	_best_score = maxi(_best_score, score)
	cfg.set_value(SAVE_SECTION, "best_score", _best_score)
	cfg.set_value(SAVE_SECTION, "round_num", round_num)
	cfg.set_value(SAVE_SECTION, "score", score)
	cfg.save(SAVE_PATH)
	_has_save = true


func _delete_save() -> void:
	var dir := DirAccess.open("user://")
	if dir and dir.file_exists("save.cfg"):
		dir.remove("save.cfg")
	_has_save = false


func _on_start() -> void:
	if game_started:
		game_paused = false
		if pause_button:
			pause_button.text = "Pause"
		return
	_load_save()
	game_started = true
	game_over = false
	game_paused = false
	if start_button:
		start_button.visible = false
	if pause_button:
		pause_button.visible = true
		pause_button.text = "Pause"
	start_round()


func _on_pause() -> void:
	if not game_started or game_over:
		return
	game_paused = not game_paused
	if pause_button:
		pause_button.text = "Reprendre" if game_paused else "Pause"


func _on_restart() -> void:
	_delete_save()
	score = 0
	round_num = 1
	game_started = true
	game_over = false
	game_paused = false
	current_weapon = 0
	banner_alpha = 0.0
	ejected_shells.clear()
	if start_button:
		start_button.visible = false
	if pause_button:
		pause_button.visible = true
		pause_button.text = "Pause"
	start_round()


func _on_save_quit() -> void:
	_save_progress()
	game_started = false
	game_paused = false
	game_over = false
	duck_alive = false
	duck_falling = false
	duck_escaped = false
	banner_alpha = 0.0
	ejected_shells.clear()
	if start_button:
		start_button.visible = true
	if pause_button:
		pause_button.visible = false
		pause_button.text = "Pause"
	queue_redraw()


func start_round() -> void:
	ducks_per_round = DUCKS_PER_ROUND_BASE + (round_num - 1) / 10
	ducks_to_pass = maxi(3, ducks_per_round - 2)
	ducks_hit_in_round = 0
	ducks_spawned_in_round = 0
	ducks_escaped_in_round = 0
	current_decor = (round_num - 1) % DECOR_COUNT
	var new_weapon := mini((round_num - 1) / WEAPON_LEVEL_STEP, WEAPON_NAMES.size() - 1)
	if new_weapon != current_weapon:
		current_weapon = new_weapon
		banner_text = "NOUVELLE ARME : " + WEAPON_NAMES[current_weapon] + " !"
		banner_color = Color(1.0, 0.8, 0.2)
		banner_alpha = 1.0
	_spawn_duck()


func _spawn_duck() -> void:
	if ducks_spawned_in_round >= ducks_per_round:
		_end_round()
		return
	ducks_spawned_in_round += 1
	duck_alive = true
	duck_falling = false
	duck_escaped = false
	duck_lifetime = DUCK_LIFETIME
	ammo = WEAPON_AMMO[current_weapon]
	var min_x := SPAWN_MARGIN_X
	var max_x := maxf(min_x + 1.0, _screen.x - SPAWN_MARGIN_X)
	duck_pos = Vector2(randf_range(min_x, max_x), _screen.y - 140.0)
	var base_speed := BASE_SPEED + (round_num - 1) * SPEED_PER_LEVEL
	base_speed = minf(base_speed, MAX_SPEED)
	var dir_x := -1.0 if randf() < 0.5 else 1.0
	duck_vel = Vector2(dir_x * base_speed, -base_speed * 0.75)


func _end_round() -> void:
	if ducks_hit_in_round >= ducks_to_pass:
		if round_num >= MAX_LEVEL:
			game_over = true
			duck_alive = false
			duck_falling = false
			duck_escaped = false
			_save_progress()
		else:
			banner_text = "MANCHE RÉUSSIE !"
			banner_color = Color(0.2, 0.9, 0.3)
			banner_alpha = 1.0
			round_num += 1
			_save_progress()
			start_round()
	else:
		game_over = true
		duck_alive = false
		duck_falling = false
		duck_escaped = false
		banner_text = "MANCHE RATÉE"
		banner_color = Color(1.0, 0.3, 0.3)
		banner_alpha = 1.0
		_save_progress()


func _on_duck_escaped() -> void:
	ducks_escaped_in_round += 1
	if ducks_escaped_in_round >= MAX_ESCAPED:
		game_over = true
		banner_text = "TROP DE CANARDS ÉCHAPPÉS !"
		banner_color = Color(1.0, 0.3, 0.3)
		banner_alpha = 1.0
		_save_progress()
	else:
		_spawn_duck()


func _process(delta: float) -> void:
	if not _ready_done:
		return
	wing_timer += delta * 12.0
	decor_scroll += delta * decor_scroll_speed
	if flash_alpha > 0.0:
		flash_alpha = maxf(0.0, flash_alpha - delta * 4.0)
	if tap_alpha > 0.0:
		tap_alpha = maxf(0.0, tap_alpha - delta * 3.0)
	if banner_alpha > 0.0:
		banner_alpha = maxf(0.0, banner_alpha - delta / ROUND_BANNER_DURATION)
	if gun_recoil > 0.0:
		gun_recoil = maxf(0.0, gun_recoil - delta * 8.0)
	if gun_flash > 0.0:
		gun_flash = maxf(0.0, gun_flash - delta * 12.0)

	var i := ejected_shells.size() - 1
	while i >= 0:
		var s: Dictionary = ejected_shells[i]
		s["vel"].y += 800.0 * delta
		s["pos"] += s["vel"] * delta
		s["rot"] += s["rot_speed"] * delta
		s["life"] -= delta
		if s["life"] <= 0.0:
			ejected_shells.remove_at(i)
		i -= 1

	if game_paused:
		queue_redraw()
		return

	if not game_started or game_over:
		queue_redraw()
		return

	if duck_alive:
		duck_pos += duck_vel * delta
		if not duck_escaped:
			if duck_pos.x <= 60.0 or duck_pos.x >= _screen.x - 60.0 or duck_pos.y <= SPAWN_MARGIN_TOP:
				duck_escaped = true
			elif duck_pos.y > _screen.y - SPAWN_MARGIN_BOTTOM:
				duck_pos.y = _screen.y - SPAWN_MARGIN_BOTTOM
				duck_vel.y = -absf(duck_vel.y)
			if duck_lifetime > 0.0:
				duck_lifetime -= delta
				if duck_lifetime <= 0.0:
					duck_escaped = true
		else:
			duck_vel = Vector2(0.0, -ESCAPE_SPEED)
			if duck_pos.y < -80.0:
				duck_alive = false
				_on_duck_escaped()
	elif duck_falling:
		duck_pos.y += FALL_SPEED * delta
		if duck_pos.y > _screen.y - GROUND_H + 10.0:
			duck_falling = false
			_spawn_duck()

	queue_redraw()


func _input(event: InputEvent) -> void:
	if not _ready_done or not game_started or game_paused or game_over:
		return
	var frame := Engine.get_process_frames()
	if frame == _last_frame:
		return
	var now := Time.get_ticks_msec() / 1000.0
	if now - _last_tap_time < 0.12:
		return

	var tapped := false
	if event is InputEventScreenTouch and event.pressed:
		tap_pos = event.position
		tapped = true
	elif event is InputEventMouseButton and event.pressed and event.button_index == MOUSE_BUTTON_LEFT:
		tap_pos = event.position
		tapped = true
	if not tapped:
		return

	_last_frame = frame
	_last_tap_time = now

	if duck_alive and not duck_escaped and ammo > 0:
		ammo -= 1
		flash_alpha = 0.65
		tap_alpha = 1.0
		gun_recoil = 1.0
		gun_flash = 1.0
		_spawn_shell()
		var hit_factor: float = WEAPON_HIT_FACTOR[current_weapon]
		if tap_pos.distance_to(duck_pos) <= DUCK_RADIUS * hit_factor:
			duck_alive = false
			duck_falling = true
			ducks_hit_in_round += 1
			score += 100 * round_num
		elif ammo == 0:
			duck_escaped = true


func _spawn_shell() -> void:
	var gun_base := Vector2(_screen.x - 240.0, _screen.y - 90.0)
	var shell := {
		"pos": gun_base + Vector2(0, -5),
		"vel": Vector2(randf_range(80.0, 140.0), randf_range(-320.0, -260.0)),
		"rot": 0.0,
		"rot_speed": randf_range(-8.0, 8.0),
		"life": 1.0
	}
	ejected_shells.append(shell)


func _draw() -> void:
	if not _ready_done:
		return
	var screen := _screen
	var font := ThemeDB.fallback_font

	_draw_decor(screen)
	_draw_duck_shadow()
	_draw_duck()
	_draw_gun()
	_draw_shells()

	draw_string(font, Vector2(40, 55), "NIVEAU " + str(round_num) + "/" + str(MAX_LEVEL), HORIZONTAL_ALIGNMENT_LEFT, -1, 32, Color.WHITE)
	draw_string(font, Vector2(screen.x - 320, 55), "SCORE: " + str(score), HORIZONTAL_ALIGNMENT_LEFT, -1, 32, Color.WHITE)
	draw_string(font, Vector2(screen.x - 320, 95), WEAPON_NAMES[current_weapon], HORIZONTAL_ALIGNMENT_LEFT, -1, 24, Color(1.0, 0.85, 0.3))
	for i in range(WEAPON_AMMO[current_weapon]):
		var col := Color(1.0, 0.85, 0.1) if i < ammo else Color(0.3, 0.3, 0.3, 0.5)
		draw_rect(Rect2(45 + i * 30, screen.y - 180, 18, 38), col)
	for i in range(ducks_per_round):
		var col := Color(0.9, 0.2, 0.2) if i < ducks_hit_in_round else Color(0.2, 0.2, 0.2, 0.6)
		draw_circle(Vector2(screen.x / 2.0 - (ducks_per_round * 20.0) + i * 40, screen.y - 160), 14, col)

	draw_string(font, Vector2(40, 95), "ÉCHAPPÉS: " + str(ducks_escaped_in_round) + "/" + str(MAX_ESCAPED), HORIZONTAL_ALIGNMENT_LEFT, -1, 24, Color(1.0, 0.5, 0.5))
	var current_speed := BASE_SPEED + (round_num - 1) * SPEED_PER_LEVEL
	current_speed = minf(current_speed, MAX_SPEED)
	var speed_mult := current_speed / BASE_SPEED
	draw_string(font, Vector2(40, 130), "VITESSE ×" + str(snapped(speed_mult, 0.1)), HORIZONTAL_ALIGNMENT_LEFT, -1, 22, Color(0.9, 0.9, 0.9))

	if flash_alpha > 0.0:
		draw_rect(Rect2(Vector2.ZERO, screen), Color(1, 1, 1, flash_alpha))
	if tap_alpha > 0.0:
		var c := Color(1, 0.2, 0.2, tap_alpha)
		draw_arc(tap_pos, 26.0, 0.0, TAU, 24, c, 3.0)
	if banner_alpha > 0.0:
		var bc := Color(banner_color.r, banner_color.g, banner_color.b, banner_alpha)
		draw_string(font, Vector2(screen.x / 2.0 - 220, 140), banner_text, HORIZONTAL_ALIGNMENT_CENTER, 440, 44, bc)

	if game_paused:
		draw_rect(Rect2(Vector2.ZERO, screen), Color(0, 0, 0, 0.5))
		draw_string(font, Vector2(screen.x / 2.0 - 160, screen.y / 2.0), "PAUSE", HORIZONTAL_ALIGNMENT_CENTER, 320, 64, Color.WHITE)

	if game_over:
		draw_rect(Rect2(Vector2.ZERO, screen), Color(0, 0, 0, 0.7))
		var title := "VICTOIRE !" if round_num >= MAX_LEVEL else "GAME OVER"
		draw_string(font, Vector2(screen.x / 2.0 - 180, screen.y / 2.0 - 60), title, HORIZONTAL_ALIGNMENT_CENTER, 360, 54, Color(1, 0.3, 0.3))
		draw_string(font, Vector2(screen.x / 2.0 - 260, screen.y / 2.0 - 10), "Score : " + str(score), HORIZONTAL_ALIGNMENT_CENTER, 520, 30, Color.WHITE)
		draw_string(font, Vector2(screen.x / 2.0 - 260, screen.y / 2.0 + 30), "Meilleur score : " + str(_best_score), HORIZONTAL_ALIGNMENT_CENTER, 520, 26, Color(0.9, 0.9, 0.9))

	if not game_started:
		draw_rect(Rect2(Vector2.ZERO, screen), Color(0, 0, 0, 0.5))
		draw_string(font, Vector2(screen.x / 2.0 - 260, screen.y / 2.0 - 120), "DUCK HUNT ANDROID", HORIZONTAL_ALIGNMENT_CENTER, 520, 48, Color.WHITE)
		draw_string(font, Vector2(screen.x / 2.0 - 260, screen.y / 2.0 - 60), "100 niveaux - 7 décors", HORIZONTAL_ALIGNMENT_CENTER, 520, 26, Color(0.9, 0.9, 0.9))
		if _has_save:
			draw_string(font, Vector2(screen.x / 2.0 - 260, screen.y / 2.0 - 20), "Sauvegarde : niveau " + str(round_num) + " - score " + str(score), HORIZONTAL_ALIGNMENT_CENTER, 520, 24, Color(1.0, 0.9, 0.4))
			draw_string(font, Vector2(screen.x / 2.0 - 260, screen.y / 2.0 + 20), "Meilleur score : " + str(_best_score), HORIZONTAL_ALIGNMENT_CENTER, 520, 24, Color(0.9, 0.9, 0.9))


func _draw_duck_shadow() -> void:
	if not (duck_alive or duck_falling):
		return
	var ground_y := _screen.y - GROUND_H + 20.0
	var dist := ground_y - duck_pos.y
	if dist < 0.0:
		return
	var factor := clampf(1.0 - dist / 500.0, 0.0, 1.0)
	if factor <= 0.0:
		return
	var shadow_w := 50.0 * factor
	var shadow_h := 10.0 * factor
	draw_set_transform(Vector2(duck_pos.x, ground_y), 0.0, Vector2(1.0, shadow_h / shadow_w))
	draw_circle(Vector2.ZERO, shadow_w * 0.5, Color(0, 0, 0, 0.25 * factor))
	draw_set_transform(Vector2.ZERO, 0.0, Vector2(1.0, 1.0))


func _draw_duck() -> void:
	if not (duck_alive or duck_falling):
		return
	var dir := -1.0 if duck_vel.x < 0.0 else 1.0

	draw_circle(duck_pos + Vector2(0, 0), 35, Color(0.15, 0.08, 0.03, 0.6))
	draw_circle(duck_pos + Vector2(24 * dir, -18), 21, Color(0.15, 0.08, 0.03, 0.6))

	draw_circle(duck_pos, 32, Color(0.55, 0.32, 0.14))
	draw_circle(duck_pos + Vector2(-6 * dir, 8), 20, Color(0.68, 0.45, 0.22))
	var tail := PackedVector2Array([
		duck_pos + Vector2(-30 * dir, -8),
		duck_pos + Vector2(-44 * dir, -18),
		duck_pos + Vector2(-28 * dir, 4)
	])
	draw_colored_polygon(tail, Color(0.35, 0.2, 0.08))

	draw_circle(duck_pos + Vector2(24 * dir, -18), 18, Color(0.08, 0.62, 0.18))
	draw_circle(duck_pos + Vector2(28 * dir, -24), 7, Color(0.25, 0.78, 0.32))

	var beak := PackedVector2Array([
		duck_pos + Vector2(38 * dir, -22),
		duck_pos + Vector2(58 * dir, -16),
		duck_pos + Vector2(38 * dir, -10)
	])
	draw_colored_polygon(beak, Color(1.0, 0.82, 0.0))
	draw_line(
		duck_pos + Vector2(38 * dir, -16),
		duck_pos + Vector2(56 * dir, -16),
		Color(0.6, 0.4, 0.0), 1.5
	)

	var eye_pos := duck_pos + Vector2(28 * dir, -22)
	draw_circle(eye_pos, 5, Color.WHITE)
	draw_circle(eye_pos + Vector2(1 * dir, 0), 3, Color.BLACK)
	draw_circle(eye_pos + Vector2(-1.5 * dir, -1.5), 1.2, Color.WHITE)

	var wing_angle := sin(wing_timer) * 0.6
	var wing_up := Vector2(0, -28).rotated(wing_angle * dir)
	var wing_down := Vector2(0, -18).rotated(wing_angle * dir * 0.6)
	var wing_color_dark := Color(0.35, 0.35, 0.4)
	var wing_color_light := Color(0.7, 0.7, 0.75)
	draw_colored_polygon(PackedVector2Array([
		duck_pos + Vector2(-12 * dir, -6),
		duck_pos + Vector2(8 * dir, -4),
		duck_pos + wing_down
	]), wing_color_dark)
	draw_colored_polygon(PackedVector2Array([
		duck_pos + Vector2(-14 * dir, -8),
		duck_pos + Vector2(10 * dir, -6),
		duck_pos + wing_up
	]), wing_color_light)
	draw_line(
		duck_pos + Vector2(-10 * dir, -7),
		duck_pos + wing_up,
		Color(0.5, 0.5, 0.55), 1.5
	)

	if duck_falling or duck_escaped:
		draw_line(
			duck_pos + Vector2(-6 * dir, 28),
			duck_pos + Vector2(-6 * dir, 42),
			Color(1.0, 0.55, 0.1), 3.0
		)
		draw_line(
			duck_pos + Vector2(6 * dir, 28),
			duck_pos + Vector2(6 * dir, 42),
			Color(1.0, 0.55, 0.1), 3.0
		)

	if duck_alive and not duck_escaped:
		var ratio := clampf(duck_lifetime / DUCK_LIFETIME, 0.0, 1.0)
		var bar_w := 60.0
		var bar_h := 5.0
		var bar_pos := duck_pos + Vector2(-bar_w * 0.5, -55)
		draw_rect(Rect2(bar_pos, Vector2(bar_w, bar_h)), Color(0, 0, 0, 0.5))
		var bar_color := Color(0.2, 0.9, 0.3) if ratio > 0.5 else (Color(1.0, 0.8, 0.2) if ratio > 0.25 else Color(1.0, 0.3, 0.3))
		draw_rect(Rect2(bar_pos, Vector2(bar_w * ratio, bar_h)), bar_color)


func _draw_gun() -> void:
	if not game_started or game_over:
		return
	var base := Vector2(_screen.x - 140.0, _screen.y - 90.0)
	var recoil_offset := Vector2(0, gun_recoil * 12.0)
	var gun_pos := base + recoil_offset

	var barrel_color: Color = Color(0.25, 0.25, 0.3)
	var barrel_light: Color = Color(0.45, 0.45, 0.5)
	var barrel_width: float = 120.0
	var barrel_height: float = 16.0
	match current_weapon:
		0:
			barrel_color = Color(0.25, 0.25, 0.3)
			barrel_light = Color(0.45, 0.45, 0.5)
		1:
			barrel_color = Color(0.2, 0.3, 0.4)
			barrel_light = Color(0.4, 0.5, 0.6)
		2:
			barrel_color = Color(0.35, 0.2, 0.15)
			barrel_light = Color(0.55, 0.35, 0.25)
		3:
			barrel_color = Color(0.1, 0.1, 0.15)
			barrel_light = Color(0.3, 0.3, 0.4)
			barrel_width = 140.0
		4:
			barrel_color = Color(0.15, 0.25, 0.2)
			barrel_light = Color(0.3, 0.45, 0.35)
			barrel_width = 130.0
		5:
			barrel_color = Color(0.4, 0.15, 0.15)
			barrel_light = Color(0.6, 0.3, 0.3)
			barrel_width = 150.0
			barrel_height = 20.0

	var stock := PackedVector2Array([
		gun_pos + Vector2(-10, 10),
		gun_pos + Vector2(-80, 40),
		gun_pos + Vector2(-90, 60),
		gun_pos + Vector2(-40, 60),
		gun_pos + Vector2(10, 30)
	])
	draw_colored_polygon(stock, Color(0.45, 0.25, 0.1))
	draw_line(
		gun_pos + Vector2(-10, 12),
		gun_pos + Vector2(-75, 40),
		Color(0.6, 0.35, 0.15), 2.0
	)

	draw_rect(Rect2(gun_pos + Vector2(-barrel_width, -barrel_height * 0.5), Vector2(barrel_width, barrel_height)), barrel_color)
	draw_rect(Rect2(gun_pos + Vector2(-barrel_width, -barrel_height * 0.5), Vector2(barrel_width, 4)), barrel_light)
	draw_circle(gun_pos + Vector2(-barrel_width, 0), 9, Color(0.15, 0.15, 0.2))
	draw_circle(gun_pos + Vector2(-barrel_width, 0), 5, Color(0.05, 0.05, 0.08))

	draw_circle(gun_pos + Vector2(-10, 35), 6, Color(0.2, 0.2, 0.2))
	draw_circle(gun_pos + Vector2(-10, 35), 3, Color(0.5, 0.5, 0.5))

	if gun_flash > 0.0:
		var flash_pos := gun_pos + Vector2(-barrel_width, 0)
		var flash_color := Color(1.0, 0.9, 0.3, gun_flash)
		draw_circle(flash_pos, 14.0 * gun_flash, flash_color)
		draw_circle(flash_pos, 8.0 * gun_flash, Color(1.0, 0.5, 0.1, gun_flash))
		for i in range(5):
			var angle := -PI / 2.0 + (i - 2) * 0.4
			var dist := 25.0 * gun_flash
			draw_circle(
				flash_pos + Vector2(cos(angle), sin(angle)) * dist,
				3.0 * gun_flash,
				Color(1.0, 0.7, 0.2, gun_flash * 0.7)
			)


func _draw_shells() -> void:
	for s in ejected_shells:
		var pos: Vector2 = s["pos"]
		var rot: float = s["rot"]
		var alpha: float = clampf(s["life"], 0.0, 1.0)
		var shell_w := 10.0
		var shell_h := 4.0
		var dir := Vector2(cos(rot), sin(rot))
		var perp := Vector2(-dir.y, dir.x)
		var p1 := pos - dir * shell_w * 0.5 - perp * shell_h * 0.5
		var p2 := pos + dir * shell_w * 0.5 - perp * shell_h * 0.5
		var p3 := pos + dir * shell_w * 0.5 + perp * shell_h * 0.5
		var p4 := pos - dir * shell_w * 0.5 + perp * shell_h * 0.5
		draw_colored_polygon(PackedVector2Array([p1, p2, p3, p4]), Color(1.0, 0.85, 0.2, alpha))
		var outline := Color(0.6, 0.4, 0.1, alpha)
		draw_line(p1, p2, outline, 1.0)
		draw_line(p2, p3, outline, 1.0)
		draw_line(p3, p4, outline, 1.0)
		draw_line(p4, p1, outline, 1.0)
		draw_circle(pos - perp * 0.5, 1.2, Color(1, 1, 0.8, alpha * 0.8))


func _draw_decor(screen: Vector2) -> void:
	match current_decor:
		DECOR_FOREST:
			_draw_forest(screen)
		DECOR_LAKE:
			_draw_lake(screen)
		DECOR_RIVER:
			_draw_river(screen)
		DECOR_DESERT:
			_draw_desert(screen)
		DECOR_SNOW:
			_draw_snow(screen)
		DECOR_BEACH:
			_draw_beach(screen)
		DECOR_NIGHT:
			_draw_night(screen)


func _draw_sky_gradient(screen: Vector2, top: Color, bottom: Color) -> void:
	var bands := 12
	var band_h := screen.y / float(bands)
	for i in range(bands):
		var t := float(i) / float(bands - 1)
		var c := top.lerp(bottom, t)
		draw_rect(Rect2(0, i * band_h, screen.x, band_h + 1), c)


func _draw_sun(pos: Vector2, radius: float, color: Color) -> void:
	draw_circle(pos, radius * 1.8, Color(color.r, color.g, color.b, 0.15))
	draw_circle(pos, radius * 1.4, Color(color.r, color.g, color.b, 0.25))
	draw_circle(pos, radius, color)


func _draw_cloud(pos: Vector2, scale_factor: float) -> void:
	var r := 40.0 * scale_factor
	draw_circle(pos + Vector2(0, 6 * scale_factor), r * 1.05, Color(0.6, 0.6, 0.7, 0.4))
	draw_circle(pos + Vector2(r, 6 * scale_factor), r * 1.3, Color(0.6, 0.6, 0.7, 0.4))
	draw_circle(pos + Vector2(2 * r, 6 * scale_factor), r * 0.95, Color(0.6, 0.6, 0.7, 0.4))
	draw_circle(pos, r, Color.WHITE)
	draw_circle(pos + Vector2(r, 0), r * 1.25, Color.WHITE)
	draw_circle(pos + Vector2(2 * r, 0), r * 0.9, Color.WHITE)
	draw_circle(pos + Vector2(-r * 0.3, -r * 0.3), r * 0.4, Color(1, 1, 1, 0.6))


func _draw_grass_details(screen: Vector2, ground_color: Color, grass_color: Color, count: int) -> void:
	for i in range(count):
		var seed_x := float(i) * 137.0
		var gx := fmod(seed_x + decor_scroll, screen.x + 100.0) - 50.0
		var gy := screen.y - GROUND_H + 20.0 + (i % 5) * 15.0
		var gh := 12.0 + (i % 3) * 4.0
		draw_line(Vector2(gx, gy), Vector2(gx - 3.0, gy - gh), grass_color, 2.0)
		draw_line(Vector2(gx, gy), Vector2(gx + 3.0, gy - gh), grass_color, 2.0)


func _draw_flowers(screen: Vector2, count: int) -> void:
	var colors: Array = [Color(1, 0.2, 0.2), Color(1, 0.9, 0.2), Color(1, 1, 1), Color(1, 0.5, 0.8)]
	for i in range(count):
		var seed_x := float(i) * 211.0
		var fx := fmod(seed_x + decor_scroll, screen.x + 100.0) - 50.0
		var fy := screen.y - GROUND_H + 30.0 + (i % 4) * 18.0
		var c: Color = colors[i % colors.size()]
		draw_circle(Vector2(fx, fy), 4.0, c)
		draw_circle(Vector2(fx, fy), 1.5, Color(1, 0.9, 0.3))


func _draw_pebbles(screen: Vector2, count: int) -> void:
	for i in range(count):
		var seed_x := float(i) * 173.0
		var px := fmod(seed_x + decor_scroll, screen.x + 100.0) - 50.0
		var py := screen.y - GROUND_H + 40.0 + (i % 4) * 20.0
		var r := 3.0 + (i % 3) * 1.5
		draw_circle(Vector2(px, py), r, Color(0.5, 0.5, 0.55))
		draw_circle(Vector2(px - r * 0.3, py - r * 0.3), r * 0.4, Color(0.7, 0.7, 0.75))


func _draw_forest(screen: Vector2) -> void:
	_draw_sky_gradient(screen, Color(0.3, 0.65, 0.95), Color(0.7, 0.9, 1.0))
	_draw_sun(Vector2(screen.x * 0.8, 110), 50, Color(1.0, 0.9, 0.4))
	var cloud_offset := fmod(decor_scroll * 0.3, screen.x + 300.0)
	for i in range(3):
		var cx := fmod(cloud_offset + i * 500.0, screen.x + 300.0) - 150.0
		_draw_cloud(Vector2(cx, 120), 1.0)
	var tree_offset := fmod(decor_scroll, 200.0)
	for i in range(8):
		var tx := i * 200.0 - tree_offset
		if tx < -100.0 or tx > screen.x + 100.0:
			continue
		var th := 180.0 + (i % 3) * 40.0
		draw_rect(Rect2(tx - 15.0, screen.y - GROUND_H - th, 30.0, th), Color(0.35, 0.22, 0.1))
		draw_circle(Vector2(tx, screen.y - GROUND_H - th - 30.0), 70.0, Color(0.1, 0.5, 0.15))
		draw_circle(Vector2(tx - 40.0, screen.y - GROUND_H - th - 10.0), 50.0, Color(0.15, 0.6, 0.2))
		draw_circle(Vector2(tx + 40.0, screen.y - GROUND_H - th - 10.0), 50.0, Color(0.15, 0.6, 0.2))
	draw_rect(Rect2(0, screen.y - GROUND_H, screen.x, GROUND_H), Color(0.15, 0.55, 0.18))
	draw_rect(Rect2(0, screen.y - 80, screen.x, 80), Color(0.55, 0.35, 0.15))
	_draw_grass_details(screen, Color(0.15, 0.55, 0.18), Color(0.1, 0.4, 0.12), 20)
	_draw_flowers(screen, 8)
	_draw_pebbles(screen, 6)


func _draw_lake(screen: Vector2) -> void:
	_draw_sky_gradient(screen, Color(0.45, 0.75, 1.0), Color(0.8, 0.95, 1.0))
	_draw_sun(Vector2(screen.x * 0.2, 110), 50, Color(1.0, 0.9, 0.4))
	draw_colored_polygon(PackedVector2Array([Vector2(0, screen.y - GROUND_H), Vector2(200, screen.y - GROUND_H - 250), Vector2(400, screen.y - GROUND_H)]), Color(0.5, 0.55, 0.65))
	draw_colored_polygon(PackedVector2Array([Vector2(350, screen.y - GROUND_H), Vector2(600, screen.y - GROUND_H - 300), Vector2(850, screen.y - GROUND_H)]), Color(0.55, 0.6, 0.7))
	draw_colored_polygon(PackedVector2Array([Vector2(800, screen.y - GROUND_H), Vector2(1050, screen.y - GROUND_H - 260), Vector2(1280, screen.y - GROUND_H)]), Color(0.5, 0.55, 0.65))
	draw_rect(Rect2(0, screen.y - GROUND_H, screen.x, GROUND_H), Color(0.2, 0.5, 0.75))
	for i in range(12):
		var ry := screen.y - GROUND_H + 10.0 + i * 9.0
		var rx := fmod(decor_scroll * 2.0 + i * 120.0, screen.x + 100.0) - 100.0
		draw_rect(Rect2(rx, ry, 60.0, 3.0), Color(0.4, 0.7, 0.9, 0.6))
	for i in range(10):
		draw_rect(Rect2(i * 140.0 + 40.0, screen.y - GROUND_H - 80.0, 6.0, 80.0), Color(0.3, 0.5, 0.2))
	_draw_pebbles(screen, 8)


func _draw_river(screen: Vector2) -> void:
	_draw_sky_gradient(screen, Color(0.35, 0.7, 0.95), Color(0.75, 0.92, 1.0))
	_draw_sun(Vector2(screen.x * 0.5, 90), 45, Color(1.0, 0.9, 0.4))
	draw_colored_polygon(PackedVector2Array([Vector2(0, screen.y - GROUND_H), Vector2(300, screen.y - GROUND_H - 180), Vector2(600, screen.y - GROUND_H)]), Color(0.3, 0.55, 0.3))
	draw_colored_polygon(PackedVector2Array([Vector2(500, screen.y - GROUND_H), Vector2(900, screen.y - GROUND_H - 220), Vector2(1280, screen.y - GROUND_H)]), Color(0.25, 0.5, 0.25))
	draw_rect(Rect2(0, screen.y - GROUND_H, screen.x, GROUND_H), Color(0.25, 0.6, 0.85))
	for i in range(15):
		var ry := screen.y - GROUND_H + 5.0 + i * 8.0
		var rx := fmod(decor_scroll * 3.0 + i * 90.0, screen.x + 80.0) - 80.0
		draw_rect(Rect2(rx, ry, 40.0, 3.0), Color(0.6, 0.85, 1.0, 0.7))
	draw_rect(Rect2(0, screen.y - 80, screen.x, 80), Color(0.5, 0.35, 0.2))
	_draw_grass_details(screen, Color(0.5, 0.35, 0.2), Color(0.15, 0.45, 0.15), 15)
	_draw_pebbles(screen, 6)


func _draw_desert(screen: Vector2) -> void:
	_draw_sky_gradient(screen, Color(0.8, 0.55, 0.3), Color(1.0, 0.9, 0.6))
	_draw_sun(Vector2(screen.x * 0.75, 110), 60, Color(1.0, 0.95, 0.5))
	var dune_offset := fmod(decor_scroll * 0.5, 400.0)
	for i in range(4):
		var dx := i * 400.0 - dune_offset
		if dx < -400.0 or dx > screen.x + 200.0:
			continue
		draw_colored_polygon(PackedVector2Array([Vector2(dx - 200, screen.y - GROUND_H), Vector2(dx + 100, screen.y - GROUND_H - 120), Vector2(dx + 400, screen.y - GROUND_H)]), Color(0.8, 0.65, 0.35))
	var cactus_offset := fmod(decor_scroll * 0.8, 350.0)
	for i in range(4):
		var cx := i * 350.0 - cactus_offset + 80.0
		if cx < -50.0 or cx > screen.x + 50.0:
			continue
		var ch := 90.0 + (i % 2) * 30.0
		draw_rect(Rect2(cx, screen.y - GROUND_H - ch, 18.0, ch), Color(0.2, 0.55, 0.25))
		draw_rect(Rect2(cx - 20.0, screen.y - GROUND_H - ch + 30.0, 12.0, 30.0), Color(0.2, 0.55, 0.25))
		draw_rect(Rect2(cx + 24.0, screen.y - GROUND_H - ch + 40.0, 12.0, 25.0), Color(0.2, 0.55, 0.25))
	draw_rect(Rect2(0, screen.y - GROUND_H, screen.x, GROUND_H), Color(0.9, 0.75, 0.45))
	for i in range(8):
		var ry := screen.y - GROUND_H + 20.0 + i * 12.0
		var rx := fmod(decor_scroll * 2.0 + i * 160.0, screen.x + 100.0) - 100.0
		draw_rect(Rect2(rx, ry, 50.0, 2.0), Color(0.8, 0.65, 0.35))
	_draw_pebbles(screen, 10)


func _draw_snow(screen: Vector2) -> void:
	_draw_sky_gradient(screen, Color(0.55, 0.65, 0.75), Color(0.85, 0.9, 0.95))
	_draw_sun(Vector2(screen.x * 0.3, 100), 40, Color(1.0, 1.0, 0.95))
	draw_colored_polygon(PackedVector2Array([Vector2(0, screen.y - GROUND_H), Vector2(250, screen.y - GROUND_H - 320), Vector2(500, screen.y - GROUND_H)]), Color(0.85, 0.9, 0.98))
	draw_colored_polygon(PackedVector2Array([Vector2(250, screen.y - GROUND_H - 320), Vector2(350, screen.y - GROUND_H - 260), Vector2(380, screen.y - GROUND_H - 220), Vector2(250, screen.y - GROUND_H - 240), Vector2(120, screen.y - GROUND_H - 220), Vector2(150, screen.y - GROUND_H - 260)]), Color(0.7, 0.78, 0.88))
	draw_colored_polygon(PackedVector2Array([Vector2(700, screen.y - GROUND_H), Vector2(1000, screen.y - GROUND_H - 350), Vector2(1280, screen.y - GROUND_H)]), Color(0.85, 0.9, 0.98))
	draw_colored_polygon(PackedVector2Array([Vector2(1000, screen.y - GROUND_H - 350), Vector2(1100, screen.y - GROUND_H - 280), Vector2(1120, screen.y - GROUND_H - 230), Vector2(1000, screen.y - GROUND_H - 260), Vector2(880, screen.y - GROUND_H - 230), Vector2(900, screen.y - GROUND_H - 280)]), Color(0.7, 0.78, 0.88))
	var pine_offset := fmod(decor_scroll, 220.0)
	for i in range(6):
		var px := i * 220.0 - pine_offset + 60.0
		if px < -60.0 or px > screen.x + 60.0:
			continue
		var ph := 130.0 + (i % 2) * 30.0
		draw_rect(Rect2(px - 6.0, screen.y - GROUND_H - ph + 40.0, 12.0, ph), Color(0.12, 0.35, 0.2))
		draw_colored_polygon(PackedVector2Array([Vector2(px - 35.0, screen.y - GROUND_H - ph + 60.0), Vector2(px, screen.y - GROUND_H - ph - 20.0), Vector2(px + 35.0, screen.y - GROUND_H - ph + 60.0)]), Color(0.12, 0.35, 0.2))
		draw_circle(Vector2(px, screen.y - GROUND_H - ph - 10.0), 8.0, Color(0.9, 0.95, 1.0))
	draw_rect(Rect2(0, screen.y - GROUND_H, screen.x, GROUND_H), Color(0.95, 0.97, 1.0))
	for i in range(25):
		var fx := fmod(decor_scroll * 1.5 + i * 97.0, screen.x)
		var fy := fmod(i * 53.0 + decor_scroll * 0.7, screen.y - 20.0) + 10.0
		draw_circle(Vector2(fx, fy), 2.5, Color(1, 1, 1, 0.8))
	_draw_pebbles(screen, 6)


func _draw_beach(screen: Vector2) -> void:
	_draw_sky_gradient(screen, Color(0.3, 0.75, 0.95), Color(0.7, 0.95, 1.0))
	_draw_sun(Vector2(screen.x * 0.85, 100), 55, Color(1.0, 0.9, 0.4))
	draw_rect(Rect2(0, screen.y - GROUND_H - 60.0, screen.x, 60.0), Color(0.2, 0.65, 0.85))
	for i in range(10):
		var wx := fmod(decor_scroll * 2.0 + i * 140.0, screen.x + 120.0) - 120.0
		var wy := screen.y - GROUND_H - 50.0 + (i % 3) * 15.0
		draw_rect(Rect2(wx, wy, 80.0, 4.0), Color(0.55, 0.85, 0.95))
	draw_rect(Rect2(0, screen.y - GROUND_H, screen.x, GROUND_H), Color(0.95, 0.9, 0.7))
	var palm_offset := fmod(decor_scroll, 400.0)
	for i in range(3):
		var px := i * 400.0 - palm_offset + 150.0
		if px < -80.0 or px > screen.x + 80.0:
			continue
		var ph := 200.0
		draw_rect(Rect2(px - 6.0, screen.y - GROUND_H - ph, 12.0, ph), Color(0.45, 0.3, 0.15))
		for j in range(5):
			var angle := -PI + j * (PI / 4.0)
			var lx := px + cos(angle) * 70.0
			var ly := screen.y - GROUND_H - ph + sin(angle) * 40.0
			draw_colored_polygon(PackedVector2Array([Vector2(px, screen.y - GROUND_H - ph), Vector2(lx, ly - 8.0), Vector2(lx, ly + 8.0)]), Color(0.15, 0.6, 0.25))
		draw_circle(Vector2(px, screen.y - GROUND_H - ph + 10.0), 7.0, Color(0.55, 0.35, 0.15))
	_draw_pebbles(screen, 8)
	_draw_flowers(screen, 4)


func _draw_night(screen: Vector2) -> void:
	_draw_sky_gradient(screen, Color(0.02, 0.03, 0.1), Color(0.15, 0.2, 0.4))
	for i in range(40):
		var sx := fmod(i * 173.0, screen.x)
		var sy := fmod(i * 91.0, 300.0) + 20.0
		draw_circle(Vector2(sx, sy), 1.5, Color.WHITE)
	draw_circle(Vector2(screen.x - 180, 130), 45, Color(0.95, 0.95, 0.8))
	draw_circle(Vector2(screen.x - 160, 120), 38, Color(0.02, 0.03, 0.1))
	var hill_offset := fmod(decor_scroll * 0.6, 500.0)
	for i in range(3):
		var hx := i * 500.0 - hill_offset - 100.0
		draw_colored_polygon(PackedVector2Array([Vector2(hx, screen.y - GROUND_H), Vector2(hx + 250, screen.y - GROUND_H - 160), Vector2(hx + 500, screen.y - GROUND_H)]), Color(0.08, 0.15, 0.1))
	draw_rect(Rect2(0, screen.y - GROUND_H, screen.x, GROUND_H), Color(0.05, 0.1, 0.08))
	_draw_pebbles(screen, 6)
