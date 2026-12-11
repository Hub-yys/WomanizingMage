class_name SettingsPanel
extends VBoxContainer
## 设置页 —— 三行等宽：语言 / 窗口模式 / 音量
##
## 三条硬性交互（game-menu-design §4.3）：
##   拖滑块 → 右侧百分比实时变
##   点喇叭 → 滑块归零 + 数字 0%；再点恢复静音前的值
##   切语言 → 整页文案立刻切换，并持久化
## 静音时**不调 rebuild()** —— 只改图标和值，避免整页跳一下。

signal layout_dirty

const ROW_W := 404.0
const LABEL_W := 130.0
const CTRL_W := 260.0
const ICON_BOX := 42.0

var _lang_opt: OptionButton
var _mode_opt: OptionButton
var _vol_slider: HSlider
var _vol_label: Label
var _mute_btn: Button
var _title: Label
var _labels: Dictionary = {}
var _pre_mute := 1.0


func _ready() -> void:
	add_theme_constant_override("separation", 10)
	alignment = BoxContainer.ALIGNMENT_CENTER
	_build()
	_sync_from_settings()
	I18n.lang_changed.connect(_on_lang_changed)
	refresh_text()


func _on_lang_changed(_l: String) -> void:
	refresh_text()


func _build() -> void:
	_title = Label.new()
	_title.add_theme_font_override("font", G.serif())
	_title.add_theme_font_size_override("font_size", G.FS_H2)
	_title.add_theme_color_override("font_color", G.MI_BAI)
	_title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	add_child(_title)

	# ---- 语言
	_lang_opt = _combo_row("set_language")
	_lang_opt.add_item("简体中文", 0)
	_lang_opt.add_item("English", 1)
	_lang_opt.item_selected.connect(_on_lang)

	# ---- 窗口模式
	_mode_opt = _combo_row("set_window")
	_mode_opt.add_item(I18n.t("set_windowed"), 0)
	_mode_opt.add_item(I18n.t("set_fullscreen"), 1)
	_mode_opt.item_selected.connect(_on_mode)

	# ---- 音量行：喇叭(方形Button) + 滑块 + 百分比
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 10)
	row.custom_minimum_size = Vector2(ROW_W, ICON_BOX)
	add_child(row)

	var lab := Label.new()
	lab.custom_minimum_size = Vector2(LABEL_W, 0)
	lab.add_theme_font_override("font", G.serif())
	lab.add_theme_font_size_override("font_size", G.FS_SMALL)
	lab.add_theme_color_override("font_color", G.MI_BAI)
	_labels["set_volume"] = lab
	row.add_child(lab)

	_mute_btn = Button.new()
	_mute_btn.custom_minimum_size = Vector2(ICON_BOX, ICON_BOX)
	_mute_btn.flat = true
	_mute_btn.focus_mode = Control.FOCUS_NONE
	_mute_btn.add_theme_font_override("font", G.serif())
	_mute_btn.add_theme_font_size_override("font_size", 20)
	for s in ["normal", "hover", "pressed", "focus"]:
		_mute_btn.add_theme_stylebox_override(s, G.sb_empty())
	_mute_btn.add_theme_color_override("font_color", G.GOLD)
	_mute_btn.add_theme_color_override("font_hover_color", G.MI_BAI)
	_mute_btn.pressed.connect(_on_mute)
	row.add_child(_mute_btn)

	_vol_slider = HSlider.new()
	_vol_slider.min_value = 0.0
	_vol_slider.max_value = 1.0
	_vol_slider.step = 0.01
	_vol_slider.custom_minimum_size = Vector2(CTRL_W - ICON_BOX - 96, ICON_BOX)
	_vol_slider.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	_vol_slider.value_changed.connect(_on_volume)
	row.add_child(_vol_slider)

	_vol_label = Label.new()
	_vol_label.custom_minimum_size = Vector2(64, 0)
	_vol_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	_vol_label.add_theme_font_override("font", G.serif())
	_vol_label.add_theme_font_size_override("font_size", G.FS_SMALL)
	_vol_label.add_theme_color_override("font_color", G.GOLD)
	row.add_child(_vol_label)


