class_name Board
extends RefCounted
## 체스판 규칙 (요정 기물 포함). Node 를 쓰지 않음 → 시험 · 봇에서 그대로 씀.
## 칸 번호 = file + rank*8 (a1 = 0, h8 = 63). 수 = UCI 글 ("e2e4", "e7e8q").
## 승급은 퀸만. 캐슬링은 진짜 룩 (R/r) 이 제자리에 있을 때만.
## 칸 글자 = 기물 이름 (pieces.cfg). 처음 기물은 한 글자, 나머지는 낱말 (백 = 대문자). FEN 에서는 "(LANCE)" 처럼 괄호.
## meta = 칸마다 이 판 동안의 기물 상태 (더한 걸음 · 남은 횟수 …, 기물과 같이 움직임) · flags = 판 전체 상태 (기절 · 거미줄 …)

var sq: Array[String] = []
var white_to_move := true
var castle := ""          # "KQkq" 의 일부
var ep := -1              # 앙파상으로 잡을 수 있는 칸
var halfmove := 0
var fullmove := 1
var meta := {}            # 칸 → {"walks": [걸음 글], "uses": n, …}
var flags := {}           # "frozen": [칸] · "web": [칸] · "rage": n · "king_only": bool …

static func from_fen(fen: String) -> Board:
	var b := Board.new()
	b.sq.resize(64)
	b.sq.fill("")
	var f := fen.split(" ")
	var rows := f[0].split("/")
	for r in 8:
		var file := 0
		var row := rows[r]
		var k := 0
		while k < row.length():
			var ch := row[k]
			if ch.is_valid_int():
				file += int(ch)
			elif ch == "(":
				var e := row.find(")", k)
				b.sq[file + (7 - r) * 8] = row.substr(k + 1, e - k - 1)
				file += 1
				k = e
			else:
				b.sq[file + (7 - r) * 8] = ch
				file += 1
			k += 1
	b.white_to_move = f.size() < 2 or f[1] == "w"
	b.castle = f[2] if f.size() > 2 and f[2] != "-" else ""
	b.ep = name_to_sq(f[3]) if f.size() > 3 and f[3] != "-" else -1
	b.halfmove = int(f[4]) if f.size() > 4 else 0
	b.fullmove = int(f[5]) if f.size() > 5 else 1
	b._fix_castle()
	return b

func to_fen() -> String:
	var rows: Array[String] = []
	for r in range(7, -1, -1):
		var s := ""
		var empty := 0
		for file in 8:
			var p := sq[file + r * 8]
			if p == "":
				empty += 1
			else:
				if empty > 0:
					s += str(empty)
					empty = 0
				s += p if p.length() == 1 else "(" + p + ")"
		if empty > 0:
			s += str(empty)
		rows.append(s)
	return "%s %s %s %s %d %d" % ["/".join(rows), "w" if white_to_move else "b", castle if castle != "" else "-", sq_name(ep) if ep >= 0 else "-", halfmove, fullmove]

## 엔진에 보낼 판: 괴물 글자를 엔진이 아는 기물로 바꿈
func to_engine_fen() -> String:
	var b := copy()
	for i in 64:
		if b.sq[i] != "":
			b.sq[i] = Pieces.engine_letter(b.sq[i])
	return b.to_fen()

func copy() -> Board:
	var b := Board.new()
	b.sq = sq.duplicate()
	b.white_to_move = white_to_move
	b.castle = castle
	b.ep = ep
	b.halfmove = halfmove
	b.fullmove = fullmove
	b.meta = meta.duplicate(true)
	b.flags = flags.duplicate(true)
	return b

static func sq_name(i: int) -> String:
	return "abcdefgh"[i % 8] + str(i / 8 + 1)

static func name_to_sq(n: String) -> int:
	return "abcdefgh".find(n[0]) + (int(n[1]) - 1) * 8

static func is_white(p: String) -> bool:
	return p != "" and p == p.to_upper()

## 캐슬링 권리 정리: 킹 · 룩 갈래 기물이 제자리에 없으면 지운다
## (12-01 사용자 "가끔 캐슬링이 안될 때가 있어": 예전엔 룩을 키우면 캐슬링이 사라졌음 → 룩에서 키운 기물도 캐슬링, 엔진도 castlingRookPieces 로 같게)
func _fix_castle() -> void:
	var out := ""
	for c in castle:
		var ok := false
		match c:
			"K": ok = sq[4] == "K" and castle_rook(sq[7], true)
			"Q": ok = sq[4] == "K" and castle_rook(sq[0], true)
			"k": ok = sq[60] == "k" and castle_rook(sq[63], false)
			"q": ok = sq[60] == "k" and castle_rook(sq[56], false)
		if ok:
			out += c
	castle = out

