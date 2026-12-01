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
	s.txt(Vector2(X, y), "%s %d" % [T.s("moves_left"), g.moves_used], 11, TvScreen.C_DIM)
	y += 16
	# 내일 아침 (12-01 사용자 "체스 게임에서 레버 횟수나 공 횟수가 오르거나 하는거야? … 잘 보이게") · 주간 미션
	y = morning_box(s, y)
	y = bet_box(s, y)
	var room := (CheatView.BAR_Y - 32.0 if g.cheat.open() else 360.0) - y
	if g.inspect >= 0 and g.board.sq[g.inspect] != "":
		info(s, Vector2(X, y), g.board.sq[g.inspect], g.board.meta.get(g.inspect, {}), room)
	elif room > 30:
		s.para(Vector2(X, y + 14), T.s("inspect_hint"), 11, TvScreen.C_DIM, WD)
	CheatView.bar(s)
	if g.state == Game.St.PLAY:
		if not g.bonus.is_empty():
			s.button(Rect2(X, 374, 90, 22), T.s("skip_bonus"), "skip")
		elif g.selected >= 0 and Monsters.can_press(g.board, g.selected):
			s.button(Rect2(X, 374, 120, 22), T.s("power_" + g.board.sq[g.selected].to_lower()), "power")
		var armed := g.resign_t >= 0.0 and g.state_t - g.resign_t < 3.0
		s.button(Rect2(X, 402, 110 if armed else 90, 22), T.s("resign_sure") if armed else T.s("resign"), "resign")
	if g.engine_note != "":
		s.txt(Vector2(X, 368), g.engine_note, 11, TvScreen.C_RED, HORIZONTAL_ALIGNMENT_LEFT, 180)

## 내일 아침 칸: 버틴 수 → 레버 +1 (20 · 40수) · 잡은 기계 기물 (폰 빼고) → 공 +1. 돌려줌 = 아래 y
static func morning_box(s: TvScreen, y: float) -> float:
	var g := s.game
	s.txt(Vector2(X, y + 12), T.s("morning_title"), 12, TvScreen.C_ACCENT)
	y += 16
	var mv := g.moves_used
	var cut := Charms.total(g.run, "survivor")
	var got := 0
	var next := -1
	for m in Pinball.num_s("day", "survive", "20,40").split(","):
		var need := int(m) - cut
		if mv >= need:
			got += 1
		elif next < 0:
			next = need
	var line := T.s("morning_lever") % got
	if next > 0:
		line += "  " + T.s("morning_next") % (next - mv)
	s.txt(Vector2(X, y + 11), line, 11, TvScreen.C_TEXT if got == 0 else Color(0.5, 1.0, 0.5))
	y += 14
	var tm := int(Pinball.num("day", "trophy_max", 5))
	s.txt(Vector2(X, y + 11), T.s("morning_ball") % [mini(g.trophies, tm), tm], 11, TvScreen.C_TEXT if g.trophies == 0 else Color(0.5, 1.0, 0.5))
	return y + 20

## 주간 미션 칸 (14차): 5줄 (빨강 = 필수) · 지금까지 / 필요. 돌려줌 = 아래 y
static func bet_box(s: TvScreen, y: float) -> float:
	var g := s.game
	var l := g.mission.list()
	if l.is_empty():
		return y
	s.txt(Vector2(X, y + 12), T.s("wk_title") % Tribute.week_of(g.run.games) + "  " + T.s("wk_reward"), 12, CheatView.C_CHEAT)
	y += 16
	for m in l:
		var ok := bool(m["ok"])
		var col := Color(0.5, 1.0, 0.5) if ok else (TvScreen.C_RED if bool(m["red"]) else TvScreen.C_TEXT)
		var right := "✓" if ok else "%d/%d" % [int(m["n"]), int(m["need"])]
		s.txt(Vector2(X, y + 11), ("! " if bool(m["red"]) else "· ") + Weekly.text(m, T.lang), 11, col, HORIZONTAL_ALIGNMENT_LEFT, WD - 38)
		s.txt(Vector2(X, y + 11), right, 11, col, HORIZONTAL_ALIGNMENT_RIGHT, WD)
		y += 14
	return y + 6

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
	var sel := g.shop_sel
	if sel < 0 or not rs.army.has(sel):
		# 상점 = 기물 · 부적 · 가게 (13차: 돈 기계 없음, 탭 두 개)
		var h := s.para(Vector2(X, y + 22), T.s("shop_hint"), 10, TvScreen.C_DIM, WD, 3)
		var ty := y + 26 + h
		s.button(Rect2(X, ty, 90, 18), ("> " if g.shop_tab == "charm" else "") + T.s("tab_charm"), "tab_charm", true, 10)
		s.button(Rect2(X + 94, ty, 88, 18), ("> " if g.shop_tab == "store" else "") + T.s("tab_store"), "tab_store", true, 10)
		if rs.free_charm:
			s.txt(Vector2(X, ty + 32), T.s("free_charm"), 10, TvScreen.C_ACCENT)
			ty += 14
		if g.shop_tab == "store":
			CheatView.store(s, ty + 22)
		else:
			CharmView.shop(s, ty + 22)
		_enemy_note(s)
	else:
		TreeView.draw(s)
		_node_side(s, y + 12)
	s.button(Rect2(X, 414, 150, 22), T.s("try_again") + " ▶", "continue")
	if not g.shop.undo.is_empty():
		s.button(Rect2(X + 154, 414, 30, 22), T.s("undo"), "undo")

