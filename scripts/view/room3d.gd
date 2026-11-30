class_name Room3D
extends Node3D
## 3D 방 (14차, docs/핀볼_설계.md): 의자에 앉아 몸을 돌림. 앞 = TV (체스) + 오른쪽 기계 (핀볼 · 777), 뒤 = 게시판 · 단말기 · 자판기, 아래 = 책상.
## TV 를 누르면 시선 고정 (TV 가 화면을 채움) → 마우스로 체스. W · A · S · D 하나 누르면 풀림.
## (11-30 사용자 "체스 대국 하는 곳에는 클릭하면 시선 고정되고 마우스 자유롭게 움직이게 하자 … wasd 중 하나 누르면 풀리게")
## 예전 2D 방 (room.gd) 과 같은 이름 (coins · shake · noise · hit · screen_to_content …) 을 써서 main.gd 가 그대로 부름.
## 기계 (핀볼판 · 릴 · 레버 · 손) = machine3d.gd.

const TV_POS := Vector3(-0.62, 1.09, -0.672)   # TV 유리 가운데
const TV_SIZE := Vector2(0.64, 0.48)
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
var _coin_root: Node3D
var _coin_n := -1
var _cal: Label3D
var _note: Label3D
var _stickers: Array = []            # 부적 스티커 [MeshInstance3D, Label3D]
var _hit_t: Array[float] = [0.0, 0.0, 0.0, 0.0, 0.0, 0.0, 0.0, 0.0]
var _targets: Array = []             # 누르면 다가가는 것 [AABB, 시선 이름]
var _notes: Array = []               # 게시판 쪽지 [MeshInstance3D, Label3D]
var _week_title: Label3D
var term: TermScreen
var _term_glass: MeshInstance3D
const TERM_SIZE := Vector2(0.48, 0.36)
var _week_hint: Label3D
var _caps: Array = []                # 자판기 캡슐 [MeshInstance3D, Label3D]
var _vend_re: MeshInstance3D
var _vend_re_lb: Label3D
var _vend_info: Label3D

func _ready() -> void:
	var env := WorldEnvironment.new()
	var e := Environment.new()
	e.background_mode = Environment.BG_COLOR
	e.background_color = Color(0.02, 0.018, 0.015)
	e.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	e.ambient_light_color = Color(0.55, 0.45, 0.38)
	e.ambient_light_energy = 0.35
	env.environment = e
	add_child(env)
	cam = Camera3D.new()
	cam.fov = FOV
	cam.near = 0.03
	add_child(cam)
	cam.current = true
	cam.transform = view_xf("front")
	_build_room()
	_build_desk()
	_build_tv()
	_build_back()
	machine = Machine3D.new()
	add_child(machine)
	_targets.append([AABB(Vector3(-1.08, 0.76, -1.25), Vector3(0.9, 0.7, 0.62)), "tv"])
	_targets.append([machine.aabb(), "machine"])
	_targets.append([AABB(Vector3(-1.6, 0.6, -1.3), Vector3(2.0, 0.2, 0.9)), "desk"])
	_targets.append([AABB(Vector3(-1.65, 0.95, 2.4), Vector3(1.2, 0.8, 0.1)), "board"])
	_targets.append([AABB(Vector3(-0.32, 0.75, 2.0), Vector3(0.64, 0.5, 0.45)), "term"])
	_targets.append([AABB(Vector3(0.75, 0.0, 1.9), Vector3(0.7, 1.8, 0.6)), "vend"])

