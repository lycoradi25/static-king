class_name BrickView
extends Node2D
## 체스 벽돌깨기 시범판 화면 (12-02 넷째판: 내려오는 버티기 + 상납금). brick_tv.gd 가 브라운관 TV 안에 띄움.
## 규칙은 rules/brick.gd 에 묻고 events 로 손맛을 낸다. 그리기는 brick_draw.gd.
## 조작: 마우스를 누른 채 겨누고 떼면 발사 · ←/→ 겨누기 + 스페이스 발사 · F = 빨리 · X = 거둬들이기 · R = 다시 · T = 자동 구경
## 시험용 (디버그 빌드만): -- --shot=out/a.png --t=4 --seed=3 [--aim=70 = 겨누는 모습만]

const OFF := Vector2(430, 30)
const NAME := {"P": "폰", "N": "나이트", "B": "비숍", "R": "룩", "Q": "퀸", "K": "킹", "A": "아치비숍", "C": "챈슬러", "Z": "아마존"}
const MONEY := Color("ffd34d")

var tv: Node2D
var g: BrickGame
var fx := BrickFx.new()
var sfx: BrickSfx
var font: Font
var seed_v := 1
var auto := false
var late := true  # 최종장 시험 설정 (L 로 바꿈)
var fast := false
var aiming := false
var aim := 90.0
var _acc := 0.0
var freeze := 0.0
var _since_stop := 1.0
var shake := 0.0
var flash := {}
var red := 0.0
var white := 0.0  # 판 전체 번쩍 (크게 터질 때)
var punch := 0.0  # 화면 확대 펀치 (brick_tv.gd 가 씀)
var plans: Array = []  # 적 미리 보기 [기물, 갈 칸] (판 모양이 바뀔 때만 다시 계산 → 렉 줄이기)
var _plan_ver := -1
var _snd := 0
var _shot := ""
var _shot_t := 4.0
var _clock := 0.0
var shown_money := 0.0
var _demo := ""  # 시험 화면용 (디버그만): big = 거대 적 룩 한 칸 예고

func _ready() -> void:
	var args := {}
	for a in OS.get_cmdline_user_args():
		var kv := a.trim_prefix("--").split("=", true, 1)
		args[kv[0]] = kv[1] if kv.size() > 1 else "1"
	font = load("res://assets/fonts/Galmuri11-Bold.ttf")
	sfx = BrickSfx.new()
	add_child(sfx)
	seed_v = int(args.get("seed", str(randi() % 100000)))
	if OS.is_debug_build() and args.has("shot"):
		_shot = args["shot"]
		_shot_t = float(args.get("t", "4"))
		auto = not args.has("aim")
		_demo = args.get("demo", "")
	late = bool(BrickGame.new(1, false).cfg.get_value("late", "default_on", true))
	if args.has("late"):
		late = args["late"] != "0"
	_restart()
	if args.has("aim"):
		aim = float(args["aim"])

func _restart() -> void:
	g = BrickGame.new(seed_v, _demo == "", late)
	if _demo == "big":
		g.add_brick("R", "foe", 2, 3, 120, 2)
		g.add_brick("P", "me", 3, 5, 20)
		g.add_brick("Q", "foe", 5, 1, 40, 2)
		g.add_brick("P", "foe", 6, 3, 20)
		g.add_brick("R", "me", 1, 8, 30)
	seed_v += 1
	fx = BrickFx.new()
	flash.clear()
	freeze = 0.0
	aim = 90.0
	shown_money = 0.0

func _launch_pos() -> Vector2:
	return OFF + Vector2(g.launch_x, g.floor_y)

func _aim_to(m: Vector2) -> void:
	var d := m - _launch_pos()
	if d.y < -4.0:
		aim = clampf(rad_to_deg(atan2(-d.y, d.x)), 8.0, 172.0)

## 게임오버 화면에서 누르기 = 다시
func _advance() -> bool:
	if g.state == "over":
		_restart()
		return true
	return false

