class_name Room
extends Control
## 어두운 방 + 책상 위 낡은 브라운관 TV. TV 화면 = SubViewport (TvScreen) 를 CRT 셰이더로 보여 줌.
## 크기 · 색 숫자는 여기 한 곳 (💡 Claude 첫 값 — 해 보고 고침).

const SCREEN_W := 704.0      # 화면에 보이는 TV 화면 크기 (속 해상도 640×480 의 1.1 배)
const SCREEN_H := 528.0
const BEZEL := Vector2(44, 40)     # 화면 둘레 플라스틱 두께
const SIDE_W := 150.0             # 오른쪽 손잡이 판
const DESK := 0.87                # 책상 윗변 (화면 높이 비율)
const CURVE := 0.025              # 화면 휘어짐 (crt.gdshader 와 입력 좌표가 같이 씀, 11-29 사용자 "너무 왜곡")

var screen_tex: TextureRect
var bg: ColorRect
var crt: ShaderMaterial
var room_mat: ShaderMaterial
var shake := 0.0
var noise := 0.0
var glow := 0.0
var led_t := 0.0
var font: Font
var _shake_off := Vector2.ZERO
var body: Control
var coins := 0                   # 책상 위 동전 더미 (돈)
var note := ""                    # TV 에 붙은 쪽지
var run: RunState                 # 부적 스티커 (TV 오른쪽 벽)
var mouse := Vector2(-1, -1)
var overlay: Control              # TV 화면 위 (부적 설명)
var _tip := -1
var _hit: Array[float] = [0.0, 0.0, 0.0, 0.0, 0.0, 0.0, 0.0, 0.0]   # 부적이 터진 뒤 흔들림 (칸마다)
var _labels: Array[String] = ["", "", "", "", "", "", "", ""]     # 터질 때 스티커 옆에 뜨는 글 ("+3" · "×2")
var pan := 0.0                    # 0 = TV, 1 = 오른쪽 돈 기계 (cabinet.gd)
var pan_to := 0.0
var lever := 0.0                  # 돈 기계 레버를 당긴 정도 (1 → 0)
var can_pan := false              # 화살표를 보일까 (켜기 · 소개 중에는 안 보임)
var money_tex: TextureRect
var game: Game                    # 돈 기계 미션 릴 · 전광판이 읽음
var reel_spin: Array[float] = [0.0, 0.0, 0.0, 0.0, 0.0, 0.0]   # 미션 릴 줄마다 남은 도는 시간
var led_msg := ""                 # 전광판에 번쩍이는 글 (미션 성공 · 실패)
var led_msg_t := 0.0
var led_ok := true
var led_i := 0
var led_n := 0
var drop := 0.0                   # 동전 받이로 동전이 쏟아짐 (1 → 0)

func _ready() -> void:
	font = load("res://assets/fonts/Galmuri11-Bold.ttf")
	set_anchors_and_offsets_preset(PRESET_FULL_RECT)
	mouse_filter = MOUSE_FILTER_IGNORE
	bg = ColorRect.new()
	bg.set_anchors_and_offsets_preset(PRESET_FULL_RECT)
	bg.mouse_filter = MOUSE_FILTER_IGNORE
	room_mat = ShaderMaterial.new()
	room_mat.shader = load("res://shaders/room.gdshader")
	bg.material = room_mat
	add_child(bg)
	body = Control.new()
	body.set_anchors_and_offsets_preset(PRESET_FULL_RECT)
	body.mouse_filter = MOUSE_FILTER_IGNORE
	body.draw.connect(_draw_body)
	add_child(body)

func setup(vp: SubViewport) -> void:
	screen_tex = TextureRect.new()
	screen_tex.texture = vp.get_texture()
	screen_tex.stretch_mode = TextureRect.STRETCH_SCALE
	screen_tex.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	screen_tex.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR
	screen_tex.mouse_filter = MOUSE_FILTER_IGNORE
	crt = ShaderMaterial.new()
	crt.shader = load("res://shaders/crt.gdshader")
	crt.set_shader_parameter("curve", CURVE)
	screen_tex.material = crt
	add_child(screen_tex)
	overlay = Control.new()
	overlay.set_anchors_and_offsets_preset(PRESET_FULL_RECT)
	overlay.mouse_filter = MOUSE_FILTER_IGNORE
	overlay.draw.connect(_draw_tip)
	add_child(overlay)

