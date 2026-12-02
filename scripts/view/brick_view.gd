class_name BrickView
extends Node2D
## 체스 벽돌깨기 시범판 화면 (12-02 셋째판: 벽돌 = 내 기물 · 부수면 돈). brick_tv.gd 가 브라운관 TV 안에 띄움.
## 규칙은 rules/brick.gd 에 묻고 events 로 손맛을 낸다. 그리기는 brick_draw.gd.
## 조작: 마우스를 누른 채 겨누고 떼면 발사 · ←/→ 겨누기 + 스페이스 발사 · F = 빨리 · X = 거둬들이기 · R = 다시 · T = 자동 구경
## 시험용 (디버그 빌드만): -- --shot=out/a.png --t=4 --seed=3 [--aim=70 = 겨누는 모습만]

const OFF := Vector2(430, 30)
const NAME := {"P": "폰", "N": "나이트", "B": "비숍", "R": "룩", "Q": "퀸", "K": "킹"}
const MONEY := Color("ffd34d")

var tv: Node2D
var g: BrickGame
var fx := BrickFx.new()
var sfx: BrickSfx
var font: Font
var seed_v := 1
var auto := false
var fast := false
var aiming := false
var aim := 90.0
var _acc := 0.0
var freeze := 0.0
var _since_stop := 1.0
var shake := 0.0
var flash := {}
var red := 0.0
var _snd := 0
var _shot := ""
var _shot_t := 4.0
var _clock := 0.0
var shown_money := 0.0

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
	_restart()
	if args.has("aim"):
		aim = float(args["aim"])

func _restart() -> void:
	g = BrickGame.new(seed_v)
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

## 판 끝 화면에서 누르기 = 다음 판 (채움) · 다시 (못 채움)
func _advance() -> bool:
	if g.state == "clear":
		g.next_round()
		shown_money = 0.0
		return true
	if g.state == "fail":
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
	shown_money = move_toward(shown_money, g.earned, maxf(20.0, absf(g.earned - shown_money) * 6.0) * dt)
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
			if auto and g.state != "clear" and g.state != "fail":
				g.auto()
			g.events.clear()
			g.step()
			for e in g.events:
				_on_event(e)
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
			fx.burst(pos, Color.WHITE, 2, 160.0, 2.5)
			_sound("hit", _pitch(), -2.0)
			shake = maxf(shake, _feel("shake_hit"))
		"break":
			var r: Rect2 = e.rect
			var col := Color("e9dcbc") if e.side == "me" else Color("ff4a4a")
			fx.burst(r.get_center(), col, 16, 320.0, 6.0)
			fx.burst(r.get_center(), Color.WHITE, 5, 420.0, 3.0)
			if e.side == "me":
				sfx.play("break", _pitch())
				shake = maxf(shake, _feel("shake_rook") if e.kind == "R" or e.kind == "Q" else _feel("shake_break"))
				_stop(_feel("hitstop_break"))
		"money":
			_sound("pick", 1.2 + minf(e.mult, 4.0) * 0.15, -2.0)
			var big: bool = e.gain >= 5
			fx.pop(pos, "+%d" % e.gain, MONEY, 18 + mini(e.gain, 14), 0.9)
			if e.mult > 1.05:
				fx.pop(pos + Vector2(0, 18), "×%.1f" % e.mult, Color("ff9a3d"), 13, 0.7)
			fx.burst(pos, MONEY, 6 if big else 3, 260.0, 3.0)
		"no_pay":
			fx.pop(pos, "돈 없음", Color("ff6a6a"), 14, 0.8)
		"king_lost":
			sfx.play("mate")
			shake = maxf(shake, 14.0)
			red = 1.0
			fx.pop(pos, "킹이 깨짐! −%d" % e.lost, Color("ff4a4a"), 24, 1.4)
		"splash":
			for c in e.cells:
				fx.line(pos, _cell_c(c), Color(MONEY, 0.8), 4.0, 0.25)
			if e.kind == "R":
				sfx.play("crack")
			elif e.kind == "Q":
				fx.ring(pos, MONEY, 80.0, 0.35)
				sfx.play("burst")
		"foe_attack":
			for c in e.cells:
				fx.line(pos, _cell_c(c), Color("ff3b3b"), 6.0, 0.45)
			fx.ring(pos, Color("ff3b3b"), 70.0, 0.4)
			fx.pop(pos + Vector2(0, -24), "상대 %s 공격!" % NAME[e.kind], Color("ff5a5a"), 18, 1.0)
			sfx.play("stung")
			sfx.play("king", 0.8)
			shake = maxf(shake, _feel("shake_foe"))
			red = maxf(red, 0.6)
			_stop(_feel("hitstop_foe"))
		"collect":
			sfx.play("pick", 1.4)
			fx.ring(pos, Color.WHITE, 36.0, 0.3)
			fx.pop(pos + Vector2(0, -18), "+1 공", Color.WHITE, 18)
		"pawn_move":
			fx.line(e.from, e.to, Color(1, 1, 1, 0.3), 3.0, 0.3)
		"promote":
			sfx.play("promote")
			fx.ring(pos, MONEY, 70.0, 0.5)
			fx.pop(pos + Vector2(0, -26), "승급! 퀸 (9)", MONEY, 18, 1.2)
		"turn":
			sfx.play("paddle", 0.8)
		"clear":
			sfx.play("win")
			_stop(_feel("hitstop_win"))
			shake = maxf(shake, 10.0)
			fx.burst(Vector2(g.W * 0.5, g.H * 0.4), MONEY, 60, 560.0, 8.0)
		"fail":
			sfx.play("mate")
			shake = maxf(shake, 10.0)
			red = 1.0

func _draw() -> void:
	BrickDraw.all(self)
