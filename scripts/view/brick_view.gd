class_name BrickView
extends Node2D
## 체스 벽돌깨기 시범판 화면 (12-02, 스와이프 방식 · scenes/brick.tscn). 규칙은 rules/brick.gd 에 묻고 events 로 손맛.
## 조작: 마우스를 누른 채 겨누고 떼면 발사 · ←/→ 겨누기 + 스페이스 발사 · F = 빨리 · X = 거둬들이기 · R = 다시 · T = 자동 구경
## 시험용 (디버그 빌드만): -- --shot=out/a.png --t=4 --seed=3 --army=R,N,B (자동으로 t 초 뒤 찍음)

const OFF := Vector2(430, 30)
const BLACK := {"P": "♟", "N": "♞", "B": "♝", "R": "♜", "Q": "♛", "K": "♚"}
const WHITE := {"P": "♙", "N": "♘", "B": "♗", "R": "♖", "Q": "♕"}
const NAME := {"P": "폰", "N": "나이트", "B": "비숍", "R": "룩", "Q": "퀸", "K": "킹"}
const BRICK_COL := {"P": Color("5d5677"), "N": Color("6f4f9a"), "B": Color("2f6f99"), "R": Color("9a5530"),
	"Q": Color("b0305e"), "K": Color("c99a2e")}
const BALL_COL := {"P": Color("f2efe6"), "N": Color("c9b6ff"), "B": Color("8fd3ff"), "R": Color("ffb36b"), "Q": Color("ff7fb0")}
const HELP := {"P": "맨 위에 닿으면 그 턴 동안 퀸", "N": "맞히면 L 자로 앞줄 건너뜀",
	"B": "늘 45도로만 튐", "R": "가로 · 세로로 날면 관통", "Q": "모두 관통 · 피해 2"}

var g: BrickGame
var fx := BrickFx.new()
var sfx: BrickSfx
var font: Font
var glyph: Font
var seed_v := 1
var army_arg: Array = []
var auto := false
var fast := false
var aiming := false
var aim := 90.0
var _acc := 0.0
var freeze := 0.0
var _since_stop := 1.0
var shake := 0.0
var flash := {}
var _snd := 0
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
		auto = not args.has("aim")
	_restart()
	if args.has("aim"):
		aim = float(args["aim"])

func _restart() -> void:
	g = BrickGame.new(seed_v, army_arg)
	seed_v += 1
	fx = BrickFx.new()
	flash.clear()
	freeze = 0.0
	aim = 90.0

func _launch_pos() -> Vector2:
	return OFF + Vector2(g.launch_x, g.floor_y)

func _aim_to(m: Vector2) -> void:
	var d := m - _launch_pos()
	if d.y < -4.0:
		aim = clampf(rad_to_deg(atan2(-d.y, d.x)), 8.0, 172.0)

func _unhandled_input(ev: InputEvent) -> void:
	if ev is InputEventMouseButton and ev.button_index == MOUSE_BUTTON_LEFT:
		if g.state == "win" or g.state == "mate":
			if ev.pressed:
				_restart()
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
				if g.state == "aim":
					g.fire(aim)
				elif g.state != "fire":
					_restart()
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
		if fast or (g.state == "fire" and g.queue.is_empty() and g.turn_time > _feel("fast_after")):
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
	return 1.0 + mini(g.combo, 24) * _feel("combo_pitch")

## 공이 많아 소리 · 멈칫이 쏟아지지 않게 한 프레임에 몇 개만
func _sound(kind: String, pitch: float = 1.0, vol: float = 0.0) -> void:
	if _snd < 4:
		_snd += 1
		sfx.play(kind, pitch, vol)

