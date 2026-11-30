class_name Pinball
extends RefCounted
## 핀볼 규칙 (14차, docs/핀볼_설계.md). 공은 위에서 떨어지며 판 위 기물 (둥근 범퍼) 에 튕기고, 부딪힐 때마다 돈.
## 결정적: 고도 물리 엔진은 안 씀. 같은 시드 + 같은 배치 + 같은 발사 자리 = 같은 길 (시험 · 리플레이).
## 3D 화면은 drop() 이 돌려준 길 (path) 과 부딪힘 (hits) 을 그대로 다시 그릴 뿐.
## 좌표 = 칸 단위: x 0 (a 열 왼쪽) ~ 8, y 0 (8 줄 위) ~ 8 (1 줄 아래). 칸 i (a1 = 0) 의 가운데 = (i%8 + 0.5, 7 - i/8 + 0.5).
## 숫자 = data/pinball.cfg. 공이 많아져 느려지면 이 파일만 C++ (GDExtension) 로 옮김.

const DATA := "res://data/pinball.cfg"
const DT := 1.0 / 120.0          # 계산 한 걸음 (초)
const REC := 2                   # 길은 이 걸음마다 한 점 (60 점 / 초)

static var _cfg: ConfigFile

## 판 위 기물: 칸 → {"code", "look", "tier", "hp", "gold", "obst"}
var pieces := {}
var holes: Array[int] = []
var flags := {}                  # 오늘 판 전체 효과 (777 같은 갈래 3개): "p" · "b" · "r" · "q"
var tribe := {}                  # 종족 강화 단계 (갈래 → 1 ~ 5, 확률 단말기)
var mods := {}                   # 부적: tough 버팀 · pawn 폰 돈 · combo 콤보 최대 · queen 퀸 공 배율 · safety 바닥 받침
var rng := RandomNumberGenerator.new()

func _init(seed_value: int = 1) -> void:
	rng.seed = seed_value

static func cfg() -> ConfigFile:
	if _cfg == null:
		_cfg = ConfigFile.new()
		_cfg.load(DATA)
	return _cfg

static func num(sec: String, key: String, def: float = 0.0) -> float:
	return float(cfg().get_value(sec, key, def))

static func num_s(sec: String, key: String, def: String = "") -> String:
	return str(cfg().get_value(sec, key, def))

static func center(i: int) -> Vector2:
	return Vector2(i % 8 + 0.5, 7 - i / 8 + 0.5)

## 판 좌표 → 칸 (-1 = 판 밖)
static func sq_at(p: Vector2) -> int:
	if p.x < 0 or p.x >= 8 or p.y < 0 or p.y >= 8:
		return -1
	return (7 - int(p.y)) * 8 + int(p.x)

## 버팀 횟수 = 갈래 기본 + 강화 단계 (+ 폰 종족 강화)
func hp_of(code: String) -> int:
	var lk := Pieces.look(code)
	var n := int(num("look_" + lk, "hp", 3)) + Pieces.tier(code) + int(mods.get("tough", 0))
	if lk == "p":
		n += int(tribe.get("p", 0))
	return n

## 내 기물 놓기 (구멍 · 장애물 칸에는 못 놓음). 이미 기물이 있으면 바꿈 → 돌려줌: 원래 있던 것 ("" = 빈칸)
func can_place(i: int) -> bool:
	return i >= 0 and i < 64 and not i in holes and not (pieces.has(i) and bool(pieces[i]["obst"]))

func place(i: int, code: String, gold: bool = false) -> bool:
	if not can_place(i):
		return false
	pieces[i] = {"code": code, "look": Pieces.look(code), "tier": Pieces.tier(code), "hp": hp_of(code), "gold": gold, "obst": false}
	return true

## 잡혀 간 기물 = 장애물 (막기만: 돈 없음 · 공을 먹지 않음 · 부서지지 않음, 11-30 사용자 "장애물은 막기만")
func place_obstacle(i: int, code: String) -> void:
	pieces[i] = {"code": code, "look": Pieces.look(code), "tier": 0, "hp": 999, "gold": false, "obst": true}

## 기물이 부딪힐 때 버는 돈 (배율 전)
func base_money(pc: Dictionary) -> int:
	if bool(pc["obst"]):
		return 0
	var lk: String = pc["look"]
	var n := int(num("look_" + lk, "money", 1)) + int(pc["tier"])
	if lk == "p":
		n += int(tribe.get("p", 0)) + int(mods.get("pawn", 0))
		if flags.has("p"):
			n += int(num("slot", "pawn_bonus", 3))
	return n

