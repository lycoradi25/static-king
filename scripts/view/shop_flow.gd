class_name ShopFlow
extends RefCounted
## 상점 흐름 (질 때): 내 기물 고르기 → 진화 트리 → 사기 · 합체 / 부적 사기 · 팔기 / 되돌리기. game.gd 에서 나눔 (300줄 규칙).
## 고른 칸 · 트리 상태는 Game 에 둠 (화면이 읽음). 규칙 판단은 RunState.

var g: Game
var undo: Array = []         # 산 것 되돌리기 (이 상점 안에서만): RunState.snapshot() 들

func _init(game: Game) -> void:
	g = game

func open() -> void:
	g.board = Board.from_fen(g.run.start_fen(g.run.mods))
	g.last_move = ""
	g.shop_sel = -1
	g.fuse = {}
	g.tree_root = ""
	g.tree_node = ""
	undo.clear()
	g.go_state(Game.St.SHOP)
	g.store_sel = ""
	g.menu.save_run("shop")
	g.analyze()
	g.tut.on_shop()

func click(i: int) -> void:
	g.fx.emit("sfx", {"k": "click"})
	if not g.fuse.is_empty():
		var picks: Array = g.fuse["picks"]
		if i in picks:
			picks.erase(i)
		elif g.run.can_pick(g.fuse["id"], g.fuse["core"], picks, i):
			picks.append(i)
		return
	g.shop_sel = i if g.run.army.has(i) else -1
	g.tree_root = ""
	g.tree_node = ""
	if g.shop_sel >= 0:
		g.tut.on_shop_select()

func press(id: String) -> void:
	var rs := g.run
	var before := [rs.army.duplicate(), rs.enemy.duplicate(), rs.mods.duplicate()]
	_press(id)
	# 군대 · 기계 · 가게 효과가 바뀌었으면 판을 다시 놓고 평가 막대를 다시 잼 (11-30 사용자 "기물 업그레이드 하고 바로 올라가는게 보이도록")
	if g.state == Game.St.SHOP and (rs.army != before[0] or rs.enemy != before[1] or rs.mods != before[2]):
		g.board = Board.from_fen(rs.start_fen(rs.mods))
		g.analyze()
	# 산 것 · 판 것도 바로 저장 (이어 하기). 다시 도전은 start_stage 가 저장
	if id != "continue" and g.state == Game.St.SHOP:
		g.menu.save_run("shop")

func _press(id: String) -> void:
	var rs := g.run
	if id.begins_with("node:"):
		var code := id.substr(5)
		g.tree_node = code
		# 처음 기물 (예: 폰 → 나이트) 은 접혀 있음 → 누르면 그 기물부터 나무를 다시 그림
		if Pieces.tier(code) == 0 and code != g.tree_top():
			g.tree_root = code
		return
	if id.begins_with("buynode:"):
		# 트리 더블 클릭 = 바로 사기 (합체면 재료 고르기로) (11-30 사용자 "테크트리 더블 클릭해도 구매가 되는")
		var code2 := id.substr(8)
		g.tree_node = code2
		var up := direct_id(code2)
		if up == "":
			return
		if up.begins_with("fuse_"):
			start_fuse(up)
		else:
			buy(up)
		return
	match id:
		"tree_back":
			g.tree_root = ""
			g.tree_node = ""
		"tree_close":
			g.shop_sel = -1
			g.tree_root = ""
			g.tree_node = ""
		"fuse_ok":
			if not g.fuse.is_empty():
				var before := rs.snapshot()
				if rs.fuse(g.fuse["id"], g.fuse["core"], g.fuse["picks"]):
					undo.append(before)
					# 희생의 제단: 합체마다 돈 + 잡기 돈 쌓임
					var alt := Charms.on_fuse(rs)
					if alt > 0:
						rs.add(alt)
						g.fx.emit("charm", {"hits": Charms.slots_of(rs, "altar"), "labels": ["+%d" % alt]})
					var core: int = g.fuse["core"]
					g.fuse = {}
					g.fx.emit("shake", {"amt": 12.0})
					g.fx.emit("static", {"amt": 0.8})
					bought(core)
		"fuse_cancel":
			g.fuse = {}
		"undo":
			do_undo()
		"reroll":
			var before4 := rs.snapshot()
			if rs.reroll():
				undo.append(before4)
				g.fx.emit("lever", {})
				g.fx.emit("sfx", {"k": "click"})
				g.fx.emit("static", {"amt": 0.4})
		"slot":
			var before5 := rs.snapshot()
			if rs.buy_slot():
				undo.append(before5)
				g.fx.emit("sfx", {"k": "coin"})
				g.fx.emit("glow", {"amt": 0.5})
		"tab_charm", "tab_store":
			g.shop_tab = id.substr(4)
		"continue":
			g.fuse = {}
			undo.clear()
			g.tut.on_continue()
			g.start_stage()
		_:
			if id.begins_with("up:") and g.shop_sel >= 0:
				buy(id.substr(3))
			elif id.begins_with("fuse:") and g.shop_sel >= 0:
				start_fuse(id.substr(5))
			elif id.begins_with("charm:"):
				var before2 := rs.snapshot()
				if rs.buy_charm(id.substr(6)):
					undo.append(before2)
					g.fx.emit("sfx", {"k": "coin"})
					g.fx.emit("glow", {"amt": 0.6})
					g.fx.emit("charm", {"hits": [rs.charms.size() - 1], "labels": ["NEW"]})
			elif id.begins_with("sell:"):
				var before3 := rs.snapshot()
				if rs.sell_charm(int(id.substr(5))) >= 0:
					undo.append(before3)
					g.fx.emit("sfx", {"k": "coin"})
			elif id.begins_with("mtab:"):
				g.money_tab = id.substr(5)
			elif id.begins_with("stake:"):
				g.bet_stake = int(id.substr(6))
			elif id.begins_with("bet:"):
				var bp := id.split(":")
				var before7 := rs.snapshot()
				if Store.bet(rs, bp[1], bp[2], g.bet_stake):
					undo.append(before7)
					g.fx.emit("sfx", {"k": "coin"})
					g.fx.emit("glow", {"amt": 0.4})
			elif id.begins_with("isel:"):
				g.store_sel = id.substr(5)
			elif id.begins_with("ibuy:"):
				var it := id.substr(5)
				g.store_sel = it
				var before6 := rs.snapshot()
				if Store.buy(rs, it, g.eval_target):
					undo.append(before6)
					g.fx.emit("sfx", {"k": "coin"})
					g.fx.emit("glow", {"amt": 0.6})
					if it == "devil_deal" or it == "loan":
						g.fx.emit("shake", {"amt": 10.0})
						g.fx.emit("static", {"amt": 0.7})
			elif id.begins_with("cleft:") or id.begins_with("cright:"):
				var k := int(id.split(":")[1])
				rs.move_charm(k, -1 if id.begins_with("cleft:") else 1)

