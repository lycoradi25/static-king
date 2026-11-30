class_name Machine3D
extends Node3D
## 오른쪽 기계 (14차): 위 = 핀볼판 (기울어진 체스판, TV 판보다 큼) · 아래 = 777 릴 3칸 · 오른쪽 레버 · 판 아래 = 손 (나온 기물 받침).
## 그림 + 마우스만. 규칙 · 순서는 pinball_flow.gd (game.gamble).
## 기물 = 둥근 범퍼 (원판 + 기물 그림). 내 기물 = 상아색 · 황금 = 돈 ×2 · 회색 = 잡혀 간 기물 (막기만).
## (11-30 사용자 "플레이어 기물은 직접 드래그나 클릭 두번으로 배치")

const POS := Vector3(0.95, 0.0, -1.35)
const S := 0.085                         # 판 한 칸 (m)
const BOARD_AT := Vector3(0.0, 1.36, 0.17) # 판 가운데 (기계 기준)
const TILT := -14.0
const FOCUS := Vector3(0.95, 1.1, -1.25)
const DRAG_MIN := 6.0
const REEL_Y := 0.655

var game: Game
var board_root: Node3D
var _pieces_root: Node3D
var _tray_root: Node3D
var _fx_root: Node3D
var _ball: MeshInstance3D
var _ghost: MeshInstance3D
var _reels: Array = []           # [Label3D, MeshInstance3D]
var _lever: Node3D
var _lever_t := 9.0
var _info: Label3D
var _hint: Label3D
var _marquee: Label3D
var _sig := ""
var _bump := {}                  # 칸 → 범퍼 노드 (부딪히면 통통)
var _pops: Array = []            # [Label3D, t]
var _hover := Vector2(-9, -9)    # 판 좌표
var _drag := {}                  # {"tray": k} | {"sq": i}, "at": 화면 자리, "moved"
var _drag_node: Node3D
var _trail: Array = []           # 공 꼬리 (작은 공들)
var _bits: Array = []            # 깨진 조각 [Node3D, 속도, 시간]
var _sum: Label3D                # 이번 공 번 돈

