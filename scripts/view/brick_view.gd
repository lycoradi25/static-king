class_name BrickView
extends Node2D
## 체스 벽돌깨기 시범판 화면 (12-02, scenes/brick.tscn). 규칙은 rules/brick.gd 에 묻고 events 로 손맛을 낸다.
## 조작: 마우스 · A/D · ←/→ = 내 킹 (패들) · 클릭 · 스페이스 = 쏘기 · 1~5 = 쏠 기물 고르기 · R = 다시 · T = 자동 구경
## 시험용 (디버그 빌드만): -- --shot=out/a.png --t=4 --seed=3 --army=R,N,B (자동 조종으로 t 초 뒤 찍음)

const OFF := Vector2(400, 30)
const BLACK := {"P": "♟", "N": "♞", "B": "♝", "R": "♜", "Q": "♛", "K": "♚"}
const WHITE := {"P": "♙", "N": "♘", "B": "♗", "R": "♖", "Q": "♕"}
const NAME := {"P": "폰", "N": "나이트", "B": "비숍", "R": "룩", "Q": "퀸", "K": "킹"}
const KEYS := ["P", "N", "B", "R", "Q"]
const BRICK_COL := {"P": Color("5d5677"), "N": Color("6f4f9a"), "B": Color("2f6f99"), "R": Color("9a5530"),
	"Q": Color("b0305e"), "K": Color("c99a2e")}
const BALL_COL := {"P": Color("f2efe6"), "N": Color("c9b6ff"), "B": Color("8fd3ff"), "R": Color("ffb36b"), "Q": Color("ff7fb0")}
const HELP := {"P": "기본 · 맨 위에 닿으면 퀸 승급", "N": "벽돌을 맞히면 L 자로 앞줄 건너뜀",
	"B": "늘 45도로만 튐", "R": "가로 · 세로로 날면 관통", "Q": "모두 관통 · 피해 2"}

var g: BrickGame
var fx := BrickFx.new()
var sfx: BrickSfx
var font: Font
var glyph: Font
var seed_v := 1
var army_arg: Array = []
var auto := false
var _acc := 0.0
var freeze := 0.0
var shake := 0.0
var red := 0.0
var squash := 0.0
var flash := {}
var trail: Array[Vector2] = []
var _shot := ""
var _shot_t := 4.0
var _clock := 0.0

func _ready() -> void:
	var args := {}
	for a in OS.get_cmdline_user_args():
		var kv := a.trim_prefix("--").split("=", true, 1)
		args[kv[0]] = kv[1] if kv.size() > 1 else "1"
	font = load("res://assets/fonts/Galmuri11-Bold.ttf")
	glyph = load("res://assets/fonts/DejaVuSans.ttf")
	sfx = BrickSfx.new()
	add_child(sfx)
	seed_v = int(args.get("seed", str(randi() % 100000)))
	if args.has("army"):
		army_arg = str(args["army"]).split(",")
	if OS.is_debug_build() and args.has("shot"):
		_shot = args["shot"]
		_shot_t = float(args.get("t", "4"))
		auto = true
	_restart()

func _restart() -> void:
	g = BrickGame.new(seed_v, army_arg)
	seed_v += 1
	fx = BrickFx.new()
	flash.clear()
	trail.clear()
	freeze = 0.0

func _unhandled_input(ev: InputEvent) -> void:
	if ev is InputEventMouseMotion and not auto:
		g.target_x = ev.position.x - OFF.x
	elif ev is InputEventMouseButton and ev.pressed and ev.button_index == MOUSE_BUTTON_LEFT:
		_launch()
	elif ev is InputEventKey and ev.pressed and not ev.echo:
		match ev.keycode:
			KEY_SPACE, KEY_W, KEY_UP: _launch()
			KEY_R: _restart()
			KEY_T: auto = not auto
			KEY_1, KEY_2, KEY_3, KEY_4, KEY_5: g.pick(KEYS[ev.keycode - KEY_1])

func _launch() -> void:
	if g.state == "win" or g.state == "mate":
		_restart()
	else:
		g.launch(-12.0)

