class_name BrickGame
extends RefCounted
## 체스 벽돌깨기 시범판 규칙 (12-02 넷째판: 내려오는 버티기 + 상납금). 화면 없음 · 결정적 (시드 RNG · 고정 걸음).
## 한 판 = 한 번 쏘기 (공 여러 개, 탄 퍼짐). 공이 다 돌아오면 적은 체스처럼 바닥 쪽으로 · 내 기물은 한 칸 내려옴 · 새 줄.
## 어떤 기물이든 맨 아래 줄에 닿으면 게임오버. 아군 · 적 모두 부수면 돈 (값 × 콤보 배수). 적이 잡아먹은 내 기물은 돈 없음.
## tribute every 판마다 상납금 (모은 돈에서, 못 내면 끝). 움직임 · 새 줄 · 연쇄는 brick_react.gd.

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
var state := "aim"  # aim · fire · over
var why := ""  # 게임오버 까닭: bottom · tribute
var level := 1
var bank := 0  # 모은 돈
var tribute := 40
var paid := 0  # 낸 상납금 합
var breaks := 0  # 이번 판 깬 기물 (콤보 배수)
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
var _live := 0  # 아직 날고 있는 공
## 칸 지도 (렉 줄이기, 12-03): 칸 → 그 칸을 차지한 기물. 기물이 생기거나 · 없어지거나 · 움직이면 touch() → 다음에 물을 때 다시 만듦
var _grid: Array = []
var _dirty := true
var version := 0  # 판 모양이 바뀔 때마다 +1 (화면이 적 미리 보기를 다시 계산할 때 봄)

var late := false  # 최종장 시험 설정 ([late] 이 덮어씀)
var start_level := 1
var no_foe := false

func _init(seed_v: int = 1, setup: bool = true, late_mode: bool = false) -> void:
	rng.seed = seed_v
	_auto_rng.seed = seed_v * 7 + 3
	cfg.load("res://data/brick.cfg")
	late = late_mode
	start_level = int(cfg.get_value("late", "start_level", 30)) if late else 1
	level = start_level
	cols = num("field", "cols", 7)
	rows = num("field", "rows", 11)
	cell = num("field", "cell", 60.0)
	radius = num("ball", "radius", 7.0)
	ball_count = num("ball", "count", 10)
	spread = num("ball", "spread", 7.0)
	tribute = num("tribute", "amount", 40)
	W = cols * cell
	H = rows * cell
	floor_y = H - float(num("field", "floor_gap", 12.0))
	launch_x = W * 0.5
	if setup:
		for i in int(num("field", "start_rows", 3)):
			if i > 0:
				for b in bricks:
					b.r += 1
				touch()
				for p in pickups:
					p.r += 1
			# 처음 깔 때 아래쪽 줄은 내 기물만 (적이 첫 판에 바로 바닥까지 오지 않게) · 적은 맨 위 두 줄에서
			no_foe = i < int(num("field", "start_rows", 3)) - 2
			BrickReact.spawn_row(self)
		no_foe = false

## 숫자 읽기. 최종장이면 [late] 의 "칸/이름" 이 먼저 (예: row/foe_chance)
func num(sec: String, key: String, def: Variant) -> Variant:
	if late and cfg.has_section_key("late", sec + "/" + key):
		return cfg.get_value("late", sec + "/" + key)
	return cfg.get_value(sec, key, def)

## size 2 = 2×2 거대 기물 (c, r = 왼쪽 위 칸)
func add_brick(kind: String, side: String, c: int, r: int, hp: int, size: int = 1) -> Dictionary:
	var b := {"id": _next_id, "kind": kind, "side": side, "c": c, "r": r, "w": size, "h": size, "hp": hp, "max": hp}
	_next_id += 1
	bricks.append(b)
	touch()
	return b

func remove_brick(b: Dictionary) -> void:
	b["dead"] = true
	bricks.erase(b)
	touch()

func alive(b: Dictionary) -> bool:
	return not b.get("dead", false)

## 기물이 움직였거나 생겼거나 없어짐 → 칸 지도를 새로
func touch() -> void:
	_dirty = true
	version += 1

func _rebuild() -> void:
	_grid.resize(cols * rows)
	_grid.fill(null)
	for b in bricks:
		for dc in b.w:
			for dr in b.h:
				var c: int = b.c + dc
				var r: int = b.r + dr
				if inside(c, r):
					_grid[r * cols + c] = b
	_dirty = false

func rect_of(b: Dictionary) -> Rect2:
	return Rect2(b.c * cell, b.r * cell, b.w * cell, b.h * cell)

func brick_at(c: int, r: int) -> Dictionary:
	if not inside(c, r):
		return {}
	if _dirty:
		_rebuild()
	var b: Variant = _grid[r * cols + c]
	return b if b != null else {}

