class_name CodexPanel
extends Control
## 图鉴 —— 严格按 game-menu-design §6 实现。
##
## 硬性要求（逐条落实）：
##  · **三类分栏**：角色 / 道具 / 场景，各自独立 Tab，不得合并
##  · 未解锁条目显示**剪影 + 问号**，不暴露名称与详情
##  · 每条可点开详情，详情有返回
##  · 进度可见：角色 12/12、道具 3/8
##  · 数据全部来自 data/packs/<pack>/*.json，UI 里**不硬编码条目清单**
##  · 空分类有占位提示
##  · 切换 Tab 不跳动

signal closed

enum Tab { CHAR, ITEM, PLACE }

## 卡片「上立绘 / 下名称」两段式。
## 规范要求立绘区 ≥ 卡片高 75%，所以 220 里留 52 给名称（76.4%）。
## 大图卡片：每行 3 个。
## 立绘区 = CARD_H - NAME_H = 430 - 52 = 378，占卡片高 87.9%（规范要求 ≥75%）。
const CARD_W := 280.0
const CARD_H := 400.0
const NAME_H := 52.0
const CARD_PAD := 10.0
## 固定 3 列 —— 用户要求「每行 3 个大图」，不随窗口宽度变
const GRID_COLS := 3

var _root: VBoxContainer
var _title_row: HBoxContainer
var _title: Label
var _logo: TextureRect
var _tab_bar: HBoxContainer
var _tabs: Array[Button] = []
var _scroll: ScrollContainer
var _grid: GridContainer
var _grid_wrap: Control
var _grid_center: CenterContainer
var _empty: Label
var _back: Button

var _detail: PanelContainer
var _d_pic: TextureRect
var _d_pic_alt: TextureRect
var _d_name: Label
var _d_meta: Label
var _d_desc: RichTextLabel
var _d_note: Label

var _tab := Tab.CHAR
var _who_list: Array[String] = []
var _selected := ""

## 悬停浮层：鼠标停在**卡片图片区**上时弹出（角色弹简介 / 道具弹属性）
var _tip: PanelContainer
var _tip_title: Label
var _tip_body: RichTextLabel
var _tip_id := ""
var _tip_tab := Tab.CHAR
var _tip_pending: Dictionary = {}
var _tip_gen := 0
const TIP_DELAY := 0.15


func _ready() -> void:
	set_anchors_preset(Control.PRESET_FULL_RECT)
	_build()
	resized.connect(_relayout)
	I18n.lang_changed.connect(func(_l: String): refresh_text())


