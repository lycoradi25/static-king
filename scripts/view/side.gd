class_name SidePanel
extends RefCounted
## 오른쪽 칸 (x 448~632): 두는 중 = 고른 기물의 행마 · 능력 설명 / 상점 = 업그레이드 카드 · 진화 트리 · 합체.
## (11-29 사용자 "오른쪽에 진화 트리나 기물 행마 설명 뜨게 하자")

const X := 448.0
const WD := 184.0
const USES := {"blackq": 1, "timeq": 1, "blackhole": 1, "keeper": 2}

# ---------- 두는 중 ----------
static func play(s: TvScreen) -> void:
	var g := s.game
	var y := 70.0
	var st := T.s("your_move") if g.state == Game.St.PLAY else ""
	var col := TvScreen.C_TEXT
	if g.state == Game.St.THINK:
		st = T.s("thinking") + ".".repeat(int(g.state_t * 3.0) % 4)
		col = TvScreen.C_RED
	elif not g.bonus.is_empty():
		st = T.s("again")
		col = TvScreen.C_ACCENT
	s.txt(Vector2(X, y), st, 22, col)
	y += 22
	s.txt(Vector2(X, y), "%s %d  ·  %s ● %d" % [T.s("moves_left"), g.moves_used, T.s("earned"), g.earned], 11, TvScreen.C_DIM)
	y += 14
	if g.inspect >= 0 and g.board.sq[g.inspect] != "":
		info(s, Vector2(X, y), g.board.sq[g.inspect], g.board.meta.get(g.inspect, {}), 270.0)
	else:
		s.para(Vector2(X, y + 14), T.s("pays"), 11, TvScreen.C_DIM, WD)
		s.para(Vector2(X, y + 90), T.s("inspect_hint"), 11, TvScreen.C_DIM, WD)
	if g.state == Game.St.PLAY:
		if not g.bonus.is_empty():
			s.button(Rect2(X, 374, 90, 22), T.s("skip_bonus"), "skip")
		elif g.selected >= 0 and Monsters.can_press(g.board, g.selected):
			s.button(Rect2(X, 374, 120, 22), T.s("power_" + g.board.sq[g.selected].to_lower()), "power")
		s.button(Rect2(X, 402, 90, 22), T.s("resign"), "resign")
	if g.engine_note != "":
		s.txt(Vector2(X, 368), g.engine_note, 11, TvScreen.C_RED, HORIZONTAL_ALIGNMENT_LEFT, 180)

## 기물 하나 설명: 이름 · 걸음 · 능력 · 남은 횟수 · 걸음 그림. 돌려줌 = 쓴 높이
static func info(s: TvScreen, pos: Vector2, code: String, meta: Dictionary, max_h: float, wd: float = WD, show_diagram := true) -> float:
	var x := pos.x
	var y := pos.y
	var low := code.to_lower()
	s._piece(Vector2(x - 4, y - 2), code, 0.6)
	s.txt(Vector2(x + 26, y + 20), Pieces.name_of(low, T.lang), 16, TvScreen.C_TEXT if Board.is_white(code) else TvScreen.C_RED)
	y += 34
	y += s.para(Vector2(x, y), Pieces.desc(low, T.lang), 11, TvScreen.C_TEXT, wd) + 2
	var ab := Pieces.ability_text(low, T.lang)
	if ab != "":
		y += s.para(Vector2(x, y), "★ " + ab, 11, TvScreen.C_ACCENT, wd, 5) + 2
	if USES.has(low):
		var left: int = USES[low] - int(meta.get("used", 0))
		s.txt(Vector2(x, y + 10), "%s %d" % [T.s("uses_left"), maxi(0, left)], 11, TvScreen.C_DIM)
		y += 14
	var extra: Array = meta.get("walks", [])
	if not extra.is_empty():
		y += s.para(Vector2(x, y), "%s +%d" % [T.s("extra_walks"), extra.size()], 11, TvScreen.C_DIM, wd) + 2
	if show_diagram and y - pos.y + 80 <= max_h:
		diagram(s, Vector2(x, y + 2), code, extra)
		y += 80
	return y - pos.y

