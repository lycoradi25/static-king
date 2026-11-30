class_name MissionFlow
extends RefCounted
## 판 안의 미션 (돈 기계 아래 릴). 판이 시작되면 줄을 돌리고, 판 안 사건마다 맞는지 보고 수당을 줌.
## 첫 수 전에는 릴을 눌러 홀드 · 다시 돌리기 (돈) · 판돈 얹기. 규칙 판단 = rules/missions.gd.
## 판 중 성공 = 번 돈 (저금 규칙 그대로) · 판이 끝난 뒤 성공 (판 끝 · 버티기) = 바로 안전한 돈.

var g: Game
var lines: Array = []        # 이번 판 미션 줄 (Missions.roll)
var spins := 0               # 이번 판 다시 돌린 횟수 (값이 두 배씩)
var free_spin := false       # 단골 부적: 판마다 한 번 공짜
var total := 0               # 이번 판 미션으로 번 돈 (전광판)

func _init(game: Game) -> void:
	g = game

func reset() -> void:
	lines.clear()
	spins = 0
	total = 0
	free_spin = Charms.has(g.run, "m_regular")
	for k in Missions.lines(g.run):
		lines.append(Missions.roll(g.run))
	g.fx.emit("reels", {"lines": range(lines.size())})

func snap() -> Dictionary:
	return {"lines": lines.duplicate(true), "spins": spins, "free": free_spin, "total": total}

func unsnap(d: Dictionary) -> void:
	lines = (d["lines"] as Array).duplicate(true)
	spins = d["spins"]
	free_spin = d["free"]
	total = d["total"]

## 첫 수 전에만 손볼 수 있음
func can_tune() -> bool:
	return g.moves_used == 0 and (g.state == Game.St.PLAY or g.state == Game.St.INTRO)

func spin_price() -> int:
	return 0 if free_spin else Missions.spin_price(spins)

func press(id: String) -> void:
	var p := id.split(":")
	var i := int(p[1]) if p.size() > 1 else -1
	if i < 0 or i >= lines.size() or not can_tune():
		return
	var l: Dictionary = lines[i]
	match p[0]:
		"mhold":
			var h: Array = l["hold"]
			h[int(p[2])] = not h[int(p[2])]
		"mspin":
			var c := spin_price()
			if g.run.coins < c:
				return
			g.run.coins -= c
			if free_spin:
				free_spin = false
			else:
				spins += 1
			Missions.reroll(g.run, l)
			g.fx.emit("reels", {"lines": [i]})
			g.fx.emit("sfx", {"k": "static"})
		"mstake":
			# 판돈: 0 → 2 → 5 → 10 → 0 (돌려받음)
			var ss := Missions.stakes()
			var now := int(l["stake"])
			var k := ss.find(now)
			var nxt := ss[k + 1] if k + 1 < ss.size() else 0
			if now == 0:
				nxt = ss[0]
			g.run.coins += now
			if g.run.coins < nxt:
				nxt = 0
			g.run.coins -= nxt
			l["stake"] = nxt
			g.fx.emit("sfx", {"k": "coin"})

# ---------- 사건 ----------
## 내가 잡음 (to = 잡은 칸, cap = 잡힌 기계 기물, mover = 잡은 내 기물)
func on_capture(to: int, cap: String, mover: String) -> void:
	for i in lines.size():
		var l: Dictionary = lines[i]
		if not _open(l):
			continue
		var w := str(l["w"])
		if w == "w_cap" or (w == "w_first" and g.caps_n == 1):
			var code := mover if str(l["side"]) == "me" else cap
			if Missions.piece_ok(str(l["pc"]), code) and Missions.at_ok(str(l["at"]), int(l["v"]), to):
				_win(i, to)
		if w == "w_first" and g.caps_n == 1 and str(l["st"]) == "":
			_lose(i, to)

## 기계가 내 기물을 잡음
func on_lost(to: int, cap: String) -> void:
	for i in lines.size():
		var l: Dictionary = lines[i]
		if not _open(l):
			continue
		if str(l["w"]) == "w_lose" and Missions.piece_ok(str(l["pc"]), cap) and Missions.at_ok(str(l["at"]), int(l["v"]), to):
			_win(i, to)
		elif str(l["sp"]) == "s_clean":
			_lose(i, to)

## 내가 체크함 (to = 둔 칸, mover = 둔 기물)
func on_check(to: int, mover: String) -> void:
	for i in lines.size():
		var l: Dictionary = lines[i]
		if not _open(l):
			continue
		if str(l["w"]) == "w_check" and Missions.piece_ok(str(l["pc"]), mover) and Missions.at_ok(str(l["at"]), int(l["v"]), to):
			_win(i, to)
		elif str(l["sp"]) == "s_blitz":
			_win(i, to)