func _stop(t: float) -> void:
	if _since_stop > 0.12 or t > 0.2:
		freeze = maxf(freeze, t)
		_since_stop = 0.0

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
			_sound("king" if e.kind == "K" else "hit", _pitch() if e.kind != "K" else 1.0, -2.0)
			shake = maxf(shake, _feel("shake_king") * 0.4 if e.kind == "K" else _feel("shake_hit"))
		"pierce":
			fx.ring(pos, BALL_COL[e.kind], 22.0, 0.2)
		"break":
			var col: Color = BRICK_COL.get(e.kind, Color.WHITE)
			var r: Rect2 = e.rect
			fx.burst(r.get_center(), col.lightened(0.3), 16, 320.0, 6.0)
			fx.burst(r.get_center(), Color.WHITE, 6, 420.0, 3.0)
			sfx.play("break", _pitch())
			shake = maxf(shake, _feel("shake_break"))
			_stop(_feel("hitstop_break"))
			if g.combo >= 3:
				fx.pop(r.get_center(), "×%d" % g.combo, Color("fff1b0").lerp(Color("ff6a3d"), minf(1.0, g.combo / 30.0)), 16 + mini(g.combo / 2, 16))
		"pawn_shard":
			for c in e.cells:
				fx.line(pos, Vector2((c.x + 0.5) * g.cell, (c.y + 0.5) * g.cell), Color("ffe08a"), 4.0, 0.25)
		"crack":
			var y: float = (e.r + 0.5) * g.cell
			var x: float = (e.c + 0.5) * g.cell
			fx.line(Vector2(0, y), Vector2(g.W, y), Color("ffb36b"), 6.0, 0.35)
			fx.line(Vector2(x, 0), Vector2(x, g.H), Color("ffb36b"), 6.0, 0.35)
			sfx.play("crack")
			shake = maxf(shake, _feel("shake_rook"))
			fx.pop(pos + Vector2(0, -20), "금!", Color("ffb36b"), 20)
		"diag":
			var reach: float = float(e.reach) + 0.5
			for d in [Vector2(1, 1), Vector2(-1, 1), Vector2(1, -1), Vector2(-1, -1)]:
				fx.line(pos, pos + d * g.cell * reach, Color("8fd3ff"), 5.0, 0.3)
		"burst":
			fx.ring(pos, Color("ff7fb0"), 90.0, 0.4)
			sfx.play("burst")
			shake = maxf(shake, _feel("shake_rook"))
		"dodge":
			fx.line(e.from, e.to, Color(1, 1, 1, 0.5), 3.0, 0.3)
			fx.ring(e.to, BRICK_COL[e.kind].lightened(0.4), 40.0, 0.3)
			fx.pop(e.to + Vector2(0, -26), "도망!" if e.kind == "N" else "킹 옆으로", Color("e0d0ff"), 16)
		"jump":
			fx.line(e.from, e.to, Color("c9b6ff"), 3.0, 0.3)
			fx.ring(e.to, Color("c9b6ff"), 24.0, 0.25)
			_sound("jump", 1.0, -4.0)
		"promote":
			_sound("promote", 1.0, -3.0)
			fx.ring(pos, Color("ffd34d"), 60.0, 0.4)
			fx.burst(pos, Color("ffd34d"), 8, 260.0, 4.0)
			fx.pop(pos + Vector2(0, 40), "승급!", Color("ffd34d"), 20, 0.8)
		"collect":
			sfx.play("pick", 1.4)
			fx.ring(pos, BALL_COL[e.kind], 36.0, 0.3)
			fx.pop(pos + Vector2(0, -18), "+%s" % NAME[e.kind], BALL_COL[e.kind], 18)
		"gain":
			fx.pop(Vector2(g.launch_x, g.floor_y - 30), "+%d 공" % e.kinds.size(), Color("fff1b0"), 22, 1.0)
		"turn":
			sfx.play("paddle", 0.8)
		"queen_rush":
			fx.pop(pos + Vector2(0, -26), "퀸 돌진!", Color("ff7fb0"), 18, 1.0)
		"king_arrive":
			sfx.play("king", 0.7, 4.0)
			shake = maxf(shake, 14.0)
			fx.ring(pos, Color("ffd34d"), 200.0, 0.7)
			fx.pop(pos + Vector2(0, 90), "상대 킹 등장!", Color("ffd34d"), 30, 1.6)
		"mate":
			sfx.play("mate")
			shake = maxf(shake, 12.0)
		"win":
			sfx.play("win")
			_stop(_feel("hitstop_win"))
			shake = maxf(shake, _feel("shake_king") * 1.6)
			fx.burst(pos, Color("ffd34d"), 60, 560.0, 8.0)
			fx.burst(pos, Color.WHITE, 30, 700.0, 4.0)
			fx.ring(pos, Color("ffd34d"), 240.0, 0.8)

# ---------- 그리기 (나머지는 brick_draw.gd) ----------

func _draw() -> void:
	BrickDraw.all(self)