## 공 하나를 x 자리 (0 ~ 8) 에서 떨어뜨림. 판 위 기물의 버팀이 줄고, 다 되면 사라짐 (오늘만).
## 돌려줌: {"path": PackedVector2Array (1/60 초마다), "hits": [{"t", "sq", "coins", "broke", "pos"}],
##          "coins": int, "end": "drain" | "hole" | "time", "promo_t": float (퀸 공이 된 때, -1 = 안 됨), "time": 초}
func drop(x: float) -> Dictionary:
	var r := num("ball", "radius", 0.17)
	var br := num("ball", "bumper", 0.34)
	var hr := num("ball", "hole", 0.3)
	var grav := num("ball", "gravity", 9.0)
	var wb := num("ball", "wall_bounce", 0.65)
	var bb := num("ball", "bounce", 0.8)
	var drain := num("ball", "drain_y", 8.3)
	var max_t := num("ball", "max_time", 30.0)
	var stuck_t := num("ball", "stuck_time", 3.0)
	var every := int(num("ball", "combo_every", 3))
	if flags.has("b"):
		every = maxi(1, every / 2)
	var cmax := num("ball", "combo_max", 4.0) + 0.5 * int(tribe.get("n", 0)) + int(mods.get("combo", 0))
	var saves := int(mods.get("safety", 0))
	var promo_y := num("ball", "promo_y", 7.0)
	var pos := Vector2(clampf(x, r, 8.0 - r), num("ball", "start_y", -0.5))
	var vel := Vector2(rng.randf_range(-0.3, 0.3), 0.0)
	var path := PackedVector2Array([pos])
	var hits: Array = []
	var coins := 0
	var nhits := 0
	var t := 0.0
	var step := 0
	var promo_t := -1.0
	var next_x2 := false
	var last_hit := {}            # 칸 → 마지막으로 돈 준 때 (붙어 있는 동안 또 세지 않음)
	var best_y := pos.y
	var best_t := 0.0
	var end := "time"
	while t < max_t:
		t += DT
		step += 1
		vel.y += grav * DT
		vel = vel.limit_length(16.0)
		pos += vel * DT
		# 벽 (왼 · 오른 · 위)
		if pos.x < r:
			pos.x = r
			vel.x = absf(vel.x) * wb
			if flags.has("r") or int(tribe.get("r", 0)) > 0:
				coins += _wall_pay(hits, t, pos)
		elif pos.x > 8.0 - r:
			pos.x = 8.0 - r
			vel.x = -absf(vel.x) * wb
			if flags.has("r") or int(tribe.get("r", 0)) > 0:
				coins += _wall_pay(hits, t, pos)
		if pos.y < -1.5:
			pos.y = -1.5
			vel.y = absf(vel.y) * wb
		# 구멍
		var here := sq_at(pos)
		if here >= 0 and here in holes and pos.distance_to(center(here)) < hr:
			end = "hole"
			path.append(pos)
			break
		# 기물 (가까운 칸들만 봄)
		var fx := int(floor(pos.x))
		var fy := int(floor(pos.y))
		for dy in range(-1, 2):
			for dx in range(-1, 2):
				var cx := fx + dx
				var cy := fy + dy
				if cx < 0 or cx > 7 or cy < 0 or cy > 7:
					continue
				var i := (7 - cy) * 8 + cx
				if not pieces.has(i):
					continue
				var c := center(i)
				var d := pos.distance_to(c)
				if d >= r + br or d < 0.0001:
					continue
				var n := (pos - c) / d
				pos = c + n * (r + br)
				var vn := vel.dot(n)
				if vn < 0.0:
					vel -= (1.0 + bb) * vn * n
				var pc: Dictionary = pieces[i]
				if t - float(last_hit.get(i, -9.0)) < 0.12:
					continue
				last_hit[i] = t
				vel = _kick(pc, n, vel)
				if bool(pc["obst"]):
					continue
				nhits += 1
				var mult := minf(cmax, 1.0 + 0.5 * (nhits / every))
				if bool(pc["gold"]):
					mult *= 2.0
				if promo_t >= 0.0:
					mult *= 2.0 + int(mods.get("queen", 0))
				if next_x2:
					mult *= 3.0 if int(tribe.get("q", 0)) > 0 else 2.0
					next_x2 = false
				if flags.has("q"):
					mult *= 2.0
				if pc["look"] == "q":
					next_x2 = true
				var got := int(floor(base_money(pc) * mult))
				coins += got
				pc["hp"] = int(pc["hp"]) - 1
				var broke := int(pc["hp"]) <= 0
				if broke:
					pieces.erase(i)
				hits.append({"t": t, "sq": i, "coins": got, "broke": broke, "pos": pos})
		if promo_t < 0.0 and pos.y >= promo_y:
			promo_t = t
		# 갇힘 막기: 오래 안 내려가면 살짝 흔듦
		if pos.y > best_y + 0.4:
			best_y = pos.y
			best_t = t
		elif t - best_t > stuck_t:
			vel += Vector2(rng.randf_range(-3.0, 3.0), 2.0)
			best_t = t
		if step % REC == 0:
			path.append(pos)
		if pos.y > drain and saves > 0:
			# 받침 (부적): 바닥에서 한 번 튕겨 올림
			saves -= 1
			pos.y = drain - 0.05
			vel = Vector2(rng.randf_range(-2.0, 2.0), -9.5)
			hits.append({"t": t, "sq": -2, "coins": 0, "broke": false, "pos": pos})
		if pos.y > drain:
			end = "drain"
			path.append(pos)
			break
	return {"path": path, "hits": hits, "coins": coins, "end": end, "promo_t": promo_t, "time": t}

