class_name BrickGame
extends RefCounted
## 체스 벽돌깨기 시범판 규칙 (12-02, 스와이프 벽돌깨기 방식). 화면 없음 · 결정적 (시드 RNG 하나 · 고정 걸음 step).
## 한 턴: 조준 → 내 군대 (공) 를 한 줄로 쏨 → 다 돌아오면 상대 군대가 한 줄 내려오고 새 줄.
## 첫 공이 떨어진 자리가 다음 쏘는 자리. +기물 줍기 = 공이 늘어남. 벽돌이 맨 아래 줄에 닿으면 메이트 (짐).
## 정해진 턴에 2×2 킹 보스가 나오고, 깨면 이김. 벽돌 반응은 brick_react.gd.

const STEP := 1.0 / 120.0

var cfg := ConfigFile.new()
var cols := 7
var rows := 11
var cell := 60.0
var W := 420.0
var H := 660.0
var floor_y := 648.0
var radius := 7.0

var bricks: Array[Dictionary] = []
var pickups: Array[Dictionary] = []  # {c, r, kind}
var army: Array[String] = []
var balls: Array[Dictionary] = []
var queue: Array[String] = []  # 이번 턴에 아직 안 나간 공
var gained: Array[String] = []  # 이번 턴에 주운 것 (턴 끝에 더함)
var launch_x := 210.0
var next_x := -1.0
var aim_deg := 90.0
var state := "aim"  # aim · fire · win · mate
var turn := 1
var combo := 0
var best_combo := 0
var broken := 0
var time := 0.0
var turn_time := 0.0
var events: Array[Dictionary] = []
var rng := RandomNumberGenerator.new()
var _spawn_t := 0.0
var _next_id := 1
var _auto_rng := RandomNumberGenerator.new()

func _init(seed_v: int = 1, army_override: Array = []) -> void:
	rng.seed = seed_v
	_auto_rng.seed = seed_v * 7 + 3
	cfg.load("res://data/brick.cfg")
	cols = num("field", "cols", 7)
	rows = num("field", "rows", 11)
	cell = num("field", "cell", 60.0)
	radius = num("ball", "radius", 7.0)
	W = cols * cell
	H = rows * cell
	floor_y = H - float(num("field", "floor_gap", 12.0))
	launch_x = W * 0.5
	var src: Array = army_override if not army_override.is_empty() else num("ball", "army", ["P"])
	for k in src:
		army.append(str(k))
	BrickReact.spawn_row(self)

func num(sec: String, key: String, def: Variant) -> Variant:
	return cfg.get_value(sec, key, def)

func add_brick(kind: String, c: int, r: int, w: int, h: int, hp: int) -> Dictionary:
	var b := {"id": _next_id, "kind": kind, "c": c, "r": r, "w": w, "h": h, "hp": hp, "max": hp, "dodged": false}
	_next_id += 1
	bricks.append(b)
	return b

func rect_of(b: Dictionary) -> Rect2:
	return Rect2(b.c * cell, b.r * cell, b.w * cell, b.h * cell)

func brick_at(c: int, r: int) -> Dictionary:
	for b in bricks:
		if c >= b.c and c < b.c + b.w and r >= b.r and r < b.r + b.h:
			return b
	return {}

func pickup_at(c: int, r: int) -> Dictionary:
	for p in pickups:
		if p.c == c and p.r == r:
			return p
	return {}

func cell_free(c: int, r: int) -> bool:
	return c >= 0 and c < cols and r >= 0 and r < rows and brick_at(c, r).is_empty() and pickup_at(c, r).is_empty()

func king() -> Dictionary:
	for b in bricks:
		if b.kind == "K":
			return b
	return {}

func emit(t: String, d: Dictionary = {}) -> void:
	d["t"] = t
	events.append(d)

func aim_dir(deg: float) -> Vector2:
	var d := clampf(deg, 8.0, 172.0)
	return Vector2(cos(deg_to_rad(d)), -sin(deg_to_rad(d)))

## 기물별 남은 수 (화면)
func count(kind: String) -> int:
	return army.count(kind)

# ---------- 쏘기 ----------

func fire(deg: float) -> void:
	if state != "aim":
		return
	aim_deg = clampf(deg, 8.0, 172.0)
	queue = army.duplicate()
	_spawn_t = 0.0
	next_x = -1.0
	combo = 0
	turn_time = 0.0
	state = "fire"
	emit("fire", {"n": queue.size()})

