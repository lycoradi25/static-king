class_name Cabinet
extends RefCounted
## 방 오른쪽의 돈 기계 (파칭코 · 슬롯머신 같은 몸통). 화면 = SubViewport (MoneyScreen).
## (11-30 사용자 "파칭코 머신같은걸 오른쪽에 둬서 화면 전환이 되게" · "돈 관련은 다른 텝에 만들자")
## 방은 pan (0 = TV, 1 = 돈 기계) 만큼 옆으로 밀림. 숫자 = 💡 Claude 첫 값.
## 3층 (11-30 사용자 "기계 하나 3층"): 위 전광판 (미션 수당) · 가운데 큰 화면 (미션 · 부적 · 가게) · 아래 미션 릴 + 동전 받이.

const DISP := Vector2(640, 360)   # 화면 속 해상도 (MoneyScreen)
const SPIN := 1.3                 # 미션 릴이 도는 시간 (칸마다 조금씩 늦게 멈춤)
const SPIN_W := 74.0              # 줄 끝 "다시" 단추 폭
const DISP_K := 0.9               # 화면에 보이는 크기 배수 (720p 기준)

static func mk(r: Room) -> float:
	return r.size.y / 720.0

## 방이 옆으로 밀리는 거리
static func pan_x(r: Room) -> float:
	return r.size.x * 0.8

## 기계 몸통 (화면 · 손잡이 빼고)
static func body_rect(r: Room) -> Rect2:
	var k := mk(r)
	var w := DISP.x * DISP_K * k + 80.0 * k
	var h := r.size.y * Room.DESK - 24.0 * k
	var cx := r.size.x / 2.0 - 30.0 * k + (1.0 - r.pan) * pan_x(r)
	return Rect2(cx - w / 2.0, 20.0 * k, w, h - 20.0 * k + 6.0 * k)

static func screen_rect(r: Room) -> Rect2:
	var b := body_rect(r)
	var k := mk(r)
	var s := DISP * DISP_K * k
	return Rect2(Vector2(b.position.x + (b.size.x - s.x) / 2.0, b.position.y + 74.0 * k) + r._shake_off * 0.5, s)

## 레버 (누르면 부적 다시 뽑기)
static func lever_rect(r: Room) -> Rect2:
	var b := body_rect(r)
	var k := mk(r)
	return Rect2(b.end.x + 4.0 * k, b.position.y + 120.0 * k - r.lever * 90.0 * k, 56.0 * k, 56.0 * k)

## 미션 릴 (아래층): 줄 l 의 칸 c (0 ~ 3), c = 4 = "다시" 단추
static func reel_rect(r: Room, l: int, c: int, n: int) -> Rect2:
	var k := mk(r)
	var sr := screen_rect(r)
	var top := sr.end.y + 20.0 * k
	var tray := body_rect(r).end.y - 66.0 * k
	var h := (tray - top) / float(maxi(1, n))
	var x0 := sr.position.x - 8.0 * k
	var wd := sr.size.x + 16.0 * k - SPIN_W * k
	if c >= 4:
		return Rect2(x0 + wd + 4.0 * k, top + l * h + 2.0 * k, SPIN_W * k - 4.0 * k, h - 4.0 * k)
	var cw := wd / 4.0
	return Rect2(x0 + c * cw, top + l * h + 2.0 * k, cw - 4.0 * k, h - 4.0 * k)

## 방 좌표 → 누른 미션 버튼 ("" = 없음)
static func reel_hit(r: Room, p: Vector2) -> String:
	if r.game == null:
		return ""
	var n := r.game.mission.lines.size()
	for l in n:
		for c in 5:
			if reel_rect(r, l, c, n).has_point(p):
				return ("mspin:%d" % l) if c == 4 else ("mhold:%d:%d" % [l, c])
	return ""

static func to_content(r: Room, p: Vector2) -> Vector2:
	var s := screen_rect(r)
	return (p - s.position) / s.size * DISP

## 화면 넘기는 화살표 (TV 쪽 = 오른쪽 아래 "돈 기계 ▶", 기계 쪽 = 왼쪽 아래 "◀ TV")
static func arrow_rect(r: Room) -> Rect2:
	var k := mk(r)
	var w := 150.0 * k
	if r.pan < 0.5:
		return Rect2(r.size.x - w - 16.0 * k, r.size.y - 60.0 * k, w, 40.0 * k)
	return Rect2(16.0 * k, r.size.y - 60.0 * k, w, 40.0 * k)

