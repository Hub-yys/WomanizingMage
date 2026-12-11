class_name Hud
extends Control
## HUD —— 顶部章节条 + 右下角功能键（自动/回顾/存档/菜单）+ 左下好感道心。
##
## 刻意做得很轻：本作是「读故事」，HUD 不该抢戏。所有元素贴边，中间永远干净。

signal sig_auto
signal sig_save
signal sig_log
signal sig_menu

var _top: PanelContainer
var _chapter_lbl: Label
var _place_lbl: Label
var _btns: HBoxContainer
var _auto_btn: Button
var _log_btn: Button
var _save_btn: Button
var _menu_btn: Button
var _dao_box: PanelContainer
var _dao_lbl: Label
var _aff_lbl: Label
var _auto := false


func _ready() -> void:
	set_anchors_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	_build()
	resized.connect(_relayout)
	await get_tree().process_frame
	_relayout()
	refresh_text()


func _build() -> void:
	# ---- 顶部章节条（细，几乎透明）
	_top = PanelContainer.new()
	_top.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var sb := G.sb_panel("panel_soft.png", 28)
	sb.content_margin_left = 20
	sb.content_margin_right = 20
	sb.content_margin_top = 6
	sb.content_margin_bottom = 6
	_top.add_theme_stylebox_override("panel", sb)
	add_child(_top)

	var hb := HBoxContainer.new()
	hb.add_theme_constant_override("separation", 16)
	hb.alignment = BoxContainer.ALIGNMENT_CENTER
	_top.add_child(hb)

	_chapter_lbl = Label.new()
	_chapter_lbl.add_theme_font_override("font", G.serif())
	_chapter_lbl.add_theme_font_size_override("font_size", G.FS_TINY)
	_chapter_lbl.add_theme_color_override("font_color", G.GOLD)
	hb.add_child(_chapter_lbl)

	var dot := Label.new()
	dot.text = "·"
	dot.add_theme_font_override("font", G.serif())
	dot.add_theme_font_size_override("font_size", G.FS_TINY)
	dot.add_theme_color_override("font_color", G.DIM)
	hb.add_child(dot)

	_place_lbl = Label.new()
	_place_lbl.add_theme_font_override("font", G.serif())
	_place_lbl.add_theme_font_size_override("font_size", G.FS_TINY)
	_place_lbl.add_theme_color_override("font_color", G.DIM)
	hb.add_child(_place_lbl)

	# ---- 右下功能键
	_btns = HBoxContainer.new()
	_btns.add_theme_constant_override("separation", 6)
	add_child(_btns)
	_auto_btn = _mk_btn("hud_auto", KEY_A, sig_auto)
	_log_btn = _mk_btn("hud_log", KEY_L, sig_log)
	_save_btn = _mk_btn("hud_save", KEY_F5, sig_save)
	_menu_btn = _mk_btn("hud_menu", KEY_ESCAPE, sig_menu)

	# ---- 左下 道心 / 好感
	_dao_box = PanelContainer.new()
	_dao_box.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var dsb := G.sb_panel("panel_soft.png", 28)
	dsb.content_margin_left = 18
	dsb.content_margin_right = 18
	dsb.content_margin_top = 8
	dsb.content_margin_bottom = 8
	_dao_box.add_theme_stylebox_override("panel", dsb)
	add_child(_dao_box)

	var dv := VBoxContainer.new()
	dv.add_theme_constant_override("separation", 2)
	_dao_box.add_child(dv)

	_dao_lbl = Label.new()
	_dao_lbl.add_theme_font_override("font", G.serif())
	_dao_lbl.add_theme_font_size_override("font_size", G.FS_TINY)
	_dao_lbl.add_theme_color_override("font_color", G.QING)
	dv.add_child(_dao_lbl)

	_aff_lbl = Label.new()
	_aff_lbl.add_theme_font_override("font", G.serif())
	_aff_lbl.add_theme_font_size_override("font_size", G.FS_TINY)
	_aff_lbl.add_theme_color_override("font_color", G.GOLD)
	dv.add_child(_aff_lbl)

	_dao_box.visible = false
	_aff_lbl.visible = false


