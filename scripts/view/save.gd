class_name Save
extends RefCounted
## 오래 남는 기록 (user://save.cfg, 웹은 브라우저 저장소): 엔딩을 봤나 (= 하드 모드가 열렸나) · 하드 모드도 이겼나 · 튜토리얼 · 하드로 이어 갈 군대 · 이어 하기 (지금 런).

const PATH := "user://save.cfg"

static func get_flag(key: String) -> bool:
	var c := ConfigFile.new()
	if c.load(PATH) != OK:
		return false
	return bool(c.get_value("save", key, false))

static func set_flag(key: String, v: bool = true) -> void:
	var c := ConfigFile.new()
	c.load(PATH)
	c.set_value("save", key, v)
	c.save(PATH)

## 보통 모드를 깬 때의 군대 · 돈 · 부적 (하드 모드로 이어 감, 11-30). 없으면 {}
static func get_carry() -> Dictionary:
	var c := ConfigFile.new()
	if c.load(PATH) != OK:
		return {}
	var d: Variant = c.get_value("save", "carry", {})
	return d if d is Dictionary else {}

static func set_carry(d: Dictionary) -> void:
	var c := ConfigFile.new()
	c.load(PATH)
	c.set_value("save", "carry", d)
	c.save(PATH)

## 이어 하기 (상점 · 다시 도전마다 자동 저장, 11-30). 없으면 {}
static func get_run() -> Dictionary:
	var c := ConfigFile.new()
	if c.load(PATH) != OK:
		return {}
	var d: Variant = c.get_value("save", "run", {})
	return d if d is Dictionary else {}

static func set_run(d: Dictionary) -> void:
	var c := ConfigFile.new()
	c.load(PATH)
	if d.is_empty():
		if c.has_section_key("save", "run"):
			c.erase_section_key("save", "run")
	else:
		c.set_value("save", "run", d)
	c.save(PATH)
