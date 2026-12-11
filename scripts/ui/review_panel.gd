class_name ReviewPanel
extends Control
## 回顾 —— 把已经读过的台词列出来。不是「跳过剧情」，是「再读一遍」。

signal closed

var _panel: PanelContainer
var _scroll: ScrollContainer
var _list: VBoxContainer
var _title: Label


func _ready() -> void:
	set_anchors_preset(Control.PRESET_FULL_RECT)
	_build()
	resized.connect(_relayout)


func _build() -> void:
	var dim := ColorRect.new()
	dim.color = Color(0.02, 0.025, 0.035, 0.72)
	dim.set_anchors_preset(Control.PRESET_FULL_RECT)
	dim.mouse_filter = Control.MOUSE_FILTER_STOP
	add_child(dim)

	_panel = PanelContainer.new()
	var sb := G.sb_panel("panel.png", 28)
	sb.content_margin_left = 34
	sb.content_margin_right = 34
	sb.content_margin_top = 26
	sb.content_margin_bottom = 26
	_panel.add_theme_stylebox_override("panel", sb)
	add_child(_panel)

	var v := VBoxContainer.new()
	v.add_theme_constant_override("separation", 14)
	_panel.add_child(v)

	_title = Label.new()
	_title.text = I18n.t("hud_log")
	_title.add_theme_font_override("font", G.serif())
	_title.add_theme_font_size_override("font_size", G.FS_H2)
	_title.add_theme_color_override("font_color", G.GOLD)
	_title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	v.add_child(_title)

	_scroll = ScrollContainer.new()
	_scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	_scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	v.add_child(_scroll)

	_list = VBoxContainer.new()
	_list.add_theme_constant_override("separation", 12)
	_list.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_scroll.add_child(_list)


func _relayout() -> void:
	if _panel == null:
		return
	var w := clampf(size.x * 0.78, 480.0, 1100.0)
	var h := clampf(size.y * 0.76, 320.0, 760.0)
	_panel.size = Vector2(w, h)
	_panel.position = ((size - _panel.size) * 0.5).round()


func open(log: Array) -> void:
	for c in _list.get_children():
		c.queue_free()
	for row in log:
		var who := String(row.get("who", ""))
		var txt := String(row.get("text", ""))
		var ent := VBoxContainer.new()
		ent.add_theme_constant_override("separation", 2)
		if who != "":
			var nl := Label.new()
			nl.text = who
			nl.add_theme_font_override("font", G.serif())
			nl.add_theme_font_size_override("font_size", G.FS_TINY)
			nl.add_theme_color_override("font_color", G.GOLD)
			ent.add_child(nl)
		var tl := Label.new()
		tl.text = txt
		tl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		tl.add_theme_font_override("font", G.serif())
		tl.add_theme_font_size_override("font_size", G.FS_SMALL)
		tl.add_theme_color_override("font_color", G.MI_BAI if who != "" else G.DIM)
		ent.add_child(tl)
		_list.add_child(ent)
	visible = true
	_relayout()
	await get_tree().process_frame
	_scroll.scroll_vertical = int(_scroll.get_v_scroll_bar().max_value)


func close() -> void:
	visible = false
	closed.emit()