func _process(dt: float) -> void:
	_clock += dt
	var mv := Input.get_axis("ui_left", "ui_right")
	if Input.is_key_pressed(KEY_A): mv = -1.0
	if Input.is_key_pressed(KEY_D): mv = 1.0
	if mv != 0.0 and not auto:
		g.target_x = clampf(g.paddle_x + mv * 760.0 * dt, 0.0, g.W)
	shake = maxf(0.0, shake - dt * 40.0) * pow(0.02, dt)
	red = maxf(0.0, red - dt * 2.5)
	squash = maxf(0.0, squash - dt * 6.0)
	for id in flash.keys():
		flash[id] -= dt
		if flash[id] <= 0.0:
			flash.erase(id)
	if freeze > 0.0:
		freeze -= dt
	else:
		fx.update(dt)
		_acc += minf(dt, 0.05)
		while _acc >= BrickGame.STEP and freeze <= 0.0:
			_acc -= BrickGame.STEP
			if auto:
				g.auto()
			g.events.clear()
			g.step()
			for e in g.events:
				_on_event(e)
		if not g.held and g.state == "play":
			trail.push_front(g.ball.pos)
			if trail.size() > 12:
				trail.pop_back()
		else:
			trail.clear()
	queue_redraw()
	if _shot != "" and _clock >= _shot_t:
		var path := _shot
		_shot = ""
		await RenderingServer.frame_post_draw
		get_viewport().get_texture().get_image().save_png(path)
		print("SHOT ", path)
		get_tree().quit()

func _feel(key: String) -> float:
	return float(g.num("feel", key, 0.0))

func _pitch() -> float:
	return 1.0 + mini(g.combo, 16) * _feel("combo_pitch")

func _stop(t: float) -> void:
	freeze = maxf(freeze, t)

func _on_event(e: Dictionary) -> void:
	var pos: Vector2 = e.get("pos", Vector2.ZERO)
	match e.t:
		"wall":
			sfx.play("wall", 1.0 + randf() * 0.1, -6.0)
		"paddle":
			sfx.play("paddle")
			squash = 1.0
			if int(e.combo) >= 4:
				fx.pop(pos + Vector2(0, -30), "%d 콤보!" % e.combo, Color("ffe08a"), 22, 1.0)
		"launch":
			sfx.play("launch")
		"pick":
			sfx.play("pick")
		"hit":
			flash[e.id] = 0.12
			fx.burst(pos, Color.WHITE, 5, 220.0, 3.0)
			if e.kind == "K":
				sfx.play("king", 1.0 + g.combo * 0.03, 3.0)
				shake = maxf(shake, _feel("shake_king"))
				_stop(_feel("hitstop_king"))
				var k := g.king()
				if not k.is_empty():
					fx.pop(e.center + Vector2(0, -34), "♚ %d / %d" % [k.hp, k.max], Color("ffd34d"), 22)
			else:
				sfx.play("hit", _pitch())
				shake = maxf(shake, _feel("shake_hit"))
				_stop(_feel("hitstop_hit"))
		"pierce":
			fx.ring(pos, Color("ffb36b"), 26.0, 0.25)
		"break":
			var col: Color = BRICK_COL.get(e.kind, Color.WHITE)
			var r: Rect2 = e.rect
			fx.burst(r.get_center(), col.lightened(0.3), 16, 320.0, 6.0)
			fx.burst(r.get_center(), Color.WHITE, 6, 420.0, 3.0)
			sfx.play("break", _pitch())
			shake = maxf(shake, _feel("shake_break"))
			_stop(_feel("hitstop_break"))
			if g.combo >= 2:
				fx.pop(r.get_center(), "×%d" % g.combo, Color("fff1b0").lerp(Color("ff6a3d"), minf(1.0, g.combo / 14.0)), 16 + mini(g.combo, 14))
		"crack":
			var y: float = g.top + (e.r + 0.5) * g.ch
			var x: float = (e.c + 0.5) * g.cw
			fx.line(Vector2(0, y), Vector2(g.W, y), Color("ffb36b"), 5.0, 0.35)
			fx.line(Vector2(x, 0), Vector2(x, g.H), Color("ffb36b"), 5.0, 0.35)
			sfx.play("crack")
			shake = maxf(shake, _feel("shake_rook"))
			fx.pop(pos + Vector2(0, -20), "금!", Color("ffb36b"), 20)
		"diag":
			var reach: float = float(e.reach) + 0.5
			for d in [Vector2(1, 1), Vector2(-1, 1), Vector2(1, -1), Vector2(-1, -1)]:
				fx.line(pos, pos + d * Vector2(g.cw, g.ch) * reach, Color("8fd3ff"), 4.0, 0.3)
		"burst":
			fx.ring(pos, Color("ff7fb0"), 70.0, 0.4)
			sfx.play("burst")
		"shard_hit":
			sfx.play("shard", 1.0 + randf() * 0.3, -4.0)
			fx.burst(pos, Color("ffe08a"), 3, 150.0, 3.0)
		"stung":
			sfx.play("stung")
			shake = maxf(shake, 6.0)
			fx.pop(pos + Vector2(0, -24), "아야! 킹 작아짐", Color("ff5a5a"), 18)
		"dodge":
			fx.line(e.from, e.to, Color(1, 1, 1, 0.5), 3.0, 0.3)
			fx.ring(e.to, BRICK_COL[e.kind].lightened(0.4), 40.0, 0.3)
			fx.pop(e.to + Vector2(0, -22), "피함!" if e.kind == "N" else "킹 옆으로!", Color("e0d0ff"), 16)
		"jump":
			fx.line(e.from, e.to, Color("c9b6ff"), 4.0, 0.4)
			fx.ring(e.to, Color("c9b6ff"), 34.0, 0.3)
			fx.pop(e.to + Vector2(0, -18), "L 점프!", Color("c9b6ff"), 18)
			sfx.play("jump")
		"promote":
			sfx.play("promote")
			fx.ring(pos, Color("ffd34d"), 110.0, 0.6)
			fx.burst(pos, Color("ffd34d"), 24, 380.0, 5.0)
			fx.pop(pos + Vector2(0, 50), "승급! ♕ 퀸", Color("ffd34d"), 26, 1.3)
			_stop(0.08)
		"check":
			sfx.play("check")
			shake = maxf(shake, 10.0)
			red = 1.0
			fx.pop(Vector2(g.W * 0.5, g.H * 0.6), "체크!", Color("ff4d4d"), 44, 1.1)
		"mate":
			sfx.play("mate")
		"win":
			sfx.play("win")
			_stop(_feel("hitstop_win"))
			shake = maxf(shake, _feel("shake_king") * 1.6)
			fx.burst(pos, Color("ffd34d"), 60, 560.0, 8.0)
			fx.burst(pos, Color.WHITE, 30, 700.0, 4.0)
			fx.ring(pos, Color("ffd34d"), 240.0, 0.8)