func _unhandled_input(ev: InputEvent) -> void:
	if ev is InputEventMouseButton and ev.button_index == MOUSE_BUTTON_LEFT:
		if ev.pressed and _advance():
			return
		if ev.pressed and g.state == "aim":
			aiming = true
			_aim_to(ev.position)
		elif not ev.pressed and aiming:
			aiming = false
			_aim_to(ev.position)
			if ev.position.y < _launch_pos().y - 4.0:
				g.fire(aim)
	elif ev is InputEventMouseMotion and aiming:
		_aim_to(ev.position)
	elif ev is InputEventKey and ev.pressed and not ev.echo:
		match ev.keycode:
			KEY_SPACE, KEY_ENTER:
				if not _advance() and g.state == "aim":
					g.fire(aim)
			KEY_R: _restart()
			KEY_T: auto = not auto
			KEY_L:
				late = not late
				_restart()
			KEY_F: fast = not fast
			KEY_X: g.recall()

func _process(dt: float) -> void:
	_clock += dt
	_snd = 0
	var mv := Input.get_axis("ui_right", "ui_left")
	if Input.is_key_pressed(KEY_A): mv = 1.0
	if Input.is_key_pressed(KEY_D): mv = -1.0
	if mv != 0.0 and g.state == "aim":
		aim = clampf(aim + mv * 70.0 * dt, 8.0, 172.0)
	shake = maxf(0.0, shake - dt * 30.0) * pow(0.03, dt)
	red = maxf(0.0, red - dt * 2.0)
	white = maxf(0.0, white - dt * 5.0)
	punch = maxf(0.0, punch - dt * 0.35) * pow(0.02, dt)
	shown_money = move_toward(shown_money, g.bank, maxf(20.0, absf(g.bank - shown_money) * 6.0) * dt)
	for id in flash.keys():
		flash[id] -= dt
		if flash[id] <= 0.0:
			flash.erase(id)
	_since_stop += dt
	if freeze > 0.0:
		freeze -= dt
	else:
		fx.update(dt)
		var speed := 1.0
		if fast or (g.state == "fire" and g.to_fire == 0 and g.turn_time > _feel("fast_after")):
			speed = 3.0
		_acc += minf(dt, 0.05) * speed
		while _acc >= BrickGame.STEP and freeze <= 0.0:
			_acc -= BrickGame.STEP
			if auto:
				g.auto()
			g.events.clear()
			g.step()
			for e in g.events:
				_on_event(e)
	if g.version != _plan_ver:
		_plan_ver = g.version
		plans.clear()
		for b in g.bricks:
			if b.side == "foe":
				var to := BrickReact.plan(g, b)
				if to != BrickReact.NONE:
					plans.append([b, to])
	queue_redraw()
	if _shot != "" and _clock >= _shot_t:
		var path := _shot
		_shot = ""
		await RenderingServer.frame_post_draw
		get_tree().root.get_texture().get_image().save_png(path)
		print("SHOT ", path)
		get_tree().quit()

func _feel(key: String) -> float:
	return float(g.num("feel", key, 0.0))

func _pitch() -> float:
	return 1.0 + mini(g.combo, 24) * _feel("combo_pitch")

func _sound(kind: String, pitch: float = 1.0, vol: float = 0.0) -> void:
	if _snd < 4:
		_snd += 1
		sfx.play(kind, pitch, vol)

func _stop(t: float) -> void:
	if _since_stop > 0.12 or t > 0.2:
		freeze = maxf(freeze, t)
		_since_stop = 0.0

func _cell_c(c: Vector2i) -> Vector2:
	return (Vector2(c) + Vector2(0.5, 0.5)) * g.cell

