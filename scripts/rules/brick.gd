class_name BrickGame
extends RefCounted
## 체스 벽돌깨기 시범판 규칙 (12-02 셋째판: 벽돌 = 내 기물 · 부수면 돈). 화면 없음 · 결정적 (시드 RNG · 고정 걸음).
## 한 판: 내 군대 + 상대 기물 몇 개가 랜덤으로 깔림 → turns 턴 동안 공을 쏨 (탄 퍼짐) → 내 기물을 부수면 값 × 콤보 배수 돈.
## 상대 기물을 부수면 공격 칸의 내 벽돌에 피해 (그렇게 깨진 건 돈 없음). 판 끝에 할당량을 못 채우면 짐.
## 벽돌 반응 · 배치 · 폰 행진은 brick_react.gd.

const STEP := 1.0 / 120.0

var cfg := ConfigFile.new()
var cols := 7
var rows := 11
var cell := 60.0
var W := 420.0
var H := 660.0
var floor_y := 648.0
var radius := 7.0

var bricks: Array[Dictionary] = []  # {id, kind, side: "me"|"foe", c, r, w, h, hp, max}
var pickups: Array[Dictionary] = []  # {c, r}
var balls: Array[Dictionary] = []
var ball_count := 10
var spread := 7.0
var to_fire := 0
var launch_x := 210.0
var next_x := -1.0
var aim_deg := 90.0
var state := "aim"  # aim · fire · clear (할당량 채움) · fail
var round_no := 1
var turns_left := 5
var quota := 40
var earned := 0  # 이번 판
var bank := 0  # 모은 돈 (상점용, 아직 안 씀)
var breaks := 0  # 이번 턴에 깬 내 기물 (콤보 배수)
var combo := 0  # 이번 턴에 맞힌 수 (소리 · 글)
var best_combo := 0
var broken := 0
var king_lost := false
var time := 0.0
var turn_time := 0.0
var events: Array[Dictionary] = []
var rng := RandomNumberGenerator.new()
var _spawn_t := 0.0
var _next_id := 1
var _auto_rng := RandomNumberGenerator.new()

func _init(seed_v: int = 1, setup: bool = true) -> void:
	rng.seed = seed_v
	_auto_rng.seed = seed_v * 7 + 3
	cfg.load("res://data/brick.cfg")
	cols = num("field", "cols", 7)
	rows = num("field", "rows", 11)
	cell = num("field", "cell", 60.0)
	radius = num("ball", "radius", 7.0)
	ball_count = num("ball", "count", 10)
	spread = num("ball", "spread", 7.0)
	W = cols * cell
	H = rows * cell
	floor_y = H - float(num("field", "floor_gap", 12.0))
	launch_x = W * 0.5
	if setup:
		start_round()

func num(sec: String, key: String, def: Variant) -> Variant:
	return cfg.get_value(sec, key, def)

func start_round() -> void:
	bricks.clear()
	pickups.clear()
	balls.clear()
	earned = 0
	king_lost = false
	turns_left = int(num("round", "turns", 5))
	quota = ceili(float(num("round", "quota", 40)) * pow(float(num("round", "quota_grow", 1.5)), round_no - 1))
	launch_x = W * 0.5
	BrickReact.deal(self)
	state = "aim"
	emit("round", {"round": round_no, "quota": quota})

## 할당량을 채운 뒤 다음 판 (상점은 아직: 부서진 기물은 그대로 돌아옴)
func next_round() -> void:
	if state != "clear":
		return
	round_no += 1
	start_round()

func add_brick(kind: String, side: String, c: int, r: int, hp: int) -> Dictionary:
	var b := {"id": _next_id, "kind": kind, "side": side, "c": c, "r": r, "w": 1, "h": 1, "hp": hp, "max": hp}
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

func mine_left() -> int:
	return bricks.filter(func(b: Dictionary) -> bool: return b.side == "me" and b.kind != "K").size()

func emit(t: String, d: Dictionary = {}) -> void:
	d["t"] = t
	events.append(d)

func aim_dir(deg: float) -> Vector2:
	var d := clampf(deg, 8.0, 172.0)
	return Vector2(cos(deg_to_rad(d)), -sin(deg_to_rad(d)))

func mult() -> float:
	return minf(1.0 + breaks * float(num("combo", "per_break", 0.2)), float(num("combo", "max", 4.0)))

## 내 기물이 깨졌을 때 돈 (paid = 내 공 · 내 기물 연쇄로 깸. 상대 공격으로 깨지면 false)
func pay(b: Dictionary, paid: bool) -> void:
	if b.side != "me":
		return
	if b.kind == "K":
		king_lost = true
		var before := earned
		earned = floori(earned * float(num("mine", "king_penalty", 0.5)))
		emit("king_lost", {"pos": rect_of(b).get_center(), "lost": before - earned})
		return
	if not paid:
		emit("no_pay", {"pos": rect_of(b).get_center(), "kind": b.kind})
		return
	var val: Dictionary = num("mine", "value", {})
	var m := mult()
	breaks += 1
	var gain := ceili(int(val.get(b.kind, 1)) * m)
	earned += gain
	emit("money", {"pos": rect_of(b).get_center(), "gain": gain, "mult": m, "kind": b.kind})

