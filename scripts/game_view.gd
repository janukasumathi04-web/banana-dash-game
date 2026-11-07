class_name GameView
extends Control

signal caught

const W := 1280.0
const GROUND_Y := 560.0
const PLAYER_X := 220.0
const GRAVITY := 2300.0
const JUMP_V := 860.0
const SCALE := 1.3
const SPEEDS := [460.0, 676.0, 1064.0]       
const PHASE_START := [0, 100, 300]        
const ANSWER_TIME := [30, 20, 10]           
const PHASE_NAMES := ["WARM-UP", "GETTING HOT", "FULL SPRINT"]
const PHASE_COLORS := [Color("BFE8A8"), Color("FFD23F"), Color("FFB4A8")]
const SCORE_PER_PIXEL := 0.05

var running := false
var paused := false
var score := 0.0
var hi := 0
var phase := 1
var speed := 360.0
var py := 0.0          
var vy := 0.0
var invuln := 0.0
var t := 0.0
var hint_t := 0.0
var spawn_in := 900.0
var obstacles: Array = []   # {x: float, n: int}
var clouds: Array = []
var marks: Array = []


func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	for i in 4:
		clouds.append(Vector2(randf() * W, 110.0 + randf() * 150.0))
	for i in 14:
		marks.append(Vector2(randf() * W, 20.0 + randf() * 40.0))


func start(hi_score: int) -> void:
	score = 0.0
	hi = hi_score
	phase = 1
	speed = SPEEDS[0]
	py = 0.0
	vy = 0.0
	invuln = 0.0
	t = 0.0
	hint_t = 5.0
	spawn_in = 900.0
	obstacles.clear()
	running = true
	paused = false


func resume_after_correct() -> void:
	obstacles = obstacles.filter(func(o: Dictionary) -> bool: return o["x"] > PLAYER_X + 320.0)
	invuln = 1.5
	score += 50.0
	running = true


func jump() -> void:
	if running and not paused and py <= 0.5:
		vy = JUMP_V


func _unhandled_input(event: InputEvent) -> void:
	if not visible or not running:
		return
	if event is InputEventKey and event.pressed and not event.echo:
		match event.keycode:
			KEY_SPACE, KEY_UP, KEY_W:
				if paused:
					paused = false
				else:
					jump()
				get_viewport().set_input_as_handled()
			KEY_F2:
				if OS.is_debug_build():   # test helper, does nothing in the release build
					score += 500.0
			KEY_P, KEY_ESCAPE:
				paused = not paused
				get_viewport().set_input_as_handled()
	elif event is InputEventMouseButton and event.pressed and event.button_index == MOUSE_BUTTON_LEFT:
		if paused:
			paused = false
		else:
			jump()


func phase_for(sc: float) -> int:
	if sc >= PHASE_START[2]:
		return 3
	if sc >= PHASE_START[1]:
		return 2
	return 1


func _process(delta: float) -> void:
	if not visible:
		return
	if running and not paused:
		_step(delta)
	queue_redraw()


func _step(dt: float) -> void:
	t += dt
	hint_t = maxf(0.0, hint_t - dt)
	phase = phase_for(score)
	speed = move_toward(speed, SPEEDS[phase - 1], 260.0 * dt)
	score += speed * dt * SCORE_PER_PIXEL
	if score > hi:
		hi = int(score)

	vy -= GRAVITY * dt
	py += vy * dt
	if py <= 0.0:
		py = 0.0
		vy = 0.0

	spawn_in -= speed * dt
	if spawn_in <= 0.0:
		obstacles.append({"x": W + 80.0, "n": 2 if randf() < 0.3 else 1})
		var jump_span := speed * (2.0 * JUMP_V / GRAVITY)
		spawn_in = jump_span + randf_range(280.0, 560.0)

	for o in obstacles:
		o["x"] -= speed * dt
	obstacles = obstacles.filter(func(o: Dictionary) -> bool: return o["x"] > -200.0)

	for c in clouds.size():
		var p: Vector2 = clouds[c]
		p.x -= speed * 0.08 * dt
		if p.x < -160.0:
			p.x = W + 40.0
		clouds[c] = p
	for m in marks.size():
		var p: Vector2 = marks[m]
		p.x -= speed * dt
		if p.x < -60.0:
			p.x = W + randf() * 100.0
		marks[m] = p

	if invuln > 0.0:
		invuln -= dt
		return
	var me := Rect2(PLAYER_X - 14.0, GROUND_Y - py - 58.0, 28.0, 56.0)
	for o in obstacles:
		for k in int(o["n"]):
			var zx: float = o["x"] + k * 64.0
			if me.intersects(Rect2(zx - 16.0, GROUND_Y - 70.0, 36.0, 70.0)):
				running = false
				caught.emit()
				return


