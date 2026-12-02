class_name BrickGame
extends RefCounted
## 체스 벽돌깨기 시범판 규칙 (12-02). 화면 없음 · 결정적 (시드 RNG 하나 · 고정 걸음 step).
## 패들 = 내 킹 · 공 = 내 기물 (폰 · 나이트 · 비숍 · 룩 · 퀸) · 벽돌 = 상대 기물 · 2×2 킹을 깨면 이김.
## 벽돌이 맞았을 때 반응은 brick_react.gd. 화면 (view/brick_view.gd) 은 events 를 읽어 손맛을 낸다.

const STEP := 1.0 / 120.0

var cfg := ConfigFile.new()
var cols := 8
var cw := 60.0
var ch := 30.0
var top := 16.0
var W := 480.0
var H := 660.0
var paddle_y := 618.0
var paddle_w0 := 104.0
var paddle_h := 14.0
var radius := 8.0

var paddle_x := 240.0
var target_x := 240.0
var stun := 0.0
var bricks: Array[Dictionary] = []
var shards: Array[Dictionary] = []
var army: Array[String] = []
var ball := {}
var held := true
var state := "aim"  # aim (공이 패들 위) · play · win · mate
var combo := 0
var best_combo := 0
var checks := 0
var broken := 0
var time := 0.0
var events: Array[Dictionary] = []
var rng := RandomNumberGenerator.new()
var _next_id := 1
# 자동 조종 (시험 · 화면 찍기용)
var _auto_rng := RandomNumberGenerator.new()
var _auto_off := 0.0

func _init(seed_v: int = 1, army_override: Array = []) -> void:
	rng.seed = seed_v
	_auto_rng.seed = seed_v * 7 + 3
	cfg.load("res://data/brick.cfg")
	cols = cfg.get_value("field", "cols", 8)
	cw = cfg.get_value("field", "cell_w", 60.0)
	ch = cfg.get_value("field", "cell_h", 30.0)
	top = cfg.get_value("field", "top", 16.0)
	H = cfg.get_value("field", "height", 660.0)
	paddle_y = cfg.get_value("field", "paddle_y", 618.0)
	paddle_w0 = cfg.get_value("field", "paddle_w", 104.0)
	paddle_h = cfg.get_value("field", "paddle_h", 14.0)
	radius = cfg.get_value("ball", "radius", 8.0)
	W = cols * cw
	paddle_x = W * 0.5
	target_x = paddle_x
	_load_layout()
	var src: Array = army_override if not army_override.is_empty() else cfg.get_value("layout", "army", ["P"])
	for k in src:
		army.append(str(k))
	_next_ball()

func num(sec: String, key: String, def: Variant) -> Variant:
	return cfg.get_value(sec, key, def)

func _load_layout() -> void:
	var rows: Array = cfg.get_value("layout", "rows", [])
	var hp: Dictionary = cfg.get_value("bricks", "hp", {})
	var king_done := false
	for r in rows.size():
		var line: String = rows[r]
		for c in mini(line.length(), cols):
			var k := line[c]
			if k == "." or k == " ":
				continue
			if k == "K":
				if king_done:
					continue
				king_done = true
				add_brick("K", c, r, 2, 2, int(hp.get("K", 6)))
			else:
				add_brick(k, c, r, 1, 1, int(hp.get(k, 1)))

func add_brick(kind: String, c: int, r: int, w: int, h: int, hp: int) -> Dictionary:
	var b := {"id": _next_id, "kind": kind, "c": c, "r": r, "w": w, "h": h, "hp": hp, "max": hp}
	_next_id += 1
	bricks.append(b)
	return b

func rect_of(b: Dictionary) -> Rect2:
	return Rect2(b.c * cw, top + b.r * ch, b.w * cw, b.h * ch)

func paddle_w() -> float:
	return paddle_w0 * (float(num("bricks", "stun_scale", 0.6)) if stun > 0.0 else 1.0)

func brick_at(c: int, r: int) -> Dictionary:
	for b in bricks:
		if c >= b.c and c < b.c + b.w and r >= b.r and r < b.r + b.h:
			return b
	return {}

func king() -> Dictionary:
	for b in bricks:
		if b.kind == "K":
			return b
	return {}

func emit(t: String, d: Dictionary = {}) -> void:
	d["t"] = t
	events.append(d)

# ---------- 공 고르기 · 쏘기 ----------

