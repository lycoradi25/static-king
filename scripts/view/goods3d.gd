class_name Goods3D
extends Node3D
## 손에 잡히는 것들 (12-01 사용자 "대국 끝나면, 오른 쪽 777머신과 티켓과 공을 받아서 그걸 넣어서 돌린단 느낌" ·
## "핀볼에서 돈도 클로버 핏처럼 짤랑거리게 돈 나오는 곳에서 나오게"):
## 1. 대국에 지면 (판을 잠깐 보여 준 뒤) TV 옆에 붙은 배출함 틈에서 레버 티켓이 나오고 쇠공은 컵으로 굴러 나옴
##    (12-01 사용자 "TV에서 물건 나오는 곳 따로 만들어 슬롯머신과 TV 사이 … TV랑 딱 붙어있는 느낌")
## 2. 아침: 티켓 · 쇠공이 릴 아래 받침대로 (12-01 "받침대 777머신 아래쪽에 배치") → 쇠공은 저절로 통에 부어짐 ·
##    티켓은 레버 하나에 하나씩 구멍으로 (넣으면 초록 불)
## 3. 핀볼 돈: 공이 끝나면 맨 아래 배출구로 와르르 (큰돈 = 큰 동전 · 오래) + 그동안 카메라가 배출구로 (12-01 "아래쪽 개찰구?에 돈 나오며 화면 거기 클로즈업")
##    → 하루가 끝나면 책상 동전 더미로
## 규칙은 PinballFlow (tomorrow · tix_wait · balls_wait · payout) 에 묻기만 함.

# 기계 기준 자리 (machine3d.gd 와 같은 좌표)
const SLOT := Vector3(-0.39, 0.6, 0.305)
const HOPPER := Vector3(-0.54, 0.5, 0.2)
const HOLDER := Vector3(0.0, 0.47, 0.36)   # 받침대 (릴 바로 아래, 앞으로 튀어나옴) = 남은 티켓 · 붓기 전 쇠공
const TRAY := Vector3(0.0, 0.15, 0.39)     # 동전 배출구 받이 (맨 아래, 무릎 높이)
const TRAY_W := 0.5
const TRAY_D := 0.16
const CHUTE := Vector3(0.0, 0.26, 0.305)
const COIN_MAX := 90

var game: Game
var machine: Machine3D
var room: Room3D
var _items: Array = []        # 티켓 · 쇠공 [{"node", "kind", "v", "a": 출발, "b": 도착, "t", "dur", "arc", "die"}]
var _mode := ""               # "" | "desk" | "shelf"
var _hopper_root: Node3D
var _hopper_n := -1
var _hopper_lb: Label3D
var _coins: Array = []        # [{"node", "vel", "rest", "b": 칸}]
var _heights: Array[float] = []
var _slot_lamp: MeshInstance3D
var _lamp_on := -1
var _clink_t := 0.0
var _sweep: Array = []        # 책상으로 쓸려 가는 동전 [{"node", "a", "b", "t"}]

