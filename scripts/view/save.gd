class_name Save
extends RefCounted
## 오래 남는 기록 (user://save.cfg, 웹은 브라우저 저장소): 엔딩을 봤나 (= 하드 모드가 열렸나) · 하드 모드도 이겼나.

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