## 캐슬링할 수 있는 기물: 룩 갈래 (생김새 r)
static func castle_rook(p: String, white: bool) -> bool:
	return p != "" and is_white(p) == white and Pieces.look(p) == "r"

func king_sq(white: bool) -> int:
	return sq.find("K" if white else "k")

## i 칸을 by_white 쪽이 노리나
func attacked(i: int, by_white: bool) -> bool:
	var f := i % 8
	var r := i / 8
	# 폰
	var pr := r - 1 if by_white else r + 1
	if pr >= 0 and pr < 8:
		for df in [-1, 1]:
			var pf: int = f + df
			if pf >= 0 and pf < 8 and sq[pf + pr * 8] == ("P" if by_white else "p"):
				return true
	# 나머지: 칸마다 그 기물이 i 에 닿나 (기물이 적어 충분히 빠름)
	for j in 64:
		var p := sq[j]
		if p == "" or is_white(p) != by_white or p.to_lower() == "p":
			continue
		if i in _reach(j, p):
			return true
	return false

## j 칸 기물 p 가 노리는 칸들 (잡을 수 있는 칸 · 자기 편 막힘 무시 — 잡기 판단용)
func _reach(j: int, p: String) -> Array[int]:
	return _walks(j, p)["cap"]

## j 칸 기물 p 의 걸음 (기본 + 이 판에 더한 걸음): {"quiet": [...], "cap": [...]}
func _walks(j: int, p: String) -> Dictionary:
	var w := is_white(p)
	var out: Dictionary = Betza.reach(sq, j, Pieces.walk(p), w)
	var m: Dictionary = meta.get(j, {})
	for extra in m.get("walks", []):
		var e: Dictionary = Betza.reach(sq, j, str(extra), w)
		for k in ["quiet", "cap"]:
			for t in e[k]:
				if not t in out[k]:
					out[k].append(t)
	return out

func in_check() -> bool:
	var k := king_sq(white_to_move)
	return k >= 0 and attacked(k, not white_to_move)

func legal_moves() -> Array[String]:
	var out: Array[String] = []
	for m in _pseudo():
		var b := copy()
		b._apply(m)
		var k := b.king_sq(white_to_move)
		if k >= 0 and not b.attacked(k, not white_to_move):
			out.append(m)
	return out

func legal_from(i: int) -> Array[String]:
	var pre := sq_name(i)
	return legal_moves().filter(func(m: String) -> bool: return m.begins_with(pre))

func is_mate() -> bool:
	return in_check() and legal_moves().is_empty()

func is_stalemate() -> bool:
	return not in_check() and legal_moves().is_empty()

## 둘 다 메이트할 기물이 없음 (킹 대 킹 · 킹+나이트/비숍 하나 대 킹) → 무승부
func is_dead_draw() -> bool:
	var extra: Array[String] = []
	for p in sq:
		if p != "" and p.to_lower() != "k":
			extra.append(p)
	if extra.is_empty():
		return true
	return extra.size() == 1 and extra[0].to_lower() in ["n", "b", "fers", "camel", "zebra", "hopper"]

## 이 편에 킹만 남음 (메이트를 걸 수 없음)
func only_king(white: bool) -> bool:
	for p in sq:
		if p != "" and is_white(p) == white and p.to_lower() != "k":
			return false
	return true

## 같은 판 세기용 열쇠 (수 번호 빼고)
func position_key() -> String:
	var f := to_fen().split(" ")
	return " ".join(f.slice(0, 4))

func play(m: String) -> bool:
	if not m in legal_moves():
		return false
	_apply(m)
	return true

## 이 수가 잡는 기물 ("" = 안 잡음, 앙파상 포함)
func captured_by(m: String) -> String:
	var from := name_to_sq(m.substr(0, 2))
	var to := name_to_sq(m.substr(2, 2))
	if sq[to] != "":
		return sq[to]
	if sq[from].to_lower() == "p" and to == ep:
		return "p" if is_white(sq[from]) else "P"
	return ""