func _next_ball() -> void:
	if army.is_empty():
		state = "mate"
		emit("mate")
		return
	var k: String = army.pop_front()
	ball = {"kind": k, "pos": Vector2(paddle_x, paddle_y - radius - 1.0), "vel": Vector2.ZERO,
		"jump_cd": 0.0, "pierced": {}}
	held = true
	state = "aim"

## 패들 위 공을 남은 군대의 다른 기물로 바꿈 (쏘기 전만)
func pick(kind: String) -> bool:
	if state != "aim" or ball.kind == kind:
		return false
	var i := army.find(kind)
	if i < 0:
		return false
	army[i] = ball.kind
	ball.kind = kind
	emit("pick", {"kind": kind})
	return true

func launch(angle_deg: float = -12.0) -> void:
	if state != "aim":
		return
	var a := deg_to_rad(angle_deg)
	ball.vel = Vector2(sin(a), -cos(a)) * speed()
	if ball.kind == "B":
		ball.vel = _diag(ball.vel)
	held = false
	state = "play"
	emit("launch", {"kind": ball.kind})

func speed() -> float:
	return minf(float(num("ball", "speed", 520.0)) + combo * float(num("ball", "speed_per_combo", 8.0)),
		float(num("ball", "speed_max", 780.0)))

func _diag(v: Vector2) -> Vector2:
	var sx := 1.0 if v.x >= 0.0 else -1.0
	var sy := 1.0 if v.y >= 0.0 else -1.0
	return Vector2(sx, sy).normalized() * v.length()

func _ortho(v: Vector2) -> bool:
	var lim := deg_to_rad(float(num("ball", "rook_axis_deg", 22.0)))
	var a := absf(atan2(v.y, v.x))  # 0 ~ PI
	var off := minf(minf(a, absf(a - PI * 0.5)), absf(PI - a))
	return off <= lim

## 공이 지금 관통하는가 (룩 = 가로 · 세로일 때 · 퀸 = 늘)
func piercing() -> bool:
	if held or ball.is_empty():
		return false
	return ball.kind == "Q" or (ball.kind == "R" and _ortho(ball.vel))

# ---------- 한 걸음 ----------

func step() -> void:
	if state == "win" or state == "mate":
		return
	time += STEP
	stun = maxf(0.0, stun - STEP)
	var hw := paddle_w() * 0.5
	paddle_x = clampf(target_x, hw, W - hw)
	if held:
		ball.pos = Vector2(paddle_x, paddle_y - radius - 1.0)
	else:
		_move_ball()
	BrickReact.move_shards(self)

func _move_ball() -> void:
	ball.jump_cd = maxf(0.0, ball.jump_cd - STEP)
	var v: Vector2 = ball.vel
	var n := maxi(1, ceili(v.length() * STEP / 3.0))
	var sdt := STEP / n
	for i in n:
		if state != "play":
			return
		ball.pos += ball.vel * sdt
		_walls()
		_paddle()
		_bricks()
		if ball.pos.y - radius > H:
			_lose_ball()
			return

func _walls() -> void:
	var p: Vector2 = ball.pos
	if p.x < radius:
		ball.pos.x = radius
		ball.vel.x = absf(ball.vel.x)
		emit("wall", {"pos": ball.pos})
	elif p.x > W - radius:
		ball.pos.x = W - radius
		ball.vel.x = -absf(ball.vel.x)
		emit("wall", {"pos": ball.pos})
	if p.y < radius:
		ball.pos.y = radius
		ball.vel.y = absf(ball.vel.y)
		emit("wall", {"pos": ball.pos})
		if ball.kind == "P":
			# 폰이 맨 윗줄 (상대 진영 끝) 에 닿음 = 승급
			ball.kind = "Q"
			emit("promote", {"pos": ball.pos})

func _paddle() -> void:
	if ball.vel.y <= 0.0:
		return
	var p: Vector2 = ball.pos
	var hw := paddle_w() * 0.5
	if p.y + radius >= paddle_y and p.y - radius <= paddle_y + paddle_h and absf(p.x - paddle_x) <= hw + radius:
		var off := clampf((p.x - paddle_x) / hw, -1.0, 1.0)
		var a := deg_to_rad(float(num("ball", "paddle_angle", 62.0))) * off
		ball.vel = Vector2(sin(a), -cos(a)) * speed()
		if ball.kind == "B":
			ball.vel = _diag(ball.vel)
		ball.pos.y = paddle_y - radius
		emit("paddle", {"pos": ball.pos, "combo": combo, "off": off})
		combo = 0

