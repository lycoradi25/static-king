class_name Cabinet
extends RefCounted
## 방 오른쪽의 돈 기계 (파칭코 · 슬롯머신 같은 몸통). 화면 = SubViewport (MoneyScreen).
## (11-30 사용자 "파칭코 머신같은걸 오른쪽에 둬서 화면 전환이 되게" · "돈 관련은 다른 텝에 만들자")
## 방은 pan (0 = TV, 1 = 돈 기계) 만큼 옆으로 밀림. 숫자 = 💡 Claude 첫 값.

const DISP := Vector2(640, 480)   # 화면 속 해상도 (MoneyScreen)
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
	c.draw_string(r.font, Vector2(top.position.x, top.position.y + 36 * k), T.s("cab_title"), HORIZONTAL_ALIGNMENT_CENTER, top.size.x, int(26 * k), Color(1.0, 0.82, 0.3))
	# 화면 둘레
	var sr := screen_rect(r)
	r._box(sr.grow(12 * k), Color(0.06, 0.05, 0.05), 10 * k, Color(0.85, 0.65, 0.2), int(2 * k))
	# 아래 동전 받이
	var tray := Rect2(b.position.x + 60 * k, b.end.y - 64 * k, b.size.x - 120 * k, 40 * k)
	r._box(tray, Color(0.1, 0.08, 0.06), 10 * k, Color(0.85, 0.65, 0.2), int(2 * k))
	for i in mini(r.coins, 14):
		c.draw_circle(Vector2(tray.position.x + 24 * k + i * 26 * k, tray.end.y - 12 * k), 10 * k, Color(0.95, 0.72, 0.25))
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