## 전술 (fork …)
func on_tactic(kind: String, sq: int) -> void:
	for i in lines.size():
		var l: Dictionary = lines[i]
		if _open(l) and str(l["sp"]) == "s_fork" and kind == "fork":
			l["prog"] = int(l["prog"]) + 1
			if int(l["prog"]) >= int(l["n"]):
				_win(i, sq)

## 저금
func on_bank() -> void:
	for i in lines.size():
		var l: Dictionary = lines[i]
		if _open(l) and str(l["w"]) == "w_bank" and Missions.board_has(g.board, l, true):
			_win(i, -1)

## 내 수 하나 (mover = 움직인 기물)
func on_my_move(mover: String) -> void:
	var n := g.moves_used
	for i in lines.size():
		var l: Dictionary = lines[i]
		if not _open(l):
			continue
		match str(l["sp"]):
			"s_survive", "s_clean":
				l["prog"] = n
				if n >= int(l["n"]):
					_win(i, -1)
			"s_still":
				if Missions.piece_ok(str(l["pc"]), mover):
					_lose(i, -1)
				else:
					l["prog"] = n
					if n >= int(l["n"]):
						_win(i, -1)
			"s_blitz":
				l["prog"] = n
				if n >= int(l["n"]) and not g.board.in_check():
					_lose(i, -1)

## 판 끝: 메이트 · 판 끝 미션, 남은 줄은 실패 (저주 벌금)
func on_end(white_won: bool, reason: String) -> void:
	for i in lines.size():
		var l: Dictionary = lines[i]
		if not _open(l):
			continue
		var ok := false
		match str(l["w"]):
			"w_mate":
				var k := g.board.king_sq(false)
				ok = white_won and reason == "mated" and Missions.at_ok(str(l["at"]), int(l["v"]), k)
			"w_end":
				ok = Missions.board_has(g.board, l, true)
		if str(l["sp"]) == "s_survive":
			ok = g.moves_used >= int(l["n"])
		if ok:
			_win(i, -1, true)
		else:
			_lose(i, -1)

# ---------- 돈 ----------
func _open(l: Dictionary) -> bool:
	return str(l["st"]) == ""

func _win(i: int, sq: int, safe: bool = false) -> void:
	var l: Dictionary = lines[i]
	var chained := false
	for o in lines:
		if str(o["st"]) == "ok":
			chained = true
	l["st"] = "ok"
	var n := Missions.pay(g.run, l, chained)
	total += n
	if g.logging:
		g.ev_log.append({"k": "mission", "v": n, "id": "%s%s" % [l["w"], l["sp"]], "moves": g.moves_used})
	g.money.viewers += 1
	var label := T.s("mission_ok") % (i + 1)
	if safe:
		n = Charms.final(g.run, n)
		g.run.add(n)
		g.money.back += n
		g.fx.emit("pop", {"sq": sq, "text": "%s +%d" % [label, n], "delay": 0.5})
	else:
		g.money.pay(sq, label, n, 0.2)
	g.fx.emit("mission", {"i": i, "ok": true, "n": n})
	g.fx.emit("glow", {"amt": 1.0})
	g.fx.emit("sfx", {"k": "win", "delay": 0.3})
	# 만점: 모든 줄 성공
	if Charms.has(g.run, "m_full") and lines.all(func(o: Dictionary) -> bool: return str(o["st"]) == "ok"):
		var b := total * int(Charms.val("m_full", "amt", 1))
		g.run.add(b)
		g.money.back += b
		g.fx.emit("pop", {"sq": -1, "text": "%s +%d" % [Charms.name_of("m_full", T.lang), b], "delay": 0.9})
		g.fx.emit("charm", {"hits": Charms.slots_of(g.run, "m_full"), "labels": ["+%d" % b], "delay": 0.9})

func _lose(i: int, sq: int) -> void:
	var l: Dictionary = lines[i]
	l["st"] = "fail"
	var f := mini(g.run.coins, Missions.fine(g.run, l))
	if f > 0:
		g.run.coins -= f
		g.fx.emit("pop", {"sq": sq, "text": "%s -%d" % [Missions._nm("b_curse", T.lang), f], "delay": 0.4})
	g.fx.emit("mission", {"i": i, "ok": false, "n": -f})

## 전광판에 보일 줄 (성공 · 실패 · 남음)
func counts() -> Vector3i:
	var v := Vector3i.ZERO
	for l in lines:
		match str(l["st"]):
			"ok": v.x += 1
			"fail": v.y += 1
			_: v.z += 1
	return v
