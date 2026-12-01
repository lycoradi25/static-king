class_name Monsters
extends RefCounted
## 괴물 · 큰 괴물 능력 (엔진은 걸음만 알고 능력은 모름 → 수를 둔 뒤 우리가 판을 고침).
## 능력 글 = data/pieces.cfg 의 ab. 💡 Claude 안 (설계 문서 "Static King 기물 진화 설계").
## 돌려주는 일 (event) = Dictionary:
##   kill {sq, p, label, half}  적을 없앰 (돈 = 값, half 면 절반) · again {sq, n, caps}  한 번 더 둠
##   stun {sq} · save {sq, label} · spawn {sq, p} · grow {sq, label} · note {sq, label}
## 판마다 횟수는 board.meta[칸]["used"], 판 전체 상태는 board.flags.

const ADJ: Array = [[1, 0], [-1, 0], [0, 1], [0, -1], [1, 1], [1, -1], [-1, 1], [-1, -1]]

# ---------- 판 시작 ----------
static func on_start(b: Board) -> Array:
	var out: Array = []
	for j in 64:
		match b.sq[j]:
			"ARCHANGEL":
				var pawns: Array[int] = []
				for i in 64:
					if b.sq[i] == "P" and not b.meta.get(i, {}).get("wing", false):
						pawns.append(i)
				pawns.sort_custom(func(x: int, y: int) -> bool: return _dist(x, j) < _dist(y, j) or (_dist(x, j) == _dist(y, j) and x < y))
				for i in pawns.slice(0, 2):
					var m: Dictionary = b.meta.get(i, {})
					m["wing"] = true
					m["walks"] = (m.get("walks", []) as Array) + ["fmF"]
					b.meta[i] = m
					out.append({"k": "grow", "sq": i, "label": "wing"})
			"COPYKING":
				_add_walk(b, j, "Q")
				out.append({"k": "grow", "sq": j, "label": "copy"})
	return out

# ---------- 내 수 뒤 ----------
## before = 두기 전 판, b = 둔 판 (고침), m = 둔 수
static func after_white(before: Board, b: Board, m: String) -> Array:
	var out: Array = []
	var from := Board.name_to_sq(m.substr(0, 2))
	var to := Board.name_to_sq(m.substr(2, 2))
	var p := b.sq[to]
	if p == "" or not Board.is_white(p):
		return out
	var victim := before.captured_by(m)
	var cap := victim != ""
	match p.to_lower():
		"mortar":
			if cap:
				for d in [[1, 0], [-1, 0], [0, 1], [0, -1]]:
					_kill_if(b, _off(to, d), out, "blast", true)
		"forkrider":
			var hit: Array[int] = []
			for t in b._reach(to, p):
				if b.sq[t] != "" and not Board.is_white(b.sq[t]):
					hit.append(t)
			if hit.size() >= 2:
				var best := _best(b, hit)
				if best >= 0:
					_kill(b, best, out, "fork")
		"thunder":
			if cap:
				var near: Array[int] = []
				for d in ADJ:
					var t := _off(to, d)
					if t >= 0 and b.sq[t] != "" and not Board.is_white(b.sq[t]):
						near.append(t)
				var best := _best(b, near)
				if best >= 0:
					_freeze(b, best)
					out.append({"k": "stun", "sq": best})
		"hound":
			if cap:
				out.append({"k": "again", "sq": to, "n": 2, "caps": true})
		"infk":
			if cap:
				out.append({"k": "again", "sq": to, "n": 5, "caps": true})
		"mimic", "copyking":
			if cap and victim.to_lower() != "k":
				var lim := 3 if p == "COPYKING" else 4
				var ws: Array = b.meta.get(to, {}).get("walks", [])
				var w := Pieces.walk(victim)
				if ws.size() < lim and not w in ws:
					_add_walk(b, to, w)
					out.append({"k": "grow", "sq": to, "label": "copy"})
		"weaver":
			var path := _between(from, to)
			if not path.is_empty():
				b.flags["web"] = path
				out.append({"k": "note", "sq": to, "label": "web"})
		"siege":
			if cap:
				var df := to % 8 - from % 8
				var dr := to / 8 - from / 8
				var step := [df, dr]
				if df == 0 or dr == 0 or abs(df) == abs(dr):
					step = [signi(df), signi(dr)]
				_kill_if(b, _off(to, step), out, "pierce")
		"flail":
			if cap:
				_kill_if(b, _off(to, [1, 0]), out, "smash", true)
				_kill_if(b, _off(to, [-1, 0]), out, "smash", true)
		"rampage":
			if cap:
				var d := [signi(to % 8 - from % 8), signi(to / 8 - from / 8)]
				var t := _off(to, d)
				while t >= 0 and (b.sq[t] == "" or _enemy_pawn(b.sq[t])):
					_kill_if(b, t, out, "burn", true)
					t = _off(t, d)
		"storm":
			if cap and int(b.flags.get("rage", 0)) >= 5 and not b.flags.get("storm_done", false):
				b.flags["storm_done"] = true
				for t in 64:
					if t % 8 == to % 8 or t / 8 == to / 8:
						_kill_if(b, t, out, "storm", true)
		"chain":
			if cap:
				var mid := _between(from, to)
				var full: Array[int] = []
				for t in mid:
					if before.sq[t] != "":
						full.append(t)
				if full.size() == 1:
					_kill_if(b, full[0], out, "chain")
		"blackq":
			if _use(b, to, 1):
				out.append({"k": "again", "sq": -1, "n": 1, "caps": false})
		"timeq":
			if _use(b, to, 1):
				out.append({"k": "again", "sq": -1, "n": 2, "caps": false})
		"tsarina":
			if b.in_check():
				b.flags["king_only"] = true
				out.append({"k": "note", "sq": b.king_sq(false), "label": "king_only"})
		"hero":
			if to / 8 == 7:
				b.sq[to] = "AMAZON"
				out.append({"k": "grow", "sq": to, "label": "hero"})
		"nuke":
			if to / 8 == 7:
				out += _detonate(b, to)
	b._fix_castle()
	return out