func _combo_row(key: String) -> OptionButton:
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 10)
	row.custom_minimum_size = Vector2(ROW_W, 46)
	add_child(row)

	var lab := Label.new()
	lab.custom_minimum_size = Vector2(LABEL_W, 0)
	lab.add_theme_font_override("font", G.serif())
	lab.add_theme_font_size_override("font_size", G.FS_SMALL)
	lab.add_theme_color_override("font_color", G.MI_BAI)
	lab.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	_labels[key] = lab
	row.add_child(lab)

	var ob := OptionButton.new()
	ob.custom_minimum_size = Vector2(CTRL_W, 44)
	ob.add_theme_font_override("font", G.serif())
	ob.add_theme_font_size_override("font_size", G.FS_SMALL)
	# 整套 stylebox 覆盖（Godot 默认浅灰底 + 箭头贴边，在深色面板里非常扎眼）
	var sb := G.sb_panel("panel.png", 28, Color(1.07, 1.07, 1.12))
	sb.content_margin_left = 14
	sb.content_margin_right = 30      # 给右侧箭头留位置
	sb.content_margin_top = 8
	sb.content_margin_bottom = 8
	for st in ["normal", "hover", "pressed", "focus", "disabled"]:
		ob.add_theme_stylebox_override(st, sb)
	ob.add_theme_color_override("font_color", G.MI_BAI)
	ob.add_theme_color_override("font_hover_color", Color("#fff6e4"))
	ob.add_theme_color_override("font_pressed_color", G.GOLD)
	var pop := G.sb_panel("panel.png", 28)
	pop.content_margin_left = 10
	pop.content_margin_right = 10
	pop.content_margin_top = 8
	pop.content_margin_bottom = 8
	ob.get_popup().add_theme_stylebox_override("panel", pop)
	ob.get_popup().add_theme_font_override("font", G.serif())
	ob.get_popup().add_theme_font_size_override("font_size", G.FS_SMALL)
	ob.get_popup().add_theme_color_override("font_color", G.MI_BAI)
	row.add_child(ob)
	return ob


# --------------------------------------------------------------- 同步
func _sync_from_settings() -> void:
	var lang := String(SaveSys.settings.get("lang", "zh"))
	_lang_opt.select(0 if lang == "zh" else 1)
	_mode_opt.select(int(SaveSys.settings.get("window_mode", 0)))

	var vol := float(SaveSys.settings.get("volume", 1.0))
	var muted := bool(SaveSys.settings.get("mute", false))
	if muted and vol <= 0.001:
		vol = 0.0
	_vol_slider.set_value_no_signal(vol)
	_vol_label.text = "%d%%" % int(round(vol * 100.0))
	_refresh_mute_icon(muted or vol <= 0.001)


func _refresh_mute_icon(muted: bool) -> void:
	# 用字符画喇叭，避免额外贴图依赖
	_mute_btn.text = "♩" if not muted else "✕"
	_mute_btn.add_theme_color_override("font_color",
		G.DIM if muted else G.GOLD)


# --------------------------------------------------------------- 交互
func _on_lang(idx: int) -> void:
	var l := "zh" if idx == 0 else "en"
	SaveSys.set_setting("lang", l)
	I18n.set_lang(l)


func _on_mode(idx: int) -> void:
	SaveSys.set_setting("window_mode", idx)
	var mode := int(idx)
	var w := get_window()
	if mode == 1:
		w.mode = Window.MODE_FULLSCREEN
	else:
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
	await get_tree().process_frame
	layout_dirty.emit()


func _on_volume(v: float) -> void:
	# 拖滑块：数字实时跟着变（不 rebuild）
	_vol_label.text = "%d%%" % int(round(v * 100.0))
	SaveSys.set_setting("volume", v)
	if v > 0.001 and bool(SaveSys.settings.get("mute", false)):
		SaveSys.set_setting("mute", false)
	_refresh_mute_icon(v <= 0.001)
	Audio.refresh_volume()


func _on_mute() -> void:
	var cur := float(_vol_slider.value)
	var muted := bool(SaveSys.settings.get("mute", false))
	if not muted and cur > 0.001:
		# 记下静音前的值，再归零
		_pre_mute = cur
		SaveSys.set_setting("mute", true)
		SaveSys.set_setting("volume", 0.0)
		_vol_slider.set_value_no_signal(0.0)
		_vol_label.text = "0%"
		_refresh_mute_icon(true)
	else:
		var back := maxf(_pre_mute, 0.02)
		SaveSys.set_setting("mute", false)
		SaveSys.set_setting("volume", back)
		_vol_slider.set_value_no_signal(back)
		_vol_label.text = "%d%%" % int(round(back * 100.0))
		_refresh_mute_icon(false)
	Audio.refresh_volume()


# --------------------------------------------------------------- 文案
func refresh_text() -> void:
	_title.text = I18n.t("set_heading")
	for k in _labels:
		_labels[k].text = I18n.t(k)
	_lang_opt.set_item_text(0, "简体中文")
	_lang_opt.set_item_text(1, "English")
	_mode_opt.set_item_text(0, I18n.t("set_windowed"))
	_mode_opt.set_item_text(1, I18n.t("set_fullscreen"))
	var sel := _lang_opt.selected
	_lang_opt.select(0 if I18n.lang == "zh" else 1)
	if sel != _lang_opt.selected:
		pass


# --------------------------------------------------------------- 自检探针
## 供 tests 断言用：返回当前控件状态
func probe() -> Dictionary:
	return {
		"lang": I18n.lang,
		"lang_idx": _lang_opt.selected,
		"mode_idx": _mode_opt.selected,
		"volume": _vol_slider.value,
		"vol_text": _vol_label.text,
		"mute": bool(SaveSys.settings.get("mute", false)),
		"slider_instance": _vol_slider.get_instance_id(),
		"label_text": _labels["set_language"].text,
	}