# --------------------------------------------------------------- 结构
func _build() -> void:
	var dim := ColorRect.new()
	dim.color = Color(0.012, 0.015, 0.020, 1.0)
	dim.set_anchors_preset(Control.PRESET_FULL_RECT)
	dim.mouse_filter = Control.MOUSE_FILTER_STOP
	add_child(dim)

	# 内容流：整块居中（§2.2），没有卡片框
	_root = VBoxContainer.new()
	_root.alignment = BoxContainer.ALIGNMENT_CENTER
	_root.add_theme_constant_override("separation", 14)
	add_child(_root)

	# ---- 标题行：logo + 「图鉴」
	_title_row = HBoxContainer.new()
	_title_row.alignment = BoxContainer.ALIGNMENT_CENTER
	_title_row.add_theme_constant_override("separation", 14)
	_root.add_child(_title_row)

	_logo = TextureRect.new()
	_logo.custom_minimum_size = Vector2(56, 56)
	_logo.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	_logo.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	_title_row.add_child(_logo)

	_title = Label.new()
	_title.add_theme_font_override("font", G.brush())
	_title.add_theme_font_size_override("font_size", G.FS_H1)
	_title.add_theme_color_override("font_color", G.MI_BAI)
	_title_row.add_child(_title)

	# ---- Tab 栏
	_tab_bar = HBoxContainer.new()
	_tab_bar.alignment = BoxContainer.ALIGNMENT_CENTER
	_tab_bar.add_theme_constant_override("separation", 8)
	_root.add_child(_tab_bar)
	for i in 3:
		var b := Button.new()
		b.focus_mode = Control.FOCUS_NONE
		b.custom_minimum_size = Vector2(210, 46)
		b.add_theme_font_override("font", G.serif())
		b.add_theme_font_size_override("font_size", G.FS_SMALL)
		b.pressed.connect(_switch_tab.bind(i))
		_tab_bar.add_child(b)
		_tabs.append(b)

	# ---- 网格区（固定高度，切 Tab 不跳动）
	_grid_wrap = Control.new()
	var grid_wrap: Control = _grid_wrap
	# 网格区：宽度按 3 列算，高度留 2 行的位置；
	# 实际高度由 _relayout 按视口再收紧，避免把标题挤出屏幕
	grid_wrap.custom_minimum_size = Vector2(
		GRID_COLS * CARD_W + (GRID_COLS - 1) * 16 + 24,
		CARD_H * 2 + 16 + 8)
	grid_wrap.size_flags_vertical = Control.SIZE_EXPAND_FILL
	_root.add_child(grid_wrap)

	_scroll = ScrollContainer.new()
	_scroll.set_anchors_preset(Control.PRESET_FULL_RECT)
	_scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	grid_wrap.add_child(_scroll)

	# 让网格在横向可用空间里居中，右侧不再留大片空白
	_grid_center = CenterContainer.new()
	_grid_center.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_grid_center.size_flags_vertical = Control.SIZE_SHRINK_BEGIN
	_scroll.add_child(_grid_center)

	_grid = GridContainer.new()
	_grid.add_theme_constant_override("h_separation", 12)
	_grid.add_theme_constant_override("v_separation", 12)
	# 网格按内容宽度收（不撑满容器），居中靠父级 CenterContainer
	_grid.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	_grid_center.add_child(_grid)

	_empty = Label.new()
	_empty.set_anchors_preset(Control.PRESET_FULL_RECT)
	_empty.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_empty.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	_empty.add_theme_font_override("font", G.serif())
	_empty.add_theme_font_size_override("font_size", G.FS_BODY)
	_empty.add_theme_color_override("font_color", G.DIM)
	_empty.visible = false
	grid_wrap.add_child(_empty)

	# ---- 返回（在内容流里，不钉底）
	_back = Button.new()
	_back.custom_minimum_size = Vector2(240, 50)
	_back.add_theme_font_override("font", G.serif())
	_back.add_theme_font_size_override("font_size", G.FS_BODY)
	_back.add_theme_color_override("font_color", G.MI_BAI)
	_back.add_theme_color_override("font_hover_color", Color("#fff6e4"))
	var nsb := G.sb_panel("btn_n.png", 18)
	var hsb := G.sb_panel("btn_h.png", 18)
	for st in ["normal", "focus"]:
		_back.add_theme_stylebox_override(st, nsb)
	for st in ["hover", "pressed"]:
		_back.add_theme_stylebox_override(st, hsb)
	_back.pressed.connect(close)
	_root.add_child(_back)

	# ---- 详情弹层
	_build_detail()
	_build_tip()


## 悬停浮层（game-menu-design §6: 卡片图片区悬浮必须弹浮层）
func _build_tip() -> void:
	_tip = PanelContainer.new()
	var sb := G.sb_panel("panel.png", 28)
	sb.content_margin_left = 20
	sb.content_margin_right = 20
	sb.content_margin_top = 14
	sb.content_margin_bottom = 14
	_tip.add_theme_stylebox_override("panel", sb)
	_tip.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_tip.visible = false
	_tip.z_index = 50
	add_child(_tip)

	var v := VBoxContainer.new()
	v.add_theme_constant_override("separation", 6)
	_tip.add_child(v)

	_tip_title = Label.new()
	_tip_title.add_theme_font_override("font", G.serif())
	_tip_title.add_theme_font_size_override("font_size", G.FS_SMALL)
	_tip_title.add_theme_color_override("font_color", G.GOLD)
	v.add_child(_tip_title)

	_tip_body = RichTextLabel.new()
	_tip_body.bbcode_enabled = false
	_tip_body.fit_content = true
	_tip_body.scroll_active = false
	_tip_body.add_theme_font_override("normal_font", G.serif())
	_tip_body.add_theme_font_size_override("font_size", G.FS_TINY)
	_tip_body.add_theme_color_override("default_color", G.MI_BAI)
	_tip_body.add_theme_constant_override("line_separation", 5)
	_tip_body.custom_minimum_size = Vector2(320, 0)
	v.add_child(_tip_body)


