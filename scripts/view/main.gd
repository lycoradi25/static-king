extends Node2D
## 시작점: 방 (Room) + TV 화면 (SubViewport 속 TvScreen) + 흐름 (Game) + 효과음 (Sfx) 을 잇는다.
## 시험용 실행 인자 (디버그 빌드만): -- --shot=out/a.png --wait=3 --scene=play|shop|result|intro|boot
##   --buy=n_nrider@g1 (산 것) · --army=g1:forkrider,e2:mortar (칸에 바로) · --select=g1 · --moves=e2e4,...
##   --fuse=fuse_nuke@e2:d2,f2 (합체 고르는 중) · --hover=x,y (마우스 자리) · --drag=g1:f3 (끌어서 두기)

var room: Room
var vp: SubViewport
var screen: TvScreen
var money_screen: MoneyScreen    # 오른쪽 돈 기계 화면 (11-30)
var game: Game
var sfx: Sfx
var dust: CPUParticles2D
var _args := {}

func _ready() -> void:
	for a in OS.get_cmdline_user_args():
		var kv := a.trim_prefix("--").split("=", true, 1)
		_args[kv[0]] = kv[1] if kv.size() > 1 else "1"
	if OS.get_locale_language() != "ko":
		T.lang = 1
	if _args.has("lang"):
		T.lang = int(_args["lang"])
	var layer := CanvasLayer.new()
	add_child(layer)
	room = Room.new()
	layer.add_child(room)
	vp = SubViewport.new()
	vp.size = Vector2i(TvScreen.W, TvScreen.H)
	vp.transparent_bg = false
	vp.render_target_update_mode = SubViewport.UPDATE_ALWAYS
	vp.canvas_item_default_texture_filter = Viewport.DEFAULT_CANVAS_ITEM_TEXTURE_FILTER_NEAREST
	add_child(vp)
	screen = TvScreen.new()
	vp.add_child(screen)
	room.setup(vp)
	var vp2 := SubViewport.new()
	vp2.size = Vector2i(int(Cabinet.DISP.x), int(Cabinet.DISP.y))
	vp2.render_target_update_mode = SubViewport.UPDATE_ALWAYS
	vp2.canvas_item_default_texture_filter = Viewport.DEFAULT_CANVAS_ITEM_TEXTURE_FILTER_NEAREST
	add_child(vp2)
	money_screen = MoneyScreen.new()
	vp2.add_child(money_screen)
	room.setup_money(vp2)
	_make_dust(layer)
	sfx = Sfx.new()
	add_child(sfx)
	game = Game.new()
	add_child(game)
	screen.game = game
	money_screen.game = game
	room.game = game
	game.fx.connect(_on_fx)
	if OS.is_debug_build() and _args.has("shot"):
		_shot_flow()

func _process(_dt: float) -> void:
	room.coins = game.run.coins
	room.can_pan = game.menu.can_view()
	if not room.can_pan:
		game.view = "tv"
	room.pan_to = 1.0 if game.view == "money" else 0.0
	room.run = game.run
	room.note = ("기계를 이겨라\n도전 %d" if T.lang == 0 else "BEAT IT\nTRY %d") % game.run.games

func _make_dust(layer: CanvasLayer) -> void:
	dust = CPUParticles2D.new()
	dust.amount = 70
	dust.lifetime = 9.0
	dust.preprocess = 9.0
	dust.emission_shape = CPUParticles2D.EMISSION_SHAPE_RECTANGLE
	dust.emission_rect_extents = Vector2(700, 400)
	dust.position = Vector2(640, 360)
	dust.direction = Vector2(0.3, -1)
	dust.spread = 60.0
	dust.gravity = Vector2(0, 2)
	dust.initial_velocity_min = 3.0
	dust.initial_velocity_max = 10.0
	dust.scale_amount_min = 1.0
	dust.scale_amount_max = 2.5
	dust.color = Color(1.0, 0.9, 0.7, 0.10)
	layer.add_child(dust)

