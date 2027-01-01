class_name DialogueBox
extends Control
## 对话框 —— 本作核心玩法的载体。
##
## 「只用对话推进」的读法：**玩家永远不需要做选择题**，只需要
##   · 让文字流走下去（空格/单击/自动）
##   · 在「姿态」时刻表个态（追问 / 倾听 / 出手）—— 不是分支，是态度
## 所以对话框要做得足够享受：打字机 + 名字牌 + 自动播放 + 回顾。

signal advanced
signal act_chosen(index: int, opt: Dictionary)

const CPS := 42.0              # 每秒字数
const AUTO_HOLD := 1.35        # 自动播放时每句读完停留
const BOX_H_RATIO := 0.30      # 对话框占画面高度
const PAD := 44.0

var _box: PanelContainer
var _name_plate: PanelContainer
var _name_label: Label
var _text: RichTextLabel
var _hint: TextureRect
var _vignette: TextureRect
var _act_layer: Control

var _full := ""
var _shown := 0.0
var _typing := false
var _auto := false
var _auto_wait := 0.0
var _has_line := false

var _act_opts: Array = []
var _act_btns: Array[Button] = []
var _waiting_act := false
var _act_dim: ColorRect
var _act_col: VBoxContainer
var _act_hint: Label

var _t := 0.0
var _log: Array = []           # [{who, text}]


func _ready() -> void:
	set_anchors_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_PASS
	_build()
	resized.connect(_relayout)
	await get_tree().process_frame
	_relayout()


func _build() -> void:
	# 暗角（画面四周压深，让视线落到对话框）
	_vignette = TextureRect.new()
	_vignette.texture = G.tex(G.P_UI + "vignette.png")
	_vignette.set_anchors_preset(Control.PRESET_FULL_RECT)
	_vignette.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	_vignette.stretch_mode = TextureRect.STRETCH_SCALE
	_vignette.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(_vignette)

	# 对话框本体
	_box = PanelContainer.new()
	var sb := G.sb_panel("dialog_box.png", 48)
	sb.content_margin_left = PAD
	sb.content_margin_right = PAD
	sb.content_margin_top = 34
	sb.content_margin_bottom = 30
	_box.add_theme_stylebox_override("panel", sb)
	_box.mouse_filter = Control.MOUSE_FILTER_PASS
	add_child(_box)

	var col := VBoxContainer.new()
	col.add_theme_constant_override("separation", 10)
	_box.add_child(col)

	# 名字 + 继续提示同一行（名字在左）
	var head := HBoxContainer.new()
	head.add_theme_constant_override("separation", 12)
	col.add_child(head)

	_name_plate = PanelContainer.new()
	var nsb := G.sb_panel("panel.png", 28)
	nsb.content_margin_left = 18
	nsb.content_margin_right = 18
	nsb.content_margin_top = 4
	nsb.content_margin_bottom = 4
	_name_plate.add_theme_stylebox_override("panel", nsb)
	_name_plate.visible = false
	head.add_child(_name_plate)

	_name_label = Label.new()
	_name_label.add_theme_font_override("font", G.serif())
	_name_label.add_theme_font_size_override("font_size", G.FS_SMALL)
	_name_label.add_theme_color_override("font_color", G.GOLD)
	_name_plate.add_child(_name_label)

	var grow := Control.new()
	grow.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	head.add_child(grow)

	var hint_label := Label.new()
	hint_label.name = "Hint"
	hint_label.add_theme_font_override("font", G.serif())
	hint_label.add_theme_font_size_override("font_size", G.FS_TINY)
	hint_label.add_theme_color_override("font_color", G.DIM)
	hint_label.text = I18n.t("hint_continue")
	head.add_child(hint_label)

	# 正文
	_text = RichTextLabel.new()
	_text.bbcode_enabled = true
	_text.fit_content = false
	_text.scroll_active = false
	_text.add_theme_font_override("normal_font", G.serif())
	_text.add_theme_font_size_override("normal_font_size", G.FS_BODY)
	_text.add_theme_color_override("default_color", G.MI_BAI)
	_text.add_theme_constant_override("line_separation", 10)
	_text.size_flags_vertical = Control.SIZE_EXPAND_FILL
	_text.mouse_filter = Control.MOUSE_FILTER_IGNORE
	col.add_child(_text)

	# 右下「继续」小箭头（呼吸）
	_hint = TextureRect.new()
	_hint.texture = G.tex(G.P_UI + "arrow.png")
	_hint.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	_hint.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	_hint.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_hint.visible = false
	add_child(_hint)

	# 姿态层（覆盖全屏，三个选项竖排居中偏下）
	_act_layer = Control.new()
	_act_layer.set_anchors_preset(Control.PRESET_FULL_RECT)
	_act_layer.mouse_filter = Control.MOUSE_FILTER_PASS
	_act_layer.visible = false
	add_child(_act_layer)

	# 姿态层的暗压底：不让背景把选项吃掉（否则白字贴在亮背景上根本看不见）
	_act_dim = ColorRect.new()
	_act_dim.set_anchors_preset(Control.PRESET_FULL_RECT)
	_act_dim.color = Color(0.02, 0.025, 0.035, 0.62)
	_act_dim.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_act_layer.add_child(_act_dim)

	# 选项容器（居中对齐，宽度统一）
	_act_col = VBoxContainer.new()
	_act_col.alignment = BoxContainer.ALIGNMENT_CENTER
	_act_col.add_theme_constant_override("separation", 4)
	_act_layer.add_child(_act_col)

	_act_hint = Label.new()
	_act_hint.add_theme_font_override("font", G.serif())
	_act_hint.add_theme_font_size_override("font_size", G.FS_SMALL)
	_act_hint.add_theme_color_override("font_color", G.GOLD)
	_act_hint.add_theme_color_override("font_shadow_color", Color(0, 0, 0, 0.9))
	_act_hint.add_theme_constant_override("shadow_offset_x", 2)
	_act_hint.add_theme_constant_override("shadow_offset_y", 2)
	_act_hint.add_theme_constant_override("shadow_outline_size", 8)
	_act_hint.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_act_col.add_child(_act_hint)

	var gap := Control.new()
	gap.custom_minimum_size = Vector2(0, 10)
	_act_col.add_child(gap)


