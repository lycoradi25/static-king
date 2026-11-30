class_name MoneyScreen
extends TvScreen
## 오른쪽 돈 기계의 화면 (640×480): 슬롯 (부적) · 내기 · 가게 (소모품 · 카드 · 주식 · 빚 · 용병).
## (11-30 사용자 "파칭코 머신같은걸 오른쪽에 둬서 화면 전환이 되게" · "이 화면은 체스 기물 사고 강화+수 무르기 등 간단한 조작 정도만 하고 돈 관련은 다른 텝에")
## 그리기 도움 (txt · button · para) 은 TvScreen 것을 씀. 눌림은 Game.press 로.

const C_GOLD := Color(1.0, 0.82, 0.3)
const C_REEL := Color(0.10, 0.07, 0.06)
var spin := 0.0              # 슬롯 릴이 도는 시간 (레버)

func _process(dt: float) -> void:
	spin = maxf(0.0, spin - dt)
	super(dt)

func click(pos: Vector2, _dbl := false) -> void:
	for b in _buttons:
		if (b[0] as Rect2).has_point(pos):
			game.press(b[1])
			return

func _draw() -> void:
	_buttons.clear()
	draw_rect(Rect2(0, 0, W, H), Color(0.06, 0.03, 0.04))
	if game == null:
		return
	var rs := game.run
	txt(Vector2(W - 170, 28), "%s ● %d" % [T.s("coins"), rs.coins], 16, C_ACCENT, HORIZONTAL_ALIGNMENT_RIGHT, 150)
	var tabs := ["slot", "bet", "store"]
	for k in tabs.size():
		var id: String = tabs[k]
		var r := Rect2(16 + k * 104, 10, 100, 26)
		button(r, T.s("mtab_" + id), "mtab:" + id, game.money_tab != id, 13)
		if game.money_tab == id:
			draw_rect(Rect2(r.position.x, r.end.y + 1, r.size.x, 2), C_GOLD)
	draw_line(Vector2(12, 42), Vector2(W - 12, 42), Color(C_GOLD, 0.4), 1.0)
	var shop := game.state == Game.St.SHOP
	match game.money_tab:
		"slot": _slot(shop)
		"bet": _bets(shop)
		_: _store(shop)
	if shop:
		button(Rect2(W - 170, H - 34, 154, 24), T.s("try_again") + " ▶", "continue")
	else:
		txt(Vector2(16, H - 16), T.s("money_play"), 10, C_DIM)
	button(Rect2(16, H - 34 if shop else H - 60, 100, 22), "◀ TV", "view")