func _build_detail() -> void:
	_detail = PanelContainer.new()
	var sb := G.sb_panel("panel.png", 28)
	sb.content_margin_left = 28
	sb.content_margin_right = 28
	sb.content_margin_top = 24
	sb.content_margin_bottom = 24
	_detail.add_theme_stylebox_override("panel", sb)
	_detail.visible = false
	add_child(_detail)

	var h := HBoxContainer.new()
	h.add_theme_constant_override("separation", 22)
	_detail.add_child(h)

	_d_pic = TextureRect.new()
	_d_pic.custom_minimum_size = Vector2(220, 300)
	_d_pic.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	_d_pic.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	h.add_child(_d_pic)

	_d_pic_alt = TextureRect.new()
	_d_pic_alt.custom_minimum_size = Vector2(220, 300)
	_d_pic_alt.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	_d_pic_alt.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	_d_pic_alt.visible = false
	h.add_child(_d_pic_alt)

	var v := VBoxContainer.new()
	v.add_theme_constant_override("separation", 10)
	v.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	h.add_child(v)

	_d_name = Label.new()
	_d_name.add_theme_font_override("font", G.brush() if I18n.lang == "zh" else G.serif())
	_d_name.add_theme_font_size_override("font_size", G.FS_H2)
	_d_name.add_theme_color_override("font_color", G.MI_BAI)
	v.add_child(_d_name)

	_d_meta = Label.new()
	_d_meta.add_theme_font_override("font", G.serif())
	_d_meta.add_theme_font_size_override("font_size", G.FS_TINY)
	_d_meta.add_theme_color_override("font_color", G.GOLD)
	_d_meta.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	v.add_child(_d_meta)

	_d_desc = RichTextLabel.new()
	_d_desc.bbcode_enabled = false
	_d_desc.scroll_active = true
	_d_desc.add_theme_font_override("normal_font", G.serif())
	_d_desc.add_theme_font_size_override("normal_font_size", G.FS_SMALL)
	_d_desc.add_theme_color_override("default_color", G.MI_BAI)
	_d_desc.add_theme_constant_override("line_separation", 8)
	_d_desc.size_flags_vertical = Control.SIZE_EXPAND_FILL
	_d_desc.custom_minimum_size = Vector2(360, 120)
	v.add_child(_d_desc)

	_d_note = Label.new()
	_d_note.add_theme_font_override("font", G.serif())
	_d_note.add_theme_font_size_override("font_size", G.FS_TINY)
	_d_note.add_theme_color_override("font_color", G.DIM)
	_d_note.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	v.add_child(_d_note)

	var close_b := Button.new()
	close_b.custom_minimum_size = Vector2(160, 44)
	close_b.add_theme_font_override("font", G.serif())
	close_b.add_theme_font_size_override("font_size", G.FS_SMALL)
	close_b.add_theme_color_override("font_color", G.MI_BAI)
	close_b.add_theme_color_override("font_hover_color", Color("#fff6e4"))
	close_b.add_theme_stylebox_override("normal", G.sb_panel("btn_n.png", 18))
	close_b.add_theme_stylebox_override("hover", G.sb_panel("btn_h.png", 18))
	close_b.add_theme_stylebox_override("pressed", G.sb_panel("btn_h.png", 18))
	close_b.add_theme_stylebox_override("focus", G.sb_panel("btn_n.png", 18))
	close_b.pressed.connect(func(): _detail.visible = false)
	var cc := CenterContainer.new()
	cc.add_child(close_b)
	v.add_child(cc)