## 걸음 그림: 빈 8×8 판의 d4 에 놓았을 때 (점 = 감 · 잡음, ✕ = 잡기만, 회색 = 넘을 기물)
static func diagram(s: TvScreen, pos: Vector2, code: String, extra: Array) -> void:
	var c := 9.0
	var sq: Array[String] = []
	sq.resize(64)
	sq.fill("")
	var at := 27
	var w := Pieces.walk(code)
	var hop := w.contains("p") or w.contains("g")
	for e in extra:
		hop = hop or str(e).contains("p") or str(e).contains("g")
	if hop:
		for i in [43, 29, 25, 11, 45, 41, 13, 9]:
			sq[i] = "x"
	sq[at] = code.to_upper()
	var quiet: Array[int] = []
	var cap: Array[int] = []
	for walk in [w] + extra:
		var r: Dictionary = Betza.reach(sq, at, str(walk), true)
		for t in r["quiet"]:
			if not t in quiet: quiet.append(t)
		for t in r["cap"]:
			if not t in cap: cap.append(t)
	if code.to_lower() == "p":
		quiet = [35]
		cap = [34, 36]
	for i in 64:
		var f := i % 8
		var r := 7 - i / 8
		var rr := Rect2(pos.x + f * c, pos.y + r * c, c, c)
		s.draw_rect(rr, TvScreen.C_LIGHT.darkened(0.45) if (f + i / 8) % 2 == 1 else TvScreen.C_DARK.darkened(0.45))
		if i == at:
			s.draw_rect(rr, TvScreen.C_ACCENT)
		elif sq[i] == "x":
			s.draw_rect(rr.grow(-1), Color(0.6, 0.6, 0.6, 0.8))
		elif i in quiet:
			s.draw_circle(rr.get_center(), 2.6, TvScreen.C_TEXT)
		elif i in cap:
			var m := rr.get_center()
			s.draw_line(m - Vector2(2.5, 2.5), m + Vector2(2.5, 2.5), TvScreen.C_RED, 1.5)
			s.draw_line(m - Vector2(2.5, -2.5), m + Vector2(2.5, -2.5), TvScreen.C_RED, 1.5)
	s.draw_rect(Rect2(pos, Vector2(c, c) * 8), TvScreen.C_DIM, false, 1.0)

# ---------- 상점 ----------
static func shop(s: TvScreen) -> void:
	var g := s.game
	if not g.fuse.is_empty():
		_fuse_side(s)
		s.button(Rect2(X, 414, 150, 22), T.s("try_again") + " ▶", "continue")
		return
	var rs := g.run
	var y := 66.0
	s.txt(Vector2(X, y), T.s("shop"), 22, TvScreen.C_ACCENT)
	y += 12
	var sel := g.shop_sel
	var tip := ""
	if sel < 0 or not rs.army.has(sel):
		s.para(Vector2(X, y + 12), T.s("shop_hint"), 11, TvScreen.C_DIM, WD)
	else:
		var cur: String = rs.army[sel]
		s._piece(Vector2(X - 4, y), cur.to_upper(), 0.55)
		s.txt(Vector2(X + 24, y + 18), "%s  %s" % [Board.sq_name(sel), Pieces.name_of(cur, T.lang)], 11, TvScreen.C_TEXT)
		y += 30
		var ups := rs.upgrades_for(sel)
		var fus := rs.fusions_for(cur)
		if ups.is_empty() and fus.is_empty():
			s.txt(Vector2(X, y + 12), T.s("no_up"), 11, TvScreen.C_DIM)
			y += 20
		if not ups.is_empty():
			tip = rs.item_letter(ups[0])
		elif not fus.is_empty():
			tip = rs.item_letter(fus[0])
		for id in ups:
			var r := Rect2(X, y, WD, 38)
			if _card(s, r, rs.item_letter(id), "● %d" % rs.price(id), "up:" + id, rs.can_buy(id, sel), _chain(rs, rs.item_letter(id))):
				tip = rs.item_letter(id)
			y += 41
		for id in fus:
			var to := rs.item_letter(id)
			var have := _have_mats(rs, id, sel)
			var r := Rect2(X, y, WD, 38)
			var mt := T.s("mats") + " " + " + ".join(_names(rs.mats(id)))
			if _card(s, r, to, T.s("fuse_pick"), "fuse:" + id, have, mt, true):
				tip = to
			y += 41
		var used := rs.fusions_using(cur)
		if not used.is_empty() and y < 380:
			var names: Array[String] = []
			for id in used:
				names.append(Pieces.name_of(rs.item_letter(id), T.lang))
			s.para(Vector2(X, y + 10), T.s("mat_for") + " " + ", ".join(names), 11, TvScreen.C_DIM, WD, 2)
	s.button(Rect2(X, 414, 150, 22), T.s("try_again") + " ▶", "continue")
	if tip != "":
		_tooltip(s, tip)

## 카드 하나. 돌려줌 = 마우스가 올라와 있나
static func _card(s: TvScreen, r: Rect2, code: String, label: String, id: String, enabled: bool, sub: String, big := false) -> bool:
	var hot := r.has_point(s.hover)
	s.draw_rect(r, Color(0.05, 0.10, 0.08) if not hot else Color(0.09, 0.17, 0.13))
	s.draw_rect(r, (TvScreen.C_RED if big else TvScreen.C_ACCENT) if enabled else TvScreen.C_DIM, false, 1.0)
	s._piece(r.position + Vector2(-2, 2), code.to_upper(), 0.55)
	s.txt(r.position + Vector2(28, 15), Pieces.name_of(code, T.lang), 11, TvScreen.C_TEXT)
	s.para(r.position + Vector2(28, 30), sub, 11, TvScreen.C_DIM, r.size.x - 30, 1)
	s.button(Rect2(r.end.x - 56, r.position.y + 3, 53, 16), label, id, enabled)
	return hot