func _ready() -> void:
	var chrome := B3.mat(Color(0.8, 0.8, 0.78), 0.25, 0.9)
	var dark := B3.mat(Color(0.04, 0.04, 0.04), 0.6)
	# 티켓 구멍 (릴 왼쪽) + 불 (빨강 = 잠김 · 초록 = 티켓 들어감)
	B3.box(machine, Vector3(0.11, 0.05, 0.012), SLOT, chrome)
	B3.box(machine, Vector3(0.085, 0.008, 0.014), SLOT, dark)
	_slot_lamp = B3.ball(machine, 0.011, SLOT + Vector3(0.0, 0.037, 0.0), B3.mat(Color(1.0, 0.2, 0.1), 0.4, 0.0, 2.0))
	B3.label(machine, "TICKET", SLOT + Vector3(0, -0.04, 0.008), 0.016, Color(1.0, 0.85, 0.45))
	# 쇠공 통 (왼쪽 옆, 유리 기둥)
	B3.box(machine, Vector3(0.1, 0.02, 0.1), HOPPER, chrome)
	B3.box(machine, Vector3(0.12, 0.03, 0.03), HOPPER + Vector3(0.07, 0.0, 0.0), chrome)
	B3.cyl(machine, 0.055, 0.3, HOPPER + Vector3(0, 0.16, 0), B3.mat(Color(0.7, 0.85, 1.0, 0.18), 0.1, 0.0))
	B3.cyl(machine, 0.058, 0.015, HOPPER + Vector3(0, 0.315, 0), chrome)
	_hopper_root = Node3D.new()
	_hopper_root.position = HOPPER
	machine.add_child(_hopper_root)
	_hopper_lb = B3.label(machine, "", HOPPER + Vector3(0, -0.035, 0.06), 0.022, Color(1.0, 0.85, 0.45))
	# 받침대 (릴 아래)
	B3.box(machine, Vector3(0.64, 0.015, 0.13), HOLDER, chrome)
	B3.box(machine, Vector3(0.64, 0.025, 0.008), HOLDER + Vector3(0, 0.012, 0.062), chrome)
	# 동전 배출구 (맨 아래) + 받이
	B3.box(machine, Vector3(0.2, 0.06, 0.012), CHUTE + Vector3(0, 0, 0.002), chrome)
	var fl := TRAY + Vector3(0, -0.005, 0)
	B3.box(machine, Vector3(TRAY_W, 0.01, TRAY_D), fl, chrome)
	B3.box(machine, Vector3(TRAY_W, 0.045, 0.01), fl + Vector3(0, 0.02, TRAY_D * 0.5), chrome)
	B3.box(machine, Vector3(0.01, 0.045, TRAY_D), fl + Vector3(-TRAY_W * 0.5, 0.02, 0), chrome)
	B3.box(machine, Vector3(0.01, 0.045, TRAY_D), fl + Vector3(TRAY_W * 0.5, 0.02, 0), chrome)
	B3.box(machine, Vector3(0.16, 0.035, 0.016), CHUTE + Vector3(0, 0, 0.004), dark)
	_heights.resize(10)
	_heights.fill(0.0)

# ---------- 매 프레임 ----------
func sync(dt: float) -> void:
	if game == null:
		return
	var pf := game.gamble
	var st := game.state
	if st == Game.St.RESULT and not game.result_win and not game.result_hold() and not game.broke:
		if _mode != "desk":
			_print_desk(pf)
	elif st == Game.St.GAMBLE and pf.pb != null:
		if _mode == "desk":
			_to_shelf(pf)
		elif _mode == "":
			_build_shelf(pf)
		_sync_insert(pf)
		_sync_hopper(pf)
		_sync_lamp(pf)
		_sync_coins(dt, pf)
	elif _mode != "":
		_clear_items()
	if st != Game.St.GAMBLE and not _coins.is_empty():
		_start_sweep()
	_animate(dt)
	_animate_sweep(dt)

# ---------- 1. 책상에 받기 ----------
func _tv_slot() -> Vector3:
	return Room3D.DISP_SLIT

func _print_desk(pf: PinballFlow) -> void:
	_clear_items()
	_mode = "desk"
	var tm := pf.tomorrow()
	var k := 0
	var tk: Array = tm["tickets"]
	# 티켓 = 배출함 틈에서 나와 앞 책상에 부채꼴로 · 쇠공 = 아래 컵으로 굴러 나옴
	for j in tk.size():
		var n := _ticket(str(tk[j]))
		var to := Vector3(-0.17 + j * 0.075, 0.762 + j * 0.002, -0.5 + (j % 2) * 0.015)
		_fly(n, "ticket", tk[j], _tv_slot(), to, 0.5, 0.06, 0.25 + 0.3 * k)
		k += 1
	var bl: Array = tm["balls"]
	var cup := Room3D.DISP_CUP
	for j in bl.size():
		var n := _ball(str(bl[j]))
		var a := float(j) * 2.4
		var to := cup + Vector3(cos(a) * (0.0 if j == 0 else 0.03), 0.022 + (j / 6) * 0.03, sin(a) * (0.0 if j == 0 else 0.025))
		_fly(n, "ball", bl[j], Room3D.DISP_BALL, to, 0.35, 0.01, 0.25 + 0.3 * k)
		k += 1