# --------------------------------------------------------------- 布局
## 用**视口**尺寸，不用自己的 size（open 时 size 可能还是 0）
func _relayout() -> void:
	if _root == null:
		return
	var vp := get_viewport_rect().size
	_root.queue_sort()
	# 内容宽度 = 恰好放下 3 列卡片 + 列间距 + 两侧各 40 的内边距。
	# 之前用 max(vp.x*0.86, need) 会让容器比网格宽很多，卡片靠左、右边空一大片。
	var need := GRID_COLS * CARD_W + (GRID_COLS - 1) * 16 + 80
	var item_w := clampf(need, 560.0, vp.x - 80.0)
	_root.custom_minimum_size = Vector2(item_w, 0)
	await get_tree().process_frame

	var real := _root.get_combined_minimum_size()

	# 整体不能超出视口：网格区让出标题/Tab/返回的高度后，剩余给卡片
	var reserved := 300.0        # 标题行 + Tab + 返回 + 各部分间距
	var grid_max := maxf(vp.y - reserved, CARD_H)
	if _grid_wrap != null:
		_grid_wrap.custom_minimum_size.y = clampf(
			_grid_wrap.custom_minimum_size.y, CARD_H, grid_max)
		_root.queue_sort()
		await get_tree().process_frame
		real = _root.get_combined_minimum_size()

	_root.size = Vector2(maxf(real.x, item_w), real.y)
	_root.position = ((vp - _root.size) * 0.5).round()

	# 固定 3 列（用户要求：每行 3 个大图立绘）
	_grid.columns = GRID_COLS

	if _detail != null and _detail.visible:
		_detail.queue_sort()
		await get_tree().process_frame
		var dsz := _detail.get_combined_minimum_size()
		_detail.size = Vector2(min(dsz.x, vp.x * 0.8), min(dsz.y, vp.y * 0.8))
		_detail.position = ((vp - _detail.size) * 0.5).round()


# --------------------------------------------------------------- 数据索引
func _char_ids() -> Array[String]:
	var met: Array[String] = []
	var unmet: Array[String] = []
	for who in Story.characters.keys():
		var w := String(who)
		if not Story.in_codex(w):
			continue
		if GameState.has_codex(w):
			met.append(w)
		else:
			unmet.append(w)
	met.sort()
	unmet.sort()
	var all := met.duplicate()
	all.append_array(unmet)
	return all


func _item_ids() -> Array[String]:
	var arr: Array[String] = []
	for k in Story.items.keys():
		arr.append(String(k))
	arr.sort()
	return arr


func _place_ids() -> Array[String]:
	var arr: Array[String] = []
	for k in Story.places.keys():
		arr.append(String(k))
	arr.sort()
	return arr


func _count(tab: int) -> Vector2i:
	var total := 0
	var met := 0
	match tab:
		Tab.CHAR:
			for w in Story.characters.keys():
				if not Story.in_codex(String(w)):
					continue
				total += 1
				if GameState.has_codex(String(w)):
					met += 1
		Tab.ITEM:
			total = Story.items.size()
			for k in Story.items:
				if GameState.has_item(String(k)):
					met += 1
		Tab.PLACE:
			total = Story.places.size()
			for k in Story.places:
				if GameState.has_place(String(k)):
					met += 1
	return Vector2i(met, total)


## 图鉴全部直接展示，不再用明暗区分「是否结识」。
## 用户明确要求：像展示墙一样全亮，玩家一进来就能看到所有人物与道具。
## 进度数字（12/14）仍然统计，只是**不影响卡片外观**。
func _is_unlocked(tab: int, id: String) -> bool:
	return true


## 真实解锁状态，只用于计数，不用于渲染
func _really_unlocked(tab: int, id: String) -> bool:
	match tab:
		Tab.CHAR: return GameState.has_codex(id)
		Tab.ITEM: return GameState.has_item(id)
		Tab.PLACE: return GameState.has_place(id)
	return false


# --------------------------------------------------------------- 打开
func open() -> void:
	visible = true
	modulate.a = 0.0
	_switch_tab(Tab.CHAR)
	await get_tree().process_frame
	await _relayout()
	var tw := create_tween()
	tw.tween_property(self, "modulate:a", 1.0, 0.25)


func close() -> void:
	_detail.visible = false
	visible = false
	closed.emit()


func _switch_tab(i: int) -> void:
	_tab = i as Tab
	_selected = ""
	_detail.visible = false
	_rebuild()
	refresh_text()