## 시선마다 카메라 자리
func view_xf(v: String) -> Transform3D:
	var t := Transform3D()
	match v:
		"tv":
			var d := (TV_SIZE.y * 0.5 + 0.04) / tan(deg_to_rad(FOV * 0.5))
			t.origin = TV_POS + Vector3(0, 0, d)
			return t.looking_at(TV_POS, Vector3.UP)
		"machine":
			var c := Machine3D.FOCUS
			t.origin = c + Vector3(0, 0.1, 1.65)
			return t.looking_at(c, Vector3.UP)
		"back":
			t.origin = Vector3(0.0, 1.3, -0.3)
			return t.looking_at(Vector3(0.0, 1.2, 2.4), Vector3.UP)
		"board":
			t.origin = Vector3(-1.05, 1.35, 1.6)
			return t.looking_at(Vector3(-1.05, 1.35, 2.45), Vector3.UP)
		"term":
			var tc := _term_glass.global_position
			t.origin = tc + Vector3(0, 0, -((TERM_SIZE.y * 0.5 + 0.04) / tan(deg_to_rad(FOV * 0.5))))
			return t.looking_at(tc, Vector3.UP)
		"vend":
			t.origin = Vector3(1.1, 1.3, 0.75)
			return t.looking_at(Vector3(1.1, 1.1, 2.2), Vector3.UP)
		"desk":
			t.origin = Vector3(-0.6, 1.5, 0.15)
			return t.looking_at(Vector3(-0.6, 0.78, -0.75), Vector3.UP)
	t.origin = Vector3(0.12, 1.38, 1.3)
	return t.looking_at(Vector3(0.12, 1.1, -1.4), Vector3.UP)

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
	tv_mat.set_shader_parameter("noise", noise)
	tv_mat.set_shader_parameter("glow", glow)
	_update_desk()
	_update_stickers(dt)
	_update_board()
	_update_vend()
	if game != null:
		machine.game = game
		term.game = game
		machine.sync(dt)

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
			term.hover = _quad_px(_term_glass, TERM_SIZE, Vector2(TermScreen.W, TermScreen.H), e.position)
	elif e is InputEventMouseButton and e.button_index == MOUSE_BUTTON_LEFT:
		if view == "term" and arrived():
			if e.pressed:
				term.click(_quad_px(_term_glass, TERM_SIZE, Vector2(TermScreen.W, TermScreen.H), e.position))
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
			if view == "vend" and arrived() and game != null and _vend_click(o, d):
				return
			# 뒤 벽 게시판 쪽지 = 미션 바꾸기 (게시판 앞에서)
			if view == "board" and arrived() and game != null:
				for k in _notes.size():
					var nt: MeshInstance3D = _notes[k][0]
					if (nt.global_transform * nt.get_aabb()).intersects_ray(o, d) != null:
						game.mission.reroll(k)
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
	B3.box(self, Vector3(5.0, 0.05, 4.6), Vector3(0, 2.625, 0.2), B3.mat(Color(0.12, 0.1, 0.08)))
	B3.box(self, Vector3(5.0, 2.6, 0.05), Vector3(0, 1.3, -2.05), wall)
	B3.box(self, Vector3(5.0, 2.6, 0.05), Vector3(0, 1.3, 2.5), wall)
	B3.box(self, Vector3(0.05, 2.6, 4.6), Vector3(-2.5, 1.3, 0.2), wall)
	B3.box(self, Vector3(0.05, 2.6, 4.6), Vector3(2.5, 1.3, 0.2), wall)
	# 벽 아래 나무 판 · 위 몰딩
	for z in [-2.02, 2.47]:
		B3.box(self, Vector3(5.0, 0.9, 0.02), Vector3(0, 0.45, z), B3.mat(Color(0.2, 0.13, 0.09)))
	# 천장 전구 (빛)
	var bulb := OmniLight3D.new()
	bulb.position = Vector3(0.0, 2.3, -0.3)
	bulb.light_color = Color(1.0, 0.82, 0.6)
	bulb.light_energy = 1.6
	bulb.omni_range = 6.0
	bulb.shadow_enabled = true
	add_child(bulb)
	B3.ball(self, 0.06, Vector3(0.0, 2.38, -0.3), B3.mat(Color(1.0, 0.9, 0.7), 0.5, 0.0, 2.0))
	B3.cyl(self, 0.005, 0.22, Vector3(0.0, 2.5, -0.3), B3.mat(Color(0.05, 0.05, 0.05)))
	# 기계 쪽 붉은 빛
	var red := OmniLight3D.new()
	red.position = Vector3(1.0, 1.9, -0.6)
	red.light_color = Color(1.0, 0.45, 0.35)
	red.light_energy = 0.7
	red.omni_range = 2.5
	add_child(red)

