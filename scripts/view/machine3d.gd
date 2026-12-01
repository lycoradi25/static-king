class_name Machine3D
extends Node3D
## 오른쪽 기계 (14차): 위 = 핀볼 브라운관 (세로 화면, pin_screen.gd) · 아래 = 777 릴 3칸 · 오른쪽 레버.
## 그림 + 마우스만. 규칙 · 순서는 pinball_flow.gd (game.gamble).
## (11-30 사용자 "플레이어 기물은 직접 드래그나 클릭 두번으로 배치")
## (12-01 사용자 "지금 tv감성이 좋아. 핀볼도 그렇게" → 판 · 기물 · 공은 3D 대신 브라운관 속 2D · "크기 좀 다 키워봐" → SC)

const POS := Vector3(1.05, 0.0, -1.3)
const YAW := -17.0                       # 의자 쪽으로 돌림 (12-01 사용자 "배치도 … 플레이어 친화적이면서 구도도 보기 좋게")
const SC := 1.2                          # 기계 전체 크기 (12-01 "크기 좀 다 키워봐" 1.15 → "핀볼 더 키우고" 1.3, 천장도 3 m 로)
const SCR := Vector2(0.76, 1.05)        # 핀볼 화면 유리 (m, 기계 기준) = PinScreen 420 x 580 비율
const BOARD_AT := Vector3(0.0, 1.47, 0.17) # 화면 가운데 (기계 기준)
const TILT := -12.0
const DRAG_MIN := 6.0
const REEL_Y := 0.655

var game: Game
var board_root: Node3D
var glass: MeshInstance3D
var pin: PinScreen
var _reels: Array = []           # [Label3D, MeshInstance3D]
var _lever: Node3D
var _lever_t := 9.0
var _info: Label3D
var _hint: Label3D
var _marquee: Label3D
var _drag := {}                  # {"sq": i}, "at": 화면 자리, "moved" (판 위 기물 옮기기)
var focus := "reel"
var pay_t := 0.0                 # > 0 = 아래 배출구 클로즈업 (동전이 쏟아지는 동안, goods3d 가 정함)

func _ready() -> void:
	position = POS
	rotation_degrees = Vector3(0, YAW, 0)
	var red := B3.mat(Color(0.55, 0.08, 0.07), 0.45, 0.2)
	var chrome := B3.mat(Color(0.8, 0.8, 0.78), 0.25, 0.9)
	var dark := B3.mat(Color(0.06, 0.05, 0.05), 0.6)
	# 아래 몸통 (777)
	B3.box(self, Vector3(0.9, 0.86, 0.6), Vector3(0, 0.43, 0), red)
	B3.box(self, Vector3(0.92, 0.03, 0.62), Vector3(0, 0.875, 0), chrome)
	B3.box(self, Vector3(0.66, 0.31, 0.02), Vector3(0, 0.69, 0.3), dark)
	for k in 3:
		var reel := B3.box(self, Vector3(0.18, 0.17, 0.03), Vector3((k - 1) * 0.205, REEL_Y, 0.305), B3.mat(Color(0.96, 0.94, 0.88), 0.5))
		var lb := B3.label(reel, "7", Vector3(0, -0.005, 0.016), 0.12, Color(0.1, 0.08, 0.06), true)
		_reels.append([lb, reel])
	_info = B3.label(self, "", Vector3(0, 0.815, 0.312), 0.026, Color(1.0, 0.85, 0.45))
	_hint = B3.label(self, "", Vector3(0, 0.783, 0.312), 0.02, Color(0.6, 0.9, 1.0))
	# (동전 받이 · 티켓 구멍 · 쇠공 통 = goods3d.gd)
	# 레버 (오른쪽)
	B3.box(self, Vector3(0.05, 0.12, 0.12), Vector3(0.475, 0.62, 0.26), chrome)
	_lever = Node3D.new()
	_lever.position = Vector3(0.51, 0.62, 0.26)
	add_child(_lever)
	B3.cyl(_lever, 0.012, 0.32, Vector3(0, 0.16, 0), chrome)
	B3.ball(_lever, 0.04, Vector3(0, 0.34, 0), B3.mat(Color(0.9, 0.12, 0.1), 0.3, 0.1))
	# 위 = 핀볼 브라운관 (뒤로 살짝 기움)
	board_root = Node3D.new()
	board_root.position = BOARD_AT
	board_root.rotation_degrees = Vector3(TILT, 0, 0)
	add_child(board_root)
	B3.box(board_root, Vector3(0.94, 1.2, 0.12), Vector3(0, 0, -0.07), red)
	B3.box(board_root, Vector3(0.84, 1.13, 0.02), Vector3(0, 0, 0.0), B3.mat(Color(0.05, 0.05, 0.05), 0.4))
	var vp := SubViewport.new()
	# 12-01 사용자 "화면들이 너무 깨져보여" → 속 글 · 그림을 두 배 해상도로 그림 (좌표는 그대로)
	vp.size = Vector2i(PinScreen.W, PinScreen.H) * 2
	vp.size_2d_override = Vector2i(PinScreen.W, PinScreen.H)
	vp.size_2d_override_stretch = true
	vp.render_target_update_mode = SubViewport.UPDATE_ALWAYS
	add_child(vp)
	pin = PinScreen.new()
	vp.add_child(pin)
	glass = MeshInstance3D.new()
	var qm := QuadMesh.new()
	qm.size = SCR
	glass.mesh = qm
	var tm := ShaderMaterial.new()
	tm.shader = load("res://shaders/tv3d.gdshader")
	tm.set_shader_parameter("screen_tex", vp.get_texture())
	tm.set_shader_parameter("curve", 0.015)
	glass.material_override = tm
	glass.position = Vector3(0, 0, 0.012)
	board_root.add_child(glass)
	# 꼭대기 전광판
	var top := B3.box(self, Vector3(0.94, 0.16, 0.14), Vector3(0, 2.15, 0.05), dark)
	_marquee = B3.label(top, "777", Vector3(0, 0, 0.071), 0.07, Color(1.0, 0.75, 0.3))
	var lamp := OmniLight3D.new()
	lamp.position = Vector3(0, 1.95, 0.5)
	lamp.light_color = Color(1.0, 0.9, 0.75)
	lamp.light_energy = 0.4
	lamp.omni_range = 1.4
	add_child(lamp)
	scale = Vector3.ONE * SC

