class_name Room3D
extends Node3D
## 3D 방 (14차, docs/핀볼_설계.md): 의자에 앉아 몸을 돌림. 앞 = TV (체스) + 오른쪽 기계 (핀볼 · 777), 뒤 = 게시판 · 단말기 · 자판기, 아래 = 책상.
## TV 를 누르면 시선 고정 (TV 가 화면을 채움) → 마우스로 체스. W · A · S · D 하나 누르면 풀림.
## (11-30 사용자 "체스 대국 하는 곳에는 클릭하면 시선 고정되고 마우스 자유롭게 움직이게 하자 … wasd 중 하나 누르면 풀리게")
## 예전 2D 방 (room.gd) 과 같은 이름 (coins · shake · noise · hit · screen_to_content …) 을 써서 main.gd 가 그대로 부름.
## 기계 (핀볼판 · 릴 · 레버 · 손) = machine3d.gd.

const TVK := 1.3                                 # TV 크기 (12-01 사용자 "크기 좀 다 키워봐": 1 → 1.3)
const TV_BASE := Vector3(-0.6, 0.76, -0.7)       # TV 앞 아래 가운데 (책상 위)
const TV_POS := TV_BASE + Vector3(-0.02, 0.33, 0.028) * TVK   # TV 유리 가운데
const TV_SIZE := Vector2(0.64, 0.48) * TVK
# TV 오른쪽에 붙은 배출함 (12-01 사용자 "TV에서 물건 나오는 곳 따로 만들어 슬롯머신과 TV 사이 … TV랑 딱 붙어있는 느낌")
const DISP := Vector3(0.044, 0.93, -0.91)        # 가운데 (TV 오른쪽 옆 x -0.041 에 딱 붙음 · 앞면 = TV 앞면 z -0.7)
const DISP_SLIT := Vector3(0.044, 1.0, -0.69)    # 티켓 나오는 틈
const DISP_BALL := Vector3(0.044, 0.82, -0.69)   # 쇠공 나오는 구멍
const DISP_CUP := Vector3(0.044, 0.77, -0.6)     # 쇠공 컵
const FOV := 50.0

var coins := 0
var run: RunState
var note := ""
var shake := 0.0
var noise := 0.0
var glow := 0.0
var channel := 1
var mouse := Vector2(-1, -1)
var game: Game
var cam: Camera3D
var view := "front"                 # front · tv · machine · back · desk
var _from := Transform3D()
var _blend := 1.0
var tv_mat: ShaderMaterial
var machine: Machine3D
var goods: Goods3D                   # 티켓 · 쇠공 · 동전 (goods3d.gd)
var _tvwide := false
var _coin_root: Node3D
var _coin_n := -1
var _cal: Label3D
var _note: Label3D
var _stickers: Array = []            # 부적 스티커 [MeshInstance3D, Label3D]
var _hit_t: Array[float] = [0.0, 0.0, 0.0, 0.0, 0.0, 0.0, 0.0, 0.0]
var _targets: Array = []             # 누르면 다가가는 것 [AABB, 시선 이름]
var back: BackWall3D                 # 뒤 벽 (게시판 · 단말기 · 자판기)
var post: ShaderMaterial             # 화면 효과 (psx_post.gdshader, 12-01 CloverPit 느낌)
var post_on := true
var _mfocus := ""