func _build_desk() -> void:
	var wood := B3.mat(Color(0.36, 0.22, 0.13), 0.7)
	B3.box(self, Vector3(1.9, 0.05, 0.85), Vector3(-0.6, 0.735, -0.85), wood)
	for p in [Vector3(-1.48, 0.355, -1.2), Vector3(0.28, 0.355, -1.2), Vector3(-1.48, 0.355, -0.5), Vector3(0.28, 0.355, -0.5)]:
		B3.box(self, Vector3(0.05, 0.71, 0.05), p, wood)
	_coin_root = Node3D.new()
	_coin_root.position = Vector3(0.02, 0.76, -0.62)
	add_child(_coin_root)
	# 달력 (책상 왼쪽)
	var cal := B3.box(self, Vector3(0.22, 0.26, 0.02), Vector3(-1.2, 0.89, -0.62), B3.mat(Color(0.92, 0.9, 0.84)), Vector3(-15, 20, 0))
	B3.box(cal, Vector3(0.22, 0.06, 0.021), Vector3(0, 0.1, 0.001), B3.mat(Color(0.75, 0.15, 0.12)))
	_cal = B3.label(cal, "", Vector3(0, -0.03, 0.012), 0.028, Color(0.1, 0.08, 0.06))

func _build_tv() -> void:
	var body := B3.mat(Color(0.33, 0.24, 0.15), 0.6)
	var dark := B3.mat(Color(0.08, 0.08, 0.07), 0.5)
	B3.box(self, Vector3(0.86, 0.66, 0.5), Vector3(-0.6, 1.09, -0.95), body)
	B3.box(self, Vector3(0.6, 0.5, 0.25), Vector3(-0.6, 1.09, -1.3), body)
	# 화면 테두리 (검은 플라스틱) · 유리
	B3.box(self, Vector3(0.7, 0.54, 0.01), Vector3(-0.63, 1.09, -0.697), dark)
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
	B3.box(self, Vector3(0.1, 0.56, 0.01), Vector3(-0.235, 1.09, -0.697), dark)
	for k in 2:
		B3.cyl(self, 0.03, 0.03, Vector3(-0.235, 1.24 - k * 0.12, -0.685), B3.mat(Color(0.75, 0.7, 0.6), 0.4, 0.3), Vector3(90, 0, 0))
	# 토끼 귀 안테나
	for s in [-1, 1]:
		B3.cyl(self, 0.004, 0.45, Vector3(-0.6 + s * 0.1, 1.6, -1.0), B3.mat(Color(0.7, 0.7, 0.7), 0.3, 0.8), Vector3(0, 0, -s * 28))
	B3.box(self, Vector3(0.12, 0.04, 0.08), Vector3(-0.6, 1.44, -1.0), dark)
	# 쪽지 (TV 왼쪽 위)
	var paper := B3.box(self, Vector3(0.15, 0.1, 0.002), Vector3(-0.96, 1.35, -0.698), B3.mat(Color(0.95, 0.88, 0.5)), Vector3(0, 0, 6))
	_note = B3.label(paper, "", Vector3(0, 0, 0.002), 0.022, Color(0.2, 0.12, 0.05))
	# 부적 스티커 자리 (TV 위 벽)
	for k in 8:
		var st := B3.box(self, Vector3(0.12, 0.12, 0.004), Vector3(-1.25 + k * 0.16, 1.82, -2.02), B3.mat(Color(0.2, 0.2, 0.2, 0.0)))
		var lb := B3.label(st, "", Vector3(0, 0, 0.004), 0.018, Color(0.15, 0.1, 0.05))
		_stickers.append([st, lb])