static func draw(r: Room) -> void:
	var b := body_rect(r)
	if b.position.x > r.size.x:
		return
	var k := mk(r)
	var c := r.body
	# 그림자 · 몸통 (빨강 + 금 테)
	r._box(Rect2(b.position.x + 16 * k, b.end.y - 8 * k, b.size.x - 32 * k, 20 * k), Color(0, 0, 0, 0.5), 24 * k)
	r._box(b, Color(0.45, 0.07, 0.08), 26 * k, Color(0.85, 0.65, 0.2), int(4 * k), 16 * k)
	r._box(b.grow(-12 * k), Color(0.32, 0.04, 0.06), 20 * k)
	# 위 간판: 전구 + 이름
	var top := Rect2(b.position.x + 24 * k, b.position.y + 12 * k, b.size.x - 48 * k, 50 * k)
	r._box(top, Color(0.08, 0.02, 0.03), 12 * k, Color(0.9, 0.7, 0.25), int(2 * k))
	var n := 18
	for i in n:
		var on := int(r.led_t * 6.0 + i) % 3 == 0
		var bx := top.position.x + 10 * k + i * (top.size.x - 20 * k) / float(n - 1)
		c.draw_circle(Vector2(bx, top.position.y - 1 * k), 4 * k, Color(1.0, 0.85, 0.3) if on else Color(0.4, 0.3, 0.1))
		c.draw_circle(Vector2(bx, top.end.y + 1 * k), 4 * k, Color(1.0, 0.85, 0.3) if not on else Color(0.4, 0.3, 0.1))
	_led(r, top, k)
	# 화면 둘레
	var sr := screen_rect(r)
	r._box(sr.grow(12 * k), Color(0.06, 0.05, 0.05), 10 * k, Color(0.85, 0.65, 0.2), int(2 * k))
	_reels(r, k)
	# 아래 동전 받이
	var tray := Rect2(b.position.x + 60 * k, b.end.y - 56 * k, b.size.x - 120 * k, 36 * k)
	r._box(tray, Color(0.1, 0.08, 0.06), 10 * k, Color(0.85, 0.65, 0.2), int(2 * k))
	for i in mini(r.coins, 14):
		c.draw_circle(Vector2(tray.position.x + 24 * k + i * 26 * k, tray.end.y - 12 * k - (r.drop * 40.0 * k * float((i * 7) % 5) / 5.0)), 10 * k, Color(0.95, 0.72, 0.25))
	# 레버 (기둥 + 빨간 공). r.lever = 당긴 정도 (0 ~ 1)
	var lr := lever_rect(r)
	var base := Vector2(b.end.x + 6 * k, b.position.y + 300 * k)
	r._box(Rect2(base - Vector2(4, 30) * k, Vector2(26, 60) * k), Color(0.6, 0.6, 0.62), 6 * k)
	c.draw_line(base + Vector2(14, 0) * k, lr.get_center(), Color(0.75, 0.75, 0.78), 8.0 * k)
	c.draw_circle(lr.get_center(), 22 * k, Color(0.85, 0.1, 0.1))
	c.draw_circle(lr.get_center() - Vector2(6, 6) * k, 7 * k, Color(1, 0.6, 0.6, 0.7))
	if lr.has_point(r.mouse):
		c.draw_arc(lr.get_center(), 27 * k, 0, TAU, 24, Color(1, 0.9, 0.4), 2.0 * k)

## 화면 넘기는 화살표 (방 위에 그림)
static func draw_arrow(r: Room) -> void:
	var a := arrow_rect(r)
	var hot := a.has_point(r.mouse)
	r._box(a, Color(0.12, 0.1, 0.08, 0.9) if not hot else Color(0.3, 0.22, 0.1, 0.95), 10 * mk(r), Color(0.9, 0.7, 0.25), int(2 * mk(r)))
	var t := T.s("to_money") if r.pan < 0.5 else T.s("to_tv")
	r.body.draw_string(r.font, Vector2(a.position.x, a.position.y + a.size.y / 2 + 7 * mk(r)), t, HORIZONTAL_ALIGNMENT_CENTER, a.size.x, int(16 * mk(r)), Color(1.0, 0.85, 0.4))