# ---------- 누르는 능력 (한 수를 씀) ----------
static func can_press(b: Board, j: int) -> bool:
	match b.sq[j]:
		"NUKE": return true
		"BLACKHOLE": return int(b.meta.get(j, {}).get("used", 0)) < 1
	return false

static func press(b: Board, j: int) -> Array:
	var out: Array = []
	match b.sq[j]:
		"NUKE":
			out = _detonate(b, j)
		"BLACKHOLE":
			if _use(b, j, 1):
				for d in ADJ:
					_kill_if(b, _off(j, d), out, "swallow", false, true)
	b._fix_castle()
	return out

static func _detonate(b: Board, j: int) -> Array:
	var out: Array = []
	for d in ADJ:
		_kill_if(b, _off(j, d), out, "nuke")
	b.sq[j] = ""
	b.meta.erase(j)
	out.append({"k": "note", "sq": j, "label": "nuke"})
	return out

# ---------- 기계 수 뒤 (지키기 · 잡혔을 때) ----------
static func after_black(before: Board, b: Board, m: String) -> Array:
	var out: Array = []
	var from := Board.name_to_sq(m.substr(0, 2))
	var to := Board.name_to_sq(m.substr(2, 2))
	b.flags["frozen"] = []
	b.flags["king_only"] = false
	var web: Array = b.flags.get("web", [])
	b.flags["web"] = []
	if to in web and b.sq[to] != "":
		_freeze(b, to)
		out.append({"k": "stun", "sq": to})
	var victim := before.sq[to]
	if victim == "" or not Board.is_white(victim) or victim == "K":
		return out
	var vm: Dictionary = before.meta.get(to, {}).duplicate(true)
	# 날개 (대천사): 한 번 버팀
	if vm.get("wing", false):
		_revert(before, b, from, to)
		b.meta[to]["wing"] = false
		out.append({"k": "save", "sq": to, "label": "wing"})
		return out
	for d in ADJ:
		var k := _off(to, d)
		if k < 0:
			continue
		if before.sq[k] == "KEEPER" and int(before.meta.get(k, {}).get("used", 0)) < 2:
			_revert(before, b, from, to)
			_use(b, k, 2)
			out.append({"k": "save", "sq": to, "label": "keeper"})
			return out
	for d in ADJ:
		var s := _off(to, d)
		if s >= 0 and b.sq[s] == "SHIELD":
			b.sq[s] = victim
			b.meta[s] = vm
			out.append({"k": "save", "sq": s, "label": "shield"})
			return out
	# 정말 잡힘
	var code := victim.to_lower()
	if code == "splitter":
		out += _spawn(b, to, "P", 2, false)
	elif code == "hydra" or (code == "n" and vm.get("head", false)):
		var heads := int(b.flags.get("heads", 0))
		var n := mini(2, 6 - heads)
		if n > 0:
			b.flags["heads"] = heads + n
			out += _spawn(b, to, "N" if code == "hydra" else "P", n, code == "hydra")
	if "STORM" in b.sq:
		b.flags["rage"] = int(b.flags.get("rage", 0)) + 1
		out.append({"k": "note", "sq": b.sq.find("STORM"), "label": "rage"})
	return out

## 기계 수를 무름: 잡으러 온 기물은 제자리로, 잡힌 내 기물은 살아남. 기계 차례는 쓴 것으로
static func _revert(before: Board, b: Board, from: int, to: int) -> void:
	b.sq[from] = before.sq[from]
	b.sq[to] = before.sq[to]
	b.meta.erase(from)
	if before.meta.has(from):
		b.meta[from] = before.meta[from].duplicate(true)
	b.meta[to] = before.meta.get(to, {}).duplicate(true)
	b.castle = before.castle
	b.ep = -1

