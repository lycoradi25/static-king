extends Node2D
## 시작점: 방 (Room) + TV 화면 (SubViewport 속 TvScreen) + 흐름 (Game) + 효과음 (Sfx) 을 잇는다.
## 시험용 실행 인자 (디버그 빌드만): -- --shot=out/a.png --wait=3 --scene=play|shop|keep|result|boot --moves=e2e4,...

var room: Room
var vp: SubViewport
var screen: TvScreen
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
	_make_dust(layer)
	sfx = Sfx.new()
	add_child(sfx)
	game = Game.new()
	add_child(game)
	screen.game = game
	game.fx.connect(_on_fx)
	if OS.is_debug_build() and _args.has("shot"):
		_shot_flow()

func _process(_dt: float) -> void:
	room.coins = game.run.coins
	room.note = ("기계를 이겨라\n%d / %d" if T.lang == 0 else "BEAT IT\n%d / %d") % [mini(game.run.stage, game.run.stage_count()), game.run.stage_count()]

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
		"pop": screen.add_pop(d.get("sq", -1), d.get("text", ""))
		"sfx":
			if d.has("delay"):
				get_tree().create_timer(d["delay"]).timeout.connect(func() -> void: sfx.play(d["k"]))
			else:
				sfx.play(d["k"])

func _unhandled_input(e: InputEvent) -> void:
	if e is InputEventMouseMotion:
		screen.hover = room.screen_to_content(e.position)
	elif e is InputEventMouseButton and e.pressed and e.button_index == MOUSE_BUTTON_LEFT:
		var p := room.screen_to_content(e.position)
		if p.x >= 0 and p.y >= 0 and p.x <= TvScreen.W and p.y <= TvScreen.H:
			screen.click(p)
	elif e is InputEventKey and e.pressed and e.keycode == KEY_F11:
		var w := get_window()
		w.mode = Window.MODE_FULLSCREEN if w.mode != Window.MODE_FULLSCREEN else Window.MODE_WINDOWED

# ---------- 시험용 화면 찍기 ----------
func _shot_flow() -> void:
	var scene: String = _args.get("scene", "play")
	for i in 200:
		if game.engine.available():
			break
		await get_tree().create_timer(0.05).timeout
	if scene != "boot":
		if _args.has("army"):
			game.run.take(str(_args["army"]))
		if _args.has("buy"):
			game.run.coins = 100
			for id in str(_args["buy"]).split(","):
				game.run.buy(id)
			game.run.coins = int(_args.get("coins", 23))
		if _args.has("stage"):
			game.run.stage = int(_args["stage"])
		game.start_stage()
		game.state = Game.St.PLAY
		for m in str(_args.get("moves", "")).split(",", false):
			game._do_move(m, game.board.white_to_move)
			for i in 100:
				if game.state != Game.St.THINK:
					break
				await get_tree().create_timer(0.05).timeout
		if _args.has("select"):
			game.click_square(Board.name_to_sq(_args["select"]))
		match scene:
			"shop": game._open_shop()
			"pick": game._open_pick()
			"keep": game.go_state(Game.St.KEEP)
			"result": game._finish(_args.get("win", "0") == "1", "mated")
			"intro": game.start_stage()
	await get_tree().create_timer(float(_args.get("wait", 1.5))).timeout
	await RenderingServer.frame_post_draw
	var img := get_viewport().get_texture().get_image()
	img.save_png(_args["shot"])
	print("SHOT ", _args["shot"])
	get_tree().quit()
