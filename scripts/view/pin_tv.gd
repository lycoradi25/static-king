class_name PinTv
extends RefCounted
## 아침 (기계 시간) 에 TV 에 보이는 것 (14차): 핀볼판 지도 (위에서 본 모습) + 오른쪽 칸 (레버 · 공 · 오늘 번 돈 · 손 기물).
## 3D 기계가 본 화면이고, TV 지도로도 같은 일을 할 수 있음 (칸 누르기 = 놓기 · 옮기기). 그림만, 규칙은 pinball_flow.gd.

const X := SidePanel.X
const WD := SidePanel.WD

static func side(s: TvScreen) -> void:
	var pf := s.game.gamble
	var rs := s.game.run
	var y := 66.0
	s.txt(Vector2(X, y), T.s("pin_title"), 20, TvScreen.C_ACCENT)
	y += 14
	s.txt(Vector2(X, y + 10), T.s("pin_look"), 11, TvScreen.C_TUT)
	y += 18
	y += s.para(Vector2(X, y + 10), T.s("pin_help"), 9, TvScreen.C_DIM, WD) + 6
	s.txt(Vector2(X, y + 10), T.s("pin_levers") % [pf.pulls, pf.max_levers(), pf.free_left], 11, TvScreen.C_TEXT)
	y += 15
	if pf.free_left <= 0 and not pf.started:
		s.txt(Vector2(X, y + 10), T.s("pin_lever_price") % pf.lever_price(), 10, TvScreen.C_ACCENT if rs.coins >= pf.lever_price() else TvScreen.C_RED)
		y += 14
	s.txt(Vector2(X, y + 10), T.s("pin_balls") % [pf.balls_left, pf.balls_total], 11, TvScreen.C_TEXT)
	y += 15
	s.txt(Vector2(X, y + 10), T.s("pin_won") % pf.day_won, 13, TvScreen.C_ACCENT)
	y += 20
	if pf.note != "" and pf.reel_t >= PinballFlow.REEL_T:
		s.txt(Vector2(X, y + 10), pf.note, 11, TvScreen.C_ACCENT)
		y += 16
	# 손에 든 기물 (누르면 고름 → 판 칸 누르기)
	if not pf.tray.is_empty():
		s.txt(Vector2(X, y + 10), T.s("pin_tray") % pf.tray.size(), 10, TvScreen.C_DIM)
		y += 14
		for k in pf.tray.size():
			var t: Dictionary = pf.tray[k]
			var r := Rect2(X + (k % 6) * 30, y + (k / 6) * 30, 28, 28)
			s.draw_rect(r, Color(0.3, 0.25, 0.1, 0.8) if bool(t["gold"]) else Color(0, 0, 0, 0.4))
			if k == pf.sel_tray:
				s.draw_rect(r, TvScreen.C_TUT, false, 2.0)
			s._piece(r.position, str(t["code"]).to_upper(), 28.0 / TvScreen.SQ)
			s._buttons.append([r, "tray:%d" % k])
		y += 30 * ceili(pf.tray.size() / 6.0) + 4
	if not pf.done():
		s.button(Rect2(X, 360, WD / 2 - 3, 24), T.s("pin_pull"), "pull", pf.can_pull(), 11)
		s.button(Rect2(X + WD / 2 + 3, 360, WD / 2 - 3, 24), T.s("pin_drop"), "drop", pf.can_drop(), 11)
	else:
		s.txt(Vector2(X, 372), T.s("pin_done"), 11, TvScreen.C_DIM)
	s.button(Rect2(X, 414, WD, 22), T.s("pin_to_shop") + " ▶", "continue", not pf.spinning(), 11 if pf.done() else 10)

## 판 지도: 구멍 · 장애물 (회색) · 내 기물 (황금 = ×2) · 공
static func board(s: TvScreen) -> void:
	var pf := s.game.gamble
	if pf.pb == null:
		return
	for i in pf.pb.holes:
		var c := s.sq_center(i)
		s.draw_circle(c, 15.0, Color(0.02, 0.02, 0.02, 0.9))
		s.draw_arc(c, 15.0, 0, TAU, 20, TvScreen.C_RED, 2.0)
	for i in pf.shown:
		var pc: Dictionary = pf.shown[i]
		var r := s.sq_rect(i)
		if bool(pc["obst"]):
			s.draw_circle(r.get_center(), 20.0, Color(0.25, 0.25, 0.25, 0.9))
			s._piece(r.position, str(pc["code"]).to_lower())
			continue
		if bool(pc["gold"]):
			s.draw_circle(r.get_center(), 21.0, Color(1.0, 0.78, 0.3, 0.55))
		s._piece(r.position, str(pc["code"]).to_upper())
		# 버팀 (남은 횟수)
		s.txt(r.position + Vector2(30, 46), str(int(pc["hp"])), 9, TvScreen.C_ACCENT)
	if pf.sel_sq >= 0:
		s.draw_rect(s.sq_rect(pf.sel_sq), Color(1.0, 0.9, 0.4, 0.45))
	if pf.sel_tray >= 0 or pf.sel_sq >= 0:
		var hv := s.board_sq(s.hover)
		if hv >= 0 and pf.pb.can_place(hv):
			s.draw_rect(s.sq_rect(hv).grow(-2), Color(TvScreen.C_TUT, 0.8), false, 2.0)
	if pf.spinning():
		var p := ball_pos(pf)
		var px := Vector2(TvScreen.BX + p.x * TvScreen.SQ, TvScreen.BY + p.y * TvScreen.SQ)
		s.draw_circle(px, 7.0, Color(1.0, 0.95, 0.8))

## 지금 공 자리 (판 좌표)
static func ball_pos(pf: PinballFlow) -> Vector2:
	var path: PackedVector2Array = pf.ball["res"]["path"]
	var f := float(pf.ball["t"]) * 60.0
	var k := clampi(int(f), 0, path.size() - 1)
	var k2 := mini(k + 1, path.size() - 1)
	return path[k].lerp(path[k2], f - int(f))