func _ticket(kind: String) -> Node3D:
	var col := {"red": Color(0.85, 0.15, 0.12), "gold": Color(1.0, 0.78, 0.25)}.get(kind, Color(0.95, 0.92, 0.82)) as Color
	var n := B3.box(self, Vector3(0.1, 0.003, 0.05), Vector3.ZERO, B3.mat(col, 0.8))
	var lb := B3.label(n, "레버" if T.lang == 0 else "LEVER", Vector3(0, 0.003, 0), 0.022, Color(0.1, 0.06, 0.04))
	lb.rotation_degrees = Vector3(-90, 0, 0)
	n.visible = false
	return n

func _ball(code: String) -> Node3D:
	var n := B3.ball(self, 0.02, Vector3.ZERO, B3.mat(Color(0.95, 0.78, 0.45) if code != "" else Color(0.88, 0.88, 0.92), 0.3, 0.55))
	if code != "":
		var lb := B3.label(n, Pieces.glyph(code), Vector3(0, 0.03, 0), 0.028, Color(1.0, 0.85, 0.5), true)
		lb.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	n.visible = false
	return n

## 날아가기: wait 초 뒤 a → b (dur 초, arc = 위로 솟는 높이)
func _fly(n: Node3D, kind: String, v: Variant, a: Vector3, b: Vector3, dur: float, arc: float, wait: float, die := false) -> Dictionary:
	var it := {"node": n, "kind": kind, "v": v, "a": a, "b": b, "t": 0.0, "dur": dur, "arc": arc, "die": die, "wait": wait}
	n.position = a
	_items.append(it)
	return it

# ---------- 2. 아침: 선반 → 구멍 · 통 ----------
func _shelf_at(kind: String, j: int) -> Vector3:
	if kind == "ticket":
		return machine.to_global(HOLDER + Vector3(-0.25 + j * 0.065, 0.01 + j * 0.003, -0.01 + (j % 2) * 0.01))
	return machine.to_global(HOLDER + Vector3(0.05 + (j % 6) * 0.042, 0.03, -0.02 + (j / 6) * 0.042))

func _to_shelf(pf: PinballFlow) -> void:
	_mode = "shelf"
	var tj := 0
	var bj := 0
	var keep: Array = []
	for it in _items:
		var n: Node3D = it["node"]
		var j := tj if it["kind"] == "ticket" else bj
		if it["kind"] == "ticket":
			tj += 1
		else:
			bj += 1
		n.visible = true
		it["a"] = n.position
		it["b"] = _shelf_at(it["kind"], j)
		it["t"] = 0.0
		it["dur"] = 0.55
		it["arc"] = 0.25
		it["wait"] = 0.05 * (tj + bj)
		keep.append(it)
	_items = keep
	# 이어 하기 등으로 수가 다르면 새로 만듦
	if tj != pf.tix_wait.size() or bj != pf.balls_wait.size():
		_clear_items()
		_build_shelf(pf)

func _build_shelf(pf: PinballFlow) -> void:
	_mode = "shelf"
	for j in pf.tix_wait.size():
		var n := _ticket(str(pf.tix_wait[j]))
		var p := _shelf_at("ticket", j)
		_fly(n, "ticket", pf.tix_wait[j], p, p, 0.01, 0.0, 0.0)
	for j in pf.balls_wait.size():
		var n := _ball(str(pf.balls_wait[j]))
		var p := _shelf_at("ball", j)
		_fly(n, "ball", pf.balls_wait[j], p, p, 0.01, 0.0, 0.0)

