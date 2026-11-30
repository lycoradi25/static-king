class_name GambleView
extends RefCounted
## CH 1 도박 화면 (체스판 룰렛): 오른쪽 칸 (판돈 · 내기 · 굴리기 · 목표) + 판 위 (내기 칸 · 공).
## 규칙 = rules/roulette.gd · 순서 · 돈 = gamble_flow.gd. 여기는 그림만.

const X := SidePanel.X
const WD := SidePanel.WD
const C_BALL := Color(1.0, 0.95, 0.75)

static func side(s: TvScreen) -> void:
	var g := s.game
	var gf := g.gamble
	var rs := g.run
	var y := 66.0
	s.txt(Vector2(X, y), T.s("g_title"), 22, TvScreen.C_ACCENT)
	y += 16
	# 오늘 목표 (쪽지)
	var tg := Roulette.target(rs)
	var won := maxi(0, gf.day_won)
	s.txt(Vector2(X, y + 10), T.s("g_target") % [won, tg] if not gf.hit_target else T.s("g_target_done"), 11, TvScreen.C_ACCENT if gf.hit_target else TvScreen.C_TEXT)
	y += 14
	s.draw_rect(Rect2(X, y, WD, 4), Color(0, 0, 0, 0.5))
	s.draw_rect(Rect2(X, y, WD * clampf(float(won) / maxf(1.0, tg), 0.0, 1.0), 4), TvScreen.C_ACCENT)
	y += 10
	s.txt(Vector2(X, y + 10), T.s("g_round") % [mini(gf.round + (0 if gf.spinning() else 1), gf.rounds()), gf.rounds(), Roulette.balls(rs)], 11, TvScreen.C_DIM)
	y += 18
	var done := gf.round >= gf.rounds() and not gf.spinning()
	if not done:
		# 판돈
		s.txt(Vector2(X, y + 10), T.s("g_stake"), 10, TvScreen.C_DIM)
		var bx := X + 44
		for v in Roulette.stakes():
			s.button(Rect2(bx, y, 32, 15), (">" if v == gf.stake else "") + str(v), "gstake:%d" % v, rs.coins >= v and not gf.spinning(), 9)
			bx += 35
		y += 20
		# 내기
		var k := 0
		for id in Roulette.bets():
			var lb := Roulette.bet_name(id, gf.bet_v if gf.bet == id and gf.bet_v >= 0 else 0, T.lang)
			if Roulette.needs_sq(id) and not (gf.bet == id and gf.bet_v >= 0):
				lb = str(Roulette.val(id, "name" if T.lang == 0 else "en", id)) % "?"
			lb = (">" if gf.bet == id else "") + lb + " ×%d" % Roulette.pay_of(rs, id)
			s.button(Rect2(X + (k % 2) * 94, y, 88, 16), lb, "gbet:" + id, not gf.spinning(), 9)
			k += 1
			if k % 2 == 0:
				y += 19
		if k % 2 == 1:
			y += 19
		y += 2
		if gf.picking:
			s.txt(Vector2(X, y + 10), T.s("g_pick"), 10, TvScreen.C_TUT)
		elif gf.bet != "" and bool(Roulette.val(gf.bet, "broad", false)):
			s.txt(Vector2(X, y + 10), T.s("g_broad"), 9, TvScreen.C_DIM)
		elif gf.bet != "":
			s.txt(Vector2(X, y + 10), T.s("g_each"), 9, TvScreen.C_DIM)
		y += 16
		s.txt(Vector2(X, y + 10), T.s("g_place") if gf.sel < 0 else T.s("g_place_to"), 9, TvScreen.C_TUT if gf.sel >= 0 else TvScreen.C_DIM)
		y += 14
		s.button(Rect2(X, y, WD, 26), T.s("g_roll") % gf.stake, "groll", gf.can_roll(), 13)
		y += 32
	# 지난 판
	if not gf.last.is_empty() and not gf.spinning():
		var l: Dictionary = gf.last
		var col := TvScreen.C_ACCENT if int(l["gain"]) > int(l["stake"]) else (TvScreen.C_TEXT if int(l["gain"]) > 0 else TvScreen.C_RED)
		s.txt(Vector2(X, y + 10), T.s("g_last") % [int(l["hits"]), int(l["win"]), int(l["coins"])], 10, col)
		y += 16
	if gf.streak > 1:
		s.txt(Vector2(X, y + 10), T.s("g_streak") % gf.streak, 10, TvScreen.C_ACCENT)
	s.button(Rect2(X, 414, WD, 22), T.s("g_to_shop") + " ▶", "continue", not gf.spinning(), 11 if done else 10)

