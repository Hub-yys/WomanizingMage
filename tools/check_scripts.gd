@tool
extends SceneTree
## 单文件解析检查器 —— 一次性把所有 .gd 的 Parse Error 抓出来，
## 而不是一次只报一个（Godot 的 --check-only 遇到依赖就返回 Compilation failed）。

const DIRS := ["res://scripts"]

var _ok := 0
var _fail := 0


func _initialize() -> void:
	var files: Array[String] = []
	for d in DIRS:
		_collect(d, files)
	files.sort()
	for f in files:
		var s = load(f)
		if s == null:
			print("[FAIL] ", f)
			_fail += 1
		elif s is GDScript and not s.can_instantiate():
			print("[FAIL] ", f)
			_fail += 1
		else:
			_ok += 1
	print("\n==== parse: ok=%d fail=%d ====" % [_ok, _fail])
	quit(0 if _fail == 0 else 1)


func _collect(dir: String, out: Array[String]) -> void:
	var da := DirAccess.open(dir)
	if da == null:
		return
	da.list_dir_begin()
	var n := da.get_next()
	while n != "":
		if n.begins_with("."):
			n = da.get_next()
			continue
		var p := dir + "/" + n
		if da.current_is_dir():
			_collect(p, out)
		elif n.ends_with(".gd"):
			out.append(p)
		n = da.get_next()
	da.list_dir_end()