# ---------- 슬롯 = 부적 ----------
func _slot(shop: bool) -> void:
	var rs := game.run
	var y := 56.0
	if rs.offers.is_empty() and rs.games < int(rs.cfg("charm_from_game", 3)):
		para(Vector2(24, y + 20), T.s("charm_later"), 12, C_DIM, 300)
	else:
		# 릴 3개 (레버 = 다시 뽑기)
		for k in 3:
			var r := Rect2(24 + k * 146, y, 136, 150)
			draw_rect(r, C_REEL)
			draw_rect(r, C_GOLD, false, 2.0)
			if spin > 0.0:
				var ids := Charms.all()
				var id0 := ids[int(spin * 40.0 + k * 7) % ids.size()]
				txt(Vector2(r.position.x, r.position.y + 80), str(Charms.val(id0, "mark", "?")), 26, Color(CharmView.group_color(id0), 0.6), HORIZONTAL_ALIGNMENT_CENTER, r.size.x)
				continue
			if k >= rs.offers.size():
				txt(Vector2(r.position.x, r.position.y + 80), "—", 26, C_DIM, HORIZONTAL_ALIGNMENT_CENTER, r.size.x)
				continue
			var id := rs.offers[k]
			var col := CharmView.group_color(id)
			draw_rect(r.grow(-4), Color(col, 0.12))
			txt(Vector2(r.position.x, r.position.y + 18), T.s("r_" + Charms.rarity(id)), 10, col, HORIZONTAL_ALIGNMENT_CENTER, r.size.x)
			var mk := str(Charms.val(id, "mark_en", "")) if T.lang == 1 else str(Charms.val(id, "mark", ""))
			txt(Vector2(r.position.x, r.position.y + 54), mk, 24, col, HORIZONTAL_ALIGNMENT_CENTER, r.size.x)
			txt(Vector2(r.position.x, r.position.y + 76), Charms.name_of(id, T.lang), 12, C_TEXT, HORIZONTAL_ALIGNMENT_CENTER, r.size.x)
			para(Vector2(r.position.x + 6, r.position.y + 92), Charms.desc(rs, id, -1, T.lang), 9, C_DIM, r.size.x - 12, 3)
			if shop:
				button(Rect2(r.position.x + 28, r.end.y + 4, 80, 18), "● %d" % rs.charm_price(id), "charm:" + id, rs.can_buy_charm(id), 10)
		if shop:
			button(Rect2(470, y + 40, 150, 26), "%s ● %d" % [T.s("lever"), rs.reroll_price()], "reroll", rs.coins >= rs.reroll_price(), 11)
			para(Vector2(470, y + 84), T.s("lever_hint"), 9, C_DIM, 150, 4)
	# 내 부적 (두 줄 × 4)
	y = 248.0
	txt(Vector2(24, y), "%s  %d/%d" % [T.s("charms"), rs.charms.size(), rs.slots], 12, C_ACCENT)
	if shop and rs.slots < int(rs.cfg("charm_slots_max", 8)):
		button(Rect2(170, y - 13, 90, 17), "%s ● %d" % [T.s("slot_buy"), rs.slot_price()], "slot", rs.can_buy_slot(), 9)
	y += 8
	var tip := -1
	for i in rs.slots:
		var x := 24.0 + (i / 4) * 300.0
		var yy := y + (i % 4) * 22.0
		if i >= rs.charms.size():
			txt(Vector2(x + 8, yy + 14), "· " + T.s("charm_empty"), 11, C_DIM)
			continue
		var id := rs.charms[i]
		draw_rect(Rect2(x, yy + 3, 4, 14), CharmView.group_color(id))
		txt(Vector2(x + 8, yy + 15), Charms.name_of(id, T.lang), 11, C_TEXT, HORIZONTAL_ALIGNMENT_LEFT, 150)
		if Rect2(x, yy, 160, 20).has_point(hover):
			tip = i
		if shop:
			if i > 0:
				button(Rect2(x + 162, yy + 1, 18, 17), "▴", "cleft:%d" % i, true, 9)
			if i < rs.charms.size() - 1:
				button(Rect2(x + 182, yy + 1, 18, 17), "▾", "cright:%d" % i, true, 9)
			if Charms.can_sell(id):
				button(Rect2(x + 204, yy + 1, 50, 17), T.s("sell"), "sell:%d" % i, true, 9)
			else:
				txt(Vector2(x + 204, yy + 14), T.s("nosell"), 9, C_RED)
	if tip >= 0:
		var id2 := rs.charms[tip]
		para(Vector2(24, 360), "%s · %s" % [Charms.name_of(id2, T.lang), Charms.desc(rs, id2, tip, T.lang)], 10, CharmView.group_color(id2), W - 48, 2)
	else:
		para(Vector2(24, 360), T.s("frame_hint"), 9, C_DIM, W - 48, 2)

