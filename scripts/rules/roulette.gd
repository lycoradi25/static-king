class_name Roulette
extends RefCounted
## 체스판 룰렛 규칙 (data/roulette.cfg). 돈은 여기서만 번다 (13차, docs/도박_설계.md).
## 공은 8줄 위에서 떨어져 한 줄씩 내려오며 (왼쪽 · 아래 · 오른쪽) 힘이 다하면 멈춤. 판 = 내 기물만 (굴리기 전 자유 배치):
##   내 폰 +원 · 나이트 L 자로 튀김 · 비숍 대각선으로 미끄러짐 · 룩 그 줄 끝까지 굴림 · 퀸 멈춤 + 배당 ×2 · 킹 멈춤
##   내 강화 기물은 부딪힐 때마다 +강화 단계 원. 기계 = 판에 판 함정 (공을 먹음), 기계가 강할수록 많아짐.
## (11-30 사용자 "도박판에는 내 기물만 … 스톡피쉬 기물 강화됨에 따라 함정 몇개 파는 것이 좋아보이는데?")
## 난수 = rs.rng 하나 (결정적). 공 하나 = {"path": [칸], "end": 칸 (-1 = 먹힘), "mul": 배수, "coins": 번 원, "ev": [[칸, 일]]}

const PATH := "res://data/roulette.cfg"
static var _cfg: ConfigFile

static func _c() -> ConfigFile:
	if _cfg == null:
		_cfg = ConfigFile.new()
		_cfg.load(PATH)
	return _cfg

static func val(id: String, key: String, def: Variant = "") -> Variant:
	return _c().get_value(id, key, def)

static func rule(key: String, def: Variant = 0) -> Variant:
	return _c().get_value("rule", key, def)

## 내기 종류 (설정 파일 순서)
static func bets() -> Array[String]:
	var out: Array[String] = []
	for id in _c().get_sections():
		if id != "rule":
			out.append(id)
	return out

static func needs_sq(id: String) -> bool:
	return str(val(id, "need", "")) == "sq"

static func bet_name(id: String, v: int, lang: int) -> String:
	var t := str(val(id, "name" if lang == 0 else "en", id))
	match id:
		"file": return t % "abcdefgh"[clampi(v, 0, 63) % 8]
		"rank": return t % str(clampi(v, 0, 63) / 8 + 1)
		"square": return t % Board.sq_name(clampi(v, 0, 63))
	return t

# ---------- 하루 ----------
static func balls(rs: RunState) -> int:
	return int(rule("balls", 3)) + Charms.total(rs, "ball_plus") + Charms.total(rs, "cursed_dice")

static func rounds(rs: RunState) -> int:
	return int(rule("rounds", 3)) + Charms.total(rs, "extra_round")

## 오늘 목표 (쪽지): 채우면 상점에서 부적 하나 공짜
static func target(rs: RunState) -> int:
	return int(round(float(rule("target", 15)) * pow(float(rule("target_grow", 1.3)), maxi(0, rs.games - 1))))

## 오늘 함정 수: 기계 강화 기물 수 + 판 수에 따라 (💡 trap_every 판마다 +1) + 저주받은 주사위
static func trap_count(rs: RunState) -> int:
	var n := 0
	for i in rs.enemy:
		if Pieces.tier(str(rs.enemy[i])) > 0:
			n += 1
	n += maxi(0, rs.games - 1) / maxi(1, int(rule("trap_every", 3)))
	if Charms.has(rs, "cursed_dice"):
		n += int(Charms.val("cursed_dice", "traps", 2))
	return mini(n, int(rule("trap_max", 8)))

## 함정 자리: 빈 칸에서 고름 (8 · 7 줄 = 공이 들어오는 곳은 빼고, rs.rng)
static func place_traps(rs: RunState, b: Board, n: int) -> Array[int]:
	var free: Array[int] = []
	for i in 64:
		if b.sq[i] == "" and i / 8 >= 1 and i / 8 <= 6:
			free.append(i)
	var out: Array[int] = []
	for k in mini(n, free.size()):
		var j := rs.rng.randi_range(0, free.size() - 1)
		out.append(free[j])
		free.remove_at(j)
	out.sort()
	return out

## 도박판: 내 군대 + 내 킹만 (기계 기물 없음)
static func board_of(rs: RunState) -> Board:
	var b := Board.from_fen(rs.start_fen(rs.mods))
	for i in 64:
		if b.sq[i] != "" and not Board.is_white(b.sq[i]):
			b.sq[i] = ""
	return b

## 날마다 받는 밑천 (+ 이자 부적)
static func day_cash(rs: RunState) -> int:
	var n := int(rule("start_cash", 10)) if rs.games <= 1 else int(rule("day_cash", 6))
	return n + mini(Charms.total(rs, "interest"), rs.coins / 10)

static func stakes() -> Array[int]:
	var out: Array[int] = []
	for s in str(rule("stakes", "1,3,5,10")).split(","):
		out.append(int(s))
	return out

# ---------- 공 ----------
static func _in(f: int, r: int) -> bool:
	return f >= 0 and f < 8 and r >= 0 and r < 8

