class_name TreeView
extends RefCounted
## 상점 진화 트리: 판 자리에 위 → 아래 나무로 그림 (11-29 사용자 "진화 트리 조금 더 진화트리처럼 보여줘. 아래 -> 이런 식으로").
## 칸 하나 = 기물 상자 (기호 · 이름 · 값). 맨 위 = 지금 기물, 바로 아래 = 지금 살 수 있는 것, 그 아래 = 먼 단계 (흐리게).
## 합체 (큰 괴물) = 빨간 상자 + 아래에 재료 기호. 처음 기물 (폰 → 나이트) 은 접혀 있고 누르면 그 기물부터 다시 그림.
## 한 번 누르기 = 설명, 두 번 누르기 = 사기 (screen.gd 가 "buynode:" 로 바꿈) · 돈이 모자라면 값이 빨강.

const R := Rect2(50, 50, 380, 380)
const BOX := Vector2(70, 50)
const ROW := 70.0

static func draw(s: TvScreen) -> void:
	var g := s.game
	var rs := g.run
	var top := g.tree_top()
	if top == "":
		return
	s.draw_rect(R, Color(0.02, 0.04, 0.03, 0.97))
	s.draw_rect(R, TvScreen.C_DIM, false, 1.0)
	s.txt(R.position + Vector2(10, 16), T.s("tree"), 11, TvScreen.C_ACCENT)
	# 판 클릭을 막는 바탕 (상자 버튼이 먼저 잡힘)
	var nodes: Array = []      # [이름, 깊이, 열 위치, 부모 index, 업그레이드 id]
	_layout(rs, top, 0, -1, "", nodes, [0.0])
	var leaves := 0.0
	for n in nodes:
		leaves = maxf(leaves, n[2] + 1.0)
	var col := minf(76.0, (R.size.x - 10) / maxf(1.0, leaves))
	var x0 := R.position.x + (R.size.x - col * leaves) / 2.0
	var pos: Array[Vector2] = []
	for n in nodes:
		pos.append(Vector2(x0 + n[2] * col + col / 2.0, R.position.y + 28 + n[1] * ROW))
	# 화살표 먼저
	for k in nodes.size():
		var pi: int = nodes[k][3]
		if pi < 0:
			continue
		var a := pos[pi] + Vector2(0, BOX.y)
		var b := pos[k]
		var mid := (a.y + b.y) / 2.0
		var c := TvScreen.C_TEXT if nodes[pi][1] == 0 else TvScreen.C_DIM
		s.draw_polyline(PackedVector2Array([a, Vector2(a.x, mid), Vector2(b.x, mid), b - Vector2(0, 3)]), Color(c, 0.8), 1.5)
		s.draw_colored_polygon(PackedVector2Array([b, b + Vector2(-4, -6), b + Vector2(4, -6)]), Color(c, 0.9))
	var sel := g.tree_node if g.tree_node != "" else top
	var cur: String = rs.army.get(g.shop_sel, "")
	for k in nodes.size():
		_node(s, pos[k], nodes[k], sel, cur, top)
	if g.tree_root != "":
		s.button(Rect2(R.end.x - 150, R.position.y + 4, 70, 16), "◂ " + T.s("back"), "tree_back")
	s.button(Rect2(R.end.x - 74, R.position.y + 4, 70, 16), "✕ " + T.s("board"), "tree_close")
	s._buttons.append([R, "noop"])

## 깊이 우선으로 놓기: 잎마다 한 열. 돌려줌 = 이 기물의 열 위치
static func _layout(rs: RunState, code: String, depth: int, parent: int, id: String, nodes: Array, next_col: Array) -> float:
	var me := nodes.size()
	nodes.append([code, depth, 0.0, parent, id])
	var kids: Array = []
	# 처음 기물 (폰 → 나이트) 은 접음 · 깊이 4 넘으면 멈춤
	if depth == 0 or Pieces.tier(code) > 0:
		if depth < 4:
			kids = rs.children(code)
	if kids.is_empty():
		nodes[me][2] = next_col[0]
		next_col[0] += 1.0
	else:
		var xs: Array[float] = []
		for c in kids:
			xs.append(_layout(rs, c[0], depth + 1, me, c[1], nodes, next_col))
		nodes[me][2] = (xs[0] + xs[xs.size() - 1]) / 2.0
	return nodes[me][2]