func _on_event(e: Dictionary) -> void:
	var pos: Vector2 = e.get("pos", Vector2.ZERO)
	match e.t:
		"launch":
			_sound("launch", 1.0, -10.0)
		"land":
			fx.ring(pos, Color(1, 1, 1, 0.6), 18.0, 0.25)
		"hit":
			flash[e.id] = 0.1
			if e.get("splash", false):
				_splash_hit(e)
				return
			fx.burst(pos, Color.WHITE, 1 if g.balls.size() > 30 else 2, 160.0, 2.5)
			_sound("hit", _pitch(), -2.0)
			shake = maxf(shake, _feel("shake_hit"))
		"break":
			_on_break(e)
		"money":
			_sound("pick", 1.2 + minf(e.mult, 4.0) * 0.15, -2.0)
			var big: bool = e.gain >= 5
			fx.pop(pos, "+%d" % e.gain, MONEY, 18 + mini(e.gain, 14), 0.9)
			if e.mult > 1.05:
				fx.pop(pos + Vector2(0, 18), "×%.1f" % e.mult, Color("ff9a3d"), 13, 0.7)
			fx.burst(pos, MONEY, 6 if big else 3, 260.0, 3.0)
		"no_pay":
			fx.pop(pos + Vector2(0, 16), "돈 없음", Color("ff6a6a"), 14, 0.8)
		"captured":
			fx.burst(pos, Color("e9dcbc"), 14, 300.0, 5.0)
			fx.ring(pos, Color("ff3b3b"), 50.0, 0.35)
			fx.pop(pos + Vector2(0, -20), "상대 %s에게 잡힘!" % NAME[e.by], Color("ff5a5a"), 16, 1.0)
			sfx.play("stung")
			shake = maxf(shake, _feel("shake_foe") * 0.6)
			red = maxf(red, 0.4)
		"foe_move":
			fx.line(e.from, e.to, Color(1, 0.25, 0.25, 0.7), 4.0, 0.35)
			_sound("jump", 0.7, -6.0)
		"splash":
			# 터짐이 닿는 칸 모양을 다 보여 줌 (빈 칸은 흐리게) + 굵은 번개 줄 (기물 있는 칸만)
			var seen := {}
			for c in e.cells:
				if not g.inside(c.x, c.y) or seen.has(c):
					continue
				seen[c] = true
				var cr := Rect2(Vector2(c) * g.cell, Vector2(g.cell, g.cell))
				fx.cell(cr, Color(1, 0.75, 0.25, 0.35), 0.3)
				if not g.brick_at(c.x, c.y).is_empty():
					fx.line(pos, _cell_c(c), Color(1, 0.55, 0.1, 0.9), 12.0, 0.3)
					fx.line(pos, _cell_c(c), Color(1, 1, 0.9, 1.0), 4.0, 0.22)
			fx.ring(pos, Color(1, 0.7, 0.2), 90.0, 0.3, 12.0, true)
			sfx.play("crack" if e.kind in ["R", "C"] else "burst", 0.9)
			shake = maxf(shake, 8.0)
			punch = maxf(punch, 0.02)
		"collect":
			sfx.play("pick", 1.4)
			fx.ring(pos, Color.WHITE, 36.0, 0.3)
			fx.pop(pos + Vector2(0, -18), "+1 공", Color.WHITE, 18)
		"turn":
			sfx.play("paddle", 0.8)
		"tribute":
			sfx.play("win", 0.8)
			shake = maxf(shake, 6.0)
			fx.pop(Vector2(g.W * 0.5, g.H * 0.45), "상납금 −%d" % e.amount, MONEY, 34, 1.6)
			fx.burst(Vector2(g.W * 0.5, g.H * 0.45), MONEY, 30, 420.0, 6.0)
		"chain":
			var n: int = e.n
			var hot := Color("fff1b0").lerp(Color("ff4a2a"), clampf(n / 50.0, 0.0, 1.0))
			fx.banner("%d 연쇄!" % n, hot, 40 + mini(n, 60) / 2, 0.8)
			sfx.play("win", 1.0 + minf(n / 60.0, 0.8), -4.0)
			punch = maxf(punch, 0.025)
			shake = maxf(shake, 5.0)
		"big_arrive":
			fx.banner("거대 %s 등장!" % NAME.get(e.kind, ""), Color("ff6a5a") if e.side == "foe" else Color("fff1b0"), 34, 1.1)
			fx.ring(pos, Color("ff3b3b") if e.side == "foe" else Color.WHITE, 140.0, 0.5, 10.0)
			sfx.play("crack", 0.6)
			shake = maxf(shake, 9.0)
		"reach":
			fx.ring(pos, Color("ff3b3b"), 120.0, 0.6)
		"over":
			sfx.play("mate")
			_stop(_feel("hitstop_win"))
			shake = maxf(shake, 14.0)
			red = 1.0