func tv_rect() -> Rect2:
	var s := size
	var w := SCREEN_W + BEZEL.x * 2 + SIDE_W
	var h := SCREEN_H + BEZEL.y * 2
	var k := minf(1.1, minf(s.x * 0.94 / w, (s.y * DESK - 100.0) / h))
	var tw := w * k
	var th := h * k
	return Rect2((s.x - tw) / 2.0 - pan * Cabinet.pan_x(self), s.y * DESK - th + 6.0 * k, tw, th)

## 돈 기계 화면 (SubViewport MoneyScreen) 을 붙임
func setup_money(vp2: SubViewport) -> void:
	money_tex = TextureRect.new()
	money_tex.texture = vp2.get_texture()
	money_tex.stretch_mode = TextureRect.STRETCH_SCALE
	money_tex.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	money_tex.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR
	money_tex.mouse_filter = MOUSE_FILTER_IGNORE
	var m := ShaderMaterial.new()
	m.shader = load("res://shaders/crt.gdshader")
	m.set_shader_parameter("curve", 0.0)
	m.set_shader_parameter("scan", 0.05)
	money_tex.material = m
	add_child(money_tex)
	move_child(money_tex, screen_tex.get_index() + 1)

func scale_k() -> float:
	return tv_rect().size.x / (SCREEN_W + BEZEL.x * 2 + SIDE_W)

func screen_rect() -> Rect2:
	var t := tv_rect()
	var k := scale_k()
	return Rect2(t.position + BEZEL * k + _shake_off, Vector2(SCREEN_W, SCREEN_H) * k)

## 방 좌표 → TV 화면 속 좌표 (crt.gdshader distort() 와 같은 식)
func screen_to_content(p: Vector2) -> Vector2:
	var r := screen_rect()
	var uv := (p - r.position) / r.size
	var c := uv - Vector2(0.5, 0.5)
	var curve := CURVE
	var r2 := c.dot(c)
	uv = Vector2(0.5, 0.5) + c * (1.0 + curve * r2 * 4.0) / (1.0 + curve)
	return uv * Vector2(TvScreen.W, TvScreen.H)

func _process(dt: float) -> void:
	shake = maxf(0.0, shake - dt * 30.0)
	noise = maxf(0.0, noise - dt * 1.6)
	glow = maxf(0.0, glow - dt * 0.9)
	led_t += dt
	for i in _hit.size():
		_hit[i] = maxf(0.0, _hit[i] - dt * 1.5)
	_shake_off = Vector2(randf_range(-1, 1), randf_range(-1, 1)) * shake
	pan = move_toward(pan, pan_to, dt * 2.6)
	pan = lerpf(pan, pan_to, minf(1.0, dt * 6.0))
	lever = maxf(0.0, lever - dt * 2.0)
	led_msg_t = maxf(0.0, led_msg_t - dt)
	drop = maxf(0.0, drop - dt * 1.5)
	for i in reel_spin.size():
		reel_spin[i] = maxf(0.0, reel_spin[i] - dt)
	if money_tex:
		var mr := Cabinet.screen_rect(self)
		money_tex.position = mr.position
		money_tex.size = mr.size
		money_tex.visible = mr.position.x < size.x
		screen_tex.visible = screen_rect().end.x > 0.0
	if screen_tex:
		var r := screen_rect()
		screen_tex.position = r.position
		screen_tex.size = r.size
		crt.set_shader_parameter("noise_amt", noise * 0.9)
		crt.set_shader_parameter("roll", noise * 0.5)
	var t := tv_rect()
	room_mat.set_shader_parameter("size", size)
	var tvc := t.position + Vector2((t.size.x - SIDE_W * scale_k()) / 2.0, t.size.y / 2.0)
	room_mat.set_shader_parameter("tv_center", tvc.lerp(Cabinet.screen_rect(self).get_center(), pan))
	room_mat.set_shader_parameter("tv_power", 0.85 + glow * 0.9 + noise * 0.4 + 0.05 * sin(led_t * 7.0))
	room_mat.set_shader_parameter("desk_y", DESK)
	body.queue_redraw()
	if overlay:
		overlay.queue_redraw()