func _on_fx(kind: String, d: Dictionary) -> void:
	match kind:
		"shake": room.shake = maxf(room.shake, d.get("amt", 6.0))
		"static": room.noise = maxf(room.noise, d.get("amt", 0.8))
		"glow": room.glow = maxf(room.glow, d.get("amt", 1.0))
		"flash": screen.flash = 1.0
		"reels":
			# 미션 릴이 돎 (판 시작 · 다시 돌리기)
			for l in d.get("lines", []):
				if int(l) < room.reel_spin.size():
					room.reel_spin[int(l)] = Cabinet.SPIN
			sfx.play("static")
		"mission":
			# 미션 성공 · 실패 → 위 전광판이 번쩍임
			var ok: bool = d.get("ok", true)
			room.led_ok = ok
			room.led_i = int(d.get("i", 0))
			room.led_n = int(d.get("n", 0))
			room.led_msg = T.s("m_led_hit") % [room.led_i + 1, room.led_n] if ok else T.s("m_led_miss") % (room.led_i + 1)
			room.led_msg_t = 2.6 if ok else 1.4
			if ok:
				room.drop = 1.0
		"lever":
			room.lever = 1.0
			money_screen.spin = 0.6
			sfx.play("static")
		"pop":
			var dl: float = d.get("delay", 0.0)
			if dl > 0.0:
				get_tree().create_timer(dl).timeout.connect(func() -> void: screen.add_pop(d.get("sq", -1), d.get("text", "")))
			else:
				screen.add_pop(d.get("sq", -1), d.get("text", ""))
		"charm":
			# 부적이 터짐 → 벽의 스티커가 흔들림
			var dl2: float = d.get("delay", 0.0)
			var hs: Array = d.get("hits", [])
			var ls: Array = d.get("labels", [])
			for k in hs.size():
				var i: int = hs[k]
				var lb: String = ls[k] if k < ls.size() else ""
				# 여러 부적이 터지면 차례로 (클로버핏처럼 하나씩)
				var at := dl2 + 0.12 * k
				# 소리도 하나씩, 차례로 음이 올라감 (11-30)
				var pitch := minf(2.2, 1.0 + 0.12 * k)
				if at > 0.0:
					get_tree().create_timer(at).timeout.connect(func() -> void:
						room.hit(i, lb)
						sfx.play("charm", pitch))
				else:
					room.hit(i, lb)
					sfx.play("charm", pitch)
		"sfx":
			if d.has("delay"):
				get_tree().create_timer(d["delay"]).timeout.connect(func() -> void: sfx.play(d["k"]))
			else:
				sfx.play(d["k"])

## 마우스: 왼쪽 = 누르기 · 끌기 · 두 번 누르기 (트리에서 사기), 오른쪽 = 닫기 (ESC 와 같음)
## 키: ESC 닫기 · 스페이스/엔터 다음으로 · Z/백스페이스 되돌리기 (상점) · F11 전체 화면 (11-30 사용자 "편의성 개선하자")
func _unhandled_input(e: InputEvent) -> void:
	var on_money := room.pan > 0.5
	if e is InputEventMouseMotion:
		room.mouse = e.position
		if on_money:
			money_screen.motion(Cabinet.to_content(room, e.position))
		else:
			screen.motion(room.screen_to_content(e.position))
	elif e is InputEventMouseButton and e.button_index == MOUSE_BUTTON_LEFT and e.pressed and room.can_pan and Cabinet.arrow_rect(room).has_point(e.position):
		game.press("view")
	elif e is InputEventMouseButton and e.button_index == MOUSE_BUTTON_LEFT and e.pressed and on_money:
		# 돈 기계: 레버 = 다시 뽑기 · 화면 = 버튼
		var rh := Cabinet.reel_hit(room, e.position)
		if Cabinet.lever_rect(room).grow(10).has_point(e.position) and game.state == Game.St.SHOP:
			game.press("reroll")
		elif rh != "":
			game.press(rh)
		else:
			var mp := Cabinet.to_content(room, e.position)
			if mp.x >= 0 and mp.y >= 0 and mp.x <= Cabinet.DISP.x and mp.y <= Cabinet.DISP.y:
				money_screen.click(mp)
	elif e is InputEventMouseButton and e.button_index == MOUSE_BUTTON_LEFT and not on_money:
		var p := room.screen_to_content(e.position)
		if not e.pressed:
			screen.release(p)
		elif p.x >= 0 and p.y >= 0 and p.x <= TvScreen.W and p.y <= TvScreen.H:
			screen.click(p, e.double_click)
	elif e is InputEventMouseButton and e.button_index == MOUSE_BUTTON_RIGHT and e.pressed:
		game.back()
	elif e is InputEventKey and e.pressed and not e.echo:
		match e.keycode:
			KEY_F11:
				var w := get_window()
				w.mode = Window.MODE_FULLSCREEN if w.mode != Window.MODE_FULLSCREEN else Window.MODE_WINDOWED
			KEY_ESCAPE:
				game.back()
			KEY_TAB:
				game.press("view")
			KEY_SPACE, KEY_ENTER, KEY_KP_ENTER:
				game.key_next()
			KEY_Z, KEY_BACKSPACE:
				if game.state == Game.St.SHOP:
					game.shop.do_undo()