func _ready() -> void:
	var env := WorldEnvironment.new()
	var e := Environment.new()
	e.background_mode = Environment.BG_COLOR
	e.background_color = Color(0.02, 0.018, 0.015)
	e.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	e.ambient_light_color = Color(0.55, 0.45, 0.38)
	e.ambient_light_energy = 0.24
	# 12-01 CloverPit 느낌: 어두운 방 + 빛 웅덩이 + 옅은 안개
	e.fog_enabled = true
	e.fog_light_color = Color(0.07, 0.05, 0.035)
	e.fog_density = 0.07
	env.environment = e
	add_child(env)
	cam = Camera3D.new()
	cam.fov = FOV
	cam.near = 0.03
	add_child(cam)
	cam.current = true
	cam.transform = view_xf("front")
	var layer := CanvasLayer.new()
	add_child(layer)
	var rect := ColorRect.new()
	rect.set_anchors_preset(Control.PRESET_FULL_RECT)
	rect.mouse_filter = Control.MOUSE_FILTER_IGNORE
	post = ShaderMaterial.new()
	post.shader = load("res://shaders/psx_post.gdshader")
	rect.material = post
	layer.add_child(rect)
	_build_room()
	_build_desk()
	_build_tv()
	back = BackWall3D.new()
	add_child(back)
	machine = Machine3D.new()
	add_child(machine)
	goods = Goods3D.new()
	goods.machine = machine
	goods.room = self
	add_child(goods)
	_targets.append([AABB(_tp(Vector3(-0.45, 0, -0.55)), Vector3(0.9, 0.7, 0.62) * TVK), "tv"])
	_targets.append([machine.aabb(), "machine"])
	_targets.append([AABB(Vector3(-1.6, 0.6, -1.3), Vector3(2.0, 0.2, 0.9)), "desk"])
	_targets.append([AABB(Vector3(-2.32, 0.95, 2.4), Vector3(1.4, 0.9, 0.1)), "board"])
	_targets.append([AABB(Vector3(-0.93, 0.8, 2.36), Vector3(1.86, 1.2, 0.12)), "term"])
	_targets.append([AABB(Vector3(0.94, 0.0, 1.85), Vector3(0.88, 2.25, 0.7)), "vend"])

## 시선마다 카메라 자리
func view_xf(v: String) -> Transform3D:
	var t := Transform3D()
	match v:
		"tv":
			var d := (TV_SIZE.y * 0.5 + 0.04) / tan(deg_to_rad(FOV * 0.5))
			if _tvwide:
				# 진 판 결과: 조금 물러나 TV 아래 책상까지 (티켓 · 쇠공이 나오는 것이 보이게)
				var c := TV_POS + Vector3(0.3, -0.17, 0)
				t.origin = c + Vector3(0.05, 0.1, d * 1.6)
				return t.looking_at(c, Vector3.UP)
			t.origin = TV_POS + Vector3(0, 0, d)
			return t.looking_at(TV_POS, Vector3.UP)
		"machine":
			return machine.view_xf()
		"back":
			t.origin = Vector3(-0.1, 1.45, -0.5)
			return t.looking_at(Vector3(0.0, 1.25, 2.4), Vector3.UP)
		"board":
			t.origin = Vector3(-1.62, 1.4, 1.35)
			return t.looking_at(Vector3(-1.62, 1.4, 2.45), Vector3.UP)
		"term":
			var tc := back.term_glass.global_position
			t.origin = tc + Vector3(0, 0, -((BackWall3D.TERM_SIZE.y * BackWall3D.TERM_K * 0.5 + 0.04) / tan(deg_to_rad(FOV * 0.5))))
			return t.looking_at(tc, Vector3.UP)
		"vend":
			t.origin = Vector3(1.38, 1.45, 0.15)
			return t.looking_at(Vector3(1.38, 1.4, 2.2), Vector3.UP)
		"desk":
			t.origin = Vector3(-0.6, 1.7, 0.5)
			return t.looking_at(Vector3(-0.6, 0.78, -0.75), Vector3.UP)
	t.origin = Vector3(0.22, 1.55, 1.9)
	return t.looking_at(Vector3(0.22, 1.42, -1.4), Vector3.UP)

func go(v: String) -> void:
	if v == view:
		return
	_from = cam.transform
	_blend = 0.0
	view = v

func locked() -> bool:
	return view in ["tv", "machine", "board", "term", "vend"]

func arrived() -> bool:
	return _blend >= 0.98

func setup(vp: SubViewport) -> void:
	tv_mat.set_shader_parameter("screen_tex", vp.get_texture())