# ---------- 그리기 ----------

func _draw() -> void:
	draw_rect(Rect2(Vector2.ZERO, get_viewport_rect().size), Color("121018"))
	var off := OFF + Vector2(randf_range(-shake, shake), randf_range(-shake, shake))
	_draw_field(off)
	for b in g.bricks:
		_draw_brick(off, b)
	for s in g.shards:
		var sc: Color = Color("ff4d8a") if s.hostile else Color("ffe08a")
		draw_rect(Rect2(off + s.pos - Vector2(3, 3), Vector2(6, 6)), sc)
	_draw_paddle(off)
	_draw_ball(off)
	fx.draw(self, off, font)
	if red > 0.0:
		draw_rect(Rect2(off, Vector2(g.W, g.H)), Color(1, 0.1, 0.1, 0.25 * red))
	_draw_side()
	if g.state == "win" or g.state == "mate":
		_draw_end(off)

func _draw_field(off: Vector2) -> void:
	draw_rect(Rect2(off - Vector2(6, 6), Vector2(g.W + 12, g.H + 6)), Color("3a3548"))
	draw_rect(Rect2(off, Vector2(g.W, g.H)), Color("1b1924"))
	for r in int(g.H / g.ch):
		for c in g.cols:
			if (r + c) % 2 == 0:
				draw_rect(Rect2(off + Vector2(c * g.cw, g.top + r * g.ch), Vector2(g.cw, g.ch)), Color(1, 1, 1, 0.025))
	# 바닥 = 내 진영 끝 (공이 닿으면 체크)
	draw_line(off + Vector2(0, g.H), off + Vector2(g.W, g.H), Color(1, 0.3, 0.3, 0.5), 3.0)