# ---------- 시험용 화면 찍기 ----------
func _shot_flow() -> void:
	var scene: String = _args.get("scene", "play")
	game.menu.autosave = false
	# --resume=7 : 첫 화면에 "이어 하기 (도전 7)" 가 있는 척
	game.menu.saved = {"run": {"games": int(_args["resume"])}, "where": "shop"} if _args.has("resume") else {}
	for i in 200:
		if game.engine.available():
			break
		await get_tree().create_timer(0.05).timeout
	if _args.has("unlock"):
		Save.set_flag("cleared", true)
	# 화면 찍기는 튜토리얼 없이 (--tut 이면 처음부터)
	game.tut.step = "select" if _args.has("tut") else ""
	if scene != "boot":
		if _args.has("hard"):
			# --hard=4 = 하드 모드 + 4판 진 뒤 (기계 강화가 2번)
			game.run.set_hard()
			for k in int(_args["hard"]):
				game.run.lose()
		if _args.has("buy"):
			# --buy=n_h@g1,q_a@d1
			game.run.coins = 1000
			for pair in str(_args["buy"]).split(","):
				var bits := pair.split("@")
				game.run.buy(bits[0], Board.name_to_sq(bits[1]))
		if _args.has("army"):
			for pair in str(_args["army"]).split(","):
				var bits := pair.split(":")
				if bits[1] == "-":
					game.run.army.erase(Board.name_to_sq(bits[0]))
				else:
					game.run.army[Board.name_to_sq(bits[0])] = bits[1]
		if _args.has("charms"):
			game.run.charms.assign(str(_args["charms"]).split(",", false))
		if _args.has("offers"):
			game.run.games = maxi(game.run.games, 3)
			game.run.roll_offers()
		# --games=3 (사기 버튼은 2판부터) · --slots=8 · --stock=2 · --debt=24
		if _args.has("games"):
			game.run.games = int(_args["games"])
		if _args.has("slots"):
			game.run.slots = int(_args["slots"])
		game.run.stock = int(_args.get("stock", 0))
		game.run.debt = int(_args.get("debt", 0))
		game.run.coins = int(_args.get("coins", 23))
		game.start_stage()
		game.state = Game.St.PLAY
		game.powers.show(Monsters.on_start(game.board))
		for m in str(_args.get("moves", "")).split(",", false):
			game._do_move(m, game.board.white_to_move)
			for i in 100:
				if game.state != Game.St.THINK:
					break
				await get_tree().create_timer(0.05).timeout
		if scene == "shop":
			game._open_shop()
			# --tab=store (가게 칸) · --isel=stock (가게에서 누른 것)
			game.shop_tab = str(_args.get("tab", "charm"))
			game.store_sel = str(_args.get("isel", ""))
		# --cards=jam:2,freeze:1 (돈 기계에서 산 카드)
		for pair in str(_args.get("cards", "")).split(",", false):
			var cb := pair.split(":")
			game.run.cards[cb[0]] = int(cb[1])
		# --view=money (돈 기계 화면) · --mtab=mission|slot|store
		if _args.get("view", "") == "money":
			game.view = "money"
			game.money_tab = str(_args.get("mtab", "slot"))
			room.pan = 1.0
			room.pan_to = 1.0
		# --aim=freeze (적 기물 고르는 중) · --hint=g1f3 (묻기 답)
		if _args.has("aim"):
			game.cheat.aim = str(_args["aim"])
		if _args.has("hint"):
			game.cheat.hint = str(_args["hint"])
		if _args.has("select"):
			game.click_square(Board.name_to_sq(_args["select"]))
		if _args.has("node"):
			game.press("node:" + str(_args["node"]))
		if _args.has("fuse"):
			var fb := str(_args["fuse"]).split("@")
			var fc := fb[1].split(":")
			game.shop_sel = Board.name_to_sq(fc[0])
			game.fuse = {"id": fb[0], "core": game.shop_sel, "picks": []}
			if fc.size() > 1:
				for n in fc[1].split(",", false):
					game.click_square(Board.name_to_sq(n))
		if _args.has("drag"):
			# --drag=g1:f3 = 마우스로 끌어서 두기 (누름 → 움직임 → 놓음)
			var dg := str(_args["drag"]).split(":")
			var a := screen.sq_center(Board.name_to_sq(dg[0]))
			var z := screen.sq_center(Board.name_to_sq(dg[1]))
			screen.click(a)
			screen.motion(a.lerp(z, 0.5))
			screen.motion(z)
			screen.release(z)
			print("DRAG ", game.last_move)
		if _args.has("charmhit"):
			# --charmhit = 부적이 터지는 모습 (차례로)
			_on_fx("charm", {"hits": [0, 1, 2], "labels": ["+2", "+3", "×3"]})
			_on_fx("pop", {"sq": Board.name_to_sq("d5"), "text": "+15"})
		if _args.has("mouse"):
			var mv := str(_args["mouse"]).split(",")
			room.mouse = Vector2(float(mv[0]), float(mv[1]))
		if _args.has("hover"):
			var hv := str(_args["hover"]).split(",")
			screen.hover = Vector2(float(hv[0]), float(hv[1]))
		if _args.has("earned"):
			game.earned = int(_args["earned"])
			game.banked = int(_args.get("banked", 0))
			game.run.coins += game.earned
		match scene:
			"result": game._finish(_args.get("win", "0") == "1", "mated")
			"intro": game.start_stage()
			"end": game.go_state(Game.St.END)
	await get_tree().create_timer(float(_args.get("wait", 1.5))).timeout
	await RenderingServer.frame_post_draw
	var img := get_viewport().get_texture().get_image()
	img.save_png(_args["shot"])
	print("SHOT ", _args["shot"])
	get_tree().quit()