func _ready() -> void:
	position = POS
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
	# 동전 받이
	B3.box(self, Vector3(0.3, 0.08, 0.06), Vector3(0, 0.18, 0.32), dark)
	# 레버 (오른쪽)
	B3.box(self, Vector3(0.05, 0.12, 0.12), Vector3(0.475, 0.62, 0.12), chrome)
	_lever = Node3D.new()
	_lever.position = Vector3(0.51, 0.62, 0.12)
	add_child(_lever)
	B3.cyl(_lever, 0.012, 0.32, Vector3(0, 0.16, 0), chrome)
	B3.ball(_lever, 0.04, Vector3(0, 0.34, 0), B3.mat(Color(0.9, 0.12, 0.1), 0.3, 0.1))
	# 위 = 핀볼판 (뒤로 살짝 기움)
	board_root = Node3D.new()
	board_root.position = BOARD_AT
	board_root.rotation_degrees = Vector3(TILT, 0, 0)
	add_child(board_root)
	B3.box(board_root, Vector3(0.9, 0.98, 0.1), Vector3(0, 0.02, -0.06), red)
	var plane := MeshInstance3D.new()
	var qm := QuadMesh.new()
	qm.size = Vector2(8 * S, 8 * S)
	plane.mesh = qm
	var cm := StandardMaterial3D.new()
	cm.albedo_texture = B3.checker(Color(0.5, 0.54, 0.42), Color(0.2, 0.29, 0.22))
	cm.texture_filter = BaseMaterial3D.TEXTURE_FILTER_NEAREST
	cm.roughness = 0.5
	plane.material_override = cm
	plane.position = Vector3(0, -0.03, 0.0)
	board_root.add_child(plane)
	# 판 둘레 (공이 튕기는 벽) · 위 발사 줄
	for sx in [-1, 1]:
		B3.box(board_root, Vector3(0.02, 0.86, 0.04), Vector3(sx * (4 * S + 0.01), 0.02, 0.02), chrome)
	B3.box(board_root, Vector3(8 * S + 0.04, 0.02, 0.04), Vector3(0, 0.45, 0.02), chrome)
	B3.box(board_root, Vector3(8 * S, 0.006, 0.01), Vector3(0, _to_local(Vector2(4, -0.5)).y + 0.04, 0.005), B3.mat(Color(1, 0.8, 0.4), 0.5, 0.0, 0.8))
	# 1 줄 아래 = 퀸 줄 표시 · 손 받침
	B3.box(board_root, Vector3(8 * S, 0.004, 0.004), Vector3(0, _to_local(Vector2(4, 7.0)).y, 0.002), B3.mat(Color(1.0, 0.85, 0.3, 0.6)))
	B3.box(board_root, Vector3(0.86, 0.02, 0.16), Vector3(0, -0.445, 0.06), dark)
	_pieces_root = Node3D.new()
	board_root.add_child(_pieces_root)
	_tray_root = Node3D.new()
	board_root.add_child(_tray_root)
	_fx_root = Node3D.new()
	board_root.add_child(_fx_root)
	_ball = B3.ball(board_root, S * 0.19, Vector3.ZERO, B3.mat(Color(0.95, 0.95, 1.0), 0.2, 0.4, 0.35))
	_ball.visible = false
	_ghost = B3.ball(board_root, S * 0.19, Vector3.ZERO, B3.mat(Color(1, 1, 1, 0.35), 0.3))
	_ghost.visible = false
	for k in 8:
		var tb := B3.ball(board_root, S * 0.15 * (1.0 - k * 0.1), Vector3.ZERO, B3.mat(Color(1.0, 0.8, 0.4, 0.5 - k * 0.055), 0.5, 0.0, 1.0))
		tb.visible = false
		_trail.append(tb)
	_sum = B3.label(board_root, "", Vector3(0.25, 0.41, 0.03), 0.04, Color(1.0, 0.85, 0.35))
	# 꼭대기 전광판
	var top := B3.box(self, Vector3(0.9, 0.16, 0.14), Vector3(0, 1.94, 0.05), dark)
	_marquee = B3.label(top, "777", Vector3(0, 0, 0.071), 0.07, Color(1.0, 0.75, 0.3))
	var lamp := OmniLight3D.new()
	lamp.position = Vector3(0, 1.75, 0.5)
	lamp.light_color = Color(1.0, 0.9, 0.75)
	lamp.light_energy = 0.4
	lamp.omni_range = 1.4
	add_child(lamp)

## 누르면 다가가는 범위 (방 기준)
func aabb() -> AABB:
	return AABB(POS + Vector3(-0.5, 0.0, -0.35), Vector3(1.1, 2.05, 0.75))

## 판 좌표 (칸 단위, y 아래로) → 판 노드 기준 자리
static func _to_local(b: Vector2) -> Vector3:
	return Vector3((b.x - 4.0) * S, (4.0 - b.y) * S - 0.03, 0.0)

func _tray_pos(k: int) -> Vector3:
	return Vector3(-0.36 + (k % 10) * 0.08, -0.40 - (k / 10) * 0.075, 0.13)