## 이번 판 다음 기계 수 (기절 · 킹만): 막을 게 없으면 [] (= 아무 수나)
static func black_moves(b: Board) -> Array[String]:
	var all := b.legal_moves()
	var frozen: Array = b.flags.get("frozen", [])
	var king_only: bool = b.flags.get("king_only", false)
	if frozen.is_empty() and not king_only:
		return []
	var k := Board.sq_name(b.king_sq(false))
	var ok: Array[String] = []
	for mv in all:
		var f := Board.name_to_sq(mv.substr(0, 2))
		if f in frozen:
			continue
		if king_only and not mv.begins_with(k):
			continue
		ok.append(mv)
	if ok.is_empty() or ok.size() == all.size():
		return []
	return ok

## 시계탑: 이번에 기계 차례를 건너뛰나
static func skip_turn(b: Board, moves_used: int, every: int) -> bool:
	return "CLOCK" in b.sq and every > 0 and moves_used > 0 and moves_used % every == 0 and not b.in_check()

# ---------- 도움 ----------
static func _off(i: int, d: Array) -> int:
	var f: int = i % 8 + int(d[0])
	var r: int = i / 8 + int(d[1])
	if f < 0 or f > 7 or r < 0 or r > 7:
		return -1
	return f + r * 8

static func _dist(a: int, b: int) -> int:
	return maxi(absi(a % 8 - b % 8), absi(a / 8 - b / 8))

## from 과 to 사이 칸들 (곧은 줄 · 대각선일 때만)
static func _between(from: int, to: int) -> Array[int]:
	var out: Array[int] = []
	var df := to % 8 - from % 8
	var dr := to / 8 - from / 8
	if not (df == 0 or dr == 0 or absi(df) == absi(dr)):
		return out
	var d := [signi(df), signi(dr)]
	var t := _off(from, d)
	while t >= 0 and t != to:
		out.append(t)
		t = _off(t, d)
	return out

## 킹이 아닌 가장 비싼 적
static func _best(b: Board, sqs: Array[int]) -> int:
	var best := -1
	for t in sqs:
		if b.sq[t].to_lower() != "k" and (best < 0 or Pieces.value(b.sq[t]) > Pieces.value(b.sq[best])):
			best = t
	return best

static func _kill(b: Board, t: int, out: Array, label: String, half := false) -> void:
	out.append({"k": "kill", "sq": t, "p": b.sq[t], "label": label, "half": half})
	b.sq[t] = ""
	b.meta.erase(t)

## t 칸에 적 (킹 빼고) 이 있으면 없앰. pawns_only = 폰만
static func _kill_if(b: Board, t: int, out: Array, label: String, pawns_only := false, half := false) -> void:
	if t < 0 or b.sq[t] == "" or Board.is_white(b.sq[t]) or b.sq[t] == "k":
		return
	if pawns_only and not _enemy_pawn(b.sq[t]):
		return
	_kill(b, t, out, label, half)

## 기계 폰 갈래 (폰 + 폰에서 키운 기물: 은장 · 방패 …) (12-01 사용자 "폰을 잡는 다는 효과에 폰 계열 변형기물이 안통한다")
static func _enemy_pawn(p: String) -> bool:
	return p != "" and not Board.is_white(p) and Pieces.look(p) == "p"

static func _freeze(b: Board, t: int) -> void:
	var fr: Array = b.flags.get("frozen", [])
	if not t in fr:
		fr.append(t)
	b.flags["frozen"] = fr

## 판마다 횟수: 남았으면 하나 쓰고 true
static func _use(b: Board, j: int, limit: int) -> bool:
	var m: Dictionary = b.meta.get(j, {})
	var used := int(m.get("used", 0))
	if used >= limit:
		return false
	m["used"] = used + 1
	b.meta[j] = m
	return true

static func _add_walk(b: Board, j: int, w: String) -> void:
	var m: Dictionary = b.meta.get(j, {})
	var ws: Array = m.get("walks", [])
	if not w in ws:
		ws.append(w)
	m["walks"] = ws
	b.meta[j] = m

## to 가까운 빈칸 n 곳에 기물 p (폰은 첫 줄 · 끝 줄 빼고)
static func _spawn(b: Board, to: int, p: String, n: int, head: bool) -> Array:
	var out: Array = []
	var free: Array[int] = []
	for i in 64:
		if b.sq[i] == "" and not (p == "P" and (i / 8 == 0 or i / 8 == 7)):
			free.append(i)
	free.sort_custom(func(x: int, y: int) -> bool: return _dist(x, to) < _dist(y, to) or (_dist(x, to) == _dist(y, to) and x < y))
	for i in free.slice(0, n):
		b.sq[i] = p
		b.meta.erase(i)
		if head:
			b.meta[i] = {"head": true}
		out.append({"k": "spawn", "sq": i, "p": p})
	return out