func _spawn_ball() -> void:
	var k: String = queue.pop_front()
	var v := aim_dir(aim_deg) * speed()
	if k == "B":
		v = _diag(v)
	balls.append({"kind": k, "base": k, "pos": Vector2(launch_x, floor_y), "vel": v, "jump_cd": 0.0,
		"pierced": {}, "done": false})
	emit("launch", {"kind": k})

func speed() -> float:
	return float(num("ball", "speed", 720.0))

func _diag(v: Vector2) -> Vector2:
	var sx := 1.0 if v.x >= 0.0 else -1.0
	var sy := 1.0 if v.y >= 0.0 else -1.0
	return Vector2(sx, sy).normalized() * v.length()

func _ortho(v: Vector2) -> bool:
	var lim := deg_to_rad(float(num("ball", "rook_axis_deg", 12.0)))
	var a := absf(atan2(v.y, v.x))
	return minf(minf(a, absf(a - PI * 0.5)), absf(PI - a)) <= lim

## 이 공이 지금 관통하는가 (룩 = 가로 · 세로일 때 · 퀸 = 늘)
func piercing(b: Dictionary) -> bool:
	return b.kind == "Q" or (b.kind == "R" and _ortho(b.vel))

# ---------- 한 걸음 ----------

func step() -> void:
	if state != "fire":
		return
	time += STEP
	turn_time += STEP
	if not queue.is_empty():
		_spawn_t -= STEP
		if _spawn_t <= 0.0:
			_spawn_ball()
			_spawn_t = float(num("ball", "interval", 0.06))
	for b in balls:
		if not b.done:
			_move_ball(b)
		if state != "fire":
			return
	if queue.is_empty() and balls.all(func(b: Dictionary) -> bool: return b.done):
		_end_turn()

func _move_ball(b: Dictionary) -> void:
	b.jump_cd = maxf(0.0, b.jump_cd - STEP)
	var n := maxi(1, ceili(speed() * STEP / 3.0))
	var sdt := STEP / n
	for i in n:
		b.pos += b.vel * sdt
		_walls(b)
		if b.pos.y >= floor_y and b.vel.y > 0.0:
			b.pos.y = floor_y
			b.done = true
			if next_x < 0.0:
				next_x = b.pos.x
				emit("land", {"pos": b.pos})
			return
		_pickups(b)
		_bricks(b)
		if state != "fire":
			return

func _walls(b: Dictionary) -> void:
	var p: Vector2 = b.pos
	if p.x < radius:
		b.pos.x = radius
		b.vel.x = absf(b.vel.x)
		_fix_flat(b)
	elif p.x > W - radius:
		b.pos.x = W - radius
		b.vel.x = -absf(b.vel.x)
		_fix_flat(b)
	if p.y < radius:
		b.pos.y = radius
		b.vel.y = absf(b.vel.y)
		emit("wall", {"pos": b.pos})
		if b.kind == "P":
			# 폰이 맨 위 (상대 진영 끝) 에 닿음 = 이번 턴 동안 퀸
			b.kind = "Q"
			emit("promote", {"pos": b.pos})

## 너무 눕게 날면 끝없이 오가므로 세로 속도를 조금 줌
func _fix_flat(b: Dictionary) -> void:
	var m := speed() * float(num("ball", "min_vy", 0.12))
	if absf(b.vel.y) < m:
		b.vel.y = m if b.vel.y >= 0.0 else -m
		b.vel = b.vel.normalized() * speed()

func _pickups(b: Dictionary) -> void:
	for p in pickups:
		var c := Vector2((p.c + 0.5) * cell, (p.r + 0.5) * cell)
		if c.distance_to(b.pos) < radius + 13.0:
			pickups.erase(p)
			gained.append(p.kind)
			emit("collect", {"pos": c, "kind": p.kind})
			return