## 트리에서 이 기물이 지금 바로 살 수 있는 것이면 그 id
func direct_id(code: String) -> String:
	var cur: String = g.run.army.get(g.shop_sel, "")
	if cur == "" or g.tree_top() != cur:
		return ""
	for c in g.run.children(cur):
		if c[0] == code:
			return c[1]
	return ""

func buy(up: String) -> void:
	var before := g.run.snapshot()
	if g.run.buy(up, g.shop_sel):
		undo.append(before)
		bought(g.shop_sel)

func start_fuse(fid: String) -> void:
	var rs := g.run
	g.fuse = {"id": fid, "core": g.shop_sel, "picks": []}
	# 재료가 하나뿐인 칸은 미리 골라 둠 (같은 재료가 딱 필요한 만큼 있을 때)
	for m in rs.mats(fid):
		var have: Array[int] = []
		for i in rs.army:
			if i != g.shop_sel and rs.army[i] == m:
				have.append(i)
		if have.size() == rs.mats(fid).count(m):
			for i in have:
				if not i in g.fuse["picks"]:
					g.fuse["picks"].append(i)

func do_undo() -> void:
	if undo.is_empty():
		return
	g.run.restore(undo.pop_back())
	g.fuse = {}
	g.tree_root = ""
	g.tree_node = ""
	if not g.run.army.has(g.shop_sel):
		g.shop_sel = -1
	g.board = Board.from_fen(g.run.start_fen(g.run.mods))
	g.analyze()
	g.fx.emit("sfx", {"k": "click"})
	g.fx.emit("static", {"amt": 0.3})

func bought(i: int) -> void:
	g.tree_root = ""
	g.tree_node = ""
	g.board = Board.from_fen(g.run.start_fen(g.run.mods))
	g.fx.emit("sfx", {"k": "coin"})
	g.fx.emit("glow", {"amt": 0.6})
	g.fx.emit("pop", {"sq": i, "text": Pieces.name_of(g.run.army[i], T.lang)})
	g.tut.on_buy()

## ESC · 우클릭: 하나씩 닫기. 닫은 게 있으면 true
func back() -> bool:
	if not g.fuse.is_empty():
		g.fuse = {}
		return true
	if g.tree_root != "":
		g.tree_root = ""
		g.tree_node = ""
		return true
	if g.tree_node != "":
		g.tree_node = ""
		return true
	if g.shop_sel >= 0:
		g.shop_sel = -1
		return true
	return false