func _mk_btn(key: String, shortcut: Key, sig: Signal) -> Button:
	var b := Button.new()
	b.text = I18n.t(key)
	b.focus_mode = Control.FOCUS_NONE
	b.custom_minimum_size = Vector2(0, 34)
	b.add_theme_font_override("font", G.serif())
	b.add_theme_font_size_override("font_size", G.FS_TINY)
	b.add_theme_color_override("font_color", G.DIM)
	b.add_theme_color_override("font_hover_color", G.GOLD)
	b.add_theme_color_override("font_pressed_color", G.ZHU)
	var sb := G.sb_panel("panel_soft.png", 28)
	sb.content_margin_left = 12
	sb.content_margin_right = 12
	sb.content_margin_top = 4
	sb.content_margin_bottom = 4
	b.add_theme_stylebox_override("normal", sb)
	var hov := G.sb_panel("panel.png", 28)
	hov.content_margin_left = 12
	hov.content_margin_right = 12
	hov.content_margin_top = 4
	hov.content_margin_bottom = 4
	b.add_theme_stylebox_override("hover", hov)
	b.add_theme_stylebox_override("pressed", hov)
	b.add_theme_stylebox_override("focus", sb)
	b.pressed.connect(func(): sig.emit())
	b.tooltip_text = "%s (%s)" % [I18n.t(key), OS.get_keycode_string(shortcut)]
	_btns.add_child(b)
	return b


func _relayout() -> void:
	var w := size.x
	var h := size.y
	if w <= 1:
		return
	_top.position = Vector2(0, 0)
	_top.size = Vector2(w, 36)

	_btns.position = Vector2(w - _btns.get_combined_minimum_size().x - 22, h - 52)
	_btns.size = _btns.get_combined_minimum_size()

	_dao_box.position = Vector2(22, h - 118)
	_dao_box.size = _dao_box.get_combined_minimum_size()


func set_place(bg_id: String) -> void:
	var names := {
		"shrine_night": "村外破庙", "village_day": "梧桐村", "village_dusk": "梧桐村",
		"forest_autumn": "村后树林", "inn_interior": "梧桐客栈",
		"liubo_home": "柳伯家", "smithy": "铁匠铺", "herb_hut": "药庐",
		"mountain_path": "山道", "mountain_night": "夜山",
		"title_valley": "关外", "chapter_end": "",
	}
	_place_lbl.text = String(names.get(bg_id, ""))


func set_auto(on: bool) -> void:
	_auto = on
	_auto_btn.add_theme_color_override("font_color", G.GOLD if on else G.DIM)
	refresh_text()


func refresh_all() -> void:
	refresh_text()
	refresh_affinity()


func refresh_affinity() -> void:
	_dao_box.visible = true
	var d := GameState.dominant_dao()
	var dv := int(GameState.dao.get(d, 0))
	_dao_lbl.text = "%s  %s %d" % [I18n.t("hud_dao"), GameState.dao_title(), dv]
	var best := ""
	var bv := -1
	for who in GameState.affinity:
		var v := GameState.get_affinity(String(who))
		if v > bv:
			bv = v
			best = String(who)
	if best != "" and bv > 0:
		_aff_lbl.visible = true
		_aff_lbl.text = "%s  %s %d" % [I18n.t("hud_affinity"), Story.char_name(best), bv]
	else:
		_aff_lbl.visible = false


func refresh_text() -> void:
	_auto_btn.text = I18n.t("hud_auto")
	_log_btn.text = I18n.t("hud_log")
	_save_btn.text = I18n.t("hud_save")
	_menu_btn.text = I18n.t("hud_menu")
	if _auto:
		_auto_btn.text = "▶ " + I18n.t("hud_auto")
	var ch := Story.chapter_title()
	var ac := Story.act_title()
	_chapter_lbl.text = ch if ac == "" else "%s · %s" % [ch, ac]
	_relayout()


func probe() -> Dictionary:
	return {"chapter": _chapter_lbl.text, "place": _place_lbl.text,
		"auto": _auto, "btn_pos": _btns.position}