func _pseudo() -> Array[String]:
	var out: Array[String] = []
	var w := white_to_move
	for i in 64:
		var p := sq[i]
		if p == "" or is_white(p) != w:
			continue
		if p.to_lower() == "p":
			_pawn_moves(out, i, w)
			# 날개 같은 더한 걸음 (끝 줄이면 승급)
			var mw: Array = meta.get(i, {}).get("walks", [])
			for extra in mw:
				var e: Dictionary = Betza.reach(sq, i, str(extra), w)
				for t in e["quiet"] + e["cap"]:
					if (t in e["quiet"] and sq[t] == "") or (sq[t] != "" and is_white(sq[t]) != w and t in e["cap"]):
						var mv := sq_name(i) + sq_name(t) + ("q" if t / 8 == (7 if w else 0) else "")
						if not mv in out:
							out.append(mv)
			continue
		var wk := _walks(i, p)
		for t in wk["quiet"]:
			out.append(sq_name(i) + sq_name(t))
		for t in wk["cap"]:
			if sq[t] != "" and is_white(sq[t]) != w:
				out.append(sq_name(i) + sq_name(t))
		if p.to_lower() == "k":
			_castles(out, i, w)
	return out

func _pawn_moves(out: Array[String], i: int, w: bool) -> void:
	var f := i % 8
	var r := i / 8
	var dr := 1 if w else -1
	var nr := r + dr
	if nr < 0 or nr > 7:
		return
	var promo := "q" if nr == (7 if w else 0) else ""
	var one := f + nr * 8
	if sq[one] == "":
		out.append(sq_name(i) + sq_name(one) + promo)
		var start := 1 if w else 6
		var two := f + (r + 2 * dr) * 8
		if r == start and sq[two] == "":
			out.append(sq_name(i) + sq_name(two))
	for df in [-1, 1]:
		var nf: int = f + df
		if nf < 0 or nf > 7:
			continue
		var t := nf + nr * 8
		if (sq[t] != "" and is_white(sq[t]) != w) or t == ep:
			out.append(sq_name(i) + sq_name(t) + promo)

func _castles(out: Array[String], k: int, w: bool) -> void:
	if attacked(k, not w):
		return
	var base := 0 if w else 56
	if k != base + 4:
		return
	if castle.contains("K" if w else "k") and sq[base + 5] == "" and sq[base + 6] == "" \
			and not attacked(base + 5, not w) and not attacked(base + 6, not w):
		out.append(sq_name(k) + sq_name(base + 6))
	if castle.contains("Q" if w else "q") and sq[base + 1] == "" and sq[base + 2] == "" and sq[base + 3] == "" \
			and not attacked(base + 3, not w) and not attacked(base + 2, not w):
		out.append(sq_name(k) + sq_name(base + 2))

func _apply(m: String) -> void:
	var from := name_to_sq(m.substr(0, 2))
	var to := name_to_sq(m.substr(2, 2))
	var p := sq[from]
	var low := p.to_lower()
	var cap := sq[to] != ""
	# 앙파상
	if low == "p" and to == ep:
		sq[to + (-8 if is_white(p) else 8)] = ""
		meta.erase(to + (-8 if is_white(p) else 8))
		cap = true
	# 캐슬링: 룩도 옮김
	if low == "k" and abs(to - from) == 2:
		var rf := from + 3 if to > from else from - 4
		var rt := from + 1 if to > from else from - 1
		sq[rt] = sq[rf]
		sq[rf] = ""
		meta.erase(rt)
		if meta.has(rf):
			meta[rt] = meta[rf]
			meta.erase(rf)
	sq[to] = p
	sq[from] = ""
	meta.erase(to)
	if meta.has(from):
		meta[to] = meta[from]
		meta.erase(from)
	if m.length() > 4:
		var promo := m[4]
		sq[to] = promo.to_upper() if is_white(p) else promo
	ep = (from + to) / 2 if low == "p" and abs(to - from) == 16 else -1
	halfmove = 0 if (low == "p" or cap) else halfmove + 1
	if not white_to_move:
		fullmove += 1
	white_to_move = not white_to_move
	_fix_castle()

## 시험용: 수 세기
func perft(depth: int) -> int:
	if depth == 0:
		return 1
	var n := 0
	for m in legal_moves():
		var b := copy()
		b._apply(m)
		n += b.perft(depth - 1)
	return n
