class_name BrickTv
extends Node2D
## 체스 벽돌깨기 시범판 시작점 (scenes/brick.tscn): 게임 화면 (BrickView) 을 브라운관 TV 안에 띄움.
## 화면은 SubViewport 에 그리고, 브라운관 셰이더 (shaders/crt.gdshader: 휘어짐 · 주사선 · 번짐) 를 씌움. 둘레 = TV 몸통.

const SCREEN := Rect2(44, 26, 1192, 670)

var box: SubViewportContainer
var view: BrickView

func _ready() -> void:
	box = SubViewportContainer.new()
	box.stretch = false
	box.position = SCREEN.position
	box.size = Vector2(1280, 720)
	box.scale = SCREEN.size / Vector2(1280, 720)
	var mat := ShaderMaterial.new()
	mat.shader = load("res://shaders/crt.gdshader")
	mat.set_shader_parameter("res", Vector2(1280, 720))
	mat.set_shader_parameter("curve", 0.03)
	mat.set_shader_parameter("scan", 0.12)
	mat.set_shader_parameter("glow", 0.35)
	mat.set_shader_parameter("aberr", 0.8)
	box.material = mat
	add_child(box)
	var vp := SubViewport.new()
	vp.size = Vector2i(1280, 720)
	vp.handle_input_locally = true
	vp.render_target_update_mode = SubViewport.UPDATE_ALWAYS
	vp.canvas_item_default_texture_filter = Viewport.DEFAULT_CANVAS_ITEM_TEXTURE_FILTER_NEAREST
	box.add_child(vp)
	view = BrickView.new()
	view.tv = self
	vp.add_child(view)

func _process(_dt: float) -> void:
	var mat := box.material as ShaderMaterial
	# 크게 터질 때 화면이 살짝 지지직
	mat.set_shader_parameter("noise_amt", clampf(view.shake / 80.0, 0.0, 0.08))
	# 크게 터지면 화면이 살짝 튀어나옴 (확대 펀치) + 색 번짐
	mat.set_shader_parameter("aberr", 0.8 + view.punch * 60.0)
	var k := 1.0 + view.punch
	box.scale = SCREEN.size / Vector2(1280, 720) * k
	box.position = SCREEN.get_center() - SCREEN.size * k * 0.5
	queue_redraw()

func _draw() -> void:
	var full := Rect2(Vector2.ZERO, get_viewport_rect().size)
	draw_rect(full, Color("17130f"))
	# TV 몸통 (짙은 나무 + 플라스틱 테)
	var body := full.grow(-4.0)
	draw_rect(body, Color("3b2a1d"))
	for i in 18:
		var y := body.position.y + i * body.size.y / 18.0
		draw_line(Vector2(body.position.x, y), Vector2(body.end.x, y + 6.0), Color(0, 0, 0, 0.08), 3.0)
	var bez := SCREEN.grow(16.0)
	_round_rect(bez, 26.0, Color("15120f"))
	_round_rect(SCREEN.grow(6.0), 18.0, Color("050505"))
	# 테 윗면 반짝
	draw_line(bez.position + Vector2(30, 2), Vector2(bez.end.x - 30, bez.position.y + 2), Color(1, 1, 1, 0.07), 2.0)
	var label := "STATIC KING"
	var f: Font = view.font if view and view.font else ThemeDB.fallback_font
	draw_string(f, Vector2(SCREEN.get_center().x - 50, full.end.y - 6), label, HORIZONTAL_ALIGNMENT_LEFT, -1, 12, Color("b59a6a"))

func _round_rect(r: Rect2, rad: float, col: Color) -> void:
	var sb := StyleBoxFlat.new()
	sb.bg_color = col
	sb.set_corner_radius_all(int(rad))
	sb.corner_detail = 8
	draw_style_box(sb, r)