func _process(dt: float) -> void:
	var wide := game != null and game.state == Game.St.RESULT and not game.result_win and not game.result_hold() and not game.broke
	if wide != _tvwide:
		_tvwide = wide
		if view == "tv":
			_from = cam.transform
			_blend = 0.0
	if view == "machine" and machine.focus != _mfocus:
		_mfocus = machine.focus
		_from = cam.transform
		_blend = 0.0
	_blend = minf(1.0, _blend + dt * 3.2)
	var goal := view_xf(view)
	var x := _from.interpolate_with(goal, ease(_blend, -2.2)) if _blend < 1.0 else goal
	# 둘러보기 시선은 마우스를 따라 살짝 돎
	if not locked() and mouse.x >= 0:
		var vs := get_viewport().get_visible_rect().size
		var m := (mouse / vs - Vector2(0.5, 0.5)) * 2.0
		x.basis = x.basis.rotated(x.basis.y.normalized(), -m.x * 0.05).rotated(x.basis.x.normalized(), -m.y * 0.03)
	shake = maxf(0.0, shake - dt * 30.0)
	noise = maxf(0.0, noise - dt * 1.8)
	glow = maxf(0.0, glow - dt * 1.5)
	if shake > 0.0:
		x.origin += Vector3(randf_range(-1, 1), randf_range(-1, 1), 0) * shake * 0.0015
	cam.transform = x
	_update_post()
	tv_mat.set_shader_parameter("noise", noise)
	tv_mat.set_shader_parameter("glow", glow)
	_update_desk()
	_update_stickers(dt)
	if game != null:
		machine.game = game
		back.game = game
		back.sync()
		machine.sync(dt)
		goods.game = game
		goods.sync(dt)

## 화면 효과 세기: 둘러볼 때 = 큰 점 · 글을 읽는 시선 (TV · 단말기 · 기계) = 작은 점 (글이 뭉개지지 않게)
func _update_post() -> void:
	var px := 2.0
	var lv := 32.0
	# 12-01 사용자 "조금만 멀어져도 화면들이 너무 깨져보여" → 둘러볼 때 2, 다가가면 1 (점 무늬도 옅게)
	px = 2.0
	lv = 32.0
	if locked() or view == "desk":
		px = 1.0
		lv = 64.0
	post.set_shader_parameter("pixel", px if post_on else 1.0)
	post.set_shader_parameter("levels", lv if post_on else 255.0)
	post.set_shader_parameter("dither", 1.0 if post_on else 0.0)

# ---------- 입력 ----------
## 마우스 → TV 속 좌표 (TV 시선이 아니면 (-1, -1))
func screen_to_content(p: Vector2) -> Vector2:
	if view != "tv" or not arrived():
		return Vector2(-1, -1)
	var o := cam.project_ray_origin(p)
	var d := cam.project_ray_normal(p)
	var hit: Variant = Plane(Vector3(0, 0, 1), TV_POS.z).intersects_ray(o, d)
	if hit == null:
		return Vector2(-1, -1)
	var q: Vector3 = hit
	var u := (q.x - (TV_POS.x - TV_SIZE.x * 0.5)) / TV_SIZE.x
	var v := ((TV_POS.y + TV_SIZE.y * 0.5) - q.y) / TV_SIZE.y
	return Vector2(u * TvScreen.W, v * TvScreen.H)

func _unhandled_input(e: InputEvent) -> void:
	if e is InputEventKey and e.pressed and not e.echo:
		match e.keycode:
			KEY_W: go("front")
			KEY_S: go("desk" if view == "front" else ("back" if view in ["board", "term", "vend"] else "front"))
			KEY_A, KEY_D: go("back" if view in ["front", "desk", "tv", "machine"] else "front")
			KEY_TAB: go("machine" if view != "machine" else "tv")
		return
	if e is InputEventMouseMotion:
		mouse = e.position
		if view == "machine":
			machine.motion(cam, e.position)
		elif view == "term":
			back.term.hover = _quad_px(back.term_glass, BackWall3D.TERM_SIZE, Vector2(TermScreen.W, TermScreen.H), e.position)
	elif e is InputEventMouseButton and e.button_index == MOUSE_BUTTON_LEFT:
		if view == "term" and arrived():
			if e.pressed:
				back.term.click(_quad_px(back.term_glass, BackWall3D.TERM_SIZE, Vector2(TermScreen.W, TermScreen.H), e.position))
			return
		if view == "machine" and arrived():
			if e.pressed:
				machine.press(cam, e.position)
			else:
				machine.release(cam, e.position)
			return
		if e.pressed and (not locked() or view == "board" or view == "vend"):
			var o := cam.project_ray_origin(e.position)
			var d := cam.project_ray_normal(e.position)
			if view == "vend" and arrived() and game != null and back.vend_click(o, d):
				return
			# 뒤 벽 게시판 쪽지 = 미션 바꾸기 (게시판 앞에서)
			if view == "board" and arrived() and game != null:
				if back.note_click(o, d):
					return
			var best := 99.0
			var pick := ""
			for t in _targets:
				var h: Variant = (t[0] as AABB).intersects_ray(o, d)
				if h != null and o.distance_to(h) < best:
					best = o.distance_to(h)
					pick = t[1]
			if pick != "" and pick != view:
				go(pick)

