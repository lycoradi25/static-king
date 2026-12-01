extends SceneTree
## 핀볼 돈 재기 (엔진 없이): 처음 군대에서 하루 레버 N 번 → 기물을 판에 흩어 놓고 공 N 개.
## 사용: godot --headless --path . -s res://tests/pinball_sim.gd -- --days=200 --levers=3 --balls=3
func _init() -> void:
	var a := {}
	for s in OS.get_cmdline_user_args():
		var kv := s.trim_prefix("--").split("=")
		a[kv[0]] = kv[1] if kv.size() > 1 else "1"
		if kv[0] == "set":
			# --set=ball.gravity:7 (cfg 숫자를 이 시험에서만 바꿈)
			var p := kv[1].split(":")
			var sk := p[0].split(".")
			Pinball.cfg().set_value(sk[0], sk[1], float(p[1]))
	var days := int(a.get("days", 200))
	var lev := int(a.get("levers", 3))
	var nb := int(a.get("balls", 3))
	var holes := int(a.get("holes", 0))
	var obst := int(a.get("obst", 0))
	var rs := RunState.new(1)
	var tot: Array = []
	var ends := {}
	var hits := 0
	var times := 0.0
	var mults := 0.0
	var rng := RandomNumberGenerator.new()
	rng.seed = 7
	for d in days:
		var pb := Pinball.new(1000 + d)
		pb.dig_holes(holes)
		var ob: Array = []
		for k in obst:
			ob.append("n")
		pb.scatter_obstacles(ob)
		var syms := Slot.symbols(rs)
		var day := 0
		for l in lev:
			var res := Slot.pull(syms, rng)
			var j := Slot.judge(res)
			for k in 3:
				var s: Dictionary = res[k]
				if s["id"] == Slot.QUEEN or s["id"] == Slot.STAR:
					continue
				var fs := pb.free_squares().filter(func(i: int) -> bool: return i >= 8 and i < 56)
				if fs.is_empty():
					continue
				var at: int = fs[rng.randi_range(0, fs.size() - 1)]
				if a.has("auto"):
					# --auto = 게임의 저절로 자리 (PinballFlow.AUTO) 순서대로
					for nm in PinballFlow.AUTO:
						var q := Board.name_to_sq(nm)
						if pb.can_place(q) and not pb.pieces.has(q):
							at = q
							break
				pb.place(at, str(s["code"]), k in j["gold"])
		for b in nb:
			var r := pb.drop(rng.randf_range(0.5, 7.5))
			day += int(r["coins"])
			ends[r["end"]] = int(ends.get(r["end"], 0)) + 1
			hits += r["hits"].size()
			times += float(r["time"])
			mults += float(r.get("best_mult", 1.0))
		tot.append(day)
	tot.sort()
	var sum := 0
	for v in tot:
		sum += v
	print("PIN days=%d levers=%d balls=%d avg=%.1f p10=%d p50=%d p90=%d hits/ball=%.1f sec/ball=%.1f mult=%.2f ends=%s" % [days, lev, nb, float(sum) / days, tot[days / 10], tot[days / 2], tot[days * 9 / 10], float(hits) / (days * nb), times / (days * nb), mults / (days * nb), ends])
	# 결정적인가
	var p1 := Pinball.new(5)
	var p2 := Pinball.new(5)
	for p in [p1, p2]:
		p.place(27, "n"); p.place(36, "b"); p.place(20, "r"); p.place(43, "p")
	print("SAME ", p1.drop(3.3)["coins"] == p2.drop(3.3)["coins"])
	quit()
