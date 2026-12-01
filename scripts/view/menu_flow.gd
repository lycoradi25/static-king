class_name MenuFlow
extends RefCounted
## 버튼 · 단축키 · 이어 하기 (game.gd 에서 나눔, 300줄 규칙).
## 이어 하기 (11-30 사용자 "해봐"): 상점을 열 때 · 다시 도전할 때마다 군대 · 돈 · 부적을 저장 → 첫 화면 "이어 하기".
## 판 가운데서 끄면 그 판 처음부터 (그 판에 번 돈은 없음). 이기면 지움.

var g: Game
var saved := {}              # 저장된 이어 하기 ({} = 없음): {"run": snapshot, "where": "shop" | "play"}
var autosave := true         # 시험 · 화면 찍기는 끔

func _init(game: Game) -> void:
	g = game
	saved = Save.get_run()

func can_resume() -> bool:
	return not saved.is_empty()

## 지금 런을 저장 (where = 다음에 켜면 갈 곳)
func save_run(where: String) -> void:
	if not autosave:
		return
	saved = {"run": g.run.snapshot(), "where": where}
	Save.set_run(saved)

func clear_run() -> void:
	saved = {}
	if autosave:
		Save.set_run({})

## 저장된 런으로 돌아감
func resume() -> void:
	var d := saved
	g.run = RunState.new(g.rng.randi())
	g.run.restore(d.get("run", {}))
	if str(d.get("where", "play")) == "shop":
		g.shop.open()
	elif str(d.get("where", "play")) == "gamble":
		g.gamble.begin(false)
	else:
		g.start_stage()

## 누를 때마다 돈이 바뀌면 기록 (산 것 · 낸 것, PlayLog)
func press(id: String) -> void:
	var c0 := g.run.coins
	var st := g.state
	_press(id)
	if g.run.coins != c0:
		PlayLog.add(g, "spend" if g.run.coins < c0 else "gain", {"id": id, "where": Game.St.keys()[st], "d": g.run.coins - c0})

func _press(id: String) -> void:
	if id == "noop" or g.result_hold():
		return
	g.fx.emit("sfx", {"k": "click"})
	if id == "lang":
		T.lang = 1 - T.lang
		return
	if id.begins_with("mhold:") or id.begins_with("mspin:") or id.begins_with("mstake:"):
		g.mission.press(id)
		return
	var rs := g.run
	match g.state:
		Game.St.BOOT:
			if not (g.engine.available() or g.state_t > 8.0):
				return
			if id == "new_hard" and hard_unlocked():
				start_hard(Save.get_carry())
				g.gamble.begin()
			elif id == "new_run" or not can_resume():
				g.gamble.begin()
			else:
				# 빈 곳 누르기 · 스페이스 = 이어 하기
				resume()
		Game.St.PLAY:
			match id:
				"resign":
					# 한 번 더 눌러야 기권 (3초 안)
					if g.resign_t >= 0.0 and g.state_t - g.resign_t < 3.0:
						g._finish(false, "resigned")
					else:
						g.resign_t = g.state_t
				"skip": g.powers.end_bonus()
				"power": g.powers.use_power()
				_:
					if id.begins_with("cheat:"):
						g.cheat.press(id.substr(6))
		Game.St.RESULT:
			if g.result_win:
				Save.set_flag("hard_cleared" if rs.hard else "cleared")
				# 보통 모드를 깬 군대 · 돈 · 부적은 하드 모드로 이어 감 (11-30 사용자 "하드모드 갈 때 업그레이드나 돈 저장되게")
				if not rs.hard:
					Save.set_carry(rs.snapshot())
					g.has_carry = true
				clear_run()
				g.go_state(Game.St.END)
			else:
				# 14차: 5일째 밤 = 상납금. 못 내면 게임 끝 (11-30 결정 카드 "돈 마감 + 주간 미션 (섞기)")
				if Tribute.due(rs.games):
					var amt := g.mission.tribute_amount()
					if rs.coins < amt:
						g.broke = true
						PlayLog.add(g, "broke", {"tribute": amt})
						clear_run()
						g.go_state(Game.St.END)
						g.fx.emit("sfx", {"k": "lose"})
						return
					rs.coins -= amt
					g.fx.emit("pop", {"sq": -1, "text": "%s -%d" % [T.s("tribute"), amt]})
				rs.lose()
				g.gamble.begin()
		Game.St.GAMBLE:
			g.gamble.press(id)
		Game.St.SHOP:
			g.shop.press(id)
		Game.St.END:
			if id == "new_hard" and not g.broke:
				start_hard(rs.snapshot() if not rs.hard else Save.get_carry())
				g.gamble.begin()
			elif id == "new_normal":
				g.broke = false
				g.run = RunState.new(g.rng.randi())
				g.gamble.begin()

## 하드 모드 시작: carry = 보통 모드를 깬 때의 군대 · 돈 · 부적 (없으면 처음부터). 이어 가면 기계도 미리 강화
func start_hard(carry: Dictionary) -> void:
	g.run = RunState.new(g.rng.randi())
	if carry.is_empty():
		g.run.set_hard()
		return
	g.run.restore(carry)
	g.run.games = 1
	g.run.hard = false
	g.run.enemy = RunState.new(1).enemy
	g.run.offers.clear()
	g.run.set_hard(int(g.run.cfg("enemy_head_start", 2)))

## ESC · 우클릭: 열린 것을 하나씩 닫음 (11-30 사용자 "esc로 창 나간다거나")
func back() -> void:
	match g.state:
		Game.St.GAMBLE:
			g.gamble.back()
		Game.St.SHOP:
			if g.shop.back():
				g.fx.emit("sfx", {"k": "click"})
		Game.St.PLAY:
			if g.cheat.aim != "":
				g.cheat.aim = ""
			elif g.resign_t >= 0.0:
				g.resign_t = -1.0
			elif g.selected >= 0 or g.inspect >= 0:
				g.selected = -1
				g.inspect = -1
				g.targets.clear()

## 단축키: 스페이스 · 엔터 = 다음으로 (켜기 · 이어 하기 · 소개 넘기기 · 결과 · 다시 도전)
func key_next() -> void:
	match g.state:
		Game.St.BOOT: press("any")
		Game.St.INTRO:
			if g.state_t > 0.3:
				g.go_state(Game.St.PLAY)
				g.powers.show(Monsters.on_start(g.board), 1)
		Game.St.RESULT: press("next")
		Game.St.GAMBLE:
			g.gamble.key_next()
		Game.St.SHOP:
			if g.fuse.is_empty():
				press("continue")
			elif g.run.can_fuse(g.fuse["id"], g.fuse["core"], g.fuse["picks"]):
				press("fuse_ok")

## 엔딩을 봤나 (= 하드 모드가 열림)
func hard_unlocked() -> bool:
	return Save.get_flag("cleared") or Save.get_flag("hard_cleared")

## 돈 기계로 넘어갈 수 있나 → 13차에 돈 기계를 뺌 (TV 하나 + 채널)
func can_view() -> bool:
	return false