# ---------- 쏘기 ----------

func fire(deg: float) -> void:
	if state != "aim":
		return
	aim_deg = clampf(deg, 8.0, 172.0)
	to_fire = ball_count
	_spawn_t = 0.0
	next_x = -1.0
	combo = 0
	breaks = 0
	turn_time = 0.0
	state = "fire"
	emit("fire", {"n": to_fire})

func _spawn_ball() -> void:
	to_fire -= 1
	# 탄 퍼짐: 공마다 겨눈 방향에서 조금씩 흩어짐
	var a := aim_deg + rng.randf_range(-spread, spread)
	balls.append({"pos": Vector2(launch_x, floor_y), "vel": aim_dir(a) * speed(), "done": false})
	emit("launch")

func speed() -> float:
	return float(num("ball", "speed", 720.0))

func _diag(v: Vector2) -> Vector2:
	var sx := 1.0 if v.x >= 0.0 else -1.0
	var sy := 1.0 if v.y >= 0.0 else -1.0
	return Vector2(sx, sy).normalized() * v.length()

# ---------- 한 걸음 ----------

func step() -> void:
	if state != "fire":
		return
	time += STEP
	turn_time += STEP
	if to_fire > 0:
		_spawn_t -= STEP
		if _spawn_t <= 0.0:
			_spawn_ball()
			_spawn_t = float(num("ball", "interval", 0.06))
	for b in balls:
		if not b.done:
			_move_ball(b)
	if to_fire == 0 and balls.all(func(b: Dictionary) -> bool: return b.done):
		_end_turn()

func _move_ball(b: Dictionary) -> void:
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
			ball_count += 1
			emit("collect", {"pos": c})
			return

func _bricks(b: Dictionary) -> void:
	var p: Vector2 = b.pos
	var best := {}
	var best_d := INF
	for br in bricks:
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
	var dx := minf(absf(p.x + radius - r2.position.x), absf(r2.end.x - (p.x - radius)))
	var dy := minf(absf(p.y + radius - r2.position.y), absf(r2.end.y - (p.y - radius)))
	if dx < dy:
		b.vel.x = absf(b.vel.x) * (-1.0 if p.x < r2.get_center().x else 1.0)
		b.pos.x = (r2.position.x - radius) if p.x < r2.get_center().x else (r2.end.x + radius)
	else:
		b.vel.y = absf(b.vel.y) * (-1.0 if p.y < r2.get_center().y else 1.0)
		b.pos.y = (r2.position.y - radius) if p.y < r2.get_center().y else (r2.end.y + radius)
	if hit.kind == "B" and hit.side == "me":
		# 내 비숍 = 공을 대각선으로 꺾는 길잡이
		b.vel = _diag(b.vel)
	_fix_flat(b)
	BrickReact.damage(self, hit, 1, p)

func _overlap(r: Rect2, p: Vector2) -> bool:
	var q := Vector2(clampf(p.x, r.position.x, r.end.x), clampf(p.y, r.position.y, r.end.y))
	return q.distance_squared_to(p) < radius * radius

func _end_turn() -> void:
	balls.clear()
	if next_x >= 0.0:
		launch_x = clampf(next_x, radius, W - radius)
	turns_left -= 1
	emit("turn_end", {"earned": earned, "breaks": breaks})
	if earned >= quota:
		_finish(true)
		return
	if turns_left <= 0 or mine_left() == 0:
		_finish(false)
		return
	BrickReact.march(self)
	state = "aim"
	emit("turn", {"left": turns_left})

func _finish(ok: bool) -> void:
	if ok:
		bank += earned
		state = "clear"
		emit("clear", {"earned": earned, "quota": quota})
	else:
		state = "fail"
		emit("fail", {"earned": earned, "quota": quota})

## 이번 턴 공을 모두 바닥으로 (화면의 "거둬들이기")
func recall() -> void:
	if state != "fire":
		return
	to_fire = 0
	for b in balls:
		if not b.done:
			b.done = true
			if next_x < 0.0:
				next_x = b.pos.x
	_end_turn()

## 자동 조종 (시험 · 화면 찍기): 내 기물이 많은 쪽 · 아무 데나
func auto() -> void:
	if state == "clear":
		next_round()
		return
	if state != "aim":
		return
	var deg := _auto_rng.randf_range(25.0, 155.0)
	var mine := bricks.filter(func(b: Dictionary) -> bool: return b.side == "me" and b.kind != "K")
	if not mine.is_empty() and _auto_rng.randf() < 0.6:
		var t: Dictionary = mine[_auto_rng.randi_range(0, mine.size() - 1)]
		var d := rect_of(t).get_center() - Vector2(launch_x, floor_y)
		deg = rad_to_deg(atan2(-d.y, d.x))
	fire(deg)