## 벽도 범퍼 (룩 3개 맞춤 · 룩 종족 강화): +1 (+ 룩 종족 단계)
func _wall_pay(hits: Array, t: float, pos: Vector2) -> int:
	if not hits.is_empty() and t - float(hits[-1]["t"]) < 0.15 and int(hits[-1]["sq"]) == -1:
		return 0
	var n := maxi(1, int(tribe.get("r", 0)))
	hits.append({"t": t, "sq": -1, "coins": n, "broke": false, "pos": pos})
	return n

## 갈래마다 튕김 (n = 기물에서 공 쪽 방향)
func _kick(pc: Dictionary, n: Vector2, vel: Vector2) -> Vector2:
	var lk: String = pc["look"]
	var k := num("look_" + lk, "kick", 2.0)
	if bool(pc["obst"]):
		return vel * 0.7
	match lk:
		"p":
			return vel + n * k
		"n":
			# 엉뚱한 쪽으로 크게 (L 자 느낌: 60 ~ 120 도 꺾음)
			var ang := rng.randf_range(PI / 3.0, PI * 2.0 / 3.0) * (1.0 if rng.randf() < 0.5 else -1.0)
			var dir := n.rotated(ang)
			if dir.y < -0.2:
				dir.y = -0.2
			return dir.normalized() * maxf(vel.length(), k + 0.5 * int(tribe.get("n", 0)))
		"b":
			# 가까운 대각선으로 꺾음
			var sx := signf(vel.x if absf(vel.x) > 0.01 else n.x)
			var sy := signf(n.y) if absf(n.y) > 0.2 else 1.0
			if sx == 0.0:
				sx = 1.0
			return Vector2(sx, sy).normalized() * maxf(vel.length(), k + 0.8 * int(tribe.get("b", 0)))
		"r":
			# 옆으로 세게
			var s := signf(n.x) if absf(n.x) > 0.05 else (1.0 if rng.randf() < 0.5 else -1.0)
			return Vector2(s * k, -1.0)
		"q":
			return n * maxf(vel.length(), k)
		"k":
			# 위로 쳐 올림
			return Vector2(n.x * 2.5, -k - 0.8 * int(tribe.get("k", 0)))
	return vel

## 공 수를 다 쓰기 전에 구멍 · 장애물 둘 칸 고르기 (기물이 없는 칸, 시드 RNG)
func free_squares() -> Array[int]:
	var out: Array[int] = []
	for i in 64:
		if not pieces.has(i) and not i in holes:
			out.append(i)
	return out

func dig_holes(n: int) -> void:
	var fs := free_squares()
	# 맨 아래 줄 (1 줄) 에는 안 팜: 퀸 공이 될 길은 남김
	fs = fs.filter(func(i: int) -> bool: return i >= 8)
	for k in mini(n, fs.size()):
		var j := rng.randi_range(0, fs.size() - 1)
		holes.append(fs[j])
		fs.remove_at(j)

func scatter_obstacles(codes: Array) -> void:
	var fs := free_squares()
	for c in codes:
		if fs.is_empty():
			return
		var j := rng.randi_range(0, fs.size() - 1)
		place_obstacle(fs[j], str(c))
		fs.remove_at(j)
