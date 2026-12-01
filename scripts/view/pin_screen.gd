class_name PinScreen
extends Control
## 핀볼판 브라운관 화면 (12-01 사용자 "지금 tv감성이 좋아. 핀볼도 그렇게 만들면 안돼?"):
## 오른쪽 기계 위 세로 브라운관 (SubViewport) 속 2D. TV 와 같은 색 · 글꼴 · 셰이더.
## 위 = 발사 줄 (누르면 공) · 가운데 = 판 8x8 · 아래 = 손 (나온 기물 받침). 그림만, 규칙 · 순서는 pinball_flow.gd.

const W := 420
const H := 580
const SQ := 48.0
const BX := 18.0
const BY := 78.0                 # 판 위 끝 (y = 0). 그 위 = 발사 줄 (y -1.3 ~ 0)
const TRAY_Y := 474.0
const TRAY_DX := 38.0
const TRAY_DY := 46.0

var game: Game
var pfont: Font
var font: Font
var hover := Vector2(-1, -1)     # 화면 픽셀
var drag_node := {}              # 끄는 중인 기물 {"code", "gold", "obst", "hp"} (비면 없음)
var hidden_sq := -1              # 끄는 중이라 판에서 안 그리는 칸
var hidden_tray := -1
var _bump := {}                  # 칸 → 통통 크기
var _pops: Array = []            # [픽셀, 글, 시간]
var _bits: Array = []            # [픽셀, 속도, 시간]

func _ready() -> void:
	size = Vector2(W, H)
	pfont = B3.font_piece()
	font = B3.font_ui()

# ---------- 좌표 ----------
static func px_of(b: Vector2) -> Vector2:
	return Vector2(BX + b.x * SQ, BY + b.y * SQ)

static func board_of(px: Vector2) -> Vector2:
	return Vector2((px.x - BX) / SQ, (px.y - BY) / SQ)

static func tray_px(k: int) -> Vector2:
	return Vector2(BX + 2 + (k % 10) * TRAY_DX + TRAY_DX * 0.5, TRAY_Y + 44 + (k / 10) * 40)

func tray_at(px: Vector2) -> int:
	for k in game.gamble.tray.size():
		if px.distance_to(tray_px(k)) < 18.0:
			return k
	return -1

static func on_shelf(px: Vector2) -> bool:
	return px.y > TRAY_Y - 6 and px.y < H and px.x > 0 and px.x < W

## "레버 더" 단추 (공짜 레버를 다 쓴 뒤 돈 내고 더 당기기) — 발사 줄 오른쪽 위
static func lever_btn() -> Rect2:
	return Rect2(W - 150, 4, 132, 22)

static func on_rail(px: Vector2) -> bool:
	var b := board_of(px)
	return b.y < 0.0 and b.y > -1.3 and b.x > 0 and b.x < 8

# ---------- 연출 ----------
func tick(dt: float, pf: PinballFlow) -> void:
	for h in pf.hit_log:
		var sq := int(h["sq"])
		_bump[sq] = 1.35
		var at := px_of(h["pos"])
		if bool(h["broke"]):
			for b in 7:
				_bits.append([px_of(Pinball.center(sq)), Vector2(randf_range(-160, 160), randf_range(-200, -40)), 0.0])
		if int(h["coins"]) > 0:
			_pops.append([at + Vector2(0, -14), "+%d" % int(h["coins"]), 0.0])
	pf.hit_log.clear()
	for k in _bump.keys():
		_bump[k] = lerpf(float(_bump[k]), 1.0, minf(1.0, dt * 10.0))
	for p in _pops:
		p[2] = float(p[2]) + dt
		p[0] = (p[0] as Vector2) + Vector2(0, -36) * dt
	_pops = _pops.filter(func(x: Array) -> bool: return float(x[2]) < 0.9)
	for b in _bits:
		b[2] = float(b[2]) + dt
		b[1] = (b[1] as Vector2) + Vector2(0, 520) * dt
		b[0] = (b[0] as Vector2) + (b[1] as Vector2) * dt
	_bits = _bits.filter(func(x: Array) -> bool: return float(x[2]) < 0.7)
	queue_redraw()

func _t(p: Vector2, s: String, sz: int, col: Color, w: float = -1, al := HORIZONTAL_ALIGNMENT_LEFT) -> void:
	draw_string(font, p, s, al, w, sz, col)