## 공 (p) 과 겹친 기물 중 가운데가 가장 가까운 것. 공이 걸친 칸 (많아야 네 칸) 만 봄
func ball_hit(p: Vector2) -> Dictionary:
	var best := {}
	var best_d := INF
	var c0 := floori((p.x - radius) / cell)
	var c1 := floori((p.x + radius) / cell)
	var r0 := floori((p.y - radius) / cell)
	var r1 := floori((p.y + radius) / cell)
	for r in range(r0, r1 + 1):
		for c in range(c0, c1 + 1):
			var br := brick_at(c, r)
			if br.is_empty() or is_same(br, best):
				continue
			var rc := rect_of(br)
			if not _overlap(rc, p):
				continue
			var d := rc.get_center().distance_squared_to(p)
			if d < best_d:
				best_d = d
				best = br
	return best

func pickup_at(c: int, r: int) -> Dictionary:
	for p in pickups:
		if p.c == c and p.r == r:
			return p
	return {}

func inside(c: int, r: int) -> bool:
	return c >= 0 and c < cols and r >= 0 and r < rows

func cell_free(c: int, r: int) -> bool:
	return inside(c, r) and brick_at(c, r).is_empty() and pickup_at(c, r).is_empty()

## 다음 상납까지 남은 판 (0 = 이번 판 끝에 냄)
func tribute_in() -> int:
	var every := int(num("tribute", "every", 5))
	var n := level - start_level + 1
	return (every - n % every) % every

func emit(t: String, d: Dictionary = {}) -> void:
	d["t"] = t
	events.append(d)

func aim_dir(deg: float) -> Vector2:
	var d := clampf(deg, 8.0, 172.0)
	return Vector2(cos(deg_to_rad(d)), -sin(deg_to_rad(d)))

func mult() -> float:
	return minf(1.0 + breaks * float(num("money", "per_break", 0.2)), float(num("money", "max_mult", 4.0)))

## 기물이 깨졌을 때 돈 (paid = 내 공 · 연쇄로 깸. 적에게 잡아먹힌 내 기물은 false)
func pay(b: Dictionary, ok: bool) -> void:
	if not ok:
		emit("no_pay", {"pos": rect_of(b).get_center(), "kind": b.kind})
		return
	var val: Dictionary = num("money", "value", {})
	var m := mult()
	breaks += 1
	var base := int(val.get(b.kind, 1)) * (int(num("big", "value_mult", 4)) if b.w > 1 else 1)
	var gain := ceili(base * m)
	bank += gain
	emit("money", {"pos": rect_of(b).get_center(), "gain": gain, "mult": m, "kind": b.kind, "side": b.side, "big": b.w > 1})
	if breaks % 10 == 0:
		emit("chain", {"n": breaks})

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
	var a := aim_deg + rng.randf_range(-spread, spread)
	_live += 1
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
	if to_fire == 0 and _live <= 0:
		_end_turn()

func _move_ball(b: Dictionary) -> void:
	# 잘게 나눠 움직임 (벽돌을 뚫지 않게): 한 번에 공 반지름의 0.8 까지
	var n := maxi(1, ceili(speed() * STEP / (radius * 0.8)))
	var sdt := STEP / n
	for i in n:
		b.pos += b.vel * sdt
		_walls(b)
		if b.pos.y >= floor_y and b.vel.y > 0.0:
			b.pos.y = floor_y
			b.done = true
			_live -= 1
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
	var best := ball_hit(p)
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
	_live = 0
	if next_x >= 0.0:
		launch_x = clampf(next_x, radius, W - radius)
	emit("turn_end", {"breaks": breaks})
	# 상납 (이 판이 상납 판이면)
	if tribute_in() == 0:
		if bank < tribute:
			_over("tribute")
			return
		bank -= tribute
		paid += tribute
		emit("tribute", {"amount": tribute})
		tribute = ceili(tribute * float(num("tribute", "grow", 1.4)))
	level += 1
	BrickReact.advance(self)
	if state == "fire":
		state = "aim"
		emit("turn", {"level": level})

func _over(reason: String) -> void:
	state = "over"
	why = reason
	emit("over", {"why": reason})

## 이번 판 공을 모두 바닥으로 (화면의 "거둬들이기")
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

## 자동 조종 (시험 · 화면 찍기): 미리 보기에서 가장 깊이 내려올 적 → 가장 아래 기물 → 아무 데나
func auto() -> void:
	if state != "aim":
		return
	var deg := _auto_rng.randf_range(25.0, 155.0)
	if not bricks.is_empty() and _auto_rng.randf() < 0.8:
		var t: Dictionary = {}
		var best := -1
		for b in bricks:
			var deep: int = b.r * 2
			if b.side == "foe":
				var to := BrickReact.plan(self, b)
				deep = (to.y if to != BrickReact.NONE else b.r) * 2 + 3
			if deep > best:
				best = deep
				t = b
		var d := rect_of(t).get_center() - Vector2(launch_x, floor_y)
		deg = rad_to_deg(atan2(-d.y, d.x)) + _auto_rng.randf_range(-4.0, 4.0)
	fire(deg)