func _build_back() -> void:
	# 뒤 벽: 미션 게시판 (코르크) · 확률 단말기 · 부적 자판기 — 14차 4단계에서 채움
	var root := Node3D.new()
	root.rotation_degrees = Vector3(0, 180, 0)
	root.position = Vector3(0, 0, 0.45)
	add_child(root)
	var cork := B3.box(root, Vector3(1.15, 0.72, 0.03), Vector3(1.05, 1.35, -2.0), B3.mat(Color(0.6, 0.42, 0.25)))
	_week_title = B3.label(cork, T.s("back_board"), Vector3(0, 0.3, 0.02), 0.045, Color(0.15, 0.08, 0.04))
	_week_hint = B3.label(cork, "", Vector3(0, -0.3, 0.02), 0.024, Color(0.2, 0.1, 0.05))
	for k in 5:
		var nt := B3.box(cork, Vector3(0.2, 0.24, 0.003), Vector3(-0.44 + k * 0.22, 0.0, 0.017), B3.mat(Color(0.95, 0.93, 0.85)), Vector3(0, 0, (k - 2) * 3))
		var lb := B3.label(nt, "", Vector3(0, 0.0, 0.003), 0.02, Color(0.15, 0.1, 0.05))
		lb.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		lb.width = 0.18 / lb.pixel_size
		_notes.append([nt, lb])
	var tbox := B3.box(root, Vector3(0.62, 0.5, 0.4), Vector3(0.0, 1.0, -1.8), B3.mat(Color(0.75, 0.72, 0.62)))
	B3.box(tbox, Vector3(0.54, 0.42, 0.01), Vector3(0, 0.02, 0.2), B3.mat(Color(0.1, 0.1, 0.08)))
	var tvp := SubViewport.new()
	tvp.size = Vector2i(TermScreen.W, TermScreen.H)
	tvp.render_target_update_mode = SubViewport.UPDATE_ALWAYS
	add_child(tvp)
	term = TermScreen.new()
	tvp.add_child(term)
	_term_glass = MeshInstance3D.new()
	var qm := QuadMesh.new()
	qm.size = TERM_SIZE
	_term_glass.mesh = qm
	var tm := ShaderMaterial.new()
	tm.shader = load("res://shaders/tv3d.gdshader")
	tm.set_shader_parameter("screen_tex", tvp.get_texture())
	tm.set_shader_parameter("curve", 0.02)
	_term_glass.material_override = tm
	_term_glass.position = Vector3(0, 0.02, 0.206)
	tbox.add_child(_term_glass)
	B3.box(root, Vector3(0.7, 0.75, 0.5), Vector3(0.0, 0.375, -1.8), B3.mat(Color(0.3, 0.2, 0.12)))
	var vend := B3.box(root, Vector3(0.7, 1.8, 0.55), Vector3(-1.1, 0.9, -1.75), B3.mat(Color(0.7, 0.12, 0.1), 0.5))
	B3.box(vend, Vector3(0.6, 1.05, 0.01), Vector3(0, 0.2, 0.278), B3.mat(Color(0.08, 0.06, 0.05)))
	B3.label(vend, T.s("back_vend"), Vector3(0, 0.8, 0.28), 0.06, Color(1, 0.95, 0.8))
	# 캡슐 3개 (상점에 나온 부적) · 다시 채우기 · 가진 부적 칸
	for k in 3:
		var cap := B3.ball(vend, 0.075, Vector3(-0.19 + k * 0.19, 0.5, 0.3), B3.mat(Color.from_hsv(k / 3.0, 0.55, 0.95), 0.3))
		var lb := B3.label(vend, "", Vector3(-0.19 + k * 0.19, 0.36, 0.29), 0.022, Color(1, 0.95, 0.85))
		lb.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		lb.width = 0.17 / lb.pixel_size
		_caps.append([cap, lb])
	_vend_re = B3.box(vend, Vector3(0.22, 0.07, 0.02), Vector3(0, 0.17, 0.29), B3.mat(Color(0.95, 0.75, 0.3), 0.4))
	_vend_re_lb = B3.label(_vend_re, "", Vector3(0, 0, 0.011), 0.03, Color(0.15, 0.08, 0.03))
	_vend_info = B3.label(vend, "", Vector3(0, -0.12, 0.29), 0.024, Color(1, 0.95, 0.8))
	_vend_info.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_vend_info.width = 0.55 / _vend_info.pixel_size