# ---------- 매 프레임 ----------
func sync(dt: float) -> void:
	var pf := game.gamble
	var on := game.state == Game.St.GAMBLE and pf.pb != null
	_lever_t += dt
	_lever.rotation_degrees.x = 55.0 * sin(clampf(_lever_t / 0.45, 0.0, 1.0) * PI)
	_marquee.text = T.s("m_marquee") % int(game.run.stacks.get("jackpot", Pinball.num("slot", "jackpot_start", 10)))
	if not on:
		_info.text = ""
		_hint.text = ""
		_ball.visible = false
		_ghost.visible = false
		if _sig != "off":
			_sig = "off"
			_clear(_pieces_root)
			_clear(_tray_root)
		return
	_info.text = T.s("m_info") % [pf.pulls, pf.max_levers(), pf.balls_left, pf.balls_total, pf.day_won]
	if pf.done():
		_hint.text = T.s("m_hint_done")
	elif not pf.tray.is_empty():
		_hint.text = T.s("m_hint_place")
	elif pf.can_pull() and pf.pulls == 0:
		_hint.text = T.s("m_hint_pull")
	elif pf.can_drop():
		_hint.text = T.s("m_hint_drop")
	elif pf.note != "" and pf.reel_t >= PinballFlow.REEL_T:
		_hint.text = pf.note
	_sync_reels(pf)
	var sig := "%s|%s|%s|%d|%d|%s" % [str(pf.shown), str(pf.pb.holes), str(pf.tray), pf.sel_tray, pf.sel_sq, str(_drag.keys())]
	if sig != _sig:
		_sig = sig
		_rebuild(pf)
	# 공
	_ball.visible = pf.spinning()
	for k in _trail.size():
		(_trail[k] as Node3D).visible = pf.spinning() and float(pf.ball["t"]) > 0.03 * (k + 1)
	if pf.spinning():
		_ball.position = _to_local(PinTv.ball_pos(pf)) + Vector3(0, 0, S * 0.19)
		var bt := float(pf.ball["t"])
		for k in _trail.size():
			var tt := maxf(0.0, bt - 0.035 * (k + 1))
			(_trail[k] as Node3D).position = _to_local(_pos_at(pf, tt)) + Vector3(0, 0, S * 0.15)
		var got := 0
		var hs: Array = pf.ball["res"]["hits"]
		for j in mini(int(pf.ball["paid"]), hs.size()):
			got += int(hs[j]["coins"])
		_sum.text = ("+%d" % got) if got > 0 else ""
	elif not pf.done():
		_sum.text = ""
	_ghost.visible = pf.can_drop() and _hover.y < 0.0 and _hover.y > -1.3 and _hover.x > 0 and _hover.x < 8
	if _ghost.visible:
		_ghost.position = _to_local(Vector2(_hover.x, -0.5)) + Vector3(0, 0, S * 0.19)
	# 부딪힘 연출
	for h in pf.hit_log:
		var sq := int(h["sq"])
		var at: Vector2 = h["pos"]
		if _bump.has(sq) and is_instance_valid(_bump[sq]):
			(_bump[sq] as Node3D).scale = Vector3.ONE * 1.35
		if bool(h["broke"]):
			# 깨짐: 조각이 튐
			for b in 6:
				var bit := B3.box(_fx_root, Vector3(0.012, 0.012, 0.008), _to_local(Pinball.center(sq)) + Vector3(0, 0, 0.03), B3.mat(Color(0.93, 0.88, 0.76)), Vector3(randf() * 90, randf() * 90, 0))
				_bits.append([bit, Vector3(randf_range(-0.4, 0.4), randf_range(0.1, 0.5), randf_range(0.1, 0.3)), 0.0])
		if int(h["coins"]) > 0:
			var lb := B3.label(_fx_root, "+%d" % int(h["coins"]), _to_local(at) + Vector3(0, 0.02, 0.06), 0.04, Color(1.0, 0.85, 0.35))
			_pops.append([lb, 0.0])
	pf.hit_log.clear()
	for b in _bump.values():
		if is_instance_valid(b):
			(b as Node3D).scale = (b as Node3D).scale.lerp(Vector3.ONE, minf(1.0, dt * 10.0))
	for p in _pops:
		p[1] = float(p[1]) + dt
		(p[0] as Label3D).position.y += dt * 0.08
		(p[0] as Label3D).modulate.a = 1.0 - float(p[1]) / 0.9
	for p in _pops.filter(func(x: Array) -> bool: return float(x[1]) >= 0.9):
		(p[0] as Node).queue_free()
	_pops = _pops.filter(func(x: Array) -> bool: return float(x[1]) < 0.9)
	for b in _bits:
		b[2] = float(b[2]) + dt
		b[1] = (b[1] as Vector3) + Vector3(0, -1.6, 0) * dt
		(b[0] as Node3D).position += (b[1] as Vector3) * dt
		(b[0] as Node3D).rotation.z += dt * 8.0
	for b in _bits.filter(func(x: Array) -> bool: return float(x[2]) > 0.7):
		(b[0] as Node).queue_free()
	_bits = _bits.filter(func(x: Array) -> bool: return float(x[2]) <= 0.7)
	if _drag_node != null and is_instance_valid(_drag_node):
		_drag_node.position = _to_local(_hover) + Vector3(0, 0, 0.05)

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

