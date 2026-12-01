class_name BackWall3D
extends Node3D
## 3D 방 뒤 벽 (14차): 주간 미션 게시판 (쪽지 누르기 = 바꾸기) · 확률 단말기 (초록 모니터 속 TermScreen) · 부적 자판기 (캡슐 누르기 = 사기).
## room3d.gd 에서 나눔 (300줄 규칙). 시선 · 다가가기는 room3d.gd.

const TERM_SIZE := Vector2(0.84, 0.49)   # 유리 (단말기 기준). 방에서 크기 = × TERM_K
const TERM_K := 1.7                       # 12-01 사용자 "크기 좀 다 키워봐" 1.15 → "디바이스 사이즈를 키우라고 … 꽉 차게 확대 안 해도 잘 보이게" 1.7
const VEND_K := 1.25
const CORK_K := 1.2

var game: Game
var term: TermScreen
var term_glass: MeshInstance3D
var _notes: Array = []               # 게시판 쪽지 [MeshInstance3D, Label3D]
var _week_title: Label3D
var _week_hint: Label3D
var _caps: Array = []                # 자판기 캡슐 [MeshInstance3D, Label3D]
var _vend_re: MeshInstance3D
var _vend_re_lb: Label3D
var _vend_info: Label3D

func sync() -> void:
	term.game = game
	sync_board()
	sync_vend()

## 게시판 쪽지를 눌렀나 → 바꾸기
func note_click(o: Vector3, d: Vector3) -> bool:
	for k in _notes.size():
		var nt: MeshInstance3D = _notes[k][0]
		if (nt.global_transform * nt.get_aabb()).intersects_ray(o, d) != null:
			game.mission.reroll(k)
			return true
	return false

func _ready() -> void:
	# 뒤 벽: 미션 게시판 (코르크) · 확률 단말기 · 부적 자판기 — 14차 4단계에서 채움
	var root := Node3D.new()
	root.rotation_degrees = Vector3(0, 180, 0)
	root.position = Vector3(0, 0, 0.45)
	add_child(root)
	var cork := B3.box(root, Vector3(1.15, 0.72, 0.03), Vector3(1.45, 1.4, -2.0), B3.mat(Color(0.6, 0.42, 0.25)))
	cork.scale = Vector3.ONE * CORK_K
	_week_title = B3.label(cork, T.s("back_board"), Vector3(0, 0.3, 0.02), 0.045, Color(0.15, 0.08, 0.04))
	_week_hint = B3.label(cork, "", Vector3(0, -0.3, 0.02), 0.024, Color(0.2, 0.1, 0.05))
	for k in 5:
		var nt := B3.box(cork, Vector3(0.2, 0.24, 0.003), Vector3(-0.44 + k * 0.22, 0.0, 0.017), B3.mat(Color(0.95, 0.93, 0.85)), Vector3(0, 0, (k - 2) * 3))
		var lb := B3.label(nt, "", Vector3(0, 0.0, 0.003), 0.02, Color(0.15, 0.1, 0.05))
		lb.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		lb.width = 0.18 / lb.pixel_size
		_notes.append([nt, lb])
	var tbox := B3.box(root, Vector3(0.98, 0.62, 0.42), Vector3(0.0, 0.75 + 0.31 * TERM_K, -1.8), B3.mat(Color(0.75, 0.72, 0.62)))
	tbox.scale = Vector3.ONE * TERM_K
	B3.box(tbox, Vector3(0.9, 0.54, 0.01), Vector3(0, 0.01, 0.21), B3.mat(Color(0.1, 0.1, 0.08)))
	var tvp := SubViewport.new()
	# 12-01 사용자 "화면들이 너무 깨져보여" → 속 글 · 그림을 두 배 해상도로 그림 (좌표는 그대로)
	tvp.size = Vector2i(TermScreen.W, TermScreen.H) * 2
	tvp.size_2d_override = Vector2i(TermScreen.W, TermScreen.H)
	tvp.size_2d_override_stretch = true
	tvp.render_target_update_mode = SubViewport.UPDATE_ALWAYS
	add_child(tvp)
	term = TermScreen.new()
	tvp.add_child(term)
	term_glass = MeshInstance3D.new()
	var qm := QuadMesh.new()
	qm.size = TERM_SIZE
	term_glass.mesh = qm
	var tm := ShaderMaterial.new()
	tm.shader = load("res://shaders/tv3d.gdshader")
	tm.set_shader_parameter("screen_tex", tvp.get_texture())
	tm.set_shader_parameter("curve", 0.02)
	term_glass.material_override = tm
	term_glass.position = Vector3(0, 0.01, 0.216)
	tbox.add_child(term_glass)
	B3.box(root, Vector3(1.5, 0.75, 0.75), Vector3(0.0, 0.375, -1.8), B3.mat(Color(0.3, 0.2, 0.12)))
	var vend := B3.box(root, Vector3(0.7, 1.8, 0.55), Vector3(-1.3, 0.9 * VEND_K, -1.75), B3.mat(Color(0.7, 0.12, 0.1), 0.5))
	vend.scale = Vector3.ONE * VEND_K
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

func sync_vend() -> void:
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

func vend_click(o: Vector3, d: Vector3) -> bool:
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

func sync_board() -> void:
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