## 화면 자리 → 평평한 화면 (QuadMesh) 속 픽셀 (빗나가면 (-1, -1))
func _quad_px(q: MeshInstance3D, sz: Vector2, px: Vector2, p: Vector2) -> Vector2:
	var o := cam.project_ray_origin(p)
	var d := cam.project_ray_normal(p)
	var gx := q.global_transform
	var hit: Variant = Plane(gx.basis.z.normalized(), gx.origin).intersects_ray(o, d)
	if hit == null:
		return Vector2(-1, -1)
	var l: Vector3 = gx.affine_inverse() * (hit as Vector3)
	return Vector2((l.x / sz.x + 0.5) * px.x, (0.5 - l.y / sz.y) * px.y)

# ---------- 만들기 ----------
func _build_room() -> void:
	var wall := B3.mat(Color(0.27, 0.22, 0.17))
	var floor_m := B3.mat(Color(0.16, 0.11, 0.08))
	B3.box(self, Vector3(5.0, 0.05, 4.6), Vector3(0, -0.025, 0.2), floor_m)
	B3.box(self, Vector3(5.0, 0.05, 4.6), Vector3(0, 3.025, 0.2), B3.mat(Color(0.12, 0.1, 0.08)))
	B3.box(self, Vector3(5.0, 3.0, 0.05), Vector3(0, 1.5, -2.05), wall)
	B3.box(self, Vector3(5.0, 3.0, 0.05), Vector3(0, 1.5, 2.5), wall)
	B3.box(self, Vector3(0.05, 3.0, 4.6), Vector3(-2.5, 1.5, 0.2), wall)
	B3.box(self, Vector3(0.05, 3.0, 4.6), Vector3(2.5, 1.5, 0.2), wall)
	# 벽 아래 나무 판 · 위 몰딩
	for z in [-2.02, 2.47]:
		B3.box(self, Vector3(5.0, 0.9, 0.02), Vector3(0, 0.45, z), B3.mat(Color(0.2, 0.13, 0.09)))
	# 천장 전구 (빛)
	var bulb := OmniLight3D.new()
	bulb.position = Vector3(0.0, 2.55, -0.1)
	bulb.light_color = Color(1.0, 0.82, 0.6)
	bulb.light_energy = 1.6
	bulb.omni_range = 6.0
	bulb.shadow_enabled = true
	add_child(bulb)
	B3.ball(self, 0.06, Vector3(0.0, 2.63, -0.1), B3.mat(Color(1.0, 0.9, 0.7), 0.5, 0.0, 2.0))
	B3.cyl(self, 0.005, 0.36, Vector3(0.0, 2.84, -0.1), B3.mat(Color(0.05, 0.05, 0.05)))
	# 기계 쪽 붉은 빛
	var red := OmniLight3D.new()
	red.position = Vector3(1.0, 1.9, -0.6)
	red.light_color = Color(1.0, 0.45, 0.35)
	red.light_energy = 0.7
	red.omni_range = 2.5
	add_child(red)
	# 화면 빛: TV 앞 (푸른 초록) · 단말기 (초록) · 자판기 (빨강)
	for l in [[Vector3(-0.6, 1.25, -0.25), Color(0.55, 0.85, 0.75), 0.45, 1.6], [Vector3(0.0, 1.2, 1.75), Color(0.35, 1.0, 0.5), 0.5, 1.7], [Vector3(1.3, 1.7, 1.55), Color(1.0, 0.3, 0.25), 0.5, 1.8]]:
		var o := OmniLight3D.new()
		o.position = l[0]
		o.light_color = l[1]
		o.light_energy = l[2]
		o.omni_range = l[3]
		add_child(o)