# ---------- 내기 ----------
func _bets(shop: bool) -> void:
	var y := 52.0
	var placed: Dictionary = game.run.bets if shop else game.money.bets
	if shop:
		txt(Vector2(24, y + 12), T.s("stake"), 11, C_ACCENT)
		var sx := 90.0
		for st in Store.stakes():
			button(Rect2(sx, y, 46, 18), "● %d" % st, "stake:%d" % st, game.bet_stake != st, 10)
			if game.bet_stake == st:
				draw_rect(Rect2(sx, y + 19, 46, 2), C_GOLD)
			sx += 50
		para(Vector2(260, y + 4), T.s("bet_hint"), 9, C_DIM, W - 284, 2)
	else:
		para(Vector2(24, y + 6), T.s("bet_live"), 10, C_DIM, W - 48, 2)
	y += 34
	for id in Store.bets():
		txt(Vector2(24, y + 12), Store.name_of(id, T.lang), 13, C_GOLD)
		y += 18
		txt(Vector2(24, y + 10), Store.desc(id, T.lang), 9, C_DIM, HORIZONTAL_ALIGNMENT_LEFT, W - 48)
		y += 16
		var cs := Store.choices(id)
		var bw := minf(120.0, (W - 48.0) / cs.size() - 4.0)
		for k in cs.size():
			var c := cs[k]
			var r := Rect2(24 + k * (bw + 4), y, bw, 22)
			var label := "%s ×%d" % [_choice_name(id, c), Store.pay_of(id, c)]
			var on := placed.has(id) and str(placed[id][0]) == c
			if shop and not placed.has(id):
				button(r, label, "bet:%s:%s" % [id, c], game.run.coins >= game.bet_stake, 10)
			else:
				draw_rect(r, Color(C_GOLD, 0.35) if on else Color(0.1, 0.08, 0.08))
				draw_rect(r, C_GOLD if on else C_DIM, false, 1.0)
				txt(Vector2(r.position.x, r.position.y + 15), label, 10, C_TEXT if on else C_DIM, HORIZONTAL_ALIGNMENT_CENTER, r.size.x)
		if placed.has(id):
			var b: Array = placed[id]
			txt(Vector2(W - 200, y - 22), T.s("bet_on") % [int(b[1]), int(b[1]) * Store.pay_of(id, str(b[0]))], 10, C_ACCENT, HORIZONTAL_ALIGNMENT_RIGHT, 176)
		y += 30

func _choice_name(id: String, c: String) -> String:
	match id:
		"bet_first": return T.s("cat_" + c)
		"bet_moves": return T.s("n_moves") % int(c)
		"bet_check": return T.s("who_" + c)
	return c

# ---------- 가게 · 주식 ----------
func _store(shop: bool) -> void:
	var rs := game.run
	if shop:
		CheatView.store(self, 50.0, 24.0, 290.0)
	else:
		para(Vector2(24, 60), T.s("store_play"), 11, C_DIM, 290)
	# 주식 시세판 (오른쪽): 지금 값 · 이번 판 값 흐름
	var r := Rect2(336, 52, 280, 200)
	draw_rect(r, Color(0.02, 0.05, 0.03))
	draw_rect(r, C_GOLD, false, 1.5)
	txt(Vector2(r.position.x + 10, r.position.y + 20), T.s("ticker"), 11, C_GOLD)
	var p := Store.stock_price(game.eval_target)
	txt(Vector2(r.position.x + 10, r.position.y + 62), "● %d" % p, 36, Color(0.4, 1.0, 0.5) if p <= 6 else C_RED)
	txt(Vector2(r.position.x + 150, r.position.y + 44), T.s("stock_have") % [rs.stock, Store.stock_cap(rs)], 11, C_TEXT)
	if rs.stock > 0:
		txt(Vector2(r.position.x + 150, r.position.y + 60), T.s("stock_worth") % (rs.stock * Store.stock_price(-1500.0) * Charms.stock_mul(rs)), 10, C_ACCENT)
	var hist: Array = game.eval_hist
	if hist.size() >= 2:
		var gr := Rect2(r.position.x + 10, r.position.y + 80, r.size.x - 20, 100)
		draw_rect(gr, Color(0, 0, 0, 0.4))
		var pts := PackedVector2Array()
		for k in hist.size():
			var v := float(Store.stock_price(hist[k]))
			pts.append(Vector2(gr.position.x + gr.size.x * k / float(hist.size() - 1), gr.end.y - (v - 1.0) / 12.0 * gr.size.y))
		draw_polyline(pts, Color(0.4, 1.0, 0.5), 2.0)
	else:
		para(Vector2(r.position.x + 10, r.position.y + 100), T.s("ticker_hint"), 9, C_DIM, r.size.x - 20, 4)
	# 빚 · 카드
	var y := r.end.y + 20
	if rs.debt > 0:
		txt(Vector2(336, y), T.s("debt_line") % rs.debt + "  " + T.s("debt_each") % mini(rs.debt, int(Store.rule("loan_pay", 12))), 11, C_RED)
		y += 18
	var cards: Array[String] = []
	for id in rs.cards:
		cards.append("%s ×%d" % [Store.name_of(id, T.lang), int(rs.cards[id])])
	if not cards.is_empty():
		para(Vector2(336, y), T.s("cards_have") + " " + " · ".join(cards), 10, CheatView.C_CHEAT, 280, 3)
