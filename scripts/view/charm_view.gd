class_name CharmView
extends RefCounted
## 상점 오른쪽 칸의 부적: 가진 부적 (자리 바꾸기 · 팔기) + 새 부적 (사기). 벽의 스티커 그림은 room.gd.
## (11-30 사용자 "부적이 그거 강화하는 기믹이어도 좋겠다")

const X := SidePanel.X
const WD := SidePanel.WD

static func group_color(id: String) -> Color:
	match Charms.group(id):
		"hunt": return Color(0.95, 0.45, 0.38)
		"vault": return Color(0.45, 0.85, 0.55)
		"tactic": return Color(0.50, 0.70, 1.0)
		"monster": return Color(0.78, 0.55, 0.95)
		"shop": return Color(0.95, 0.85, 0.45)
		"luck": return Color(0.40, 0.90, 0.90)
		"special": return Color(1.0, 0.75, 0.25)
		"curse": return Color(0.75, 0.15, 0.25)
		"swing": return Color(0.55, 0.95, 0.40)
		"cheat": return Color(1.0, 0.45, 0.75)
		"mission": return Color(1.0, 0.6, 0.2)
	return TvScreen.C_TEXT

## 돌려줌 = 쓴 아래 y
static func shop(s: TvScreen, y: float, x: float = X, wd: float = WD) -> float:
	var rs := s.game.run
	var slots := rs.slots
	if rs.offers.is_empty() and rs.charms.is_empty():
		if rs.games < int(rs.cfg("charm_from_game", 3)):
			s.para(Vector2(x, y + 10), T.s("charm_later"), 11, TvScreen.C_DIM, wd)
		return y + 20
	s.txt(Vector2(x, y + 10), "%s  %d/%d" % [T.s("charms"), rs.charms.size(), slots], 11, TvScreen.C_ACCENT)
	if slots < int(rs.cfg("charm_slots_max", 8)):
		s.button(Rect2(x + 112, y, 70, 15), "%s ● %d" % [T.s("slot_buy"), rs.slot_price()], "slot", rs.can_buy_slot(), 9)
	y += 16
	for i in slots:
		if i < rs.charms.size():
			var id := rs.charms[i]
			s.draw_rect(Rect2(x, y + 2, 4, 12), group_color(id))
			s.txt(Vector2(x + 8, y + 12), Charms.name_of(id, T.lang), 11, TvScreen.C_TEXT, HORIZONTAL_ALIGNMENT_LEFT, 96)
			if i > 0:
				s.button(Rect2(x + 106, y, 16, 15), "▴", "cleft:%d" % i, true, 9)
			if i < rs.charms.size() - 1:
				s.button(Rect2(x + 124, y, 16, 15), "▾", "cright:%d" % i, true, 9)
			if Charms.can_sell(id):
				s.button(Rect2(x + 144, y, 38, 15), T.s("sell"), "sell:%d" % i, true, 9)
			else:
				s.txt(Vector2(x + 144, y + 12), T.s("nosell"), 9, TvScreen.C_RED)
		else:
			s.txt(Vector2(x + 8, y + 12), "· " + T.s("charm_empty"), 11, TvScreen.C_DIM)
		y += 16 if slots > 5 else 18
	if rs.offers.is_empty():
		return y
	y += 4
	s.txt(Vector2(x, y + 10), T.s("charm_new"), 11, TvScreen.C_ACCENT)
	s.button(Rect2(x + 112, y, 70, 15), "↻ ● %d" % rs.reroll_price(), "reroll", rs.coins >= rs.reroll_price(), 9)
	y += 16
	var full := rs.charms.size() >= slots
	for id in rs.offers:
		var p := rs.charm_price(id)
		var y0 := y
		s.txt(Vector2(x + 8, y + 12), "%s · %s" % [Charms.name_of(id, T.lang), T.s("r_" + Charms.rarity(id))], 11, group_color(id), HORIZONTAL_ALIGNMENT_LEFT, 128)
		s.button(Rect2(x + 140, y + 1, 42, 15), "● %d" % p, "charm:" + id, rs.can_buy_charm(id), 9)
		y += 14
		y += s.para(Vector2(x + 8, y + 10), Charms.desc(rs, id, -1, T.lang), 9, TvScreen.C_DIM, wd - 8, 2)
		s.draw_rect(Rect2(x, y0 + 2, 4, y - y0), group_color(id))
		y += 5
	if full:
		s.txt(Vector2(x, y + 10), T.s("charm_full"), 9, TvScreen.C_RED)
		y += 12
	return y