# ---------- 그리기 ----------
func _draw() -> void:
	draw_rect(Rect2(0, 0, W, H), TvScreen.C_BG)
	if game == null:
		return
	var pf := game.gamble
	var on := game.state == Game.St.GAMBLE and pf.pb != null
	# 발사 줄
	var rail := Rect2(BX, BY - 1.3 * SQ, 8 * SQ, 1.3 * SQ)
	draw_rect(rail, Color(0.06, 0.1, 0.08))
	var ry := px_of(Vector2(0, -0.5)).y
	for k in 16:
		draw_line(Vector2(BX + k * SQ * 0.5 + 4, ry), Vector2(BX + k * SQ * 0.5 + 16, ry), Color(TvScreen.C_ACCENT, 0.55), 2.0)
	# 판
	for i in 64:
		var c := Pinball.center(i)
		var r := Rect2(px_of(c - Vector2(0.5, 0.5)), Vector2(SQ, SQ))
		var light := (i % 8 + i / 8) % 2 == 1
		draw_rect(r, TvScreen.C_LIGHT if light else TvScreen.C_DARK)
	draw_rect(Rect2(BX, BY, 8 * SQ, 8 * SQ), TvScreen.C_DIM, false, 2.0)
	draw_line(Vector2(BX - 4, BY - 1.3 * SQ), Vector2(BX - 4, BY + 8 * SQ), Color(0.8, 0.8, 0.78), 3.0)
	draw_line(Vector2(BX + 8 * SQ + 4, BY - 1.3 * SQ), Vector2(BX + 8 * SQ + 4, BY + 8 * SQ), Color(0.8, 0.8, 0.78), 3.0)
	# 퀸 줄 (여기까지 오면 공 ×2)
	var qy := px_of(Vector2(0, Pinball.num("ball", "promo_y", 7.0))).y
	draw_line(Vector2(BX, qy), Vector2(BX + 8 * SQ, qy), Color(TvScreen.C_ACCENT, 0.7), 2.0)
	_t(Vector2(BX + 8 * SQ - 70, qy - 3), "♛ ×2", 10, TvScreen.C_ACCENT, 66, HORIZONTAL_ALIGNMENT_RIGHT)
	# 손 받침
	draw_rect(Rect2(BX, TRAY_Y - 6, 8 * SQ, H - TRAY_Y), Color(0.02, 0.04, 0.03))
	draw_line(Vector2(BX, TRAY_Y - 6), Vector2(BX + 8 * SQ, TRAY_Y - 6), TvScreen.C_DIM, 1.0)
	if not on:
		_t(Vector2(0, BY + 4 * SQ), "777", 40, Color(TvScreen.C_ACCENT, 0.5), W, HORIZONTAL_ALIGNMENT_CENTER)
		return
	# 구멍
	for i in pf.pb.holes:
		var c := px_of(Pinball.center(i))
		draw_circle(c, SQ * 0.3, Color(0.01, 0.01, 0.01))
		draw_arc(c, SQ * 0.33, 0, TAU, 24, TvScreen.C_RED, 2.0)
	# 손 기물이 저절로 갈 자리 (순서 번호, 첫 자리는 밝게)
	if not pf.started and not pf.tray.is_empty():
		var pl := pf.plan()
		for j in pl.size():
			var cc := px_of(Pinball.center(pl[j]))
			var a := 0.9 if j == 0 else 0.35
			draw_arc(cc, SQ * 0.36, 0, TAU, 24, Color(TvScreen.C_TUT, a), 2.0)
			_t(cc + Vector2(-20, 6), str(j + 1), 16 if j == 0 else 12, Color(TvScreen.C_TUT, a), 40, HORIZONTAL_ALIGNMENT_CENTER)
	# 레버 더 (돈)
	if pf.can_pull() and pf.free_left <= 0:
		var lb := lever_btn()
		var hot := lb.has_point(hover)
		draw_rect(lb, Color(TvScreen.C_ACCENT, 0.3 if hot else 0.12))
		draw_rect(lb, TvScreen.C_ACCENT, false, 1.0)
		_t(lb.position + Vector2(0, 16), T.s("pin_more_lever") % pf.lever_price(), 12, TvScreen.C_ACCENT, lb.size.x, HORIZONTAL_ALIGNMENT_CENTER)
	# 고른 칸 · 놓을 칸
	if pf.sel_sq >= 0:
		draw_rect(Rect2(px_of(Pinball.center(pf.sel_sq) - Vector2(0.5, 0.5)), Vector2(SQ, SQ)), Color(1.0, 0.9, 0.4, 0.4))
	if pf.sel_tray >= 0 or pf.sel_sq >= 0 or not drag_node.is_empty():
		var hb := board_of(hover)
		var hv := Pinball.sq_at(hb)
		if hv >= 0 and pf.pb.can_place(hv):
			draw_rect(Rect2(px_of(Pinball.center(hv) - Vector2(0.5, 0.5)), Vector2(SQ, SQ)).grow(-2), TvScreen.C_TUT, false, 2.0)
	# 기물 (둥근 범퍼)
	for i in pf.shown:
		if i == hidden_sq:
			continue
		_token(px_of(Pinball.center(i)), pf.shown[i], float(_bump.get(i, 1.0)), i == pf.sel_sq)
	# 공 · 꼬리 (여러 개 함께)
	if pf.spinning():
		var got := 0
		for b in pf.balls:
			var bt := float(b["t"])
			for k in 8:
				var tt := bt - 0.035 * (k + 1)
				if tt > 0.0:
					draw_circle(px_of(_pos_at(b, tt)), SQ * 0.15 * (1.0 - k * 0.1), Color(1.0, 0.8, 0.4, 0.5 - k * 0.055))
			var bp := px_of(_pos_at(b, bt))
			draw_circle(bp, SQ * 0.19, Color(0.97, 0.97, 1.0))
			draw_circle(bp + Vector2(-2.5, -2.5), SQ * 0.06, Color(1, 1, 1))
			var hs: Array = b["res"]["hits"]
			for j in mini(int(b["paid"]), hs.size()):
				got += int(hs[j]["coins"])
		if got > 0:
			_t(Vector2(BX, BY - 1.3 * SQ + 18), "+%d" % got, 16, TvScreen.C_ACCENT, 8 * SQ - 6, HORIZONTAL_ALIGNMENT_RIGHT)
	if pf.can_drop() and pf.tray.is_empty() and on_rail(hover):
		draw_circle(px_of(Vector2(board_of(hover).x, -0.5)), SQ * 0.19, Color(1, 1, 1, 0.35))
	# 깨진 조각 · 번 돈
	for b in _bits:
		var a := 1.0 - float(b[2]) / 0.7
		draw_rect(Rect2((b[0] as Vector2) - Vector2(3, 3), Vector2(6, 6)), Color(0.93, 0.88, 0.76, a))
	for p in _pops:
		var a := 1.0 - float(p[2]) / 0.9
		_t((p[0] as Vector2) - Vector2(30, 0), str(p[1]), 15, Color(TvScreen.C_ACCENT, a), 60, HORIZONTAL_ALIGNMENT_CENTER)
	# 손 기물 (누를 때마다 1번 자리부터)
	if not pf.tray.is_empty():
		_t(Vector2(0, TRAY_Y + 16), T.s("pin_auto_hint"), 12, TvScreen.C_TUT, W, HORIZONTAL_ALIGNMENT_CENTER)
	elif not pf.started:
		_t(Vector2(0, TRAY_Y + 30), T.s("m_hint_pull") if pf.pulls == 0 else T.s("m_hint_drop"), 13, TvScreen.C_TUT, W, HORIZONTAL_ALIGNMENT_CENTER)
	elif not pf.done():
		_t(Vector2(0, TRAY_Y + 30), T.s("pin_more_ball"), 12, TvScreen.C_ACCENT, W, HORIZONTAL_ALIGNMENT_CENTER)
	for k in pf.tray.size():
		if k == hidden_tray:
			continue
		var t: Dictionary = pf.tray[k]
		_token(tray_px(k), {"code": t["code"], "gold": t["gold"], "obst": false, "hp": Pinball.new().hp_of(str(t["code"]))}, 0.8, k == pf.sel_tray)
	if not drag_node.is_empty():
		_token(hover, drag_node, 1.1, true)