func _draw_brick(off: Vector2, b: Dictionary) -> void:
	var r := g.rect_of(b).grow(-2.0)
	r.position += off
	var col: Color = BRICK_COL[b.kind]
	if flash.has(b.id):
		col = col.lerp(Color.WHITE, 0.8)
	draw_rect(r, col.darkened(0.45))
	draw_rect(r.grow(-2.0), col)
	draw_rect(Rect2(r.position + Vector2(2, 2), Vector2(r.size.x - 4, 3)), col.lightened(0.25))
	var fs := 44 if b.kind == "K" else 22
	var gl: String = BLACK[b.kind]
	var gw := glyph.get_string_size(gl, HORIZONTAL_ALIGNMENT_LEFT, -1, fs).x
	var at := r.get_center() + Vector2(-gw * 0.5, fs * 0.36)
	draw_string_outline(glyph, at, gl, HORIZONTAL_ALIGNMENT_LEFT, -1, fs, 3, Color(1, 1, 1, 0.55))
	draw_string(glyph, at, gl, HORIZONTAL_ALIGNMENT_LEFT, -1, fs, Color("15121c"))
	# 금 (맞은 만큼) · 남은 칸
	var lost: int = b.max - b.hp
	for i in lost:
		var x0 := r.position.x + r.size.x * (0.25 + 0.22 * i)
		draw_polyline([Vector2(x0, r.position.y + 2), Vector2(x0 + 6, r.get_center().y - 2),
			Vector2(x0 - 3, r.get_center().y + 4), Vector2(x0 + 4, r.end.y - 2)], Color(0, 0, 0, 0.7), 2.0)
	if b.max > 1:
		for i in b.max:
			var pc := Color("fff1b0") if i < b.hp else Color(0, 0, 0, 0.4)
			draw_rect(Rect2(r.end.x - 6 - i * 6, r.position.y + 3, 4, 4), pc)

func _draw_paddle(off: Vector2) -> void:
	var w := g.paddle_w()
	var sq := 1.0 + squash * 0.18
	var h := g.paddle_h / sq
	var r := Rect2(off + Vector2(g.paddle_x - w * sq * 0.5, g.paddle_y + (g.paddle_h - h)), Vector2(w * sq, h))
	var col := Color("ff7a7a") if g.stun > 0.0 else Color("efe2bf")
	draw_rect(r.grow(2.0), col.darkened(0.5))
	draw_rect(r, col)
	# 가운데 = 룩 관통 자리 (똑바로 위로 튐)
	var mid := w * 0.35 * 0.5
	draw_rect(Rect2(off + Vector2(g.paddle_x - mid, g.paddle_y + g.paddle_h - 3), Vector2(mid * 2, 3)), Color(0, 0, 0, 0.18))
	var at := off + Vector2(g.paddle_x - 11, g.paddle_y - 2)
	draw_string_outline(glyph, at, "♔", HORIZONTAL_ALIGNMENT_LEFT, -1, 24, 4, Color("15121c"))
	draw_string(glyph, at, "♔", HORIZONTAL_ALIGNMENT_LEFT, -1, 24, col)

func _draw_ball(off: Vector2) -> void:
	if g.state != "play" and g.state != "aim":
		return
	var k: String = g.ball.kind
	var col: Color = BALL_COL[k]
	for i in trail.size():
		var a := 1.0 - float(i) / trail.size()
		draw_circle(off + trail[i], g.radius * (0.4 + 0.6 * a), Color(col, 0.35 * a))
	var p: Vector2 = off + g.ball.pos
	if g.piercing():
		draw_circle(p, g.radius + 6.0 + sin(_clock * 30.0) * 2.0, Color(col, 0.35))
	draw_circle(p, g.radius + 2.0, Color("15121c"))
	draw_circle(p, g.radius, col)
	var gl: String = WHITE[k]
	draw_string(glyph, p + Vector2(-6, 5), gl, HORIZONTAL_ALIGNMENT_LEFT, -1, 13, Color("15121c"))
	if g.state == "aim":
		var a2 := deg_to_rad(-12.0)
		draw_dashed_line(p, p + Vector2(sin(a2), -cos(a2)) * 70.0, Color(1, 1, 1, 0.35), 2.0, 6.0)

func _text(at: Vector2, s: String, size: int, col: Color) -> void:
	draw_string(font, at, s, HORIZONTAL_ALIGNMENT_LEFT, -1, size, col)