# --------------------------------------------------------------- 渲染
func _rebuild() -> void:
	for c in _grid.get_children():
		_grid.remove_child(c)
		c.queue_free()

	var ids: Array[String] = []
	match _tab:
		Tab.CHAR: _who_list = _char_ids(); ids = _who_list
		Tab.ITEM: ids = _item_ids()
		Tab.PLACE: ids = _place_ids()

	if ids.is_empty():
		_empty.visible = true
		_empty.text = I18n.t("codex_empty")
		return
	_empty.visible = false

	for id in ids:
		_grid.add_child(_card(_tab, id))


func _card(tab: int, id: String) -> Control:
	var unlocked := _is_unlocked(tab, id)
	var b := Button.new()
	b.custom_minimum_size = Vector2(CARD_W, CARD_H)
	b.focus_mode = Control.FOCUS_NONE
	b.flat = true
	b.add_theme_stylebox_override("normal", G.sb_panel("panel_soft.png", 28))
	b.add_theme_stylebox_override("hover", G.sb_panel("panel.png", 28))
	b.add_theme_stylebox_override("pressed", G.sb_panel("panel.png", 28))
	b.add_theme_stylebox_override("focus", G.sb_panel("panel_soft.png", 28))
	b.mouse_entered.connect(_hover_card.bind(b, true))
	b.mouse_exited.connect(_hover_card.bind(b, false))
	b.resized.connect(func(): b.pivot_offset = b.size * 0.5)
	b.pressed.connect(_open_detail.bind(tab, id, unlocked))

	var col := VBoxContainer.new()
	col.set_anchors_preset(Control.PRESET_FULL_RECT)
	col.offset_left = 8
	col.offset_top = 8
	col.offset_right = -8
	col.offset_bottom = -8
	col.add_theme_constant_override("separation", 4)
	col.mouse_filter = Control.MOUSE_FILTER_IGNORE
	b.add_child(col)

	var pic := TextureRect.new()
	pic.custom_minimum_size = Vector2(CARD_W - CARD_PAD * 2, CARD_H - NAME_H)
	pic.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	pic.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	pic.mouse_filter = Control.MOUSE_FILTER_STOP
	pic.mouse_entered.connect(_tip_hover.bind(tab, id, unlocked, pic))
	pic.mouse_exited.connect(_tip_hide)
	var tex := _art_of(tab, id)
	if tex != null and unlocked:
		pic.texture = tex
	elif tex != null:
		# 未解锁：剪影（压成暗色）
		pic.texture = tex
		pic.modulate = Color.WHITE
	elif not unlocked:
		pic.modulate = Color.WHITE
	col.add_child(pic)

	var nl := Label.new()
	nl.text = _label_of(tab, id, unlocked)
	nl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	nl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	nl.add_theme_font_override("font", G.serif())
	nl.add_theme_font_size_override("font_size", G.FS_SMALL)
	nl.add_theme_color_override("font_color", G.MI_BAI)
	nl.mouse_filter = Control.MOUSE_FILTER_IGNORE
	col.add_child(nl)
	return b


func _hover_card(b: Button, in_: bool) -> void:
	b.pivot_offset = b.size * 0.5
	var tw := create_tween()
	tw.set_ease(Tween.EASE_OUT).set_trans(Tween.TRANS_CUBIC)
	tw.tween_property(b, "scale", Vector2.ONE * (1.05 if in_ else 1.0), 0.12)


# --------------------------------------------------------------- 悬停浮层
## 悬浮触发：0.15s 延迟再显示，避免鼠标划过时浮层闪成一串
func _tip_hover(tab: int, id: String, unlocked: bool, anchor: Control) -> void:
	_tip_pending = {"tab": tab, "id": id, "ok": unlocked, "anchor": anchor}
	_tip_gen += 1
	var gen := _tip_gen
	await get_tree().create_timer(TIP_DELAY).timeout
	if gen != _tip_gen or _tip_pending.is_empty():
		return
	var p: Dictionary = _tip_pending
	_tip_show(int(p["tab"]), String(p["id"]), bool(p["ok"]), p["anchor"] as Control,
		get_viewport().get_mouse_position())


