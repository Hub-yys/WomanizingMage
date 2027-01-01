class_name ChapterEnd
extends Control
## 章节结算 —— 道心 / 好感总账。
##
## 这一页是「只用对话推进」的收束：玩家看到这八幕里每一次表态，
## 累积成了什么道、跟谁结了多深。

signal sig_back
signal sig_next

var _panel: PanelContainer
var _v: VBoxContainer
var _title: Label
var _sub: Label
var _dao_row: HBoxContainer
var _aff_box: VBoxContainer
var _hint: Label
var _btn: Button
var _next_btn: Button


func _ready() -> void:
	set_anchors_preset(Control.PRESET_FULL_RECT)
	_build()
	resized.connect(_relayout)
	_relayout()


func _build() -> void:
	# 底：接近全黑的实底。半透会被背景细节穿透，字反而糊 ——
	# 0.965 实测仍能看到立绘，改成 0.985 后只留一点点氛围。
	var dim := ColorRect.new()
	dim.color = Color(0.010, 0.013, 0.018, 0.985)
	dim.set_anchors_preset(Control.PRESET_FULL_RECT)
	dim.mouse_filter = Control.MOUSE_FILTER_STOP
	add_child(dim)

	_panel = PanelContainer.new()
	var sb := G.sb_panel("panel.png", 28)
	sb.content_margin_left = 56
	sb.content_margin_right = 56
	sb.content_margin_top = 40
	sb.content_margin_bottom = 36
	_panel.add_theme_stylebox_override("panel", sb)
	add_child(_panel)

	_v = VBoxContainer.new()
	_v.add_theme_constant_override("separation", 20)
	_v.alignment = BoxContainer.ALIGNMENT_CENTER
	_panel.add_child(_v)

	_title = Label.new()
	_title.add_theme_font_override("font",
		G.brush() if I18n.lang == "zh" else G.serif())
	_title.add_theme_font_size_override("font_size", G.FS_H1)
	_title.add_theme_color_override("font_color", G.MI_BAI)
	_title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_v.add_child(_title)

	_sub = Label.new()
	_sub.add_theme_font_override("font", G.serif())
	_sub.add_theme_font_size_override("font_size", G.FS_SMALL)
	_sub.add_theme_color_override("font_color", G.DIM)
	_sub.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_v.add_child(_sub)

	_v.add_child(_rule())

	_dao_row = HBoxContainer.new()
	_dao_row.alignment = BoxContainer.ALIGNMENT_CENTER
	_dao_row.add_theme_constant_override("separation", 34)
	_v.add_child(_dao_row)

	_aff_box = VBoxContainer.new()
	_aff_box.add_theme_constant_override("separation", 8)
	_aff_box.alignment = BoxContainer.ALIGNMENT_CENTER
	_v.add_child(_aff_box)

	_hint = Label.new()
	_hint.add_theme_font_override("font", G.serif())
	_hint.add_theme_font_size_override("font_size", G.FS_TINY)
	_hint.add_theme_color_override("font_color", G.DIM)
	_hint.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_v.add_child(_hint)

	_btn = _mk_btn(I18n.t("end_back"))
	_btn.pressed.connect(func(): sig_back.emit())
	_next_btn = _mk_btn(I18n.t("end_next"))
	_next_btn.pressed.connect(func(): sig_next.emit())
	var row := HBoxContainer.new()
	row.alignment = BoxContainer.ALIGNMENT_CENTER
	row.add_theme_constant_override("separation", 20)
	row.add_child(_next_btn)
	row.add_child(_btn)
	var center := CenterContainer.new()
	center.add_child(row)
	_v.add_child(center)


func _mk_btn(text: String) -> Button:
	var b := Button.new()
	b.text = text
	b.custom_minimum_size = Vector2(240, 56)
	b.add_theme_font_override("font", G.serif())
	b.add_theme_font_size_override("font_size", G.FS_BODY)
	b.add_theme_color_override("font_color", G.MI_BAI)
	b.add_theme_color_override("font_hover_color", Color("#fff6e4"))
	var nsb := G.sb_panel("btn_n.png", 18)
	var hsb := G.sb_panel("btn_h.png", 18)
	for st in ["normal", "focus"]:
		b.add_theme_stylebox_override(st, nsb)
	for st in ["hover", "pressed"]:
		b.add_theme_stylebox_override(st, hsb)
	return b


func _rule() -> Control:
	var line := ColorRect.new()
	line.color = Color(G.GOLD.r, G.GOLD.g, G.GOLD.b, 0.35)
	line.custom_minimum_size = Vector2(0, 1)
	return line


func _relayout() -> void:
	if _panel == null:
		return
	var w := clampf(size.x * 0.64, 480.0, 940.0)
	var h := clampf(size.y * 0.78, 400.0, 760.0)
	_panel.size = Vector2(w, h)
	_panel.position = ((size - _panel.size) * 0.5).round()