## 위 전광판: 평소 = 이름, 판 중 = 미션 수, 성공 · 실패 = 번쩍이는 글
static func _led(r: Room, top: Rect2, k: float) -> void:
	var c := r.body
	var g := r.game
	var t := T.s("cab_title")
	var col := Color(1.0, 0.82, 0.3)
	var size := 26
	if r.led_msg_t > 0.0:
		t = r.led_msg
		var on := int(r.led_msg_t * 8.0) % 2 == 0
		col = (Color(1.0, 0.95, 0.5) if on else Color(1.0, 0.5, 0.2)) if r.led_ok else Color(1.0, 0.3, 0.3)
		size = 22
	elif g != null and not g.mission.lines.is_empty() and g.state in [Game.St.INTRO, Game.St.PLAY, Game.St.THINK, Game.St.RESULT]:
		var v := g.mission.counts()
		t = T.s("m_led") % [v.x, v.y, v.z, g.mission.total]
		col = Color(1.0, 0.6, 0.2)
		size = 18
	c.draw_string(r.font, Vector2(top.position.x, top.position.y + 25 * k + size * 0.4 * k), t, HORIZONTAL_ALIGNMENT_CENTER, top.size.x, int(size * k), col)

## 아래 미션 릴: 줄마다 4칸 (때 · 누가 · 어디 · 보너스) + 다시 단추. 홀드 = 금 테
static func _reels(r: Room, k: float) -> void:
	var g := r.game
	if g == null:
		return
	var c := r.body
	var lines: Array = g.mission.lines
	var n := maxi(3, lines.size())
	var tune := g.mission.can_tune()
	for l in n:
		var words: Array[String] = []
		var l2: Dictionary = {}
		if l < lines.size():
			l2 = lines[l]
			words = Missions.reel_words(l2, T.lang)
		var spin := r.reel_spin[l] if l < r.reel_spin.size() else 0.0
		for cc in 4:
			var rr := reel_rect(r, l, cc, n)
			var held: bool = not l2.is_empty() and (l2["hold"] as Array)[cc]
			var bg := Color(0.96, 0.93, 0.85)
			var st := str(l2.get("st", ""))
			if st == "ok":
				bg = Color(0.75, 1.0, 0.7)
			elif st == "fail":
				bg = Color(0.6, 0.55, 0.55)
			r._box(rr, bg, 6 * k, Color(1.0, 0.85, 0.3) if held else Color(0.25, 0.1, 0.05), int((3 if held else 2) * k))
			# 위아래 그늘 (릴이 둥근 느낌)
			c.draw_rect(Rect2(rr.position, Vector2(rr.size.x, rr.size.y * 0.18)), Color(0, 0, 0, 0.12))
			c.draw_rect(Rect2(rr.position.x, rr.end.y - rr.size.y * 0.18, rr.size.x, rr.size.y * 0.18), Color(0, 0, 0, 0.12))
			var word := ""
			var tc := Color(0.15, 0.06, 0.04)
			var stopped := spin <= 0.0 or (SPIN - spin) >= 0.35 + 0.22 * cc or held
			if words.is_empty():
				word = "?" if spin > 0.0 else "—"
				tc = Color(0.4, 0.35, 0.3)
			elif not stopped:
				var pool := Missions.pool(cc, T.lang)
				word = pool[int(r.led_t * 22.0 + cc * 5 + l * 3) % pool.size()]
				tc = Color(0.4, 0.3, 0.25)
			else:
				word = words[cc]
				if cc == 3:
					tc = Color(0.75, 0.1, 0.1) if str(l2["b"]) == "b_curse" else (Color(0.85, 0.45, 0.0) if str(l2["b"]) != "b_none" else tc)
			var fs := int(clampf(rr.size.y * 0.42, 9.0, 15.0 * k))
			c.draw_string(r.font, Vector2(rr.position.x, rr.position.y + rr.size.y / 2.0 + fs * 0.38), word, HORIZONTAL_ALIGNMENT_CENTER, rr.size.x, fs, tc)
			if held:
				c.draw_string(r.font, rr.position + Vector2(4, 11) * k, T.s("m_hold"), HORIZONTAL_ALIGNMENT_LEFT, -1, int(8 * k), Color(0.8, 0.5, 0.0))
		# 줄 끝: 다시 단추 (첫 수 전) · 결과 표시
		var sb := reel_rect(r, l, 4, n)
		if l2.is_empty():
			continue
		var st2 := str(l2["st"])
		if tune:
			var hot := sb.has_point(r.mouse)
			r._box(sb, Color(0.85, 0.15, 0.1) if not hot else Color(1.0, 0.3, 0.2), 8 * k, Color(1.0, 0.85, 0.3), int(2 * k))
			var lb := T.s("m_spin_free") if g.mission.free_spin else T.s("m_spin") % g.mission.spin_price()
			c.draw_string(r.font, Vector2(sb.position.x, sb.get_center().y + 4 * k), lb, HORIZONTAL_ALIGNMENT_CENTER, sb.size.x, int(10 * k), Color(1, 0.95, 0.8))
		else:
			var mark := T.s("m_ok") if st2 == "ok" else (T.s("m_fail") if st2 == "fail" else "● %d" % Missions.pay(g.run, l2, false))
			var mc := Color(0.5, 1.0, 0.5) if st2 == "ok" else (Color(1.0, 0.4, 0.4) if st2 == "fail" else Color(1.0, 0.82, 0.3))
			c.draw_string(r.font, Vector2(sb.position.x, sb.get_center().y + 5 * k), mark, HORIZONTAL_ALIGNMENT_CENTER, sb.size.x, int(14 * k), mc)

