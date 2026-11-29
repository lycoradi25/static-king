class_name Betza
extends RefCounted
## 걸음 글 (Betza 표기) → 갈 수 있는 칸. Fairy-Stockfish piece.cpp 의 from_betza 와 같은 뜻으로 읽음
## (엔진이 같은 글로 두므로 두 쪽 걸음이 꼭 같아야 함). 쓰는 것: 뜀 (W F D N A H C L Z J G K) · 미끄럼 (R B Q · 두 번 쓴 글 NN · 숫자 R2)
## · 방향 (f b l r v s h) · m 움직이기만 · c 잡기만 · p 대포 (하나 넘어서) · g 메뚜기 (넘은 바로 뒤 칸).
## 걸음 하나 = {"dirs": [Vector2i(df, dr)...], "kind": 0 뜀 | 1 미끄럼 | 2 넘기, "limit": 0 = 끝까지, "quiet": bool, "cap": bool}
## dr = 앞 (백 기준). 흑은 위아래를 뒤집음.

const LEAP := {"W": [[1, 0]], "F": [[1, 1]], "D": [[2, 0]], "N": [[2, 1]], "A": [[2, 2]], "H": [[3, 0]],
	"L": [[3, 1]], "C": [[3, 1]], "J": [[3, 2]], "Z": [[3, 2]], "G": [[3, 3]], "K": [[1, 0], [1, 1]]}
const RIDE := {"R": [[1, 0]], "B": [[1, 1]], "Q": [[1, 0], [1, 1]]}
const VERT := "fbvh"
const HORI := "rlsh"

static var _cache := {}

static func parse(s: String) -> Array:
	if _cache.has(s):
		return _cache[s]
	var out: Array = []
	var mods: Array[String] = []
	var hop := false
	var grass := false
	var rider := false
	var limit := 0
	var pre: Array[String] = []
	var i := 0
	while i < s.length():
		var c := s[i]
		if c == "m" or c == "c":
			mods.append(c)
		elif c == "p" or c == "g":
			hop = true
			grass = c == "g"
		elif c == "n" or c == "i" or c == "e":
			pass  # 막히는 뜀 · 첫 수 · 앙파상: 쓰지 않음
		elif VERT.contains(c) or HORI.contains(c):
			if i + 1 < s.length():
				var c2 := s[i + 1]
				if c2 == c or (VERT.contains(c) and HORI.contains(c2)) or (HORI.contains(c) and VERT.contains(c2)):
					pre.append(c + c2)
					i += 2
					continue
			pre.append(c + c)
		elif LEAP.has(c) or RIDE.has(c):
			var atoms: Array = RIDE[c] if RIDE.has(c) else LEAP[c]
			rider = RIDE.has(c)
			if i + 1 < s.length() and (s[i + 1].is_valid_int() or s[i + 1] == c):
				rider = true
				if s[i + 1].is_valid_int():
					limit = int(s[i + 1])
				i += 1
			if grass:
				limit = 1
			var quiet := mods.is_empty() or "m" in mods
			var cap := mods.is_empty() or "c" in mods
			var dirs: Array[Vector2i] = []
			for atom in atoms:
				var ds: Array[String] = []
				for d in pre:
					if atoms.size() == 1 and atom[1] == 0 and d[0] != d[1]:
						ds.append(d[0] + d[0])
						ds.append(d[1] + d[1])
					else:
						ds.append(d)
				for v in _dirs(atom[0], atom[1], ds):
					if not v in dirs:
						dirs.append(v)
			out.append({"dirs": dirs, "kind": 2 if hop else (1 if rider else 0), "limit": limit, "quiet": quiet, "cap": cap})
			mods.clear()
			pre.clear()
			hop = false
			grass = false
			rider = false
			limit = 0
		i += 1
	_cache[s] = out
	return out

## piece.cpp 의 8 방향 조건을 그대로 옮김. a = 앞뒤 칸 수, b = 옆 칸 수
static func _dirs(a: int, b: int, ds: Array[String]) -> Array[Vector2i]:
	var all := ds.is_empty()
	var h := func(keys: Array) -> bool:
		if all:
			return true
		for k in keys:
			if k in ds:
				return true
		return false
	var out: Array[Vector2i] = []
	if h.call(["ff", "vv", "rf", "rv", "fh", "rh", "hr"]): out.append(Vector2i(b, a))
	if h.call(["bb", "vv", "lb", "lv", "bh", "lh", "hr"]): out.append(Vector2i(-b, -a))
	if h.call(["rr", "ss", "br", "bs", "bh", "rh", "hr"]): out.append(Vector2i(a, -b))
	if h.call(["ll", "ss", "fl", "fs", "fh", "lh", "hr"]): out.append(Vector2i(-a, b))
	if h.call(["rr", "ss", "fr", "fs", "fh", "rh", "hl"]): out.append(Vector2i(a, b))
	if h.call(["ll", "ss", "bl", "bs", "bh", "lh", "hl"]): out.append(Vector2i(-a, -b))
	if h.call(["bb", "vv", "rb", "rv", "bh", "rh", "hl"]): out.append(Vector2i(b, -a))
	if h.call(["ff", "vv", "lf", "lv", "fh", "lh", "hl"]): out.append(Vector2i(-b, a))
	return out

## j 칸에서 걸음 글 s 로 갈 수 있는 곳. sq = 판 (64칸 글자). white = 움직이는 쪽.
## 돌려줌: {"quiet": 빈칸으로 가는 칸들, "cap": 잡을 수 있는 칸들 (적이 있든 없든 = 노리는 칸)}
static func reach(sq: Array[String], j: int, s: String, white: bool) -> Dictionary:
	var quiet: Array[int] = []
	var cap: Array[int] = []
	var f0 := j % 8
	var r0 := j / 8
	var flip := 1 if white else -1
	for part in parse(s):
		var kind: int = part["kind"]
		var lim: int = part["limit"]
		for d in part["dirs"]:
			var df: int = d.x
			var dr: int = d.y * flip
			var nf := f0 + df
			var nr := r0 + dr
			var count := 0
			var hurdle := false
			while nf >= 0 and nf < 8 and nr >= 0 and nr < 8:
				var t := nf + nr * 8
				var full := sq[t] != ""
				if kind != 2 or hurdle:
					if part["quiet"] and not full and not t in quiet:
						quiet.append(t)
					if part["cap"] and not t in cap:
						cap.append(t)
					count += 1
					if kind == 0 or (lim > 0 and count >= lim):
						break
				if full:
					if kind == 2 and not hurdle:
						hurdle = true
					else:
						break
				nf += df
				nr += dr
	return {"quiet": quiet, "cap": cap}
