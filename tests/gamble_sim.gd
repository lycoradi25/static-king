extends SceneTree
## 룰렛 돈 재기 (엔진 없이): 내기마다 판돈 1 당 돌려받는 돈 (기댓값) · 하루 수입.
## 사용: godot --headless --path . -s res://tests/gamble_sim.gd -- --n=4000 --games=1 --charms=piggy,slide --place=e2:e5
## 결과 1.00 = 본전. 기물 돈 (폰 +1 …) 은 판돈과 따로 "기물" 칸에.

func _init() -> void:
	var args := {}
	for a in OS.get_cmdline_user_args():
		var kv := a.trim_prefix("--").split("=", true, 1)
		args[kv[0]] = kv[1] if kv.size() > 1 else "1"
	var n := int(args.get("n", 4000))
	var rs := RunState.new(int(args.get("seed", 1)))
	rs.games = int(args.get("games", 1))
	if args.has("charms"):
		rs.charms.assign(str(args["charms"]).split(",", false))
	var b := Roulette.board_of(rs)
	for pair in str(args.get("place", "")).split(",", false):
		var pb := pair.split(":")
		var a := Board.name_to_sq(pb[0])
		var z := Board.name_to_sq(pb[1])
		var p := b.sq[z]
		b.sq[z] = b.sq[a]
		b.sq[a] = p
	var traps := Roulette.place_traps(rs, b, Roulette.trap_count(rs))
	print("판 %d · 공 %d · 함정 %s · 목표 %d" % [rs.games, Roulette.balls(rs), traps.map(func(i: int) -> String: return Board.sq_name(i)), Roulette.target(rs)])
	# 같은 공들로 모든 내기를 셈
	var ret := {}
	var piece := 0
	var eaten := 0
	var ends := {}
	for t in n:
		var used := {}
		var bs: Array = []
		for k in Roulette.balls(rs):
			var bl := Roulette.drop(rs, b, used, traps)
			bs.append(bl)
			piece += int(bl["coins"])
			if int(bl["end"]) < 0:
				eaten += 1
			else:
				ends[int(bl["end"])] = int(ends.get(int(bl["end"]), 0)) + 1
		for id in Roulette.bets():
			if Roulette.needs_sq(id):
				# 칸 · 열 · 줄: 가장 잘 맞는 자리를 미리 안다고 치지 말고 e4 · e열 · 4줄 (가운데)
				var v := Board.name_to_sq("e4")
				ret[id] = float(ret.get(id, 0.0)) + Roulette.settle(rs, id, v, 1, bs)["win"]
			else:
				ret[id] = float(ret.get(id, 0.0)) + Roulette.settle(rs, id, -1, 1, bs)["win"]
	for id in Roulette.bets():
		print("%-8s 돌려받음 %.2f" % [id, float(ret[id]) / n])
	print("기물 돈 (판마다) %.2f · 먹힌 공 %.1f%%" % [float(piece) / n, 100.0 * eaten / (n * Roulette.balls(rs))])
	var top: Array = ends.keys()
	top.sort_custom(func(x: int, y: int) -> bool: return ends[x] > ends[y])
	var tl: Array[String] = []
	for k in mini(6, top.size()):
		tl.append("%s %.0f%%" % [Board.sq_name(top[k]), 100.0 * ends[top[k]] / (n * Roulette.balls(rs))])
	print("자주 멈추는 칸: " + ", ".join(tl))
	quit(0)
