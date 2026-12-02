extends SceneTree
## 체스 벽돌깨기 시범판 (셋째판: 벽돌 = 내 기물 · 부수면 돈) 규칙 시험 (tools/test.sh 가 돌림).

var fails := 0

func check(name: String, ok: bool, detail: String = "") -> void:
	if ok:
		print("PASS ", name)
	else:
		fails += 1
		print("FAIL ", name, "  ", detail)

func _init() -> void:
	_determinism()
	_autoplay()
	_round()
	_money()
	_foe()
	_spread()
	print("RESULT ", "OK" if fails == 0 else "%d FAIL" % fails)
	quit(1 if fails > 0 else 0)

## 자동으로 여러 판 (할당량 채우면 다음 판)
func run_auto(seed_v: int, max_rounds: int) -> BrickGame:
	var g := BrickGame.new(seed_v)
	for i in 400000:
		if g.state == "clear" and g.round_no >= max_rounds:
			break
		g.auto()
		g.events.clear()
		g.step()
		if g.state == "fail":
			break
	return g

func has_event(g: BrickGame, t: String) -> bool:
	for e in g.events:
		if e.t == t:
			return true
	return false

func run_turn(g: BrickGame) -> void:
	for i in 6000:
		g.step()
		if g.state != "fire":
			return

func empty_game() -> BrickGame:
	return BrickGame.new(1, false)

func _determinism() -> void:
	var a := run_auto(5, 3)
	var b := run_auto(5, 3)
	check("같은 시드 = 같은 결과", a.bank == b.bank and a.round_no == b.round_no and a.time == b.time and a.earned == b.earned,
		"%d/%d" % [a.bank, b.bank])

func _autoplay() -> void:
	var line := ""
	var r1 := 0
	for s in range(1, 11):
		var g := run_auto(s, 6)
		if g.round_no > 1 or g.state == "clear":
			r1 += 1
		line += "%d판%s(%d/%d) " % [g.round_no, "✓" if g.state == "clear" else "✗", g.earned, g.quota]
	print("  자동 10번 (판 · 끝 판 번 돈 / 할당량): ", line)
	check("자동으로 1판 할당량을 채우는 경우가 있음", r1 > 0, str(r1))

func _round() -> void:
	var g := BrickGame.new(3)
	var mine := 0
	var foe := 0
	for b in g.bricks:
		if b.side == "me":
			mine += 1
		else:
			foe += 1
	var army: Dictionary = g.num("mine", "army", {})
	var want := 0
	for k in army:
		want += int(army[k])
	check("판 깔기 = 내 군대 전부 + 상대 몇 개 + 줍기", mine == want and foe == int(g.num("foe", "count", 4)) and g.pickups.size() == 2,
		"%d/%d %d" % [mine, want, foe])
	var top := int(g.num("field", "row_top", 1))
	var ok := true
	for b in g.bricks:
		if b.side == "me" and b.kind == "P" and b.r < top + 2:
			ok = false
	check("폰은 맨 위 두 줄에 안 깔림", ok)
	var g2 := BrickGame.new(3)
	var same := g.bricks.size() == g2.bricks.size()
	for i in g.bricks.size():
		same = same and g.bricks[i].c == g2.bricks[i].c and g.bricks[i].r == g2.bricks[i].r
	var g3 := BrickGame.new(4)
	var diff := false
	for i in mini(g.bricks.size(), g3.bricks.size()):
		diff = diff or g.bricks[i].c != g3.bricks[i].c or g.bricks[i].r != g3.bricks[i].r
	check("배치 = 시드마다 랜덤 · 같은 시드는 같음", same and diff)
	# 공 수만큼 나가고, 턴이 줄고, 첫 공 자리에서 다음 발사
	g = empty_game()
	g.start_round()
	g.bricks.clear()
	g.pickups.clear()
	g.add_brick("P", "me", 0, 3, 99)
	var n0 := g.ball_count
	var t0 := g.turns_left
	g.fire(70.0)
	var launched := 0
	var land := -1.0
	for i in 6000:
		g.step()
		for e in g.events:
			if e.t == "launch":
				launched += 1
			if e.t == "land" and land < 0.0:
				land = e.pos.x
		g.events.clear()
		if g.state != "fire":
			break
	check("공을 공 수만큼 쏨 · 턴 하나 줄어듦", launched == n0 and g.turns_left == t0 - 1, "%d/%d" % [launched, n0])
	check("다음 턴은 첫 공이 떨어진 곳에서", land >= 0.0 and is_equal_approx(g.launch_x, land))
	# 줍기 = 공 +1
	g = empty_game()
	g.start_round()
	g.bricks.clear()
	g.pickups.clear()
	g.add_brick("P", "me", 0, 3, 99)
	g.pickups.append({"c": 3, "r": 5})
	g.launch_x = 3.5 * g.cell
	var nb := g.ball_count
	g.fire(90.0)
	run_turn(g)
	check("+공 줍기", g.ball_count == nb + 1)
	# 폰 행진 · 승급
	g = empty_game()
	var p := g.add_brick("P", "me", 2, 2, 3)
	BrickReact.march(g)
	check("폰이 위로 한 칸 · 맨 윗줄 = 퀸", p.r == 1 and p.kind == "Q" and p.max == 16)
	# 턴이 다 됐는데 할당량 못 채우면 짐 · 채우면 다음 판 할당량이 커짐
	g = empty_game()
	g.start_round()
	g.bricks.clear()
	g.pickups.clear()
	g.add_brick("P", "me", 0, 3, 999)
	g.turns_left = 1
	g.fire(80.0)
	run_turn(g)
	check("할당량 못 채우면 짐", g.state == "fail")
	g = empty_game()
	g.start_round()
	var q1 := g.quota
	g.earned = q1
	g.state = "fire"
	g.to_fire = 0
	g.step()
	g.next_round()
	check("채우면 다음 판 · 할당량 커짐 · 돈 모임", g.round_no == 2 and g.quota > q1 and g.bank == q1, "%d %d" % [g.quota, g.bank])