## 자판기: 캡슐 = 상점에 나온 부적 (누르면 삼) · 다시 채우기 · 가진 부적
func _update_vend() -> void:
	if game == null:
		return
	var rs := game.run
	for k in _caps.size():
		var cap: MeshInstance3D = _caps[k][0]
		var lb: Label3D = _caps[k][1]
		cap.visible = k < rs.offers.size()
		if cap.visible:
			var id := rs.offers[k]
			lb.text = "%s\n%s\n● %d" % [Charms.name_of(id, T.lang), Charms.desc(rs, id, -1, T.lang), rs.charm_price(id)]
			lb.modulate = Color(1, 0.95, 0.85) if rs.can_buy_charm(id) else Color(0.6, 0.55, 0.5)
			cap.material_override = B3.mat(CharmView.group_color(id), 0.3)
		else:
			lb.text = ""
	_vend_re_lb.text = "↻ ● %d" % rs.reroll_price()
	var own: Array[String] = []
	for id in rs.charms:
		own.append(Charms.name_of(id, T.lang))
	_vend_info.text = T.s("vend_own") % [rs.charms.size(), rs.slots, ", ".join(own)]

func _vend_click(o: Vector3, d: Vector3) -> bool:
	var rs := game.run
	for k in _caps.size():
		var cap: MeshInstance3D = _caps[k][0]
		if cap.visible and (cap.global_transform * cap.get_aabb()).grow(0.02).intersects_ray(o, d) != null and k < rs.offers.size():
			if game.state == Game.St.SHOP:
				game.press("charm:" + rs.offers[k])
			else:
				_buy(rs.offers[k])
			return true
	if (_vend_re.global_transform * _vend_re.get_aabb()).intersects_ray(o, d) != null:
		if rs.reroll():
			game.fx.emit("sfx", {"k": "static"})
		return true
	return false

func _buy(id: String) -> void:
	if game.run.buy_charm(id):
		game.fx.emit("sfx", {"k": "charm"})
		game.fx.emit("charm", {"hits": [game.run.charms.size() - 1], "labels": ["NEW"]})

## 게시판: 이번 주 미션 5장 (빨강 = 필수 · 초록 = 성공) · 지금까지 / 필요
func _update_board() -> void:
	if game == null:
		return
	var l: Array = game.mission.list()
	_week_title.text = T.s("wk_title") % Tribute.week_of(game.run.games)
	_week_hint.text = (T.s("wk_reroll") % game.mission.reroll_price()) + "\n" + T.s("wk_red")
	for k in _notes.size():
		var nt: MeshInstance3D = _notes[k][0]
		var lb: Label3D = _notes[k][1]
		if k >= l.size():
			lb.text = ""
			continue
		var m: Dictionary = l[k]
		var ok := bool(m["ok"])
		lb.text = Weekly.text(m, T.lang) + "\n\n" + ("✓" if ok else "%d / %d" % [int(m["n"]), int(m["need"])]) + "\n●%d" % Weekly.pay(m)
		nt.material_override = B3.mat(Color(0.6, 0.9, 0.6) if ok else (Color(0.95, 0.55, 0.5) if bool(m["red"]) else Color(0.95, 0.93, 0.85)))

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