## 공 하나 떨어뜨림. used = 이번 판에 쓴 것 ({"antidote": true} …)
static func drop(rs: RunState, b: Board, used: Dictionary, traps: Array = []) -> Dictionary:
	var ball := {"path": [], "end": -1, "mul": 1, "coins": 0, "ev": []}
	var path: Array = ball["path"]
	var f := rs.rng.randi_range(0, 7)
	var r := 8
	var energy := rs.rng.randi_range(int(rule("energy_min", 1)), int(rule("energy_max", 8)))
	for _guard in 40:
		if energy <= 0 or r <= 0:
			break
		var nf := clampi(f + rs.rng.randi_range(-1, 1), 0, 7)
		r -= 1
		f = nf
		energy -= 1
		var i := f + r * 8
		path.append(i)
		if i in traps:
			if Charms.has(rs, "antidote") and not used.has("antidote"):
				used["antidote"] = true
				(ball["ev"] as Array).append([i, "antidote"])
			else:
				(ball["ev"] as Array).append([i, "trap"])
				ball["end"] = -1
				return ball
		var p := b.sq[i]
		if p == "" or not Board.is_white(p):
			continue
		var tier := Pieces.tier(p.to_lower())
		# 내 기물
		if tier > 0:
			_coin(ball, i, tier)
		match Pieces.look(p.to_lower()):
			"p":
				_coin(ball, i, int(rule("pawn_coin", 1)) + Charms.total(rs, "piggy"))
				var sf2 := _side(rs, b, f, r, traps)
				if sf2 != f:
					f = sf2
					path.append(f + r * 8)
			"n":
				var cs: Array = []
				for d in [[1, -2], [-1, -2], [2, -1], [-2, -1]]:
					if _in(f + d[0], r + d[1]) and not (f + d[0] + (r + d[1]) * 8) in traps:
						cs.append(d)
				if not cs.is_empty():
					var d: Array = cs[rs.rng.randi_range(0, cs.size() - 1)]
					f += d[0]
					r += d[1]
					path.append(f + r * 8)
					(ball["ev"] as Array).append([i, "jump"])
					_coin(ball, f + r * 8, Charms.total(rs, "cavalry_r"))
			"b":
				var dx := -1 if rs.rng.randi_range(0, 1) == 0 else 1
				var k := 0
				while _in(f + dx, r - 1) and b.sq[f + dx + (r - 1) * 8] == "" and not (f + dx + (r - 1) * 8) in traps:
					f += dx
					r -= 1
					k += 1
					path.append(f + r * 8)
				(ball["ev"] as Array).append([i, "slide"])
				_coin(ball, f + r * 8, k * Charms.total(rs, "slide"))
			"r":
				var dx2 := -1 if rs.rng.randi_range(0, 1) == 0 else 1
				while _in(f + dx2, r) and b.sq[f + dx2 + r * 8] == "" and not (f + dx2 + r * 8) in traps:
					f += dx2
					path.append(f + r * 8)
				(ball["ev"] as Array).append([i, "roll"])
				if Charms.has(rs, "bowling"):
					ball["mul"] = int(ball["mul"]) * 2
				ball["end"] = f + r * 8
				return ball
			"q":
				ball["mul"] = int(rule("queen_mul", 2)) + Charms.total(rs, "blessing")
				(ball["ev"] as Array).append([i, "queen"])
				ball["end"] = i
				return ball
			"k":
				(ball["ev"] as Array).append([i, "king"])
				_coin(ball, i, Charms.total(rs, "palace"))
				ball["end"] = i
				return ball
	ball["end"] = f + maxi(r, 0) * 8
	return ball

## 옆으로 튕김 (빈 칸 쪽으로, 없으면 그대로)
static func _side(rs: RunState, b: Board, f: int, r: int, traps: Array = []) -> int:
	var cs: Array[int] = []
	for nf in [f - 1, f + 1]:
		if _in(nf, r) and b.sq[nf + r * 8] == "" and not (nf + r * 8) in traps:
			cs.append(nf)
	if cs.is_empty():
		return f
	return cs[rs.rng.randi_range(0, cs.size() - 1)]

static func _coin(ball: Dictionary, i: int, n: int) -> void:
	if n <= 0:
		return
	ball["coins"] = int(ball["coins"]) + n
	(ball["ev"] as Array).append([i, "coin", n])

# ---------- 내기 ----------
static func matches(id: String, v: int, sq: int) -> bool:
	if sq < 0:
		return false
	var f := sq % 8
	var r := sq / 8
	match id:
		"light": return (f + r) % 2 == 1
		"dark": return (f + r) % 2 == 0
		"left": return f <= 3
		"right": return f >= 4
		"home": return r <= 3
		"far": return r >= 4
		"file": return f == v % 8
		"rank": return r == v / 8
		"corner": return f in [0, 7] and r in [0, 7]
		"square": return sq == v
	return false

## 배당 (부적이 키움)
static func pay_of(rs: RunState, id: String) -> int:
	var p := int(val(id, "pay", 2))
	match id:
		"light", "dark": p += Charms.total(rs, "monochrome")
		"left", "right", "home", "far": p += Charms.total(rs, "divide")
		"file", "rank": p += Charms.total(rs, "sniper")
		"corner": p += Charms.total(rs, "cornerman")
		"square": p += Charms.total(rs, "bullseye")
	return p

## 판 결과: 받는 돈 (판돈 포함). 공 과반 (broad) 또는 공 하나마다
static func settle(rs: RunState, id: String, v: int, stake: int, bs: Array) -> Dictionary:
	var hits := 0
	var win := 0
	var dbl := 1
	for ball in bs:
		if int(ball["mul"]) > 0 and matches(id, v, int(ball["end"])):
			hits += 1
			if bool(val(id, "broad", false)):
				dbl = maxi(dbl, int(ball["mul"]))
			else:
				win += stake * pay_of(rs, id) * (1 if bool(val(id, "nomul", false)) else int(ball["mul"]))
	if bool(val(id, "broad", false)):
		win = stake * pay_of(rs, id) * dbl if hits * 2 > bs.size() else 0
	return {"win": win, "hits": hits}