func open(end_text: String, state: Dictionary, story) -> void:
	_title.text = end_text if end_text != "" else I18n.t("end_title")
	_sub.text = String(story.chapter_title())

	for c in _dao_row.get_children():
		_dao_row.remove_child(c)
		c.queue_free()
	var dao: Dictionary = state.get("dao", {})
	var keys := [["xia", I18n.t("dao_xia")], ["ren", I18n.t("dao_ren")],
		["kuang", I18n.t("dao_kuang")]]
	var maxv := 1
	for k in keys:
		maxv = maxi(maxv, int(dao.get(k[0], 0)))
	# 主导道心单独一行强调
	var dom := "xia"
	var dv := -1
	for k in keys:
		var v0 := int(dao.get(k[0], 0))
		if v0 > dv:
			dv = v0
			dom = String(k[0])
	for k in keys:
		var kk := String(k[0])
		var vv := int(dao.get(kk, 0))
		var is_dom := (kk == dom and vv > 0 and vv == maxv)
		_dao_row.add_child(_dao_chip(String(k[1]), vv, float(vv) / float(maxv),
			G.GOLD if is_dom else G.DIM, is_dom))

	for c in _aff_box.get_children():
		_aff_box.remove_child(c)
		c.queue_free()
	var aff: Dictionary = state.get("affinity", {})
	var rows := []
	for who in aff:
		rows.append([String(who), int(aff[who])])
	rows.sort_custom(func(a, b): return a[1] > b[1])
	var shown := 0
	for r in rows:
		if r[1] <= 0:
			continue
		_aff_box.add_child(_aff_row(String(r[0]), int(r[1])))
		shown += 1
		if shown >= 6:
			break
	if shown == 0:
		var none := Label.new()
		none.text = "—"
		none.add_theme_font_override("font", G.serif())
		none.add_theme_color_override("font_color", G.DIM)
		none.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		_aff_box.add_child(none)

	var next_id: String = story.next_chapter_id()
	if next_id != "":
		_next_btn.visible = true
		_hint.text = I18n.t("end_next") + "　" + story.chapter_title_of(next_id)
	else:
		_next_btn.visible = false
		_hint.text = I18n.t("end_continue_hint")
	visible = true
	modulate.a = 0.0
	_relayout()
	var tw := create_tween()
	tw.tween_property(self, "modulate:a", 1.0, 0.45)


func _dao_chip(name: String, v: int, tier: float, col: Color, dom: bool) -> Control:
	# 竖排：名字（大字）+ 数值 + 细条
	var c := VBoxContainer.new()
	c.alignment = BoxContainer.ALIGNMENT_CENTER
	c.add_theme_constant_override("separation", 6)
	c.custom_minimum_size = Vector2(140, 0)
	c.size_flags_horizontal = Control.SIZE_SHRINK_CENTER

	var nl := Label.new()
	nl.text = name
	nl.add_theme_font_override("font", G.brush())
	nl.add_theme_font_size_override("font_size", G.FS_H1 if dom else G.FS_H2)
	nl.add_theme_color_override("font_color", col)
	nl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	c.add_child(nl)

	var vl := Label.new()
	vl.text = str(v)
	vl.add_theme_font_override("font", G.serif())
	vl.add_theme_font_size_override("font_size", G.FS_SMALL)
	vl.add_theme_color_override("font_color", col)
	vl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	c.add_child(vl)

	# 细条用两个 ColorRect 拼，避免贴图拉伸时的九宫格边角变形
	var bar := Control.new()
	bar.custom_minimum_size = Vector2(120, 6)
	var bg := ColorRect.new()
	bg.color = Color(1, 1, 1, 0.10)
	bg.set_anchors_preset(Control.PRESET_FULL_RECT)
	bar.add_child(bg)
	var fill := ColorRect.new()
	fill.color = col
	fill.anchor_left = 0
	fill.anchor_top = 0
	fill.anchor_right = maxf(tier, 0.06)
	fill.anchor_bottom = 1.0
	bar.add_child(fill)
	var holder := CenterContainer.new()
	holder.add_child(bar)
	c.add_child(holder)
	return c


func _aff_row(who: String, v: int) -> Control:
	var row := HBoxContainer.new()
	row.alignment = BoxContainer.ALIGNMENT_CENTER
	row.add_theme_constant_override("separation", 12)

	var nl := Label.new()
	nl.text = Story.char_name(who)
	nl.custom_minimum_size = Vector2(130, 0)
	nl.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	nl.add_theme_font_override("font", G.serif())
	nl.add_theme_font_size_override("font_size", G.FS_SMALL)
	nl.add_theme_color_override("font_color", G.MI_BAI)
	row.add_child(nl)

	var bar := Control.new()
	bar.custom_minimum_size = Vector2(220, 8)
	var bg := ColorRect.new()
	bg.color = Color(1, 1, 1, 0.10)
	bg.set_anchors_preset(Control.PRESET_FULL_RECT)
	bar.add_child(bg)
	var fill := ColorRect.new()
	fill.color = G.ZHU
	fill.anchor_left = 0
	fill.anchor_top = 0
	fill.anchor_right = clampf(float(v) / 100.0, 0.05, 1.0)
	fill.anchor_bottom = 1.0
	bar.add_child(fill)
	row.add_child(bar)

	var vl := Label.new()
	vl.text = str(v)
	vl.custom_minimum_size = Vector2(46, 0)
	vl.add_theme_font_override("font", G.serif())
	vl.add_theme_font_size_override("font_size", G.FS_SMALL)
	vl.add_theme_color_override("font_color", G.GOLD)
	row.add_child(vl)
	return row