func _box(r: Rect2, col: Color, radius: float, border: Color = Color(0, 0, 0, 0), bw: int = 0, shadow: float = 0.0) -> void:
	var sb := StyleBoxFlat.new()
	sb.bg_color = col
	sb.set_corner_radius_all(int(radius))
	if bw > 0:
		sb.border_color = border
		sb.set_border_width_all(bw)
	if shadow > 0.0:
		sb.shadow_color = Color(0, 0, 0, 0.6)
		sb.shadow_size = int(shadow)
		sb.shadow_offset = Vector2(0, shadow * 0.4)
	body.draw_style_box(sb, r)

func _draw_body() -> void:
	var t := tv_rect()
	t.position += _shake_off * 0.4
	var k := scale_k()
	# 그림자 (책상 위)
	body.draw_set_transform(Vector2.ZERO)
	_box(Rect2(t.position.x + 20 * k, t.end.y - 10 * k, t.size.x - 40 * k, 22 * k), Color(0, 0, 0, 0.55), 30 * k)
	# 안테나
	var top := Vector2(t.position.x + (t.size.x - SIDE_W * k) * 0.55, t.position.y + 4 * k)
	body.draw_line(top, top + Vector2(-120, -150) * k, Color(0.25, 0.24, 0.22), 4.0 * k)
	body.draw_line(top, top + Vector2(90, -170) * k, Color(0.25, 0.24, 0.22), 4.0 * k)
	body.draw_circle(top + Vector2(-120, -150) * k, 6 * k, Color(0.35, 0.33, 0.3))
	body.draw_circle(top + Vector2(90, -170) * k, 6 * k, Color(0.35, 0.33, 0.3))
	_box(Rect2(top - Vector2(26, 14) * k, Vector2(52, 18) * k), Color(0.12, 0.11, 0.1), 8 * k)
	# 몸통 (나무 무늬 플라스틱 느낌의 두 겹)
	_box(t, Color(0.20, 0.13, 0.08), 34 * k, Color(0.08, 0.05, 0.03), int(3 * k), 18 * k)
	_box(t.grow(-10 * k), Color(0.27, 0.18, 0.11), 28 * k)
	for i in 14:
		var y := t.position.y + 14 * k + i * (t.size.y - 28 * k) / 14.0
		body.draw_line(Vector2(t.position.x + 16 * k, y), Vector2(t.end.x - 16 * k, y + 3 * k), Color(0.18, 0.11, 0.06, 0.35), 2.0 * k)
	# 화면 둘레 (검은 플라스틱)
	var sr := screen_rect()
	_box(sr.grow(26 * k), Color(0.09, 0.085, 0.08), 40 * k, Color(0.03, 0.03, 0.03), int(2 * k))
	_box(sr.grow(10 * k), Color(0.02, 0.02, 0.02), 30 * k)
	# 오른쪽 손잡이 판
	var side := Rect2(t.end.x - SIDE_W * k - 4 * k, t.position.y + 26 * k, SIDE_W * k - 22 * k, t.size.y - 52 * k)
	_box(side, Color(0.13, 0.12, 0.11), 14 * k, Color(0.05, 0.05, 0.05), int(2 * k))
	var cx := side.get_center().x
	for j in 2:
		var kc := Vector2(cx, side.position.y + (70 + j * 110) * k)
		body.draw_circle(kc, 38 * k, Color(0.05, 0.05, 0.05))
		body.draw_circle(kc, 33 * k, Color(0.22, 0.21, 0.2))
		body.draw_circle(kc, 25 * k, Color(0.30, 0.28, 0.26))
		var ang := -0.8 + j * 1.9 + sin(led_t * 0.3 + j) * 0.05
		body.draw_line(kc, kc + Vector2(cos(ang), sin(ang)) * 24 * k, Color(0.85, 0.8, 0.7), 3.0 * k)
		body.draw_string(font, kc + Vector2(-40, 54) * k, ["CH", "VOL"][j], HORIZONTAL_ALIGNMENT_CENTER, 80 * k, int(11 * maxf(1.0, k)), Color(0.6, 0.55, 0.45))
	# 스피커 구멍
	for row in 6:
		for col in 5:
			body.draw_circle(Vector2(side.position.x + (26 + col * 18) * k, side.position.y + (300 + row * 16) * k), 3.2 * k, Color(0.04, 0.04, 0.04))
	# 상표 · 불빛
	body.draw_string(font, Vector2(side.position.x, side.end.y - 34 * k), "STATIC", HORIZONTAL_ALIGNMENT_CENTER, side.size.x, int(22 * maxf(0.6, k)), Color(0.75, 0.68, 0.5))
	var led_on := fmod(led_t, 2.0) < 1.6 or noise > 0.2
	body.draw_circle(Vector2(cx, side.end.y - 14 * k), 5 * k, Color(1.0, 0.2, 0.15) if led_on else Color(0.3, 0.05, 0.05))
	if led_on:
		body.draw_circle(Vector2(cx, side.end.y - 14 * k), 11 * k, Color(1.0, 0.2, 0.15, 0.18))
	# 다리
	for fx in [0.16, 0.78]:
		_box(Rect2(t.position.x + t.size.x * fx, t.end.y - 4 * k, 60 * k, 14 * k), Color(0.07, 0.06, 0.05), 4 * k)
	# 책상 위 동전 더미 (돈만큼, 최대 60개)
	var n := mini(coins, 60)
	for c in n:
		var pile := c % 3
		var h := c / 3
		var base := Vector2(t.position.x - 120 * k + pile * 34 * k, t.end.y + 4 * k - h * 6 * k)
		if base.x < 10:
			base.x += t.size.x + 200 * k
		body.draw_set_transform(base, 0.0, Vector2(1.0, 0.38))
		body.draw_circle(Vector2.ZERO, 16 * k, Color(0.45, 0.32, 0.08))
		body.draw_circle(Vector2(0, -6), 16 * k, Color(0.95, 0.72, 0.25))
		body.draw_circle(Vector2(0, -6), 11 * k, Color(0.85, 0.6, 0.18))
		body.draw_set_transform(Vector2.ZERO)
	# 쪽지 (TV 왼쪽 위에 붙은 노란 종이)
	if note != "":
		var np := t.position + Vector2(-40, 30) * k
		body.draw_set_transform(np, -0.12)
		body.draw_rect(Rect2(Vector2(4, 6) * k, Vector2(120, 84) * k), Color(0, 0, 0, 0.35))
		body.draw_rect(Rect2(Vector2.ZERO, Vector2(120, 84) * k), Color(0.93, 0.85, 0.45))
		body.draw_rect(Rect2(Vector2(40, -6) * k, Vector2(40, 14) * k), Color(0.85, 0.85, 0.8, 0.6))
		var ln := 0
		for part in note.split("\n"):
			body.draw_string(font, Vector2(8, 26 + ln * 18) * k, part, HORIZONTAL_ALIGNMENT_LEFT, 110 * k, int(11 * maxf(1.0, k)), Color(0.2, 0.12, 0.1))
			ln += 1
		body.draw_set_transform(Vector2.ZERO)
	Cabinet.draw(self)
	_draw_charms(t, k)
	Cabinet.draw_mini(self)
	if can_pan:
		Cabinet.draw_arrow(self)
	# 화면 유리 반사 (위쪽 엷은 빛)
	var gl := sr.grow(-6 * k)
	body.draw_rect(Rect2(gl.position, Vector2(gl.size.x, gl.size.y * 0.18)), Color(1, 1, 1, 0.025))