func _money() -> void:
	var g := empty_game()
	var r := g.add_brick("R", "me", 3, 5, 1)
	BrickReact.damage(g, r, 1, Vector2.ZERO)
	check("룩 = 5원 (첫 깸 배수 1)", g.earned == 5, str(g.earned))
	# 연쇄: 룩이 깨지며 같은 줄 폰을 깸 → 폰 돈에 배수
	g = empty_game()
	var r2 := g.add_brick("R", "me", 3, 5, 1)
	var p1 := g.add_brick("P", "me", 0, 5, 3)
	var p2 := g.add_brick("P", "me", 3, 2, 3)
	var far := g.add_brick("P", "me", 0, 2, 3)
	BrickReact.damage(g, r2, 1, Vector2.ZERO)
	check("룩 연쇄 (가로세로만) · 콤보 배수", not g.bricks.has(p1) and not g.bricks.has(p2) and g.bricks.has(far) and g.earned == 5 + 2 + 2,
		str(g.earned))
	g = empty_game()
	var k := g.add_brick("K", "me", 3, 5, 1)
	g.earned = 20
	BrickReact.damage(g, k, 1, Vector2.ZERO)
	check("내 킹을 깨면 이번 판 돈 반", g.earned == 10 and g.king_lost)
	g = empty_game()
	var b := g.add_brick("B", "me", 3, 5, 1)
	var d := g.add_brick("P", "me", 5, 3, 3)
	BrickReact.damage(g, b, 1, Vector2.ZERO)
	check("비숍 대각선 연쇄", not g.bricks.has(d))
	g = empty_game()
	var n := g.add_brick("N", "me", 3, 5, 1)
	var l := g.add_brick("P", "me", 4, 3, 3)
	var adj := g.add_brick("P", "me", 4, 5, 3)
	BrickReact.damage(g, n, 1, Vector2.ZERO)
	check("나이트 L 칸 터짐", not g.bricks.has(l) and g.bricks.has(adj))

func _foe() -> void:
	var g := empty_game()
	var fr := g.add_brick("R", "foe", 3, 5, 1)
	var m1 := g.add_brick("P", "me", 3, 2, 8)
	var m2 := g.add_brick("P", "me", 3, 1, 3)  # 퀸 뒤 = 막혀서 안 맞음
	var m3 := g.add_brick("N", "me", 6, 5, 8)
	BrickReact.damage(g, fr, 1, Vector2.ZERO)
	check("상대 룩을 깨면 공격 칸 (처음 막힌 곳까지) 의 내 벽돌이 깨짐", not g.bricks.has(m1) and not g.bricks.has(m3) and g.bricks.has(m2))
	check("상대 공격으로 깨진 내 기물 = 돈 없음", g.earned == 0, str(g.earned))
	g = empty_game()
	var fp := g.add_brick("P", "foe", 3, 3, 1)
	var dn := g.add_brick("P", "me", 4, 4, 3)
	var up := g.add_brick("P", "me", 4, 2, 3)
	BrickReact.damage(g, fp, 1, Vector2.ZERO)
	check("상대 폰 = 대각선 아래 공격", not g.bricks.has(dn) and g.bricks.has(up))
	g = empty_game()
	var fn := g.add_brick("N", "foe", 3, 5, 1)
	var ln := g.add_brick("B", "me", 1, 4, 8)
	BrickReact.damage(g, fn, 1, Vector2.ZERO)
	check("상대 나이트 = L 칸 공격", not g.bricks.has(ln))

func _spread() -> void:
	var g := empty_game()
	g.start_round()
	g.bricks.clear()
	g.pickups.clear()
	g.add_brick("P", "me", 0, 3, 99)
	g.fire(90.0)
	var xs := {}
	for i in 200:
		g.step()
	for b in g.balls:
		var a := rad_to_deg(atan2(-b.vel.y, b.vel.x))
		xs[snappedf(a, 0.1)] = true
	check("탄 퍼짐: 같은 조준에도 공 방향이 흩어짐", xs.size() > 3, str(xs.size()))
	g = empty_game()
	g.spread = 0.0
	g.start_round()
	g.bricks.clear()
	g.pickups.clear()
	g.fire(90.0)
	for i in 30:
		g.step()
	var same := true
	for b in g.balls:
		same = same and is_equal_approx(b.vel.x, g.balls[0].vel.x)
	check("퍼짐 0 = 모두 같은 방향 (강화로 줄일 수 있음)", same)