## 트리에서 누른 기물: 설명 + 살 수 있으면 사기 버튼 / 합체면 재료 (하위 항목) / 멀면 가는 길
static func _node_side(s: TvScreen, y: float) -> void:
	var g := s.game
	var rs := g.run
	var top := g.tree_top()
	var cur: String = rs.army[g.shop_sel]
	var node := g.tree_node if g.tree_node != "" else top
	var fus_id := rs.fusion_of(node)
	var h := info(s, Vector2(X, y), node.to_upper(), {}, 200.0, WD, fus_id == "")
	y += h + 4
	var id := ""
	if top == cur:
		for c in rs.children(cur):
			if c[0] == node:
				id = c[1]
	if node == cur:
		s.txt(Vector2(X, y + 10), T.s("now_hint"), 11, TvScreen.C_DIM)
		y += 16
	elif id != "" and not id.begins_with("fuse_"):
		s.button(Rect2(X, y, 120, 20), "%s ● %d" % [T.s("buy"), rs.price(id)], "up:" + id, rs.can_buy(id, g.shop_sel))
		y += 26
		if rs.checks_at_start(g.shop_sel, node):
			y += s.para(Vector2(X, y + 10), T.s("blocked_start"), 11, TvScreen.C_RED, WD, 2)
	elif fus_id == "":
		var pth := rs.path_to(node)
		s.para(Vector2(X, y + 10), T.s("first") + " " + " → ".join(_names(pth)), 11, TvScreen.C_DIM, WD, 3)
	if fus_id != "":
		_fusion_needs(s, fus_id, y, id != "")

## 합체에 필요한 것 (하위 항목): 중심 + 재료마다 [가진 수 / 필요 수] 와 가는 길
static func _fusion_needs(s: TvScreen, id: String, y: float, can_start: bool) -> void:
	var g := s.game
	var rs := g.run
	s.txt(Vector2(X, y + 10), T.s("needs"), 11, TvScreen.C_RED)
	y += 16
	var core := rs.fuse_core(id)
	var core_ok: bool = rs.army.get(g.shop_sel, "") == core
	s.txt(Vector2(X, y + 10), ("✓ " if core_ok else "○ ") + T.s("core") + " " + Pieces.name_of(core, T.lang), 11, TvScreen.C_TEXT if core_ok else TvScreen.C_DIM)
	y += 14
	y += s.para(Vector2(X + 12, y + 10), " → ".join(_names(rs.path_to(core))), 11, TvScreen.C_DIM, WD - 12, 2) + 2
	var mats := rs.mats(id)
	var seen: Array[String] = []
	for m in mats:
		if m in seen:
			continue
		seen.append(m)
		var need := mats.count(m)
		var have := mini(need, rs.count_of(m, g.shop_sel))
		s.txt(Vector2(X, y + 10), "%s %s %s  %d/%d" % ["✓" if have >= need else "○", T.s("sacrifice"), Pieces.name_of(m, T.lang), have, need], 11, TvScreen.C_TEXT if have >= need else TvScreen.C_DIM)
		y += 14
		y += s.para(Vector2(X + 12, y + 10), " → ".join(_names(rs.path_to(m))), 11, TvScreen.C_DIM, WD - 12, 2) + 2
	if can_start:
		var ok := _have_mats(rs, id, g.shop_sel)
		s.button(Rect2(X, minf(y + 4, 384), 130, 20), "%s ● %d" % [T.s("fuse_pick"), rs.price(id)], "fuse:" + id, ok and rs.coins >= rs.price(id))

## 하드 모드: 기계 강화 예고
static func _enemy_note(s: TvScreen) -> void:
	var rs := s.game.run
	if not rs.hard or rs.enemy_next.is_empty():
		return
	var i: int = rs.enemy_next["sq"]
	var t := T.s("enemy_next") % [int(rs.enemy_next["in"]), Board.sq_name(i), Pieces.name_of(rs.enemy[i], T.lang), Pieces.name_of(rs.item_letter(rs.enemy_next["id"]), T.lang)]
	s.para(Vector2(X, 372), t, 11, TvScreen.C_RED, WD, 3)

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