## 부적이 터짐 (main.gd 가 부름)
func hit(i: int, label: String = "") -> void:
	if i >= 0 and i < _hit.size():
		_hit[i] = 1.0
		_labels[i] = label

## 부적 칸 i 의 스티커 자리 (TV 오른쪽 벽, 위에서 아래로)
func charm_rect(i: int) -> Rect2:
	var t := tv_rect()
	var k := scale_k()
	if run == null or run.slots <= 5:
		var w := 118.0 * k
		var x := minf(t.end.x + 26.0 * k, size.x - w - 8.0)
		return Rect2(x, t.position.y + (40.0 + i * 92.0) * k, w, 70.0 * k)
	# 칸이 6개 넘으면 두 줄 (11-30 부적 칸 8 까지)
	var w2 := 100.0 * k
	var x2 := minf(t.end.x + 14.0 * k, size.x - 2.0 * w2 - 20.0)
	return Rect2(x2 + (i / 4) * (w2 + 8.0 * k), t.position.y + (40.0 + (i % 4) * 92.0) * k, w2, 70.0 * k)

## 부적 스티커: 갈래 색 종이 + 표시 + 이름. 마우스를 올리면 설명. 터지면 흔들리고 빛남
func _draw_charms(t: Rect2, k: float) -> void:
	if run == null:
		return
	var slots := run.slots
	if run.charms.is_empty() and run.offers.is_empty():
		return
	var tip := -1
	for i in slots:
		var r := charm_rect(i)
		var h := _hit[i] if i < _hit.size() else 0.0
		var ang := (-0.05 if i % 2 == 0 else 0.06) + sin(led_t * 40.0) * 0.06 * h
		var c := r.get_center()
		body.draw_set_transform(c, ang, Vector2.ONE * (1.0 + 0.12 * h))
		var rr := Rect2(-r.size / 2.0, r.size)
		if i >= run.charms.size():
			body.draw_rect(rr, Color(0.6, 0.55, 0.45, 0.25), false, 2.0 * k)
			body.draw_string(font, rr.position + Vector2(0, rr.size.y / 2 + 5 * k), T.s("charm_empty"), HORIZONTAL_ALIGNMENT_CENTER, rr.size.x, int(11 * maxf(1.0, k)), Color(0.6, 0.55, 0.45, 0.4))
		else:
			var id := run.charms[i]
			var col := CharmView.group_color(id)
			if h > 0.0:
				body.draw_rect(rr.grow(8 * k * h), Color(col, 0.35 * h))
			body.draw_rect(Rect2(rr.position + Vector2(4, 5) * k, rr.size), Color(0, 0, 0, 0.4))
			body.draw_rect(rr, col.darkened(0.15))
			body.draw_rect(rr.grow(-4 * k), col, false, 2.0 * k)
			body.draw_string(font, rr.position + Vector2(0, 30 * k), str(Charms.val(id, "mark_en", Charms.val(id, "mark", ""))) if T.lang == 1 else str(Charms.val(id, "mark", "")), HORIZONTAL_ALIGNMENT_CENTER, rr.size.x, int(20 * maxf(0.8, k)), Color(0.12, 0.08, 0.06))
			body.draw_string(font, rr.position + Vector2(0, 54 * k), Charms.name_of(id, T.lang), HORIZONTAL_ALIGNMENT_CENTER, rr.size.x, int(11 * maxf(0.9, k)), Color(0.15, 0.1, 0.08))
			if r.has_point(mouse):
				tip = i
		body.draw_set_transform(Vector2.ZERO)
		if h > 0.0 and i < _labels.size() and _labels[i] != "":
			var lp := Vector2(r.end.x - 6 * k, r.position.y + 6 * k - (1.0 - h) * 26 * k)
			body.draw_string_outline(font, lp, _labels[i], HORIZONTAL_ALIGNMENT_LEFT, -1, int(20 * maxf(0.8, k)), 5, Color(0.05, 0.03, 0.02, h))
			body.draw_string(font, lp, _labels[i], HORIZONTAL_ALIGNMENT_LEFT, -1, int(20 * maxf(0.8, k)), Color(1.0, 0.9, 0.4, h))
	_tip = tip

## 부적 설명 (TV 화면보다 위에 그림)
func _draw_tip() -> void:
	if run == null or _tip < 0 or _tip >= run.charms.size():
		return
	var r := charm_rect(_tip)
	var id := run.charms[_tip]
	var txt := Charms.desc(run, id, _tip, T.lang)
	var w := 240.0
	var box := Rect2(r.position.x - w - 10, r.position.y, w, 56)
	overlay.draw_rect(box, Color(0.04, 0.05, 0.04, 0.95))
	overlay.draw_rect(box, CharmView.group_color(id), false, 2.0)
	overlay.draw_string(font, box.position + Vector2(10, 20), "%s · %s" % [Charms.name_of(id, T.lang), T.s("g_" + Charms.group(id))], HORIZONTAL_ALIGNMENT_LEFT, w - 20, 12, CharmView.group_color(id))
	overlay.draw_multiline_string(font, box.position + Vector2(10, 38), txt, HORIZONTAL_ALIGNMENT_LEFT, w - 20, 11, 2, Color(0.85, 0.9, 0.85))