## 공이 t 초에 있던 자리 (판 좌표)
static func _pos_at(pf: PinballFlow, t: float) -> Vector2:
	var path: PackedVector2Array = pf.ball["res"]["path"]
	var f := t * 60.0
	var k := clampi(int(f), 0, path.size() - 1)
	return path[k].lerp(path[mini(k + 1, path.size() - 1)], f - int(f))

static func _glyph(s: Dictionary) -> String:
	if s["look"] == "Q":
		return "♛"
	if s["look"] == "S":
		return "★"
	return Pieces.glyph(str(s["code"]))

func _clear(n: Node) -> void:
	for c in n.get_children():
		c.queue_free()

## 판 위 기물 · 구멍 · 손 기물을 다시 만듦 (바뀔 때만)
func _rebuild(pf: PinballFlow) -> void:
	_clear(_pieces_root)
	_clear(_tray_root)
	_bump.clear()
	_drag_node = null
	for i in pf.pb.holes:
		var c := _to_local(Pinball.center(i))
		B3.cyl(_pieces_root, S * 0.36, 0.004, c + Vector3(0, 0, 0.001), B3.mat(Color(0.8, 0.12, 0.1)), Vector3(90, 0, 0))
		B3.cyl(_pieces_root, S * 0.3, 0.006, c + Vector3(0, 0, 0.002), B3.mat(Color(0.01, 0.01, 0.01)), Vector3(90, 0, 0))
	for i in pf.shown:
		var pc: Dictionary = pf.shown[i]
		var hidden: bool = _drag.has("sq") and int(_drag["sq"]) == i and bool(_drag.get("moved", false))
		if hidden:
			continue
		var node := _token(_pieces_root, pc, _to_local(Pinball.center(i)), i == pf.sel_sq)
		_bump[i] = node
	for k in pf.tray.size():
		var t: Dictionary = pf.tray[k]
		var pc := {"code": t["code"], "gold": t["gold"], "obst": false, "hp": Pinball.new().hp_of(str(t["code"]))}
		if _drag.has("tray") and int(_drag["tray"]) == k and bool(_drag.get("moved", false)):
			_drag_node = _token(_fx_root, pc, _to_local(_hover) + Vector3(0, 0, 0.05), true)
			continue
		_token(_tray_root, pc, _tray_pos(k), k == pf.sel_tray)
	if _drag.has("sq") and bool(_drag.get("moved", false)) and pf.shown.has(int(_drag["sq"])):
		_drag_node = _token(_fx_root, pf.shown[int(_drag["sq"])], _to_local(_hover) + Vector3(0, 0, 0.05), true)

## 기물 패 하나 (둥근 범퍼 + 그림 + 남은 버팀)
func _token(parent: Node3D, pc: Dictionary, at: Vector3, sel: bool) -> Node3D:
	var root := Node3D.new()
	root.position = at
	parent.add_child(root)
	var obst := bool(pc["obst"])
	var col := Color(0.45, 0.45, 0.45) if obst else (Color(1.0, 0.78, 0.3) if bool(pc["gold"]) else Color(0.93, 0.88, 0.76))
	if sel:
		B3.cyl(root, S * 0.42, 0.004, Vector3(0, 0, 0.002), B3.mat(Color(0.5, 0.85, 1.0), 0.5, 0.0, 1.0), Vector3(90, 0, 0))
	B3.cyl(root, S * 0.34, 0.032, Vector3(0, 0, 0.016), B3.mat(col, 0.4, 0.3 if bool(pc["gold"]) else 0.0), Vector3(90, 0, 0))
	B3.cyl(root, S * 0.36, 0.006, Vector3(0, 0, 0.003), B3.mat(Color(0.15, 0.1, 0.08)), Vector3(90, 0, 0))
	var code := str(pc["code"])
	B3.label(root, Pieces.glyph(code), Vector3(0, -0.002, 0.033), S * 0.5, Color(0.12, 0.1, 0.08) if not obst else Color(0.2, 0.2, 0.2), true)
	if Pieces.badge(code) != "" and not obst:
		B3.label(root, Pieces.badge(code), Vector3(S * 0.22, S * 0.2, 0.034), S * 0.22, Color(0.1, 0.5, 0.45), true)
	if not obst:
		B3.label(root, str(int(pc["hp"])), Vector3(S * 0.26, -S * 0.24, 0.034), S * 0.2, Color(0.7, 0.2, 0.1))
	return root