## TV 쪽에서 보이는 작은 전광판 (넘기지 않아도 미션이 보임)
static func draw_mini(r: Room) -> void:
	var g := r.game
	if g == null or r.pan > 0.5 or g.mission.lines.is_empty() or not g.state in [Game.St.INTRO, Game.St.PLAY, Game.St.THINK, Game.St.RESULT]:
		return
	var k := mk(r)
	var a := 1.0 - r.pan * 2.0
	var box := Rect2(r.size.x - 236 * k, r.size.y - 196 * k, 220 * k, 128 * k)
	r._box(box, Color(0.08, 0.02, 0.03, 0.92 * a), 10 * k, Color(0.9, 0.7, 0.25, a), int(2 * k))
	var c := r.body
	var head := T.s("m_led_hit") % [r.led_i + 1, r.led_n] if r.led_msg_t > 0.0 and r.led_ok else T.s("mtab_mission")
	c.draw_string(r.font, box.position + Vector2(10, 18) * k, head, HORIZONTAL_ALIGNMENT_LEFT, box.size.x - 20 * k, int(12 * k), Color(1.0, 0.82, 0.3, a))
	var lines: Array = g.mission.lines
	var spinning := r.reel_spin.size() > 0 and r.reel_spin[0] > 0.0
	for i in lines.size():
		var l: Dictionary = lines[i]
		var y := box.position.y + (36 + i * (88.0 / lines.size())) * k
		var st := str(l["st"])
		var mark := "O" if st == "ok" else ("X" if st == "fail" else "·")
		var col := Color(0.5, 1.0, 0.5, a) if st == "ok" else (Color(1.0, 0.45, 0.45, a) if st == "fail" else Color(1.0, 0.9, 0.75, a))
		var t := T.s("m_spinning") if spinning else Missions.text(l, T.lang)
		c.draw_string(r.font, Vector2(box.position.x + 10 * k, y + 6 * k), mark, HORIZONTAL_ALIGNMENT_LEFT, -1, int(11 * k), col)
		c.draw_string(r.font, Vector2(box.position.x + 24 * k, y + 6 * k), t, HORIZONTAL_ALIGNMENT_LEFT, box.size.x - 80 * k, int(9 * k), col)
		if not spinning:
			c.draw_string(r.font, Vector2(box.end.x - 56 * k, y + 6 * k), "● %d" % Missions.pay(g.run, l, false), HORIZONTAL_ALIGNMENT_RIGHT, 46 * k, int(10 * k), Color(1.0, 0.82, 0.3, a))