func _bricks(b: Dictionary) -> void:
	var p: Vector2 = b.pos
	var pierced: Dictionary = b.pierced
	for id in pierced.keys():
		var still := false
		for br in bricks:
			if br.id == id and _overlap(rect_of(br), p):
				still = true
		if not still:
			pierced.erase(id)
	var best := {}
	var best_d := INF
	for br in bricks:
		if pierced.has(br.id):
			continue
		var r := rect_of(br)
		if not _overlap(r, p):
			continue
		var d := r.get_center().distance_squared_to(p)
		if d < best_d:
			best_d = d
			best = br
	if best.is_empty():
		return
	var hit: Dictionary = best
	var r2 := rect_of(hit)
	combo += 1
	best_combo = maxi(best_combo, combo)
	var dmg: int = int(num("ball", "queen_damage", 2)) if b.kind == "Q" else 1
	if piercing(b) and hit.kind != "K":
		pierced[hit.id] = true
		emit("pierce", {"pos": p, "kind": b.kind})
		BrickReact.damage(self, hit, dmg, p, b)
		return
	var knight_jump: bool = b.kind == "N" and b.vel.y < 0.0 and b.jump_cd <= 0.0
	BrickReact.damage(self, hit, dmg, p, b)
	if knight_jump and _knight_jump(b):
		return
	var dx := minf(absf(p.x + radius - r2.position.x), absf(r2.end.x - (p.x - radius)))
	var dy := minf(absf(p.y + radius - r2.position.y), absf(r2.end.y - (p.y - radius)))
	if dx < dy:
		b.vel.x = absf(b.vel.x) * (-1.0 if p.x < r2.get_center().x else 1.0)
		b.pos.x = (r2.position.x - radius) if p.x < r2.get_center().x else (r2.end.x + radius)
	else:
		b.vel.y = absf(b.vel.y) * (-1.0 if p.y < r2.get_center().y else 1.0)
		b.pos.y = (r2.position.y - radius) if p.y < r2.get_center().y else (r2.end.y + radius)
	if hit.kind == "B" or b.kind == "B":
		# 비숍 벽돌은 공을 대각선으로 꺾음 · 비숍 공은 늘 대각선
		b.vel = _diag(b.vel)
	_fix_flat(b)

func _overlap(r: Rect2, p: Vector2) -> bool:
	var q := Vector2(clampf(p.x, r.position.x, r.end.x), clampf(p.y, r.position.y, r.end.y))
	return q.distance_squared_to(p) < radius * radius

func circle_free(p: Vector2) -> bool:
	if p.x < radius or p.x > W - radius or p.y < radius or p.y > floor_y - cell:
		return false
	for br in bricks:
		if _overlap(rect_of(br), p):
			return false
	return true

## 나이트 공: 벽돌을 맞히면 L 자로 앞줄을 건너뜀 (위로 두 칸 + 옆 한 칸)
func _knight_jump(b: Dictionary) -> bool:
	var p: Vector2 = b.pos
	var sx := 1.0 if b.vel.x >= 0.0 else -1.0
	for s in [sx, -sx]:
		var to := p + Vector2(s * cell, -2.0 * cell)
		if circle_free(to):
			emit("jump", {"from": p, "to": to})
			b.pos = to
			b.jump_cd = float(num("ball", "knight_cooldown", 0.12))
			return true
	return false

func _end_turn() -> void:
	balls.clear()
	for k in gained:
		army.append(k)
	if not gained.is_empty():
		emit("gain", {"kinds": gained.duplicate()})
	gained.clear()
	if next_x >= 0.0:
		launch_x = clampf(next_x, radius, W - radius)
	turn += 1
	BrickReact.advance(self)
	if state == "fire":
		state = "aim"
		emit("turn", {"turn": turn})

## 이번 턴 공을 모두 바닥으로 (화면의 "거둬들이기")
func recall() -> void:
	if state != "fire":
		return
	queue.clear()
	for b in balls:
		if not b.done:
			b.done = true
			if next_x < 0.0:
				next_x = b.pos.x
	_end_turn()

## 자동 조종 (시험 · 화면 찍기): 킹이 있으면 킹 쪽을 자주, 아니면 아무 데나
func auto() -> void:
	if state != "aim":
		return
	var k := king()
	var deg := _auto_rng.randf_range(20.0, 160.0)
	if not k.is_empty() and _auto_rng.randf() < 0.5:
		var d := rect_of(k).get_center() - Vector2(launch_x, floor_y)
		deg = rad_to_deg(atan2(-d.y, d.x)) + _auto_rng.randf_range(-12.0, 12.0)
	fire(deg)