# ---------- 마우스 ----------
## 화면 자리 → 판 좌표 (판 평면과 만나는 곳)
## zoff = 판보다 앞 (손 받침 기물 얼굴은 판보다 앞에 있음)
func board_at(cam: Camera3D, p: Vector2, zoff: float = 0.0) -> Vector2:
	var o := cam.project_ray_origin(p)
	var d := cam.project_ray_normal(p)
	var gx := board_root.global_transform
	var nz := gx.basis.z.normalized()
	var hit: Variant = Plane(nz, gx.origin + nz * zoff).intersects_ray(o, d)
	if hit == null:
		return Vector2(-9, -9)
	var l: Vector3 = gx.affine_inverse() * (hit as Vector3)
	return Vector2(l.x / S + 4.0, 4.0 - (l.y + 0.03) / S)

func _tray_at(b: Vector2) -> int:
	var pf := game.gamble
	var l := _to_local(b)
	for k in pf.tray.size():
		var tp := _tray_pos(k)
		if Vector2(l.x - tp.x, l.y - tp.y).length() < 0.035:
			return k
	return -1

func _on_tray_shelf(b: Vector2) -> bool:
	var l := _to_local(b)
	return l.y < -0.37 and l.y > -0.5 and absf(l.x) < 0.43

func _on_lever(cam: Camera3D, p: Vector2) -> bool:
	var o := cam.project_ray_origin(p)
	var d := cam.project_ray_normal(p)
	var box := AABB(POS + Vector3(0.43, 0.5, 0.0), Vector3(0.18, 0.5, 0.25))
	var reels := AABB(POS + Vector3(-0.33, 0.56, 0.28), Vector3(0.66, 0.2, 0.06))
	return box.intersects_ray(o, d) != null or reels.intersects_ray(o, d) != null

func motion(cam: Camera3D, p: Vector2) -> void:
	_hover = board_at(cam, p)
	if not _drag.is_empty() and p.distance_to(_drag["at"]) > DRAG_MIN and not bool(_drag.get("moved", false)):
		_drag["moved"] = true
		_sig = ""

func press(cam: Camera3D, p: Vector2) -> void:
	if game == null or game.state != Game.St.GAMBLE:
		return
	var pf := game.gamble
	if _on_lever(cam, p):
		if pf.pull():
			_lever_t = 0.0
		return
	var b := board_at(cam, p)
	_hover = b
	if b.y < 0.0 and b.y > -1.3 and b.x > 0 and b.x < 8:
		pf.drop(b.x)
		return
	var bt := board_at(cam, p, 0.16)
	var k := _tray_at(bt)
	if k >= 0:
		if pf.sel_tray != k:
			pf.click_tray(k)
		_drag = {"tray": k, "at": p, "moved": false}
		return
	if _on_tray_shelf(bt):
		pf.click_tray(-1)
		return
	var i := Pinball.sq_at(b)
	if i < 0:
		return
	var had_sel := pf.sel_tray >= 0 or pf.sel_sq >= 0
	pf.click(i)
	if not had_sel and pf.sel_sq == i:
		_drag = {"sq": i, "at": p, "moved": false}

func release(cam: Camera3D, p: Vector2) -> void:
	if _drag.is_empty() or game == null:
		_drag = {}
		return
	var pf := game.gamble
	var moved := bool(_drag.get("moved", false))
	var b := board_at(cam, p)
	var i := Pinball.sq_at(b)
	if moved:
		if _drag.has("tray"):
			if i >= 0:
				pf.place_from_tray(int(_drag["tray"]), i)
			else:
				pf.sel_tray = -1
		elif _drag.has("sq"):
			if i >= 0 and i != int(_drag["sq"]):
				pf.click(i)
			elif _on_tray_shelf(board_at(cam, p, 0.16)):
				pf.click_tray(-1)
			else:
				pf.sel_sq = -1
	_drag = {}
	_sig = ""