## 둥근 범퍼 하나: 상아 = 내 기물 · 황금 = 돈 ×2 · 회색 = 잡혀 간 기물 (막기만) · 오른쪽 아래 숫자 = 남은 버팀
func _token(c: Vector2, pc: Dictionary, k: float, sel: bool) -> void:
	var obst := bool(pc["obst"])
	var gold := bool(pc["gold"])
	var r := SQ * 0.36 * k
	if sel:
		draw_circle(c, r + 4, Color(TvScreen.C_TUT, 0.8))
	draw_circle(c, r, Color(0.15, 0.1, 0.08))
	var col := Color(0.42, 0.42, 0.42) if obst else (Color(1.0, 0.78, 0.3) if gold else TvScreen.C_WHITE_P)
	draw_circle(c, r - 2, col)
	var code := str(pc["code"])
	var fs := int(30 * k)
	var base := c + Vector2(-SQ * 0.5 * k, fs * 0.36)
	draw_string(pfont, base, Pieces.glyph(code), HORIZONTAL_ALIGNMENT_CENTER, SQ * k, fs, Color(0.12, 0.1, 0.08) if not obst else Color(0.22, 0.22, 0.22))
	if obst:
		return
	if Pieces.badge(code) != "":
		draw_string(pfont, c + Vector2(r * 0.25, -r * 0.45), Pieces.badge(code), HORIZONTAL_ALIGNMENT_LEFT, -1, int(11 * k), Color(0.1, 0.5, 0.45))
	_t(c + Vector2(r * 0.45, r + 2), str(int(pc["hp"])), int(11 * k), TvScreen.C_RED)

static func _pos_at(b: Dictionary, t: float) -> Vector2:
	var path: PackedVector2Array = b["res"]["path"]
	var f := t * 60.0
	var k := clampi(int(f), 0, path.size() - 1)
	return path[k].lerp(path[mini(k + 1, path.size() - 1)], f - int(f))