# --------------------------------------------------------------- 布局
func _relayout() -> void:
	var w := size.x
	var h := size.y
	if w <= 1 or h <= 1:
		return
	var box_w := clampf(w * 0.86, 480.0, 1180.0)
	var box_h := h * BOX_H_RATIO
	_box.size = Vector2(box_w, box_h)
	_box.position = Vector2((w - box_w) * 0.5, h - box_h - h * 0.045)

	_hint.size = Vector2(28, 28)
	_hint.position = _box.position + Vector2(box_w - 62, box_h - 46)

	if _act_layer.get_child_count() > 0:
		_layout_act()


# --------------------------------------------------------------- 台词
func show_line(text: String, who: String) -> void:
	# 新台词进来时，旧的姿态层必须收起。跳章 / 读档落在姿态节点之后时，
	# 引擎已经往下走了，姿态层若还盖着，玩家看到的是上一章的选项。
	_dismiss_act()
	_has_line = true
	var disp_name := ""
	if who != "":
		disp_name = Story.char_name(who)
	_name_plate.visible = who != ""
	_name_label.text = disp_name

	# 说话人名字颜色跟角色走
	var cd := Story.char_data(who)
	var col := String(cd.get("color", ""))
	if col != "":
		_name_label.add_theme_color_override("font_color", Color(col))
	else:
		_name_label.add_theme_color_override("font_color", G.GOLD)

	_full = _markup(text, who)
	_shown = 0.0
	_typing = true
	_text.text = ""
	_hint.visible = false
	_auto_wait = 0.0
	_log.append({"who": dia_name(who), "text": text})
	if _log.size() > 240:
		_log.pop_front()


func dia_name(who: String) -> String:
	return "" if who == "" else Story.char_name(who)