## 판 위: 내기 칸 (옅게) · 공 길 · 공
static func board(s: TvScreen) -> void:
	var gf := s.game.gamble
	# 기계 함정 (구멍)
	for i in gf.traps:
		var c := s.sq_center(i)
		s.draw_circle(c, 15.0, Color(0.02, 0.02, 0.02, 0.85))
		s.draw_arc(c, 15.0, 0, TAU, 20, TvScreen.C_RED, 2.0)
		s.txt(c + Vector2(-24, 5), T.s("g_trap_mark"), 9, TvScreen.C_RED, HORIZONTAL_ALIGNMENT_CENTER, 48)
	# 옮기려고 고른 기물 · 놓을 수 있는 칸
	if gf.sel >= 0:
		s.draw_rect(s.sq_rect(gf.sel), Color(1.0, 0.9, 0.4, 0.45))
		var hv := s.board_sq(s.hover)
		if hv >= 0 and hv != gf.sel and not hv in gf.traps:
			s.draw_rect(s.sq_rect(hv).grow(-2), Color(TvScreen.C_TUT, 0.8), false, 2.0)
	if gf.bet != "" and not gf.picking:
		for i in 64:
			if Roulette.matches(gf.bet, gf.bet_v, i):
				s.draw_rect(s.sq_rect(i), Color(1.0, 0.85, 0.3, 0.22))
	if gf.picking:
		var hv := s.board_sq(s.hover)
		for i in 64:
			if hv >= 0 and Roulette.matches(gf.bet, hv, i):
				s.draw_rect(s.sq_rect(i), Color(TvScreen.C_TUT, 0.30))
	if gf.balls.is_empty():
		return
	for k in gf.balls.size():
		var b: Dictionary = gf.balls[k]
		var path: Array = b["path"]
		if path.is_empty():
			continue
		var at := gf.ball_at(k)
		var idx: int = at[0]
		if idx == -2:
			continue
		# 지나온 길
		var pts := PackedVector2Array()
		pts.append(_top(s, int(path[0])))
		for j in mini(idx + 1, path.size()):
			pts.append(s.sq_center(int(path[j])))
		var pos: Vector2
		if idx < 0:
			pos = _top(s, int(path[0]))
		elif bool(at[2]) or idx + 1 >= path.size():
			pos = s.sq_center(int(path[path.size() - 1]))
		else:
			var a := s.sq_center(int(path[idx]))
			var c := s.sq_center(int(path[idx + 1]))
			pos = a.lerp(c, float(at[1]))
			pts.append(pos)
		if pts.size() >= 2:
			s.draw_polyline(pts, Color(C_BALL, 0.35), 2.0)
		var eaten := int(b["end"]) < 0 and bool(at[2])
		var dead := int(b["mul"]) == 0 and bool(at[2])
		if eaten:
			s.draw_arc(pos, 9.0, 0, TAU, 16, TvScreen.C_RED, 2.0)
			continue
		s.draw_circle(pos + Vector2(1, 2), 8.0, Color(0, 0, 0, 0.45))
		s.draw_circle(pos, 8.0, TvScreen.C_DIM if dead else C_BALL)
		s.draw_circle(pos - Vector2(2.5, 2.5), 2.5, Color(1, 1, 1, 0.8))
		if bool(at[2]) and not gf.spinning():
			var hit := gf.bet != "" and Roulette.matches(gf.bet, gf.bet_v, int(b["end"])) and not dead
			s.draw_arc(pos, 12.0, 0, TAU, 20, TvScreen.C_ACCENT if hit else TvScreen.C_DIM, 2.0)
			if int(b["mul"]) > 1:
				s.txt(pos + Vector2(6, -8), "×%d" % int(b["mul"]), 11, TvScreen.C_ACCENT)

## 공이 들어오는 자리 (판 위 바깥)
static func _top(s: TvScreen, first: int) -> Vector2:
	return Vector2(s.sq_center(first).x, TvScreen.BY - 10)