func _bricks() -> void:
	var p: Vector2 = ball.pos
	var pierced: Dictionary = ball.pierced
	# 관통 중인 벽돌에서 빠져나오면 지움
	for id in pierced.keys():
		var still := false
		for b in bricks:
			if b.id == id and _overlap(rect_of(b), p):
				still = true
		if not still:
			pierced.erase(id)
	var best := {}
	var best_d := INF
	for b in bricks:
		if pierced.has(b.id):
			continue
		var r := rect_of(b)
		if not _overlap(r, p):
			continue
		var d := r.get_center().distance_squared_to(p)
		if d < best_d:
			best_d = d
			best = b
	if best.is_empty():
		return
	var b: Dictionary = best
	var r2 := rect_of(b)
	combo += 1
	best_combo = maxi(best_combo, combo)
	var dmg := int(num("ball", "queen_damage", 2)) if ball.kind == "Q" else 1
	if piercing() and b.kind != "K":
		pierced[b.id] = true
		emit("pierce", {"pos": p, "kind": ball.kind})
		BrickReact.damage(self, b, dmg, p)
		_speed_up()
		return
	# 튕김: 덜 파고든 쪽으로 밀어냄
	var dx := minf(absf(p.x + radius - r2.position.x), absf(r2.end.x - (p.x - radius)))
	var dy := minf(absf(p.y + radius - r2.position.y), absf(r2.end.y - (p.y - radius)))
	var knight_jump: bool = ball.kind == "N" and ball.vel.y < 0.0 and ball.jump_cd <= 0.0
	BrickReact.damage(self, b, dmg, p)
	if knight_jump and _knight_jump(p):
		_speed_up()
		return
	if dx < dy:
		ball.vel.x = absf(ball.vel.x) * (-1.0 if p.x < r2.get_center().x else 1.0)
		ball.pos.x = (r2.position.x - radius) if p.x < r2.get_center().x else (r2.end.x + radius)
	else:
		ball.vel.y = absf(ball.vel.y) * (-1.0 if p.y < r2.get_center().y else 1.0)
		ball.pos.y = (r2.position.y - radius) if p.y < r2.get_center().y else (r2.end.y + radius)
	if b.kind == "B" or ball.kind == "B":
		# 비숍 벽돌은 공을 대각선으로 꺾음 · 비숍 공은 늘 대각선
		ball.vel = _diag(ball.vel)
	_speed_up()

func _speed_up() -> void:
	ball.vel = ball.vel.normalized() * speed()

func _overlap(r: Rect2, p: Vector2) -> bool:
	var q := Vector2(clampf(p.x, r.position.x, r.end.x), clampf(p.y, r.position.y, r.end.y))
	return q.distance_squared_to(p) < radius * radius

func circle_free(p: Vector2) -> bool:
	if p.x < radius or p.x > W - radius or p.y < radius:
		return false
	for b in bricks:
		if _overlap(rect_of(b), p):
			return false
	return true

## 나이트 공: 벽돌을 맞히면 L 자로 앞줄을 건너뜀 (위로 두 칸 + 옆 한 칸)
func _knight_jump(p: Vector2) -> bool:
	var sx := 1.0 if ball.vel.x >= 0.0 else -1.0
	for s in [sx, -sx]:
		for dyc in [2.0, 3.0]:
			var to := p + Vector2(s * cw, -dyc * ch)
			if circle_free(to):
				emit("jump", {"from": p, "to": to})
				ball.pos = to
				ball.jump_cd = float(num("ball", "knight_cooldown", 0.25))
				return true
	return false

func _lose_ball() -> void:
	checks += 1
	combo = 0
	emit("check", {"pos": Vector2(ball.pos.x, H)})
	_next_ball()

## 자동 조종 (시험 · 화면 찍기). 공 밑으로 패들을 옮기고, 맞을 때마다 조준을 바꿈.
func auto() -> void:
	if state == "aim":
		launch(_auto_rng.randf_range(-20.0, 20.0))
		return
	if state != "play":
		return
	for e in events:
		if e.t == "paddle":
			_auto_off = _auto_rng.randf_range(-0.8, 0.8)
	target_x = ball.pos.x - _auto_off * paddle_w() * 0.5