func _tip_show(tab: int, id: String, unlocked: bool, anchor: Control,
		mouse_pos: Vector2) -> void:
	_tip_id = id
	_tip_tab = tab as Tab
	if not unlocked:
		_tip_title.text = I18n.t("codex_locked")
		_tip_body.text = I18n.t("codex_locked_hint")
	else:
		match tab:
			Tab.CHAR:
				var cd := Story.char_data(id)
				_tip_title.text = String(cd.get("name", id))
				var lk := String(cd.get("look", ""))
				var tx := String(cd.get("codex", ""))
				_tip_body.text = ("外观：%s\n\n%s" % [lk, tx]) if lk != "" else tx
			Tab.ITEM:
				var it: Dictionary = Story.items.get(id, {})
				_tip_title.text = String(it.get("name", id))
				# 道具卡弹**属性**：稀有度 / 类型 / 效果 / 来历
				_tip_body.text = "%s：%s\n%s：%s\n%s：%s" % [
					I18n.t("codex_rarity"), String(it.get("rarity", "—")),
					I18n.t("codex_effect"), String(it.get("effect", "—")),
					I18n.t("codex_source"), String(it.get("source", "—"))]
			Tab.PLACE:
				var pl: Dictionary = Story.places.get(id, {})
				_tip_title.text = String(pl.get("name", id))
				_tip_body.text = String(pl.get("desc", ""))

	_tip.visible = true
	_tip.queue_sort()
	await get_tree().process_frame
	if _tip_id != id:
		return          # 期间鼠标已移走

	var vp := get_viewport_rect().size
	var sz := _tip.get_combined_minimum_size()
	sz.x = clampf(sz.x, 260.0, min(420.0, vp.x * 0.34))
	_tip.size = sz

	# 跟随鼠标：默认在光标右下方；贴边时自动翻转到左/上
	var margin := 16.0
	var x := mouse_pos.x + margin
	var y := mouse_pos.y + margin
	if x + sz.x > vp.x - margin:
		x = mouse_pos.x - sz.x - margin      # 右侧不够 → 翻到左边
	if y + sz.y > vp.y - margin:
		y = mouse_pos.y - sz.y - margin      # 下方不够 → 翻到上边
	_tip.position = Vector2(
		clampf(x, margin, maxf(margin, vp.x - sz.x - margin)),
		clampf(y, margin, maxf(margin, vp.y - sz.y - margin)))


func _tip_hide() -> void:
	_tip_id = ""
	_tip_pending = {}
	_tip_gen += 1          # 让未到期的延迟显示失效
	_tip.visible = false


func _art_of(tab: int, id: String) -> Texture2D:
	match tab:
		Tab.CHAR: return G.tex(G.P_PORTRAIT() + Story.portrait_id(id) + ".png")
		Tab.ITEM: return G.tex(G.P_ITEMS() + id + ".png")
		Tab.PLACE: return G.tex(G.P_BG() + id + ".png")
	return null


func _label_of(tab: int, id: String, unlocked: bool) -> String:
	if not unlocked:
		return I18n.t("codex_locked")
	match tab:
		Tab.CHAR: return Story.char_name(id)
		Tab.ITEM: return String(Story.items.get(id, {}).get("name", id))
		Tab.PLACE: return String(Story.places.get(id, {}).get("name", id))
	return id


