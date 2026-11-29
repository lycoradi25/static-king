class_name Powers
extends RefCounted
## 괴물 능력이 일으킨 일 (Monsters 의 event) → 돈 · 글 · 흔들림. 규칙은 판단하지 않고 보여 주기만.

var game: Game

func _init(g: Game) -> void:
	game = g

## mult = 돈 배수 (점술사 ×2). big = 큰 능력 (화면 크게 흔듦)
func show(evs: Array, mult: int = 1, big: bool = false) -> void:
	var k := 0
	var kills := 0
	for e in evs:
		var d := 0.12 * k
		match e["k"]:
			"kill":
				var v := Pieces.value(e["p"]) * mult
				if e.get("half", false):
					v = int(ceil(v / 2.0))
				if game.logging:
					game.ev_log.append({"k": "cap", "v": v, "mover": "", "look": "", "moves": game.moves_used, "again": not game.bonus.is_empty(), "power": true, "eval": game.eval_target})
				# 능력으로 잡아도 잡기 돈 (부적: 도화선 등)
				game.caps_n += 1
				var c := Charms.capture(game.run, v, {"power": true, "moves": game.moves_used, "again": not game.bonus.is_empty(), "k": game.caps_n, "eval": game.eval_target})
				v = Charms.final(game.run, c["n"])
				game.run.add(v)
				game.earned += v
				_pop(e["sq"], "%s +%d" % [T.s(e["label"]), v], d)
				if not c["hits"].is_empty():
					game.fx.emit("charm", {"hits": c["hits"], "labels": c["labels"], "delay": d})
				game.fx.emit("sfx", {"k": "capture", "delay": 0.1 + d})
				game.fx.emit("sfx", {"k": "coin", "delay": 0.25 + d})
				kills += 1
			"stun":
				_pop(e["sq"], T.s("stun"), d)
			"save":
				_pop(e["sq"], T.s(e["label"]), d)
				game.fx.emit("glow", {"amt": 0.7})
			"spawn":
				_pop(e["sq"], "+" + Pieces.name_of(e["p"], T.lang), d)
			"grow", "note":
				_pop(e["sq"], T.s(e["label"]), d)
			_:
				continue
		k += 1
	if kills > 0 or big:
		game.fx.emit("shake", {"amt": 12.0 + 3.0 * kills})
		game.fx.emit("static", {"amt": 0.35 + 0.1 * kills})
		game.say("losing")
	if big or kills >= 3:
		game.fx.emit("flash", {})
		game.machine_line = T.s("no_rule")
		game.machine_shown = 0.0

func _pop(sq_i: int, text: String, delay: float) -> void:
	game.fx.emit("pop", {"sq": sq_i, "text": text, "delay": delay})
