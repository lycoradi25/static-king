extends SceneTree
## 부적 시뮬레이션: 봇 대국 기록 (tests/econ.gd --log=) 을 부적을 낀 채로 다시 셈 → 부적마다 한 판에 더 버는 돈 · 값을 몇 판에 뽑나.
## 진짜 규칙 코드 (Charms) 를 그대로 씀. 사용: godot --headless --path . -s res://tests/charm_sim.gd -- --logs=a.json,b.json [--builds]
## 가정: 판 시작 돈 20 · 산 횟수 6 · 패배의 기억은 판마다 쌓임 (지는 판만 있음)

var games: Array = []   # [[사건 …], …]

func _init() -> void:
	var args := {}
	for a in OS.get_cmdline_user_args():
		var kv := a.trim_prefix("--").split("=", true, 1)
		args[kv[0]] = kv[1] if kv.size() > 1 else "1"
	for path in str(args.get("logs", "")).split(",", false):
		var d: Variant = JSON.parse_string(FileAccess.get_file_as_string(path))
		var cur: Array = []
		for e in d:
			if e["k"] == "start":
				cur = []
			elif e["k"] == "end":
				cur.append(e)
				if int(e["moves"]) > 3:
					games.append(cur)
				cur = []
			else:
				cur.append(e)
	print("SIM games=%d" % games.size())
	var base := _avg([])
	print("SIM base %.1f /판" % base)
	var rows: Array = []
	for id in Charms.all():
		var v := _avg([id]) - base
		var p := int(Charms.val(id, "price", 5))
		rows.append([id, v, p, (p / v) if v > 0.05 else 99.0])
	rows.sort_custom(func(a: Array, b: Array) -> bool: return a[1] > b[1])
	for r in rows:
		print("SIM %-11s %-2s +%5.1f /판  값 %2d  → %4.1f판에 뽑음" % [r[0], Charms.rarity(r[0]), r[1], r[2], r[3]])
	if args.has("builds"):
		var builds := {
			"사냥 (현상금·금테·큰사냥)": ["bounty", "frame", "biggame"],
			"사냥 모임 (모임·현상금·눈덩이)": ["guild", "bounty", "snowball"],
			"기병 (기병대·금테·현상금)": ["frame", "cavalry", "bounty"],
			"금고 (저금통·모래시계·패배의기억)": ["piggy", "hourglass", "scar"],
			"금고+거북 (금테·거북·저금통)": ["frame", "turtle", "piggy"],
			"행운 (주사위·편자·복권)": ["dice", "horseshoe", "lottery"],
			"저주 (유리대포·현상금·큰사냥)": ["glass", "bounty", "biggame"],
			"악마 (악마·현상금·금테)": ["devil", "frame", "bounty"],
			"전술 (쌍갈래·숨은손·확성기)": ["twofork", "hiddenhand", "megaphone"],
			"무지개 (무지개·저금통·현상금·주사위·확성기)": ["rainbow", "piggy", "bounty", "dice", "megaphone"],
			"5칸 사냥 (금테·큰사냥·현상금·모임·눈덩이)": ["frame", "biggame", "bounty", "guild", "snowball"],
		}
		for k in builds:
			print("SIM 빌드 %-40s %5.1f /판 (기본의 ×%.1f)" % [k, _avg(builds[k]), _avg(builds[k]) / base])
	quit(0)

## 부적 목록으로 기록을 다시 셈: 한 판 평균 (진 뒤 잃은 돈까지 뺀 순수익)
func _avg(charms: Array) -> float:
	var rs := RunState.new(42)
	rs.charms.assign(charms)
	var total := 0
	for gi in games.size():
		var evs: Array = games[gi]
		rs.coins = 20
		rs.bought = 6
		var earned := Charms.final(rs, Charms.on_start(rs)["n"])
		var start_bonus := earned
		earned = 0
		var banked := 0
		var every := Charms.bank_every(rs)
		var end_e: Dictionary = evs.back()
		var moves := int(end_e["moves"])
		var k := 0
		var banks := 0
		var next_bank := every
		var pieces := 15
		for e in evs:
			var m := int(e.get("moves", 0))
			while m > next_bank:
				banks += 1
				earned += Charms.final(rs, Charms.bank_pay(rs, banks, pieces)["n"])
				banked = earned
				next_bank += every
			match e["k"]:
				"cap":
					k += 1
					var c := Charms.capture(rs, int(e["v"]), {"mover": e.get("mover", ""), "look": e.get("look", ""), "moves": m, "again": e.get("again", false), "k": k, "eval": float(e.get("eval", 0.0)), "power": e.get("power", false)})
					earned += Charms.final(rs, c["n"])
				"tac":
					earned += Charms.final(rs, Charms.tactic(rs, e["kind"], int(e["v"]))["n"])
				"lost":
					earned -= Charms.on_lost_piece(rs)
					pieces = maxi(0, pieces - 1)
				"bank":
					pieces = int(e.get("pieces", pieces))
		while moves >= next_bank:
			banks += 1
			earned += Charms.final(rs, Charms.bank_pay(rs, banks, pieces)["n"])
			banked = earned
			next_bank += every
		var pct := Charms.loss_pct(rs)
		var lost := 0
		if not end_e["win"]:
			lost = maxi(0, int(ceil((earned - banked) * pct / 100.0))) - Charms.insurance_pay(rs)
		total += start_bonus + earned - lost
		Charms.on_end(rs, bool(end_e["win"]))
		rs.charms.assign(charms)   # 시한폭탄은 판마다 새로 (한 판 값어치를 봄)
	return float(total) / maxf(1.0, games.size())