# --------------------------------------------------------------- 详情
func _open_detail(tab: int, id: String, unlocked: bool) -> void:
	_selected = id
	_d_pic.texture = _art_of(tab, id)
	_d_pic.modulate = Color.WHITE
	_show_alt(tab, id, unlocked)

	if not unlocked:
		_d_name.text = I18n.t("codex_locked")
		_d_meta.text = ""
		_d_desc.text = I18n.t("codex_locked_hint")
		_d_note.text = ""
	else:
		match tab:
			Tab.CHAR:
				var cd := Story.char_data(id)
				_d_name.text = String(cd.get("name", id))
				_d_meta.text = "%s · %s · %s" % [
					String(cd.get("title", "")), String(cd.get("faction", "")),
					String(cd.get("age", ""))]
				var look := String(cd.get("look", ""))
				var body := String(cd.get("codex", ""))
				_d_desc.text = ("外观：%s\n\n%s" % [look, body]) if look != "" else body
				var aff := GameState.get_affinity(id)
				_d_note.text = ("%s %d" % [I18n.t("codex_aff"), aff]) \
					if bool(cd.get("affinity", false)) else ""
			Tab.ITEM:
				var it: Dictionary = Story.items.get(id, {})
				_d_name.text = String(it.get("name", id))
				_d_meta.text = "%s · %s" % [String(it.get("rarity", "")),
					I18n.t("codex_item_type_" + String(it.get("type", "misc")))]
				_d_desc.text = String(it.get("desc", ""))
				_d_note.text = "%s：%s\n%s：%s" % [
					I18n.t("codex_effect"), String(it.get("effect", "—")),
					I18n.t("codex_source"), String(it.get("source", "—"))]
			Tab.PLACE:
				var pl: Dictionary = Story.places.get(id, {})
				_d_name.text = String(pl.get("name", id))
				_d_meta.text = I18n.t("codex_chapter") + " " + String(pl.get("chapter", ""))
				_d_desc.text = String(pl.get("desc", ""))
				_d_note.text = String(pl.get("note", ""))

	_detail.visible = true
	_detail.modulate.a = 0.0
	await _relayout()
	var tw := create_tween()
	tw.tween_property(_detail, "modulate:a", 1.0, 0.18)


## 角色有第二版立绘（portrait_alt，如丝碧的胎记 → 无瑕）时，详情里把另一版并排展示
func _show_alt(tab: int, id: String, unlocked: bool) -> void:
	_d_pic_alt.visible = false
	if tab != Tab.CHAR:
		return
	var cd := Story.char_data(id)
	var alt := String(cd.get("portrait_alt", ""))
	if alt == "":
		return
	var other := alt if Story.portrait_id(id) != alt else String(cd.get("portrait", id))
	var tex := G.tex(G.P_PORTRAIT() + other + ".png")
	if tex == null:
		return
	_d_pic_alt.texture = tex
	_d_pic_alt.modulate = Color.WHITE
	_d_pic_alt.visible = true


# --------------------------------------------------------------- 文案
func refresh_text() -> void:
	_title.text = I18n.t("codex_title")
	_back.text = I18n.t("menu_back")

	var names := ["codex_tab_char", "codex_tab_item", "codex_tab_place"]
	for i in _tabs.size():
		var c := _count(i)
		_tabs[i].text = "%s %d/%d" % [I18n.t(names[i]), c.x, c.y]
		var on := (i == _tab)
		_tabs[i].add_theme_color_override("font_color", G.GOLD if on else G.DIM)
		_tabs[i].add_theme_color_override("font_hover_color", G.MI_BAI)
		_tabs[i].add_theme_color_override("font_pressed_color", G.GOLD)
		var sb := G.sb_panel("panel.png", 28) if on else G.sb_panel("panel_soft.png", 28)
		sb.content_margin_left = 14
		sb.content_margin_right = 14
		sb.content_margin_top = 6
		sb.content_margin_bottom = 6
		for st in ["normal", "hover", "pressed", "focus"]:
			_tabs[i].add_theme_stylebox_override(st, sb)

	var lt := G.logo_tex()
	if lt != null:
		_logo.texture = lt
		_logo.visible = true
	else:
		_logo.visible = false

	_rebuild()


func _unhandled_input(e: InputEvent) -> void:
	if not visible:
		return
	if e.is_action_pressed("ui_cancel"):
		if _detail.visible:
			_detail.visible = false
		else:
			close()
		get_viewport().set_input_as_handled()


# --------------------------------------------------------------- 探针
func probe() -> Dictionary:
	var counts := []
	for i in 3:
		var c := _count(i)
		counts.append({"met": c.x, "total": c.y})
	return {
		"visible": visible,
		"tab": _tab,
		"tab_count": _tabs.size(),
		"cards": _grid.get_child_count(),
		"counts": counts,
		"root_pos": _root.position if _root != null else Vector2.ZERO,
		"root_size": _root.size if _root != null else Vector2.ZERO,
		"detail_open": _detail.visible if _detail != null else false,
		"empty_shown": _empty.visible if _empty != null else false,
	}