func _build_desk() -> void:
	var wood := B3.mat(Color(0.36, 0.22, 0.13), 0.7)
	B3.box(self, Vector3(1.9, 0.05, 0.85), Vector3(-0.6, 0.735, -0.85), wood)
	for p in [Vector3(-1.48, 0.355, -1.2), Vector3(0.28, 0.355, -1.2), Vector3(-1.48, 0.355, -0.5), Vector3(0.28, 0.355, -0.5)]:
		B3.box(self, Vector3(0.05, 0.71, 0.05), p, wood)
	_coin_root = Node3D.new()
	_coin_root.position = Vector3(0.17, 0.76, -0.6)
	add_child(_coin_root)
	# 달력 (책상 왼쪽)
	var cal := B3.box(self, Vector3(0.22, 0.26, 0.02), Vector3(-1.36, 0.89, -0.55), B3.mat(Color(0.92, 0.9, 0.84)), Vector3(-15, 20, 0))
	B3.box(cal, Vector3(0.22, 0.06, 0.021), Vector3(0, 0.1, 0.001), B3.mat(Color(0.75, 0.15, 0.12)))
	_cal = B3.label(cal, "", Vector3(0, -0.03, 0.012), 0.028, Color(0.1, 0.08, 0.06))

## 하루 끝에 동전이 쓸려 가는 곳 (책상 동전 더미)
func coin_spot() -> Vector3:
	return _coin_root.global_position + Vector3(0.03, 0.04, 0)

## TV 앞 아래 가운데 기준 자리 → 방 자리 (TVK 배)
static func _tp(off: Vector3) -> Vector3:
	return TV_BASE + off * TVK

func _build_tv() -> void:
	var body := B3.mat(Color(0.33, 0.24, 0.15), 0.6)
	var dark := B3.mat(Color(0.08, 0.08, 0.07), 0.5)
	B3.box(self, Vector3(0.86, 0.66, 0.5) * TVK, _tp(Vector3(0, 0.33, -0.25)), body)
	B3.box(self, Vector3(0.6, 0.5, 0.25) * TVK, _tp(Vector3(0, 0.33, -0.6)), body)
	# 화면 테두리 (검은 플라스틱) · 유리
	B3.box(self, Vector3(0.7, 0.54, 0.01) * TVK, _tp(Vector3(-0.03, 0.33, 0.003)), dark)
	var glass := MeshInstance3D.new()
	var qm := QuadMesh.new()
	qm.size = TV_SIZE
	glass.mesh = qm
	glass.position = TV_POS
	tv_mat = ShaderMaterial.new()
	tv_mat.shader = load("res://shaders/tv3d.gdshader")
	glass.material_override = tv_mat
	add_child(glass)
	# 오른쪽 손잡이 판 · 다이얼 둘
	B3.box(self, Vector3(0.1, 0.56, 0.01) * TVK, _tp(Vector3(0.365, 0.33, 0.003)), dark)
	for k in 2:
		B3.cyl(self, 0.03 * TVK, 0.03, _tp(Vector3(0.365, 0.48 - k * 0.12, 0.015)), B3.mat(Color(0.75, 0.7, 0.6), 0.4, 0.3), Vector3(90, 0, 0))
	# 배출함 (TV 와 같은 나무 몸통 · 오른쪽 옆에 붙음): 위 틈 = 레버 티켓 · 아래 구멍 + 컵 = 쇠공
	B3.box(self, Vector3(0.17, 0.34, 0.42), DISP, body)
	B3.box(self, Vector3(0.14, 0.3, 0.01), Vector3(DISP.x, DISP.y, -0.703), B3.mat(Color(0.2, 0.14, 0.09), 0.6))
	var brass := B3.mat(Color(0.85, 0.68, 0.35), 0.35, 0.8)
	B3.box(self, Vector3(0.12, 0.03, 0.012), DISP_SLIT + Vector3(0, 0, -0.005), brass)
	B3.box(self, Vector3(0.1, 0.008, 0.014), DISP_SLIT + Vector3(0, 0, -0.003), B3.mat(Color(0.01, 0.01, 0.01)))
	B3.cyl(self, 0.03, 0.014, DISP_BALL + Vector3(0, 0, -0.005), brass, Vector3(90, 0, 0))
	B3.cyl(self, 0.022, 0.016, DISP_BALL + Vector3(0, 0, -0.003), B3.mat(Color(0.01, 0.01, 0.01)), Vector3(90, 0, 0))
	B3.box(self, Vector3(0.03, 0.012, 0.1), DISP_BALL + Vector3(0, -0.03, 0.04), brass, Vector3(-25, 0, 0))
	B3.cyl(self, 0.065, 0.012, DISP_CUP + Vector3(0, -0.004, 0), brass)
	B3.cyl(self, 0.068, 0.03, DISP_CUP + Vector3(0, 0.01, 0), B3.mat(Color(0.85, 0.68, 0.35, 0.35), 0.35, 0.8))
	B3.ball(self, 0.012, DISP_SLIT + Vector3(0.0, 0.05, -0.004), B3.mat(Color(1.0, 0.75, 0.2), 0.4, 0.0, 1.5))
	B3.label(self, "OUT", DISP_SLIT + Vector3(0, 0.085, -0.008), 0.02, Color(1.0, 0.85, 0.45))
	# 토끼 귀 안테나
	for s in [-1, 1]:
		B3.cyl(self, 0.004, 0.45 * TVK, _tp(Vector3(s * 0.1, 0.84, -0.3)), B3.mat(Color(0.7, 0.7, 0.7), 0.3, 0.8), Vector3(0, 0, -s * 28))
	B3.box(self, Vector3(0.12, 0.04, 0.08) * TVK, _tp(Vector3(0, 0.68, -0.3)), dark)
	# 쪽지 (TV 왼쪽 위)
	var paper := B3.box(self, Vector3(0.15, 0.1, 0.002) * TVK, _tp(Vector3(-0.36, 0.59, 0.002)), B3.mat(Color(0.95, 0.88, 0.5)), Vector3(0, 0, 6))
	_note = B3.label(paper, "", Vector3(0, 0, 0.002), 0.022 * TVK, Color(0.2, 0.12, 0.05))
	# 부적 스티커 자리 (TV 위 벽)
	for k in 8:
		var st := B3.box(self, Vector3(0.12, 0.12, 0.004), Vector3(-1.25 + k * 0.16, 1.82, -2.02), B3.mat(Color(0.2, 0.2, 0.2, 0.0)))
		var lb := B3.label(st, "", Vector3(0, 0, 0.004), 0.018, Color(0.15, 0.1, 0.05))
		_stickers.append([st, lb])

