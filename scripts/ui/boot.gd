extends Control
## 启动器：定窗口几何 → 进主菜单。
##
## 这里是**唯一**调用 GoldenUI 的地方。窗口尺寸不写死在任何 tscn / project.godot 里。

const TITLE_SCENE := "res://scenes/Title.tscn"

var _geo := {}


func _ready() -> void:
	apply_window_geometry()
	# 等一帧让窗口尺寸真正生效，再切场景
	await get_tree().process_frame
	get_tree().change_scene_to_file(TITLE_SCENE)


func apply_window_geometry() -> void:
	var win := get_window()
	var mode := int(SaveSys.settings.get("window_mode", 0))

	if mode == 1:
		# 全屏：原生分辨率，**不套** 0.82 / 0.87
		win.mode = Window.MODE_FULLSCREEN
		var nat := DisplayServer.screen_get_size(win.current_screen)
		print("[GoldenUI] fullscreen native %dx%d (no 0.82/0.87)" % [nat.x, nat.y])
		return

	win.mode = Window.MODE_WINDOWED
	var screen := DisplayServer.screen_get_size(win.current_screen)
	var usable := DisplayServer.screen_get_usable_rect(win.current_screen)
	var taskbar: int = max(screen.y - usable.size.y, 0)
	# 任务栏在左侧/顶部时，横向也要让开 —— 用 usable 的 origin 与 size 推
	var avail_w: int = usable.size.x
	var box := GoldenUI.compute(Vector2i(avail_w, screen.y), taskbar)
	var fit := GoldenUI.fit_aspect(box, GoldenUI.GAME_ASPECT)
	_geo = fit

	var wx := int(usable.position.x) + int(fit["x"])
	var wy := int(usable.position.y) + int(fit["y"])

	win.min_size = Vector2i(
		max(int(fit["width"] * 0.5), GoldenUI.MIN_W),
		max(int(fit["height"] * 0.5), GoldenUI.MIN_H))
	win.size = Vector2i(int(fit["width"]), int(fit["height"]))
	win.position = Vector2i(wx, wy)

	print("[GoldenUI] screen=%dx%d usable=%dx%d taskbar=%d" % [
		screen.x, screen.y, usable.size.x, usable.size.y, taskbar])
	print("[GoldenUI] golden box %dx%d @ +%d+%d -> window %dx%d @ +%d+%d (clamped=%s)" % [
		box["width"], box["height"], box["x"], box["y"],
		fit["width"], fit["height"], wx, wy, box.get("clamped", false)])


## 供设置页切换窗口模式后复用
static func apply_mode(mode: int) -> void:
	var w: Window = Engine.get_main_loop().root.get_window()
	if mode == 1:
		w.mode = Window.MODE_FULLSCREEN
		return
	w.mode = Window.MODE_WINDOWED
	var screen := DisplayServer.screen_get_size(w.current_screen)
	var usable := DisplayServer.screen_get_usable_rect(w.current_screen)
	var taskbar: int = max(screen.y - usable.size.y, 0)
	var box := GoldenUI.compute(Vector2i(usable.size.x, screen.y), taskbar)
	var fit := GoldenUI.fit_aspect(box, GoldenUI.GAME_ASPECT)
	w.size = Vector2i(int(fit["width"]), int(fit["height"]))
	w.position = Vector2i(
		int(usable.position.x) + int(fit["x"]),
		int(usable.position.y) + int(fit["y"]))