## 旁白用略淡的斜体感（字号小一号），对白正常
func _markup(text: String, who: String) -> String:
	if who == "":
		return "[color=#c9c3b4]%s[/color]" % text
	return text


func _process(delta: float) -> void:
	_t += delta
	if _hint.visible:
		_hint.modulate.a = 0.45 + 0.45 * abs(sin(_t * 2.6))
	if _typing:
		_shown += delta * CPS
		var n := int(_shown)
		if n >= _visible_len(_full):
			_finish_typing()
		else:
			_render_partial(n)
	elif _auto and _has_line and not _waiting_act:
		_auto_wait += delta
		if _auto_wait >= AUTO_HOLD:
			_auto_wait = 0.0
			advanced.emit()


# 只数可见字符（跳过 bbcode 标签）
func _visible_len(s: String) -> int:
	var n := 0
	var i := 0
	while i < s.length():
		if s[i] == "[":
			var e := s.find("]", i)
			if e != -1:
				i = e + 1
				continue
		n += 1
		i += 1
	return n


func _render_partial(n: int) -> void:
	# 逐字符推进：把 bbcode 完整标签都保留，只截断可见文字
	var out := ""
	var cnt := 0
	var i := 0
	while i < _full.length():
		if _full[i] == "[":
			var e := _full.find("]", i)
			if e != -1:
				out += _full.substr(i, e - i + 1)
				i = e + 1
				continue
		if cnt >= n:
			break
		out += _full[i]
		cnt += 1
		i += 1
	# 补齐未闭合的颜色标签
	if out.count("[color=") > out.count("[/color]"):
		out += "[/color]"
	_text.text = out


func _finish_typing() -> void:
	_typing = false
	_text.text = _full
	_text.visible_characters = -1
	_hint.visible = _act_opts.is_empty() and not _waiting_act


## 点一下：先补完打字机，再推进
func tap() -> void:
	if _waiting_act:
		return
	if _typing:
		_finish_typing()
		return
	if _has_line:
		advanced.emit()


func set_auto(on: bool) -> void:
	_auto = on
	_auto_wait = 0.0


func is_auto() -> bool:
	return _auto


# --------------------------------------------------------------- 姿态
func show_act(opts: Array) -> void:
	_act_opts = opts
	_waiting_act = true
	_hint.visible = false
	for b in _act_btns:
		_act_col.remove_child(b)
		b.queue_free()
	_act_btns.clear()

	_act_hint.text = I18n.t("act_choose")

	for i in opts.size():
		var o: Dictionary = opts[i]
		var b := Button.new()
		b.text = "%s　%s" % [String(o.get("label", "")), String(o.get("x", ""))]
		b.focus_mode = Control.FOCUS_NONE
		b.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		b.add_theme_font_override("font", G.serif())
		b.add_theme_font_size_override("font_size", G.FS_BODY)
		b.add_theme_color_override("font_color", G.MI_BAI)
		b.add_theme_color_override("font_hover_color", Color("#fff6e4"))
		# 有底且**够厚**：亮背景（树林、雪地）下也要能读。
		# panel.png 本身是 232 alpha 的深墨，这里再叠一层实底兜住。
		var nsb := StyleBoxFlat.new()
		nsb.bg_color = Color(0.055, 0.062, 0.078, 0.95)
		nsb.border_color = Color(G.GOLD_DIM.r, G.GOLD_DIM.g, G.GOLD_DIM.b, 0.65)
		nsb.set_border_width_all(1)
		nsb.set_corner_radius_all(10)
		nsb.content_margin_left = 24
		nsb.content_margin_right = 24
		nsb.content_margin_top = 12
		nsb.content_margin_bottom = 12

		var hsb := StyleBoxFlat.new()
		hsb.bg_color = Color(G.ZHU.r * 0.9, G.ZHU.g * 0.9, G.ZHU.b * 0.9, 0.97)
		hsb.border_color = Color(G.GOLD.r, G.GOLD.g, G.GOLD.b, 0.85)
		hsb.set_border_width_all(1)
		hsb.set_corner_radius_all(10)
		hsb.content_margin_left = 24
		hsb.content_margin_right = 24
		hsb.content_margin_top = 12
		hsb.content_margin_bottom = 12
		b.add_theme_stylebox_override("normal", nsb)
		b.add_theme_stylebox_override("hover", hsb)
		b.add_theme_stylebox_override("pressed", hsb)
		b.add_theme_stylebox_override("focus", nsb)
		b.mouse_entered.connect(_hover_act.bind(b, true))
		b.mouse_exited.connect(_hover_act.bind(b, false))
		b.pressed.connect(_pick.bind(i))
		b.resized.connect(func(): b.pivot_offset = b.size * 0.5)
		_act_col.add_child(b)
		_act_btns.append(b)

	_act_layer.visible = true
	await get_tree().process_frame
	_layout_act()
	# 淡入
	_act_layer.modulate.a = 0.0
	var tw := create_tween()
	tw.tween_property(_act_layer, "modulate:a", 1.0, 0.18)


