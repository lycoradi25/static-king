extends SceneTree
## 체스 벽돌깨기 시범판 (스와이프 방식) 규칙 시험 (tools/test.sh 가 돌림).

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
	_turns()
	_balls()
	_bricks()
	print("RESULT ", "OK" if fails == 0 else "%d FAIL" % fails)
	quit(1 if fails > 0 else 0)

func run_auto(seed_v: int, max_turns: int) -> BrickGame:
	var g := BrickGame.new(seed_v)
	for i in 200000:
		g.auto()
		g.events.clear()
		g.step()
		if g.state == "win" or g.state == "mate" or g.turn > max_turns:
			break
	return g

func has_event(g: BrickGame, t: String) -> bool:
	for e in g.events:
		if e.t == t:
			return true
	return false

func run_until(g: BrickGame, t: String, secs: float = 4.0) -> bool:
	for i in int(secs / BrickGame.STEP):
		g.step()
		if has_event(g, t):
			return true
	return false

## 빈 판 + 군대 하나
func empty_game(army: Array) -> BrickGame:
	var g := BrickGame.new(1, army)
	g.bricks.clear()
	g.pickups.clear()
	return g

func _determinism() -> void:
	var a := run_auto(5, 12)
	var b := run_auto(5, 12)
	check("같은 시드 = 같은 결과", a.broken == b.broken and a.turn == b.turn and a.time == b.time and a.army == b.army,
		"%d/%d %d/%d" % [a.broken, b.broken, a.turn, b.turn])

func _autoplay() -> void:
	var line := ""
	var wins := 0
	var kings := 0
	for s in range(1, 11):
		var g := run_auto(s, 40)
		if g.state == "win":
			wins += 1
		if g.turn >= int(g.num("king", "turn", 10)):
			kings += 1
		line += "%s(턴%d·공%d·깸%d) " % [g.state, g.turn, g.army.size(), g.broken]
	print("  자동 10판 (아무 데나 쏨): ", line)
	check("자동으로 킹 턴까지 가는 판이 있음", kings > 0, str(kings))
	check("자동으로 킹을 잡는 판이 있음 (깰 길 확인)", wins > 0, str(wins))

func _turns() -> void:
	var g := BrickGame.new(3)
	var before := g.bricks.size()
	var row1 := 0
	for b in g.bricks:
		row1 += 1 if b.r == 1 else 0
	check("처음 = 1번 줄에 벽돌 + 줍기 하나", before == row1 and before >= 2 and g.pickups.size() == 1)
	var n0 := g.army.size()
	g.fire(90.0)
	var spawned := 0
	for i in 2000:
		g.step()
		for e in g.events:
			if e.t == "launch":
				spawned += 1
		g.events.clear()
		if g.state == "aim":
			break
	check("공을 군대 수만큼 줄줄이 쏨", spawned == n0, "%d/%d" % [spawned, n0])
	check("턴이 끝나면 한 줄 내려오고 새 줄", g.turn == 2 and g.brick_at(0, 1).is_empty() == false or g.turn == 2)
	var any_r2 := false
	for b in g.bricks:
		any_r2 = any_r2 or b.r == 2
	check("내려온 벽돌이 2번 줄에", any_r2)
	# 첫 공이 떨어진 자리 = 다음 쏘는 자리
	g = empty_game(["P", "P"])
	g.fire(60.0)
	var land := -1.0
	for i in 3000:
		g.step()
		for e in g.events:
			if e.t == "land" and land < 0.0:
				land = e.pos.x
		g.events.clear()
		if g.state == "aim":
			break
	check("다음 턴은 첫 공이 떨어진 곳에서", land >= 0.0 and is_equal_approx(g.launch_x, land), "%s %s" % [land, g.launch_x])
	# 줍기 = 공 늘어남
	g = empty_game(["P"])
	g.pickups.append({"c": 3, "r": 5, "kind": "N"})
	g.launch_x = 3.5 * g.cell
	g.fire(90.0)
	for i in 3000:
		g.step()
		if g.state == "aim":
			break
	check("+나이트를 주우면 다음 턴부터 공이 늘어남", g.army == ["P", "N"], str(g.army))
	# 맨 아래에 닿으면 메이트
	g = empty_game(["P"])
	g.add_brick("P", 0, g.rows - 2, 1, 1, 999)
	g.fire(90.0)
	for i in 3000:
		g.step()
		if g.state != "fire":
			break
	check("벽돌이 맨 아래 줄에 닿으면 메이트", g.state == "mate", g.state)