## 넣은 만큼 선반 것을 구멍 · 통으로 날림
func _sync_insert(pf: PinballFlow) -> void:
	var tn := 0
	var bn := 0
	for it in _items:
		if it["die"]:
			continue
		if it["kind"] == "ticket":
			tn += 1
		elif it["kind"] == "ball":
			bn += 1
	for it in _items:
		if it["die"]:
			continue
		var n: Node3D = it["node"]
		if it["kind"] == "ticket" and tn > pf.tix_wait.size():
			tn -= 1
			_send(it, n, machine.to_global(SLOT + Vector3(0, 0, 0.02)), 0.35)
		elif it["kind"] == "ball" and bn > pf.balls_wait.size():
			bn -= 1
			_send(it, n, machine.to_global(HOPPER + Vector3(0, 0.34, 0)), 0.4)

func _send(it: Dictionary, n: Node3D, to: Vector3, dur: float) -> void:
	it["a"] = n.position
	it["b"] = to
	it["t"] = 0.0
	it["dur"] = dur
	it["arc"] = 0.12
	it["wait"] = 0.0
	it["die"] = true

## 쇠공 통: 넣었고 아직 안 떨어뜨린 공
func _sync_hopper(pf: PinballFlow) -> void:
	var n := pf.balls_left
	if n == _hopper_n:
		return
	_hopper_n = n
	for c in _hopper_root.get_children():
		c.queue_free()
	var m := B3.mat(Color(0.88, 0.88, 0.92), 0.3, 0.55)
	for k in mini(n, 10):
		B3.ball(_hopper_root, 0.022, Vector3(((k % 2) - 0.5) * 0.03, 0.035 + k * 0.03, ((k / 2) % 2 - 0.5) * 0.012), m)
	_hopper_lb.text = ("공 %d" if T.lang == 0 else "BALLS %d") % n if n > 0 or pf.loading() else ""

func _clear_items() -> void:
	for it in _items:
		var n: Node3D = it["node"]
		if is_instance_valid(n):
			n.queue_free()
	_items.clear()
	_mode = ""
	_hopper_n = -1

func _animate(dt: float) -> void:
	for it in _items.duplicate():
		var n: Node3D = it["node"]
		if float(it["wait"]) > 0.0:
			it["wait"] = float(it["wait"]) - dt
			if float(it["wait"]) <= 0.0:
				n.visible = true
				if _mode == "desk":
					game.fx.emit("sfx", {"k": "click" if it["kind"] == "ticket" else "move"})
			continue
		n.visible = true
		if float(it["t"]) >= 1.0:
			continue
		it["t"] = minf(1.0, float(it["t"]) + dt / maxf(0.01, float(it["dur"])))
		var u := ease(float(it["t"]), -1.8)
		n.position = (it["a"] as Vector3).lerp(it["b"], u) + Vector3(0, sin(u * PI) * float(it["arc"]), 0)
		if it["kind"] == "ticket":
			n.rotation_degrees.y = (1.0 - u) * 25.0 - 8.0 if _mode == "desk" else lerpf(n.rotation_degrees.y, Machine3D.YAW, u)
		if float(it["t"]) >= 1.0 and bool(it["die"]):
			n.queue_free()
			_items.erase(it)

# ---------- 3. 동전 받이 ----------
func _sync_lamp(pf: PinballFlow) -> void:
	var on := 1 if pf.free_left > 0 else 0
	if on == _lamp_on:
		return
	_lamp_on = on
	_slot_lamp.material_override = B3.mat(Color(0.2, 1.0, 0.35) if on == 1 else Color(1.0, 0.2, 0.1), 0.4, 0.0, 2.5)