func _draw_side() -> void:
	var dim := Color("a39cb8")
	_text(Vector2(28, 60), "체스 벽돌깨기", 30, Color("efe2bf"))
	_text(Vector2(28, 88), "시범판 · 상대 킹을 잡아라", 16, dim)
	var y := 140.0
	for line in ["마우스 · A/D = 내 킹 (패들)", "클릭 · 스페이스 = 쏘기", "1~5 = 쏠 기물 고르기", "R = 다시 · T = 자동 구경",
			"", "패들 가운데 = 똑바로 위로", "공을 놓치면 체크", "공이 다 떨어지면 메이트"]:
		_text(Vector2(28, y), line, 16, dim if line != "" else dim)
		y += 26.0
	y += 14.0
	_text(Vector2(28, y), "상대 벽돌", 18, Color("efe2bf"))
	y += 26.0
	for k in ["P", "R", "B", "N", "Q", "K"]:
		draw_string(glyph, Vector2(28, y + 2), BLACK[k], HORIZONTAL_ALIGNMENT_LEFT, -1, 20, BRICK_COL[k].lightened(0.3))
		var d: String = {"P": "한 방 · 아래로 파편", "R": "3번 · 가로세로 금", "B": "대각선 꺾기 · 연쇄",
			"N": "맞으면 L 로 도망", "Q": "8방향 파편 (킹 조심)", "K": "여러 번 · 옆으로 피함"}[k]
		_text(Vector2(56, y), d, 15, dim)
		y += 24.0
	# 오른쪽: 내 군대 (남은 공)
	var x := 908.0
	_text(Vector2(x, 60), "내 군대 (공)", 22, Color("efe2bf"))
	y = 96.0
	if g.state == "aim" or g.state == "play":
		var k0: String = g.ball.kind
		_text(Vector2(x, y), "지금" if g.state == "play" else "쏠 공", 15, dim)
		draw_circle(Vector2(x + 70, y - 5), 13, BALL_COL[k0])
		draw_string(glyph, Vector2(x + 61, y + 2), WHITE[k0], HORIZONTAL_ALIGNMENT_LEFT, -1, 19, Color("15121c"))
		_text(Vector2(x + 92, y), NAME[k0], 18, BALL_COL[k0])
		_text(Vector2(x, y + 24), HELP[k0], 14, dim)
		y += 60.0
	_text(Vector2(x, y), "남은 공", 15, dim)
	y += 24.0
	for i in KEYS.size():
		var k2: String = KEYS[i]
		var cnt := g.army.count(k2)
		var col: Color = BALL_COL[k2] if cnt > 0 else Color(1, 1, 1, 0.15)
		_text(Vector2(x, y), "%d" % (i + 1), 15, dim if cnt > 0 else col)
		draw_string(glyph, Vector2(x + 22, y + 2), WHITE[k2], HORIZONTAL_ALIGNMENT_LEFT, -1, 20, col)
		_text(Vector2(x + 48, y), "%s × %d" % [NAME[k2], cnt], 16, col)
		y += 26.0
	y += 20.0
	var cc := Color("fff1b0").lerp(Color("ff6a3d"), minf(1.0, g.combo / 14.0))
	_text(Vector2(x, y), "콤보", 15, dim)
	_text(Vector2(x, y + 50), "%d" % g.combo, 48 + mini(g.combo, 20), cc)
	_text(Vector2(x + 150, y + 22), "최고 %d" % g.best_combo, 16, dim)
	_text(Vector2(x + 150, y + 46), "깬 벽돌 %d" % g.broken, 16, dim)
	y += 100.0
	_text(Vector2(x, y), "체크 %d 번" % g.checks, 18, Color("ff7a7a") if g.checks > 0 else dim)
	var k3 := g.king()
	if not k3.is_empty():
		_text(Vector2(x, y + 30), "상대 킹 %d / %d" % [k3.hp, k3.max], 18, Color("ffd34d"))
	if auto:
		_text(Vector2(x, 690), "자동 구경 중 (T)", 15, Color("8fd3ff"))

func _draw_end(off: Vector2) -> void:
	draw_rect(Rect2(off, Vector2(g.W, g.H)), Color(0, 0, 0, 0.55))
	var win := g.state == "win"
	var t1 := "킹을 잡았다!" if win else "체크메이트"
	var col := Color("ffd34d") if win else Color("ff5a5a")
	var w := font.get_string_size(t1, HORIZONTAL_ALIGNMENT_LEFT, -1, 48).x
	draw_string_outline(font, off + Vector2(g.W * 0.5 - w * 0.5, 300), t1, HORIZONTAL_ALIGNMENT_LEFT, -1, 48, 8, Color.BLACK)
	draw_string(font, off + Vector2(g.W * 0.5 - w * 0.5, 300), t1, HORIZONTAL_ALIGNMENT_LEFT, -1, 48, col)
	var t2 := "깬 벽돌 %d · 최고 콤보 %d · 체크 %d · %.0f초" % [g.broken, g.best_combo, g.checks, g.time]
	var w2 := font.get_string_size(t2, HORIZONTAL_ALIGNMENT_LEFT, -1, 18).x
	_text(off + Vector2(g.W * 0.5 - w2 * 0.5, 345), t2, 18, Color.WHITE)
	var t3 := "클릭 · R = 다시"
	var w3 := font.get_string_size(t3, HORIZONTAL_ALIGNMENT_LEFT, -1, 18).x
	_text(off + Vector2(g.W * 0.5 - w3 * 0.5, 385), t3, 18, Color("a39cb8"))
