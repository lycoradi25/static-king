class_name CheatView
extends RefCounted
## 사기 · 가게 그림: 판 중 사기 버튼 줄 (무르기 · 묻기 · 카드) · 판 위 표시 (묻기 답 · 고르는 중) · 돈 기계의 가게 목록.

const X := SidePanel.X
const WD := SidePanel.WD
const C_CHEAT := Color(1.0, 0.45, 0.75)
const BAR_Y := 316.0

## 판 중 사기 버튼 2줄 × 3. 돌려줌 = 설명을 쓸 수 있는 맨 위 y (BAR_Y - 28)
static func bar(s: TvScreen) -> void:
	var g := s.game
	var cf := g.cheat
	if not cf.open() or not (g.state == Game.St.PLAY or g.state == Game.St.THINK):
		return
	# 돈 내는 것 (무르기 · 묻기) + 돈 기계에서 사 둔 카드 (잡음 · 얼리기 · 매수, 가진 것만)
	var ids: Array[String] = Store.of_kind("cheat")
	for id in Store.of_kind("card"):
		if int(g.run.cards.get(id, 0)) > 0 or cf.uses.has(id):
			ids.append(id)
	var hot := ""
	for k in ids.size():
		var id := ids[k]
		var r := Rect2(X + (k % 3) * 62, BAR_Y + (k / 3) * 24, 58, 20)
		var label := "%s ●%d" % [Store.val(id, "mark", ""), cf.price(id)]
		if Store.kind(id) == "card":
			label = "%s ×%d" % [Store.val(id, "mark", ""), int(g.run.cards.get(id, 0))]
		s.button(r, label, "cheat:" + id, cf.can(id), 10)
		if cf.aim == id:
			s.draw_rect(r.grow(2), C_CHEAT, false, 2.0)
		if r.has_point(s.hover):
			hot = id
	# 설명 (마우스를 올린 것 · 고르는 중인 것)
	var y := BAR_Y - 30
	s.draw_rect(Rect2(X - 2, y - 2, WD + 4, 28), Color(TvScreen.C_BG, 0.92))
	if cf.aim != "":
		s.para(Vector2(X, y + 9), T.s("aim_" + cf.aim), 9, C_CHEAT, WD, 2)
	elif hot != "":
		s.para(Vector2(X, y + 9), "%s · %s" % [Store.name_of(hot, T.lang), Store.desc(hot, T.lang)], 9, C_CHEAT, WD, 2)
	elif cf.hint == "?":
		s.txt(Vector2(X, y + 12), T.s("hint_wait"), 10, TvScreen.C_TUT)
	elif cf.hint == "-":
		s.txt(Vector2(X, y + 12), T.s("hint_none"), 10, TvScreen.C_DIM)
	elif cf.hint != "":
		s.txt(Vector2(X, y + 12), "%s %s → %s" % [T.s("hint_is"), cf.hint.substr(0, 2), cf.hint.substr(2, 2)], 10, TvScreen.C_TUT)
	else:
		s.txt(Vector2(X, y + 12), T.s("cheats"), 10, C_CHEAT)

## 판 위 표시
static func marks(s: TvScreen) -> void:
	var g := s.game
	var cf := g.cheat
	if g.state != Game.St.PLAY and g.state != Game.St.THINK:
		return
	var b := g.board
	if cf.aim != "":
		for i in 64:
			if b.sq[i] != "" and not Board.is_white(b.sq[i]) and b.sq[i] != "k":
				s.draw_rect(s.sq_rect(i).grow(-2), Color(C_CHEAT, 0.65 + 0.3 * sin(g.state_t * 7.0)), false, 2.5)
	if cf.hint.length() >= 4:
		for k in [0, 2]:
			var i := Board.name_to_sq(cf.hint.substr(k, 2))
			s.draw_rect(s.sq_rect(i), Color(TvScreen.C_TUT, 0.35))
		s.draw_line(s.sq_center(Board.name_to_sq(cf.hint.substr(0, 2))), s.sq_center(Board.name_to_sq(cf.hint.substr(2, 2))), Color(TvScreen.C_TUT, 0.8), 3.0)
	if cf.call_sq >= 0:
		s.draw_arc(s.sq_center(cf.call_sq), 20.0, 0, TAU, 24, C_CHEAT, 2.0)
	for i in 64:
		if (b.meta.get(i, {}) as Dictionary).get("turncoat", false) and b.sq[i] != "":
			s.txt(s.sq_rect(i).position + Vector2(34, 46), "$", 11, C_CHEAT)

## 상점 "가게" 칸. y = 시작 y
static func store(s: TvScreen, y: float, x: float = X, wd: float = WD) -> void:
	var g := s.game
	var rs := g.run
	# 지금 가진 것: 주식 · 빚 · 다음 판 효과
	var st := T.s("stock_line") % [rs.stock, Store.stock_cap(rs), Store.stock_price(g.eval_target)]
	if rs.debt > 0:
		st += "  ·  " + T.s("debt_line") % rs.debt
	s.txt(Vector2(x, y + 10), st, 10, TvScreen.C_ACCENT)
	y += 14
	if rs.hard and not rs.enemy_next.is_empty():
		var i: int = rs.enemy_next["sq"]
		var t := T.s("enemy_next") % [int(rs.enemy_next["in"]), Board.sq_name(i), Pieces.name_of(rs.enemy[i], T.lang), Pieces.name_of(rs.item_letter(rs.enemy_next["id"]), T.lang)]
		y += s.para(Vector2(x, y + 9), t, 9, TvScreen.C_RED, wd, 2) + 2
	var hot := g.store_sel
	for id in Store.shelf(rs):
		var why := Store.why_not(rs, id, g.eval_target)
		var nr := Rect2(x, y, 128, 15)
		var col := C_CHEAT if Store.kind(id) == "keep" else TvScreen.C_TEXT
		if why == "have":
			col = TvScreen.C_ACCENT
		if nr.has_point(s.hover):
			hot = id
		s._buttons.append([nr, "isel:" + id])
		if id == g.store_sel:
			s.draw_rect(nr, Color(1, 1, 1, 0.08))
		var mark := "✓ " if why == "have" else ""
		s.txt(Vector2(x + 2, y + 12), mark + Store.name_of(id, T.lang), 10, col, HORIZONTAL_ALIGNMENT_LEFT, 126)
		var p := Store.item_price(rs, id, g.eval_target)
		var lb := "● %d" % p if p > 0 else ("+%d" % _gain(id))
		if why == "have" or why == "full":
			lb = T.s("why_" + why)
		s.button(Rect2(x + 132, y, 50, 15), lb, "ibuy:" + id, why == "", 9)
		if why == "coins":
			s.txt(Vector2(x + 132, y + 12), lb, 9, TvScreen.C_RED, HORIZONTAL_ALIGNMENT_CENTER, 50)
		y += 16
	# 설명
	if hot != "":
		y += 2
		s.draw_rect(Rect2(x, y, wd, 2), Color(C_CHEAT, 0.6))
		s.para(Vector2(x, y + 12), Store.desc(hot, T.lang), 9, C_CHEAT, wd, 3)

static func _gain(id: String) -> int:
	match id:
		"loan": return int(Store.rule("loan", 30))
		"devil_deal": return int(Store.val(id, "gain", 30))
	return 0
