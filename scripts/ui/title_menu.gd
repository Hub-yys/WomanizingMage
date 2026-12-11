extends Control
## 主菜单 —— 严格照 game-menu-design：
##   无卡片框 / 内容整体居中 / 首行 logo+游戏名 / 悬浮 scale 放大 / 返回也在流里
##
## 居中用 get_combined_minimum_size()，不是「期望宽度」—— 这一条踩过四次坑。

const GAME_SCENE := "res://scenes/Game.tscn"

const HOVER_SCALE := 1.08
const ANIM_TIME := 0.12

var _backdrop: Backdrop
var _scrim: ColorRect
var _root_box: VBoxContainer
var _title_row: HBoxContainer
var _logo: TextureRect
var _name_label: Label
var _sub_label: Label
var _body: VBoxContainer
var _back_btn: Button
var _toast: Label
var _settings: SettingsPanel
var _codex: CodexPanel

var _page := "main"          # main | settings
var _cur_color := {}   # Button -> Color


func _ready() -> void:
	set_anchors_preset(Control.PRESET_FULL_RECT)
	_build()
	I18n.lang_changed.connect(_on_lang_changed)
	_refresh_text()
	await get_tree().process_frame
	_relayout()


func _on_lang_changed(_l: String) -> void:
	_refresh_text()


func _build() -> void:
	# ---- 动态主题背景（水/雾/光柱；主题缺失时降级为静态渐变）
	_backdrop = Backdrop.new()
	_backdrop.set_anchors_preset(Control.PRESET_FULL_RECT)
	add_child(_backdrop)

	# ---- 遮罩（0.45~0.55 之间：低了文字读不清，高了背景看不见）
	_scrim = ColorRect.new()
	_scrim.set_anchors_preset(Control.PRESET_FULL_RECT)
	_scrim.color = Color(0.035, 0.045, 0.055, 0.46)
	_scrim.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(_scrim)

	# ---- 内容流（整块居中，不加任何 Panel）
	_root_box = VBoxContainer.new()
	_root_box.add_theme_constant_override("separation", 14)
	_root_box.alignment = BoxContainer.ALIGNMENT_CENTER
	add_child(_root_box)

	# 标题行：logo + 文字列
	_title_row = HBoxContainer.new()
	_title_row.alignment = BoxContainer.ALIGNMENT_CENTER
	_title_row.add_theme_constant_override("separation", 18)
	_root_box.add_child(_title_row)

	_logo = TextureRect.new()
	_logo.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	_logo.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	_logo.custom_minimum_size = Vector2(96, 96)
	_title_row.add_child(_logo)

	var text_col := VBoxContainer.new()
	text_col.alignment = BoxContainer.ALIGNMENT_CENTER
	text_col.add_theme_constant_override("separation", 4)
	_title_row.add_child(text_col)

	_name_label = Label.new()
	_name_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_name_label.add_theme_font_override("font", G.brush())
	_name_label.add_theme_font_size_override("font_size", G.FS_TITLE)
	_name_label.add_theme_color_override("font_color", G.MI_BAI)
	text_col.add_child(_name_label)

	_sub_label = Label.new()
	_sub_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_sub_label.add_theme_font_override("font", G.serif())
	_sub_label.add_theme_font_size_override("font_size", G.FS_SMALL)
	_sub_label.add_theme_color_override("font_color", G.GOLD)
	text_col.add_child(_sub_label)

	# 标题与菜单之间的呼吸
	var spacer := Control.new()
	spacer.custom_minimum_size = Vector2(0, 26)
	_root_box.add_child(spacer)

	_body = VBoxContainer.new()
	_body.alignment = BoxContainer.ALIGNMENT_CENTER
	_body.add_theme_constant_override("separation", 6)
	_root_box.add_child(_body)

	# 返回（子页才有；也是流里的一项，不钉底部）
	_back_btn = _make_item("menu_back", _on_back)
	_back_btn.visible = false
	_root_box.add_child(_back_btn)

	# 设置页
	_settings = SettingsPanel.new()
	_settings.visible = false
	_root_box.add_child(_settings)

	# 图鉴（全屏覆盖，不进内容流）
	_codex = CodexPanel.new()
	_codex.visible = false
	# z_index 置顶：图鉴是全屏覆盖层，必须压过菜单内容流
	# （只靠 add_child 顺序不够 —— CanvasItem 的绘制与鼠标命中都不保证）
	_codex.z_index = 100
	_codex.set_anchors_preset(Control.PRESET_FULL_RECT)
	add_child(_codex)
	_codex.closed.connect(func(): _codex.visible = false)

	# 页脚提示
	_toast = Label.new()
	_toast.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_toast.add_theme_font_override("font", G.serif())
	_toast.add_theme_font_size_override("font_size", G.FS_TINY)
	_toast.add_theme_color_override("font_color", G.DIM)
	_toast.modulate.a = 0.0
	_root_box.add_child(_toast)


