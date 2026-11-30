class_name B3
extends RefCounted
## 3D 방 만들기 도우미 (14차): 상자 · 원기둥 · 공 · 글 · 재질. 각진 모양 위주 (블렌더 없이 고도 기본 모양으로).

static var _mats := {}
static var _font_ui: Font
static var _font_piece: Font

static func mat(col: Color, rough: float = 0.85, metal: float = 0.0, emit: float = 0.0) -> StandardMaterial3D:
	var key := "%s|%.2f|%.2f|%.2f" % [col.to_html(), rough, metal, emit]
	if _mats.has(key):
		return _mats[key]
	var m := StandardMaterial3D.new()
	m.albedo_color = col
	m.roughness = rough
	m.metallic = metal
	if col.a < 1.0:
		m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	if emit > 0.0:
		m.emission_enabled = true
		m.emission = col
		m.emission_energy_multiplier = emit
	_mats[key] = m
	return m

static func box(parent: Node, size: Vector3, pos: Vector3, m: Material, rot: Vector3 = Vector3.ZERO) -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	var bm := BoxMesh.new()
	bm.size = size
	mi.mesh = bm
	mi.material_override = m
	mi.position = pos
	mi.rotation_degrees = rot
	parent.add_child(mi)
	return mi

## 원기둥 (기본 축 = 위아래 y). rot 으로 눕힘
static func cyl(parent: Node, radius: float, height: float, pos: Vector3, m: Material, rot: Vector3 = Vector3.ZERO, sides: int = 24) -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	var cm := CylinderMesh.new()
	cm.top_radius = radius
	cm.bottom_radius = radius
	cm.height = height
	cm.radial_segments = sides
	cm.rings = 1
	mi.mesh = cm
	mi.material_override = m
	mi.position = pos
	mi.rotation_degrees = rot
	parent.add_child(mi)
	return mi

static func ball(parent: Node, radius: float, pos: Vector3, m: Material) -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	var sm := SphereMesh.new()
	sm.radius = radius
	sm.height = radius * 2.0
	sm.radial_segments = 16
	sm.rings = 8
	mi.mesh = sm
	mi.material_override = m
	mi.position = pos
	parent.add_child(mi)
	return mi

static func font_ui() -> Font:
	if _font_ui == null:
		_font_ui = load("res://assets/fonts/Galmuri11-Bold.ttf")
	return _font_ui

static func font_piece() -> Font:
	if _font_piece == null:
		_font_piece = load("res://assets/fonts/DejaVuSans.ttf")
	return _font_piece

## 글 (평평하게 붙음, +z 를 봄). height = 글자 높이 (m)
static func label(parent: Node, text: String, pos: Vector3, height: float, col: Color, piece: bool = false) -> Label3D:
	var l := Label3D.new()
	l.text = text
	l.font = font_piece() if piece else font_ui()
	l.font_size = 64
	l.pixel_size = height / 64.0
	l.modulate = col
	l.outline_size = 0
	l.position = pos
	l.shaded = false
	l.double_sided = false
	l.texture_filter = BaseMaterial3D.TEXTURE_FILTER_LINEAR
	parent.add_child(l)
	return l

## 8 × 8 체스판 무늬 그림 (칸마다 한 점, 가까이 보면 또렷하게)
static func checker(light: Color, dark: Color) -> ImageTexture:
	var img := Image.create(8, 8, false, Image.FORMAT_RGB8)
	for y in 8:
		for x in 8:
			img.set_pixel(x, y, light if (x + y) % 2 == 0 else dark)
	return ImageTexture.create_from_image(img)