func _sync_coins(dt: float, pf: PinballFlow) -> void:
	# 공이 다 끝나고 (릴도 멈춘 뒤) 모인 돈을 한꺼번에: 큰돈 = 큰 동전 (●10 · ●5) · 많을수록 오래 쏟아짐
	if pf.payout > 0 and pf.balls.is_empty() and pf.reel_t >= PinballFlow.REEL_T:
		var d := pf.payout
		pf.payout = 0
		var spawned := 0
		while d > 0 and spawned < 70:
			var v := 10 if d >= 60 else (5 if d >= 15 else 1)
			d -= v
			_spawn_coin(v, spawned)
			spawned += 1
		machine.pay_t = 1.0 + minf(1.6, spawned * 0.04)
	_clink_t = maxf(0.0, _clink_t - dt)
	for c in _coins:
		if bool(c["rest"]):
			continue
		var n: Node3D = c["node"]
		if float(c["wait"]) > 0.0:
			c["wait"] = float(c["wait"]) - dt
			continue
		n.visible = true
		var vel: Vector3 = c["vel"]
		vel.y -= 3.2 * dt
		c["vel"] = vel
		n.position += vel * dt
		var lo := TRAY + Vector3(-TRAY_W * 0.5 + 0.02, 0, -TRAY_D * 0.5 + 0.02)
		var hi := TRAY + Vector3(TRAY_W * 0.5 - 0.02, 1, TRAY_D * 0.5 - 0.02)
		n.position.x = clampf(n.position.x, lo.x, hi.x)
		n.position.z = clampf(n.position.z, lo.z, hi.z)
		var b := clampi(int((n.position.x - lo.x) / (hi.x - lo.x) * 10.0), 0, 9)
		var rest_y := TRAY.y + 0.004 + _heights[b]
		if n.position.y <= rest_y and vel.y < 0.0:
			n.position.y = rest_y
			c["rest"] = true
			_heights[b] = minf(_heights[b] + 0.005, 0.05)
			n.rotation_degrees = Vector3(randf_range(-12, 12), randf_range(0, 360), randf_range(-12, 12))
			if _clink_t <= 0.0:
				_clink_t = 0.05
				game.fx.emit("sfx", {"k": "coin"})
	while _coins.size() > COIN_MAX:
		var old: Dictionary = _coins.pop_front()
		(old["node"] as Node3D).queue_free()

func _spawn_coin(v: int, k: int) -> void:
	var r := 0.026 if v >= 10 else (0.021 if v >= 5 else 0.016)
	var col := Color(1.0, 0.82, 0.35) if v >= 10 else (Color(0.85, 0.85, 0.8) if v >= 5 else Color(0.95, 0.72, 0.3))
	var n := B3.cyl(machine, r, 0.005, CHUTE + Vector3(randf_range(-0.05, 0.05), 0.0, 0.02), B3.mat(col, 0.3, 0.85), Vector3(90, 0, 0), 14)
	n.visible = false
	_coins.append({"node": n, "vel": Vector3(randf_range(-0.3, 0.3), randf_range(0.0, 0.25), randf_range(0.15, 0.5)), "rest": false, "wait": 0.35 + 0.035 * k})

## 하루가 끝나면 받이의 동전을 책상 동전 더미로
func _start_sweep() -> void:
	var to := room.coin_spot()
	for k in _coins.size():
		var n: Node3D = _coins[k]["node"]
		var g := n.global_position
		n.reparent(self)
		n.global_position = g
		_sweep.append({"node": n, "a": g, "b": to + Vector3(randf_range(-0.03, 0.03), 0, randf_range(-0.03, 0.03)), "t": -0.015 * k})
	_coins.clear()
	_heights.fill(0.0)

func _animate_sweep(dt: float) -> void:
	for s in _sweep.duplicate():
		s["t"] = float(s["t"]) + dt / 0.7
		var n: Node3D = s["node"]
		if float(s["t"]) <= 0.0:
			continue
		var u := ease(minf(1.0, float(s["t"])), -1.6)
		n.global_position = (s["a"] as Vector3).lerp(s["b"], u) + Vector3(0, sin(u * PI) * 0.3, 0)
		if float(s["t"]) >= 1.0:
			n.queue_free()
			_sweep.erase(s)