## 이 기물 다음 갈래 글: "→ 대포 → 박격포 → 핵폭탄 폰" (갈래가 여럿이면 "갈래 n")
static func _chain(rs: RunState, code: String) -> String:
	var br := rs.branches(code)
	if br.is_empty():
		return T.s("top")
	if br.size() > 1:
		return "%s %d" % [T.s("branches"), br.size()]
	return "→ " + " → ".join(_names(br[0]))

static func _names(codes: Array) -> Array[String]:
	var out: Array[String] = []
	for c in codes:
		out.append(Pieces.name_of(str(c), T.lang))
	return out

## 합체 재료가 군대에 다 있나 (중심 칸 빼고)
static func _have_mats(rs: RunState, id: String, core: int) -> bool:
	var need := rs.mats(id)
	for i in rs.army:
		if i != core and rs.army[i] in need:
			need.erase(rs.army[i])
	return need.is_empty()

## 판 위쪽 (기계 기물 쪽) 에 띄우는 설명: 왼쪽 = 이름 · 걸음 · 능력, 오른쪽 = 걸음 그림 · 진화 트리
static func _tooltip(s: TvScreen, code: String) -> void:
	var r := Rect2(52, 52, 376, 236)
	s.draw_rect(r, Color(0.02, 0.04, 0.03, 0.95))
	s.draw_rect(r, TvScreen.C_DIM, false, 1.0)
	info(s, r.position + Vector2(10, 6), code.to_upper(), {}, 230.0, 176.0, false)
	var x2 := r.position.x + 200
	diagram(s, Vector2(x2, r.position.y + 10), code, [])
	var y := r.position.y + 96
	var br := s.game.run.branches(code)
	if br.is_empty():
		s.txt(Vector2(x2, y + 10), T.s("top"), 11, TvScreen.C_DIM)
		return
	s.txt(Vector2(x2, y + 10), T.s("tree"), 11, TvScreen.C_ACCENT)
	y += 18
	for path in br:
		if y > r.end.y - 14:
			break
		y += s.para(Vector2(x2, y + 2), "→ " + " → ".join(_names(path)), 11, TvScreen.C_TEXT, r.end.x - x2 - 6, 2) + 1

## 합체 고르는 중
static func _fuse_side(s: TvScreen) -> void:
	var g := s.game
	var rs := g.run
	var fz: Dictionary = g.fuse
	var id: String = fz["id"]
	var to := rs.item_letter(id)
	var y := 66.0
	s.txt(Vector2(X, y), T.s("fuse"), 22, TvScreen.C_RED)
	y += 10
	s._piece(Vector2(X - 4, y), to.to_upper(), 0.55)
	s.txt(Vector2(X + 24, y + 18), Pieces.name_of(to, T.lang), 11, TvScreen.C_TEXT)
	y += 34
	y += s.para(Vector2(X, y), T.s("fuse_hint"), 11, TvScreen.C_DIM, WD) + 6
	s.txt(Vector2(X, y + 10), "%s %s  (%s)" % ["✓", Pieces.name_of(rs.fuse_core(id), T.lang), Board.sq_name(fz["core"])], 11, TvScreen.C_TEXT)
	y += 16
	var all_m := rs.mats(id)
	var done_n := all_m.size() - rs.mats_left(id, fz["picks"]).size()
	for k in all_m.size():
		var done := k < done_n
		s.txt(Vector2(X, y + 10), ("✓ " if done else "○ ") + Pieces.name_of(all_m[k], T.lang), 11, TvScreen.C_TEXT if done else TvScreen.C_DIM)
		y += 16
	y += 8
	s.para(Vector2(X, y), T.s("fuse_warn"), 11, TvScreen.C_RED, WD)
	var can := rs.can_fuse(id, fz["core"], fz["picks"])
	s.button(Rect2(X, 362, 110, 22), "%s ● %d" % [T.s("fuse_go"), rs.price(id)], "fuse_ok", can)
	s.button(Rect2(X + 116, 362, 66, 22), T.s("cancel"), "fuse_cancel")
	_tooltip_small(s, to)

static func _tooltip_small(s: TvScreen, code: String) -> void:
	var r := Rect2(52, 52, 376, 110)
	s.draw_rect(r, Color(0.02, 0.04, 0.03, 0.9))
	s.draw_rect(r, TvScreen.C_DIM, false, 1.0)
	var low := code.to_lower()
	s.para(r.position + Vector2(10, 18), Pieces.desc(low, T.lang), 11, TvScreen.C_TEXT, r.size.x - 110)
	s.para(r.position + Vector2(10, 50), "★ " + Pieces.ability_text(low, T.lang), 11, TvScreen.C_ACCENT, r.size.x - 110, 4)
	diagram(s, Vector2(r.end.x - 86, r.position.y + 14), code, [])