## 누르면 다가가는 범위 (방 기준)
func aabb() -> AABB:
	var xf := Transform3D(Basis(Vector3.UP, deg_to_rad(YAW)).scaled(Vector3.ONE * SC), POS)
	return xf * AABB(Vector3(-0.5, 0.0, -0.35), Vector3(1.1, 2.3, 0.75))

## 기계 시선: 화면과 릴이 한눈에 (기계가 돌아간 만큼 같이 돎)
## 12-01 사용자 "아래 래버 돌릴 때는 화면이 아래로 클로즈업되고, 래버 다 돌리면 핀볼이 확대되는 식으로"
## focus = "reel" (릴 · 레버 가까이) | "board" (핀볼 화면이 시야를 채움)
func view_xf() -> Transform3D:
	var gx := global_transform
	var t := Transform3D()
	if focus == "pay":
		# 아래 배출구 (무릎 높이) 클로즈업 (12-01 사용자 "아래쪽 개찰구?에 돈 나오며 화면 거기 클로즈업")
		t.origin = gx * Vector3(0.02, 0.6, 1.0)
		return t.looking_at(gx * Vector3(0.0, 0.17, 0.38), Vector3.UP)
	if focus == "reel":
		# 티켓 구멍 · 릴 · 받침대 (남은 티켓) · 레버가 한눈에
		t.origin = gx * Vector3(0.08, 0.95, 1.45)
		return t.looking_at(gx * Vector3(0.04, 0.58, 0.3), Vector3.UP)
	var c := board_root.global_transform * Vector3(0, -0.02, 0)
	var n := board_root.global_transform.basis.z.normalized()
	var h := SCR.y * SC * 0.5 + 0.05
	t.origin = c + n * (h / tan(deg_to_rad(Room3D.FOV * 0.5)))
	return t.looking_at(c, board_root.global_transform.basis.y.normalized())

## 지금 어디를 볼지 (레버를 당기는 동안 = 릴, 공짜 레버를 다 쓰면 = 핀볼 화면)
func _pick_focus(pf: PinballFlow) -> String:
	if pf.pb == null:
		return "reel"
	if pay_t > 0.0:
		return "pay"
	if pf.reel_t < PinballFlow.REEL_T + 0.7:
		return "reel"
	if not pf.started and pf.tray.is_empty() and pf.pulls < pf.max_levers() and (pf.free_left > 0 or not pf.tix_wait.is_empty()):
		return "reel"
	return "board"