## 터짐 피해를 받은 기물: 칸 전체가 주황으로 번쩍 · 불꽃 · 피해 숫자 · 흔들림 (깨지면 break 가 따로 더 터짐)
func _splash_hit(e: Dictionary) -> void:
	var r: Rect2 = e.rect
	var c := r.get_center()
	fx.cell(r, Color(1, 0.6, 0.15, 1.0), 0.4)
	fx.burst(c, Color(1, 0.7, 0.2), 10, 340.0, 5.0)
	fx.burst(c, Color.WHITE, 4, 420.0, 3.0)
	fx.pop(c + Vector2(0, -6), "-%d" % int(e.n), Color("ff9a3d"), 22, 0.6)
	_sound("crack", 1.2 + randf() * 0.3, -3.0)
	shake = maxf(shake, 6.0)
	_stop(_feel("hitstop_splash"))

## 기물이 깨짐: 값이 클수록 (룩 · 퀸 · 변형 · 2×2) 더 세게 — 조각 · 충격파 · 번쩍 · 확대 펀치 · 멈춤
func _on_break(e: Dictionary) -> void:
	var r: Rect2 = e.rect
	var c := r.get_center()
	var big := r.size.x > g.cell * 1.5
	var val := int((g.num("money", "value", {}) as Dictionary).get(e.kind, 1)) * (int(g.num("big", "value_mult", 4)) if big else 1)
	var power := clampf(val / 9.0, 0.15, 1.0)
	var foe: bool = e.side == "foe"
	var col := Color("ff4a4a") if foe else Color("f3e6c4")
	var tex := BrickSprites.tex(e.kind, "foe" if foe else "me")
	fx.shatter(tex, c + Vector2(0, -3), 3.0 * (2.0 if big else 1.0) * (g.cell / 60.0), 260.0 + 340.0 * power + (300.0 if big else 0.0), c + Vector2(0, 14))
	fx.ring(c, Color.WHITE, (40.0 + 50.0 * power) * (2.0 if big else 1.0), 0.22, 6.0 + 10.0 * power, true)
	fx.ring(c, col, (60.0 + 70.0 * power) * (2.2 if big else 1.0), 0.4, 4.0 + 8.0 * power)
	fx.burst(c, col, int(10 + 18 * power) * (2 if big else 1), 300.0 + 260.0 * power, 6.0)
	fx.burst(c, Color.WHITE, int(4 + 6 * power), 520.0, 3.0)
	sfx.play("break", _pitch())
	if power >= 0.5 or big:
		sfx.play("burst", 1.1 - power * 0.3)
		white = maxf(white, 0.2 + 0.4 * power + (0.3 if big else 0.0))
	shake = maxf(shake, _feel("shake_break") + _feel("shake_rook") * power + (8.0 if big else 0.0))
	punch = maxf(punch, 0.008 + 0.022 * power + (0.04 if big else 0.0))
	if big:
		fx.banner("거대 %s 격파!" % NAME.get(e.kind, ""), BrickView.MONEY, 38, 1.0)
		_stop(_feel("hitstop_big"))
	else:
		_stop(_feel("hitstop_break") * (1.0 + power))

func _draw() -> void:
	BrickDraw.all(self)