# --------------------------------------------------------------- 菜单项
## 只造按钮，不挂到树上 —— 由调用方决定放进 _body 还是别处
func _make_item(text_key: String, cb: Callable) -> Button:
	var b := Button.new()
	b.text = I18n.t(text_key)
	b.flat = true
	b.focus_mode = Control.FOCUS_NONE
	b.add_theme_font_override("font", G.serif())
	b.add_theme_font_size_override("font_size", G.FS_H2)
	# 透明底 + 无边框：让文字本身成为视觉主体
	for s in ["normal", "hover", "pressed", "disabled", "focus"]:
		b.add_theme_stylebox_override(s, G.sb_empty())
	_set_item_color(b, G.MI_BAI)
	b.mouse_entered.connect(_on_hover.bind(b, true))
	b.mouse_exited.connect(_on_hover.bind(b, false))
	b.pressed.connect(cb)
	# pivot 必须先设，否则从左上角"长出去"
	b.resized.connect(func(): b.pivot_offset = b.size * 0.5)
	return b


func _set_item_color(b: Button, c: Color) -> void:
	_cur_color[b] = c
	b.add_theme_color_override("font_color", c)
	b.add_theme_color_override("font_hover_color", c)
	b.add_theme_color_override("font_pressed_color", c)
	b.add_theme_color_override("font_focus_color", c)


func _on_hover(b: Button, in_: bool) -> void:
	var target := HOVER_SCALE if in_ else 1.0
	var col := G.GOLD if in_ else G.MI_BAI
	b.pivot_offset = b.size * 0.5
	var tw := create_tween()
	tw.set_ease(Tween.EASE_OUT).set_trans(Tween.TRANS_CUBIC)
	tw.tween_property(b, "scale", Vector2.ONE * target, ANIM_TIME)
	var from: Color = _cur_color.get(b, G.MI_BAI)
	_cur_color[b] = col
	var ct := create_tween()
	ct.tween_method(func(c: Color): _set_item_color(b, c), from, col, ANIM_TIME)


# --------------------------------------------------------------- 页面
func _show_main() -> void:
	_page = "main"
	for c in _body.get_children():
		_body.remove_child(c)
		c.queue_free()
	_cur_color.clear()
	var start := _make_item("menu_start", _on_start)
	_body.add_child(start)
	var cont := _make_item("menu_continue", _on_continue)
	cont.disabled = not SaveSys.has_save(0)
	_body.add_child(cont)
	_body.add_child(_make_item("menu_codex", _on_codex))
	_body.add_child(_make_item("menu_settings", _on_settings))
	_body.add_child(_make_item("menu_quit", _on_quit))
	_back_btn.visible = false
	_settings.visible = false
	_title_row.visible = true
	_relayout()


func _show_settings() -> void:
	_page = "settings"
	for c in _body.get_children():
		_body.remove_child(c)
		c.queue_free()
	_cur_color.clear()
	_settings.visible = true
	_back_btn.visible = true
	_root_box.move_child(_back_btn, _root_box.get_child_count() - 1)
	_relayout()


func _on_start() -> void:
	GameState.reset()
	I18n.set_lang(String(SaveSys.settings.get("lang", "zh")))
	get_tree().change_scene_to_file(GAME_SCENE)


func _on_continue() -> void:
	if not SaveSys.load_game(0):
		_toast.text = I18n.t("menu_empty_save")
		_toast.modulate.a = 1.0
		return
	get_tree().change_scene_to_file(GAME_SCENE)


func _on_codex() -> void:
	_codex.open()
	_codex.modulate.a = 1.0


func _on_settings() -> void:
	_show_settings()


func _on_back() -> void:
	_show_main()


func _on_quit() -> void:
	get_tree().quit()


# --------------------------------------------------------------- 布局
## 唯一居中写法：用**实际**最小尺寸算位置
func _relayout() -> void:
	var vp := size
	var item_w := clampf(vp.x - 88.0, 320.0, 680.0)
	_root_box.custom_minimum_size = Vector2(item_w, 0)
	_root_box.queue_sort()
	await get_tree().process_frame

	var real := _root_box.get_combined_minimum_size()
	_root_box.size = Vector2(maxf(real.x, item_w), real.y)
	_root_box.position = ((vp - _root_box.size) * 0.5).round()

	# 所有子项统一宽度（只有一个来源，不允许各自乘系数）
	var w := maxf(real.x, item_w)
	for c in _body.get_children():
		if c is Control:
			c.custom_minimum_size.x = w
	_settings.custom_minimum_size.x = w
	_name_label.custom_minimum_size.x = 0


func _notification(what: int) -> void:
	if what == NOTIFICATION_RESIZED and _root_box != null:
		_relayout()


func _refresh_text() -> void:
	# 标题跟随剧本包：换包即换名字，不用改代码
	_name_label.text = Story.meta_text("title", I18n.t("game_title"))
	_sub_label.text = Story.meta_text("subtitle", I18n.t("game_sub"))
	# 行楷是中文书法体，英文在它下面会歪斜难读 —— 英文用衬线体
	var brush_ok := I18n.lang == "zh"
	_name_label.add_theme_font_override("font", G.brush() if brush_ok else G.serif())
	var lt := G.logo_tex()
	if lt != null:
		_logo.texture = lt
		_logo.visible = true
	else:
		_logo.visible = false      # 降级：结构不变，只是少一个元素
	_back_btn.text = I18n.t("menu_back")
	_settings.refresh_text()
	if _page == "settings":
		_show_settings()
	else:
		_show_main()


func _unhandled_input(e: InputEvent) -> void:
	if e.is_action_pressed("ui_cancel") and _page == "settings":
		_show_main()
		get_viewport().set_input_as_handled()