# ---------- 매 프레임 ----------
func sync(dt: float) -> void:
	var pf := game.gamble
	pin.game = game
	var on := game.state == Game.St.GAMBLE and pf.pb != null
	_lever_t += dt
	pay_t = maxf(0.0, pay_t - dt)
	_lever.rotation_degrees.x = 55.0 * sin(clampf(_lever_t / 0.45, 0.0, 1.0) * PI)
	_marquee.text = T.s("m_marquee") % int(game.run.stacks.get("jackpot", Pinball.num("slot", "jackpot_start", 10)))
	if not on:
		_info.text = ""
		_hint.text = ""
		pin.queue_redraw()
		return
	pin.tick(dt, pf)
	focus = _pick_focus(pf)
	_info.text = T.s("m_info") % [pf.pulls, pf.max_levers(), pf.balls_left, pf.balls_total, pf.day_won]
	var tix_on := not pf.started and pf.tray.is_empty() and pf.pulls < pf.max_levers()
	if pf.done():
		_hint.text = T.s("m_hint_done")
	elif not pf.tray.is_empty() and not pf.started:
		_hint.text = T.s("m_hint_place")
	elif tix_on and pf.free_left > 0:
		_hint.text = T.s("m_hint_armed")
	elif tix_on and not pf.tix_wait.is_empty():
		_hint.text = (T.s("m_hint_load") if pf.pulls == 0 else T.s("m_hint_more")) % pf.tix_wait.size()
	elif pf.can_pull() and pf.pulls == 0:
		_hint.text = T.s("m_hint_pull")
	elif pf.can_drop():
		_hint.text = T.s("m_hint_drop")
	elif pf.note != "" and pf.reel_t >= PinballFlow.REEL_T:
		_hint.text = pf.note
	_sync_reels(pf)

func _sync_reels(pf: PinballFlow) -> void:
	for k in 3:
		var lb: Label3D = _reels[k][0]
		var reel: MeshInstance3D = _reels[k][1]
		var stop := 0.45 + 0.35 * k
		if pf.reels.is_empty():
			lb.text = "7"
			lb.modulate = Color(0.75, 0.1, 0.08)
			continue
		var s: Dictionary = pf.reels[k]
		if pf.reel_t < stop:
			var syms: Array = pf.syms
			var j := int(pf.reel_t * 22.0 + k * 5) % maxi(1, syms.size())
			lb.text = _glyph(syms[j])
			lb.modulate = Color(0.3, 0.3, 0.3)
			reel.position.y = REEL_Y + sin(pf.reel_t * 60.0) * 0.004
			continue
		reel.position.y = REEL_Y
		lb.text = _glyph(s)
		var gold: bool = k in pf.judge.get("gold", [])
		lb.modulate = Color(0.8, 0.1, 0.1) if s["look"] == "Q" else (Color(0.85, 0.55, 0.05) if gold else Color(0.1, 0.08, 0.06))
		reel.material_override = B3.mat(Color(1.0, 0.9, 0.55) if gold else Color(0.96, 0.94, 0.88), 0.5)

static func _glyph(s: Dictionary) -> String:
	if s["look"] == "Q":
		return "♛"
	if s["look"] == "S":
		return "★"
	return Pieces.glyph(str(s["code"]))

# ---------- 마우스 ----------
## 화면 자리 → 핀볼 화면 픽셀 (유리 평면과 만나는 곳)
func screen_px(cam: Camera3D, p: Vector2) -> Vector2:
	var o := cam.project_ray_origin(p)
	var d := cam.project_ray_normal(p)
	var gx := glass.global_transform
	var hit: Variant = Plane(gx.basis.z.normalized(), gx.origin).intersects_ray(o, d)
	if hit == null:
		return Vector2(-999, -999)
	var l: Vector3 = gx.affine_inverse() * (hit as Vector3)
	return Vector2((l.x / SCR.x + 0.5) * PinScreen.W, (0.5 - l.y / SCR.y) * PinScreen.H)

## 핀볼 화면 픽셀 → 3D 방 화면 자리 (시험)
func view_of_px(cam: Camera3D, px: Vector2) -> Vector2:
	return cam.unproject_position(glass.to_global(Vector3((px.x / PinScreen.W - 0.5) * SCR.x, (0.5 - px.y / PinScreen.H) * SCR.y, 0.0)))

## 판 좌표 (칸 단위) · 손 기물 → 3D 방 화면 자리 (시험)
func view_of_board(cam: Camera3D, b: Vector2) -> Vector2:
	return view_of_px(cam, PinScreen.px_of(b))

func view_of_tray(cam: Camera3D, k: int) -> Vector2:
	return view_of_px(cam, PinScreen.tray_px(k))