func _layout_act() -> void:
	if _act_col == null:
		return
	var w := size.x
	var h := size.y
	var col_w := clampf(w * 0.52, 380.0, 680.0)
	_act_col.custom_minimum_size = Vector2(col_w, 0)
	for b in _act_btns:
		b.custom_minimum_size = Vector2(col_w, 0)
	_act_col.queue_sort()
	await get_tree().process_frame
	var real := _act_col.get_combined_minimum_size()
	_act_col.size = Vector2(maxf(real.x, col_w), real.y)
	# 整块落在画面中偏上：顶部 y≈0.055h 是飘字区，底部 0.62h 以下是对话框，
	# 姿态块必须整个待在 [0.10h, 0.60h] 之间。
	var top := maxf(h * 0.10, (h * 0.60 - _act_col.size.y) * 0.5)
	_act_col.position = Vector2((w - _act_col.size.x) * 0.5, top)


func _hover_act(b: Button, in_: bool) -> void:
	var tw := create_tween()
	tw.set_ease(Tween.EASE_OUT).set_trans(Tween.TRANS_CUBIC)
	tw.tween_property(b, "scale", Vector2.ONE * (1.06 if in_ else 1.0), 0.12)
	b.add_theme_color_override("font_color", G.GOLD if in_ else G.MI_BAI)
	b.add_theme_color_override("font_hover_color", G.GOLD if in_ else G.MI_BAI)


func _pick(i: int) -> void:
	if not _waiting_act:
		return
	_waiting_act = false
	var o: Dictionary = _act_opts[i]
	# 玩家台词也进回顾
	var echo := String(o.get("x", ""))
	if echo != "":
		_log.append({"who": I18n.t("game_title"), "text": "（%s）%s" % [String(o.get("label", "")), echo]})
	var tw := create_tween()
	tw.tween_property(_act_layer, "modulate:a", 0.0, 0.14)
	tw.tween_callback(func():
		_act_layer.visible = false
		for b in _act_btns:
			if b.get_parent() != null:
				b.get_parent().remove_child(b)
			b.queue_free()
		_act_btns.clear())
	_act_opts = []
	act_chosen.emit(i, o)


## 立刻收起姿态层（不走淡出）。新台词 / 跳章时用。
func _dismiss_act() -> void:
	if not _waiting_act and not _act_layer.visible:
		return
	_waiting_act = false
	_act_layer.visible = false
	_act_layer.modulate.a = 1.0
	for b in _act_btns:
		if b.get_parent() != null:
			b.get_parent().remove_child(b)
		b.queue_free()
	_act_btns.clear()
	_act_opts = []


func is_waiting_act() -> bool:
	return _waiting_act


# --------------------------------------------------------------- 回顾
func get_log() -> Array:
	return _log


# --------------------------------------------------------------- 自检探针
func probe() -> Dictionary:
	return {
		"typing": _typing,
		"text": _text.text,
		"full": _full,
		"name": _name_label.text,
		"name_visible": _name_plate.visible,
		"act_visible": _act_layer.visible,
		"act_count": _act_btns.size(),
		"auto": _auto,
		"box": {"pos": _box.position, "size": _box.size},
		"screen": size,
	}