func _draw() -> void:
	var font := ThemeDB.fallback_font
	draw_rect(Rect2(0, 0, W, 720), Ui.CREAM)
	for c in clouds:
		draw_rect(Rect2(c.x, c.y, 110, 16), Color("DDD9C8"))
		draw_rect(Rect2(c.x + 24, c.y - 16, 56, 16), Color("DDD9C8"))
	draw_rect(Rect2(0, GROUND_Y, W, 4), Ui.INK)
	for m in marks:
		draw_rect(Rect2(m.x, GROUND_Y + m.y, 18 + int(m.y) % 3 * 12, 4), Ui.INK)

	for o in obstacles:
		for k in int(o["n"]):
			Sprites.zombie(self, Vector2(o["x"] + k * 64.0, GROUND_Y), SCALE, t + k * 0.7)
	var blink := invuln > 0.0 and int(invuln * 10.0) % 2 == 0
	if not blink:
		Sprites.runner(self, Vector2(PLAYER_X, GROUND_Y - py), SCALE, t, py > 0.5)

	# HUD bar
	draw_rect(Rect2(0, 0, W, 72), Ui.INK)
	var tag := Rect2(40, 18, 260, 36)
	draw_rect(tag, PHASE_COLORS[phase - 1])
	draw_string(font, Vector2(tag.position.x, 43), "PHASE %d · %s" % [phase, PHASE_NAMES[phase - 1]], HORIZONTAL_ALIGNMENT_CENTER, tag.size.x, 17, Ui.INK)
	draw_string(font, Vector2(330, 42), "Speed", HORIZONTAL_ALIGNMENT_LEFT, -1, 15, Color.WHITE)
	for i in 3:
		draw_rect(Rect2(392 + i * 34, 31, 28, 10), Ui.BANANA if i < phase else Ui.MUTE)
	draw_string(font, Vector2(520, 42), "Answer time if caught: %d s" % ANSWER_TIME[phase - 1], HORIZONTAL_ALIGNMENT_LEFT, -1, 15, Ui.BANANA)
	draw_string(font, Vector2(820, 40), "HI %05d" % hi, HORIZONTAL_ALIGNMENT_RIGHT, 150, 18, Color("9AA3B5"))
	draw_string(font, Vector2(990, 46), "%05d" % int(score), HORIZONTAL_ALIGNMENT_RIGHT, 170, 34, Ui.BANANA)
	draw_string(font, Vector2(1180, 42), "P = pause", HORIZONTAL_ALIGNMENT_LEFT, -1, 14, Color("9AA3B5"))

	if hint_t > 0.0:
		draw_string(font, Vector2(0, 640), "Space, Up arrow, click or tap to jump", HORIZONTAL_ALIGNMENT_CENTER, W, 20, Ui.MUTE)
	if paused:
		draw_rect(Rect2(0, 72, W, 648), Color(0.09, 0.125, 0.18, 0.7))
		draw_string(font, Vector2(0, 360), "PAUSED", HORIZONTAL_ALIGNMENT_CENTER, W, 44, Color.WHITE)
		draw_string(font, Vector2(0, 410), "Press P, Space or click to resume", HORIZONTAL_ALIGNMENT_CENTER, W, 20, Ui.BANANA)