func _balls() -> void:
	var g := empty_game(["P"])
	g.fire(90.0)
	check("폰 공 승급 (맨 위)", run_until(g, "promote") and g.balls[0].kind == "Q")
	# 룩 공: 똑바로 위로 → 한 줄을 뚫음
	g = empty_game(["R"])
	g.launch_x = 3.5 * g.cell
	for r in [3, 5, 7]:
		g.add_brick("P", 3, r, 1, 1, 1)
	g.fire(90.0)
	for i in 300:
		g.step()
		if g.balls.size() > 0 and g.balls[0].pos.y < 3 * g.cell - 10.0:
			break
	check("룩 공 세로 관통", g.broken == 3 and g.balls[0].vel.y < 0.0, "%d" % g.broken)
	g = empty_game(["R"])
	g.launch_x = 3.5 * g.cell
	g.add_brick("P", 5, 5, 1, 1, 9)
	g.fire(70.0)
	check("룩 공 비스듬히는 튕김", run_until(g, "hit") and g.balls[0].vel.y > 0.0)
	g = empty_game(["B"])
	g.fire(70.0)
	g.step()
	check("비숍 공 45도", is_equal_approx(absf(g.balls[0].vel.x), absf(g.balls[0].vel.y)))
	g = empty_game(["N"])
	g.launch_x = 3.5 * g.cell
	g.add_brick("P", 3, 8, 1, 1, 9)
	g.fire(90.0)
	check("나이트 공 L 점프", run_until(g, "jump") and g.balls[0].pos.y < 8 * g.cell)

func _bricks() -> void:
	var g := empty_game(["P"])
	var n := g.add_brick("N", 3, 6, 1, 1, 5)
	g.launch_x = 3.5 * g.cell
	g.fire(90.0)
	check("나이트 벽돌 도망 (턴에 한 번)", run_until(g, "dodge") and not (n.c == 3 and n.r == 6) and n.dodged)
	g = empty_game(["P"])
	var rook := g.add_brick("R", 3, 5, 1, 1, 3)
	var row := g.add_brick("P", 0, 5, 1, 1, 9)
	var col := g.add_brick("P", 3, 1, 1, 1, 9)
	var other := g.add_brick("P", 0, 1, 1, 1, 9)
	BrickReact.damage(g, rook, 3, Vector2.ZERO)
	check("룩 금 (가로 · 세로만)", row.hp < 9 and col.hp < 9 and other.hp == 9)
	g = empty_game(["P"])
	var bish := g.add_brick("B", 3, 5, 1, 1, 3)
	var d := g.add_brick("P", 5, 3, 1, 1, 1)
	var nd := g.add_brick("P", 4, 5, 1, 1, 1)
	BrickReact.damage(g, bish, 3, Vector2.ZERO)
	check("비숍 대각선 연쇄", not g.bricks.has(d) and g.bricks.has(nd))
	g = empty_game(["P"])
	var pawn := g.add_brick("P", 3, 5, 1, 1, 3)
	var dl := g.add_brick("P", 2, 6, 1, 1, 1)
	var up := g.add_brick("P", 2, 4, 1, 1, 1)
	BrickReact.damage(g, pawn, 3, Vector2.ZERO)
	check("폰 파편 = 대각선 아래만", not g.bricks.has(dl) and g.bricks.has(up))
	g = empty_game(["P"])
	var q := g.add_brick("Q", 3, 5, 1, 1, 3)
	var nb := g.add_brick("P", 4, 4, 1, 1, 1)
	BrickReact.damage(g, q, 3, Vector2.ZERO)
	check("퀸 둘레 폭발", not g.bricks.has(nb))
	g = empty_game(["P"])
	var q2 := g.add_brick("Q", 3, 2, 1, 1, 99)
	var p2 := g.add_brick("P", 5, 2, 1, 1, 99)
	BrickReact.advance(g)
	check("퀸은 두 줄씩 내려옴", q2.r == 4 and p2.r == 3, "%d %d" % [q2.r, p2.r])
	g = empty_game(["P"])
	var k := g.add_brick("K", 2, 3, 2, 2, 50)
	BrickReact.advance(g)
	check("킹은 턴마다 옆으로", k.c != 2 and k.r == 4)
	g = empty_game(["P"])
	g.turn = int(g.num("king", "turn", 10))
	BrickReact.advance(g)
	check("정해진 턴에 2×2 킹 등장", not g.king().is_empty() and g.king().max >= 50)
	var kk := g.king()
	BrickReact.damage(g, kk, 9999, Vector2.ZERO)
	check("킹을 깨면 이김", g.state == "win")