func _update_desk() -> void:
	var n := mini(coins, 80)
	if n != _coin_n:
		_coin_n = n
		for c in _coin_root.get_children():
			c.queue_free()
		var gold := B3.mat(Color(0.95, 0.75, 0.3), 0.35, 0.8)
		for k in n:
			var stack := k / 20
			var h := k % 20
			B3.cyl(_coin_root, 0.022, 0.006, Vector3(stack * 0.05, 0.003 + h * 0.0065, (stack % 2) * 0.02), gold, Vector3.ZERO, 16)
		B3.label(_coin_root, "● %d" % coins, Vector3(0.07, 0.17, 0.0), 0.035, Color(1.0, 0.85, 0.45))
	if run != null:
		var d := run.games
		var sh := Tribute.short(d, run.coins)
		var tail := T.s("cal_short") % sh if sh > 0 else (T.s("cal_tonight") if Tribute.days_left(d) == 0 else T.s("cal_left") % Tribute.days_left(d))
		_cal.text = T.s("cal_week") % [Tribute.week_of(d), Tribute.day_in_week(d), Tribute.this_week(d), tail]
		_cal.modulate = Color(0.75, 0.1, 0.08) if sh > 0 else Color(0.1, 0.08, 0.06)
	_note.text = note

func _update_stickers(dt: float) -> void:
	if run == null:
		return
	for k in _stickers.size():
		var st: MeshInstance3D = _stickers[k][0]
		var lb: Label3D = _stickers[k][1]
		var has := k < run.charms.size()
		st.material_override = B3.mat(Color.from_hsv(float(k) / 8.0, 0.35, 0.95) if has else Color(0, 0, 0, 0.0))
		lb.text = Charms.name_of(run.charms[k], T.lang) if has else ""
		_hit_t[k] = maxf(0.0, _hit_t[k] - dt * 2.5)
		st.scale = Vector3.ONE * (1.0 + 0.25 * _hit_t[k])

## 부적이 터짐 → 스티커가 흔들림
func hit(i: int, _label: String = "") -> void:
	if i >= 0 and i < _hit_t.size():
		_hit_t[i] = 1.0
