extends Node
## 存档 + 设置。都落 user:// 下的 JSON / cfg，不依赖任何插件。

signal saved(slot: int)
signal loaded(slot: int)

const SETTINGS_PATH := "user://settings.json"

var settings := {
	"lang": "zh",
	"window_mode": 0,      # 0 窗口 / 1 全屏
	"volume": 1.0,
	"mute": false,
}


func _ready() -> void:
	load_settings()


# --------------------------------------------------------------- 设置
func load_settings() -> void:
	if not FileAccess.file_exists(SETTINGS_PATH):
		return
	var d = JSON.parse_string(FileAccess.get_file_as_string(SETTINGS_PATH))
	if not (d is Dictionary):
		return
	for k in settings.keys():
		if d.has(k):
			var want: Variant = settings[k]
			var got: Variant = d[k]
			if typeof(want) == TYPE_INT:
				settings[k] = int(got)
			elif typeof(want) == TYPE_FLOAT:
				settings[k] = float(got)
			elif typeof(want) == TYPE_BOOL:
				settings[k] = bool(got)
			else:
				settings[k] = String(got)


func save_settings() -> void:
	var f := FileAccess.open(SETTINGS_PATH, FileAccess.WRITE)
	if f == null:
		push_warning("cannot write settings")
		return
	f.store_string(JSON.stringify(settings, "\t"))
	f.close()


func set_setting(k: String, v: Variant, persist := true) -> void:
	if not settings.has(k):
		push_warning("unknown setting: " + k)
		return
	settings[k] = v
	if persist:
		save_settings()


# --------------------------------------------------------------- 存档
func slot_path(slot: int) -> String:
	return "user://save_%d.json" % slot


func has_save(slot: int = 0) -> bool:
	return FileAccess.file_exists(slot_path(slot))


func save_game(slot: int = 0) -> bool:
	var d := GameState.to_dict()
	d["ver"] = 1
	d["ts"] = int(Time.get_unix_time_from_system())
	var f := FileAccess.open(slot_path(slot), FileAccess.WRITE)
	if f == null:
		return false
	f.store_string(JSON.stringify(d, "\t"))
	f.close()
	saved.emit(slot)
	return true


func load_game(slot: int = 0) -> bool:
	if not has_save(slot):
		return false
	var d = JSON.parse_string(FileAccess.get_file_as_string(slot_path(slot)))
	if not (d is Dictionary):
		return false
	GameState.from_dict(d)
	loaded.emit(slot)
	return true


func peek_save(slot: int = 0) -> Dictionary:
	if not has_save(slot):
		return {}
	var d = JSON.parse_string(FileAccess.get_file_as_string(slot_path(slot)))
	return d if d is Dictionary else {}


func delete_save(slot: int = 0) -> void:
	if has_save(slot):
		DirAccess.remove_absolute(ProjectSettings.globalize_path(slot_path(slot)))