static func _node(s: TvScreen, p: Vector2, n: Array, sel: String, cur: String, top: String) -> void:
	var g := s.game
	var rs := g.run
	var code: String = n[0]
	var depth: int = n[1]
	var id: String = n[4]
	var r := Rect2(p - Vector2(BOX.x / 2.0, 0), BOX)
	var fusion := id.begins_with("fuse_")
	var direct := depth == 1 and top == cur
	var can := false
	if direct:
		can = rs.can_buy(id, g.shop_sel) if not fusion else SidePanel._have_mats(rs, id, g.shop_sel) and rs.coins >= rs.price(id)
	var far := depth >= 2 or (depth == 1 and top != cur)
	var bg := Color(0.05, 0.10, 0.08)
	if code == sel:
		bg = Color(0.20, 0.32, 0.24)
	elif r.has_point(s.hover):
		bg = Color(0.10, 0.18, 0.14)
	s.draw_rect(r, bg)
	var edge := TvScreen.C_DIM
	if depth == 0:
		edge = TvScreen.C_ACCENT
	elif fusion:
		edge = TvScreen.C_RED
	elif can:
		edge = TvScreen.C_ACCENT
	elif direct:
		edge = TvScreen.C_TEXT
	s.draw_rect(r, edge, false, 2.0 if (depth == 0 or can) else 1.0)
	var a := 0.55 if far and code != sel else 1.0
	s._piece(r.position + Vector2(BOX.x / 2.0 - 15, -3), code.to_upper(), 0.62)
	if a < 1.0:
		s.draw_rect(r.grow(-1), Color(0.02, 0.04, 0.03, 1.0 - a))
	var nm := Pieces.name_of(code, T.lang)
	var fs := 11
	while fs > 7 and s.ui_font.get_string_size(nm, HORIZONTAL_ALIGNMENT_LEFT, -1, fs).x > BOX.x - 4:
		fs -= 1
	s.txt(Vector2(r.position.x, r.position.y + 37), nm, fs, Color(TvScreen.C_TEXT, a), HORIZONTAL_ALIGNMENT_CENTER, BOX.x)
	var sub := ""
	var sc := Color(TvScreen.C_DIM, a)
	if depth == 0:
		sub = T.s("now") if top == cur else ""
		sc = TvScreen.C_ACCENT
	elif fusion:
		sub = "%s ● %d" % [T.s("fuse_pick"), rs.price(id)]
		sc = Color(TvScreen.C_RED, maxf(a, 0.8))
	elif Pieces.tier(code) == 0 and depth > 0:
		sub = "● %d  ▸" % rs.price(id)
	else:
		sub = "● %d" % rs.price(id)
		if can:
			sc = TvScreen.C_ACCENT
		elif direct:
			sc = TvScreen.C_RED   # 돈이 모자람
	s.txt(Vector2(r.position.x, r.position.y + 48), sub, 9, sc, HORIZONTAL_ALIGNMENT_CENTER, BOX.x)
	# 합체: 아래에 재료 기호 "+♟+♟"
	if fusion:
		var mats := rs.mats(id)
		var w := mats.size() * 20.0
		var mx := p.x - w / 2.0
		for m in mats:
			var have := rs.count_of(m, g.shop_sel if top == cur else -1) > 0
			s.txt(Vector2(mx, r.end.y + 13), "+", 11, TvScreen.C_RED)
			s.draw_string(s.piece_font, Vector2(mx + 6, r.end.y + 15), Pieces.glyph(m), HORIZONTAL_ALIGNMENT_LEFT, -1, 14, TvScreen.C_WHITE_P if have else TvScreen.C_DIM)
			mx += 20.0
	s._buttons.append([r, "node:" + code])