## 화면 자리 → 판 좌표
func board_at(cam: Camera3D, p: Vector2) -> Vector2:
	return PinScreen.board_of(screen_px(cam, p))

func _local_ray(cam: Camera3D, p: Vector2) -> Array:
	var inv := global_transform.affine_inverse()
	return [inv * cam.project_ray_origin(p), (inv.basis * cam.project_ray_normal(p)).normalized()]

func _on_lever(cam: Camera3D, p: Vector2) -> bool:
	var r := _local_ray(cam, p)
	var box := AABB(Vector3(0.43, 0.5, 0.12), Vector3(0.2, 0.55, 0.3))
	var reels := AABB(Vector3(-0.33, 0.56, 0.28), Vector3(0.66, 0.2, 0.06))
	return box.intersects_ray(r[0], r[1]) != null or reels.intersects_ray(r[0], r[1]) != null

## 티켓 구멍 · 받침대 (goods3d.gd SLOT · HOLDER)
func _on_slot(cam: Camera3D, p: Vector2) -> bool:
	var r := _local_ray(cam, p)
	var slot := AABB(Goods3D.SLOT + Vector3(-0.08, -0.06, -0.03), Vector3(0.16, 0.12, 0.08))
	var holder := AABB(Goods3D.HOLDER + Vector3(-0.32, -0.03, -0.08), Vector3(0.64, 0.1, 0.16))
	return slot.intersects_ray(r[0], r[1]) != null or holder.intersects_ray(r[0], r[1]) != null

func _drag_look(pf: PinballFlow) -> void:
	pin.drag_node = {}
	pin.hidden_sq = -1
	pin.hidden_tray = -1
	if _drag.is_empty() or not bool(_drag.get("moved", false)):
		return
	if _drag.has("tray") and int(_drag["tray"]) < pf.tray.size():
		var t: Dictionary = pf.tray[int(_drag["tray"])]
		pin.hidden_tray = int(_drag["tray"])
		pin.drag_node = {"code": t["code"], "gold": t["gold"], "obst": false, "hp": Pinball.new().hp_of(str(t["code"]))}
	elif _drag.has("sq") and pf.shown.has(int(_drag["sq"])):
		pin.hidden_sq = int(_drag["sq"])
		pin.drag_node = pf.shown[int(_drag["sq"])]

func motion(cam: Camera3D, p: Vector2) -> void:
	pin.hover = screen_px(cam, p)
	if not _drag.is_empty() and p.distance_to(_drag["at"]) > DRAG_MIN and not bool(_drag.get("moved", false)):
		_drag["moved"] = true
	if game != null and game.gamble.pb != null:
		_drag_look(game.gamble)

func press(cam: Camera3D, p: Vector2) -> void:
	if game == null or game.state != Game.St.GAMBLE:
		return
	var pf := game.gamble
	# 레버 하나 = 티켓 하나 (12-01 사용자 "레버 내리기 전에 핀볼 티켓 넣는거"): 티켓 구멍 · 받침대 = 넣기 · 레버 = (안 넣었으면 넣고) 당기기
	if _on_slot(cam, p):
		pf.insert_ticket()
		return
	if _on_lever(cam, p):
		if pf.lever() == "pull":
			_lever_t = 0.0
		return
	var px := screen_px(cam, p)
	pin.hover = px
	if PinScreen.on_rail(px):
		pf.drop(PinScreen.board_of(px).x)
		return
	if pin.lever_btn().has_point(px) and pf.can_pull():
		if pf.pull():
			_lever_t = 0.0
		return
	var i := Pinball.sq_at(PinScreen.board_of(px))
	if i < 0:
		return
	var had_sel := pf.sel_sq >= 0
	pf.click(i)
	if not had_sel and pf.sel_sq == i:
		_drag = {"sq": i, "at": p, "moved": false}

func release(cam: Camera3D, p: Vector2) -> void:
	if _drag.is_empty() or game == null:
		_drag = {}
		return
	var pf := game.gamble
	var moved := bool(_drag.get("moved", false))
	var px := screen_px(cam, p)
	var i := Pinball.sq_at(PinScreen.board_of(px))
	if moved:
		if _drag.has("tray"):
			if i >= 0:
				pf.place_from_tray(int(_drag["tray"]), i)
			else:
				pf.sel_tray = -1
		elif _drag.has("sq"):
			if i >= 0 and i != int(_drag["sq"]):
				pf.click(i)
			elif PinScreen.on_shelf(px):
				pf.click_tray(-1)
			else:
				pf.sel_sq = -1
	_drag = {}
	_drag_look(pf)
