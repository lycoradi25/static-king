extends SceneTree
## 핀볼 돈 재기 (잘 두는 사람): 기물마다 놓을 칸을 몇 번 떨어뜨려 보고 고름 (머릿속 시험 = 다른 시드), 공은 그 자리 근처로.
## 사용: godot --headless --path . -s res://tests/pinball_sim2.gd -- --days=60 --levers=2 --balls=3 --holes=2 --obst=3
const XS := [2.5, 3.5, 4.0, 4.5, 5.5]

func _clone(pb: Pinball, seed_value: int) -> Pinball:
	var c := Pinball.new(seed_value)
	c.pieces = pb.pieces.duplicate(true)
	c.holes = pb.holes.duplicate()
	c.tribe = pb.tribe.duplicate()
	c.mods = pb.mods.duplicate()
	c.flags = pb.flags.duplicate()
	return c

## 지금 판에서 x 마다 공 3개 머릿속으로 → 가장 좋은 x 와 그 값
func _best_x(pb: Pinball, nb: int, s: int) -> Array:
	var best := -1.0
	var bx := 4.0
	for x in XS:
		var tot := 0.0
		for k in 2:
			var c := _clone(pb, s + k * 31)
			for b in nb:
				tot += c.drop(x + (b - 1) * 0.15)["coins"]
		if tot > best:
			best = tot
			bx = x
	return [bx, best]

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
	var days := int(a.get("days", 60))
	var lev := int(a.get("levers", 2))
	var nb := int(a.get("balls", 3))
	var holes := int(a.get("holes", 0))
	var obst := int(a.get("obst", 0))
	var rs := RunState.new(1)
	# --army=b1:forkrider,c1:amazon (강화한 군대 = 릴 그림이 바뀜) · --tough=1 (강철 받침 부적)
	if a.has("army"):
		for kv in str(a["army"]).split(","):
			var p2 := kv.split(":")
			rs.army[Board.name_to_sq(p2[0])] = p2[1]
	var tot: Array = []
	var ends := {}
	var hits := 0
	var times := 0.0
	var rng := RandomNumberGenerator.new()
	rng.seed = 7
	for d in days:
		var pb := Pinball.new(1000 + d)
		pb.mods = {"tough": int(a.get("tough", 0))}
		pb.dig_holes(holes)
		var ob: Array = []
		for k in obst:
			ob.append("n")
		pb.scatter_obstacles(ob)
		var syms := Slot.symbols(rs)
		for l in lev:
			var res := Slot.pull(syms, rng)
			var j := Slot.judge(res)
			for k in 3:
				var s: Dictionary = res[k]
				if s["id"] == Slot.QUEEN or s["id"] == Slot.STAR:
					continue
				if a.has("auto"):
					# 자동 자리 (pinball_flow.gd AUTO 순서)
					for nm in PinballFlow.AUTO:
						var ai := Board.name_to_sq(nm)
						if pb.can_place(ai) and not pb.pieces.has(ai):
							pb.place(ai, str(s["code"]), k in j["gold"])
							break
					continue
				var best := -1.0
				var bi := -1
				var fs := pb.free_squares()
				for t in 14:
					var i: int = fs[rng.randi_range(0, fs.size() - 1)]
					var c := _clone(pb, 5)
					c.place(i, str(s["code"]), k in j["gold"])
					var v: float = _best_x(c, nb, d * 7 + t)[1]
					if v > best:
						best = v
						bi = i
				pb.place(bi, str(s["code"]), k in j["gold"])
		var bx: float = _best_x(pb, nb, d * 13 + 1)[0]
		var day := 0
		for b in nb:
			var r := pb.drop(bx + rng.randf_range(-0.2, 0.2))
			day += int(r["coins"])
			ends[r["end"]] = int(ends.get(r["end"], 0)) + 1
			hits += r["hits"].size()
			times += float(r["time"])
		tot.append(day)
	tot.sort()
	var sum := 0
	for v in tot:
		sum += v
	print("PIN2 days=%d levers=%d balls=%d holes=%d avg=%.1f p10=%d p50=%d p90=%d hits/ball=%.1f sec/ball=%.1f ends=%s" % [days, lev, nb, holes, float(sum) / days, tot[days / 10], tot[days / 2], tot[days * 9 / 10], float(hits) / (days * nb), times / (days * nb), ends])
	quit()
