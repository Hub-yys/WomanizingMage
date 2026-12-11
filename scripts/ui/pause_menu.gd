class_name PauseMenu
extends Control
## 游戏内暂停菜单 —— 同样的无框居中结构，返回也在流里。

signal sig_resume
signal sig_save
signal sig_title

var _box: VBoxContainer
var _btns: Array[Button] = []


func _ready() -> void:
	set_anchors_preset(Control.PRESET_FULL_RECT)
	_build()
	resized.connect(_relayout)
	await get_tree().process_frame
	_relayout()


func _build() -> void:
	var dim := ColorRect.new()
	dim.color = Color(0.015, 0.02, 0.028, 0.78)
	dim.set_anchors_preset(Control.PRESET_FULL_RECT)
	dim.mouse_filter = Control.MOUSE_FILTER_STOP
	add_child(dim)

	_box = VBoxContainer.new()
	_box.add_theme_constant_override("separation", 4)
	_box.alignment = BoxContainer.ALIGNMENT_CENTER
	add_child(_box)

	var t := Label.new()
	t.text = I18n.t("hud_menu")
	t.add_theme_font_override("font", G.brush())
	t.add_theme_font_size_override("font_size", G.FS_H1)
	t.add_theme_color_override("font_color", G.MI_BAI)
	t.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_box.add_child(t)

	var sp := Control.new()
	sp.custom_minimum_size = Vector2(0, 22)
	_box.add_child(sp)

	_add("hud_save", func(): sig_save.emit())
	_add("end_back", func(): sig_title.emit())
	_add("menu_back", func(): sig_resume.emit())


func _add(key: String, cb: Callable) -> void:
	var b := Button.new()
	b.text = I18n.t(key)
	b.flat = true
	b.focus_mode = Control.FOCUS_NONE
	b.add_theme_font_override("font", G.serif())
	b.add_theme_font_size_override("font_size", G.FS_H2)
	for s in ["normal", "hover", "pressed", "focus", "disabled"]:
		b.add_theme_stylebox_override(s, G.sb_empty())
	b.add_theme_color_override("font_color", G.MI_BAI)
	b.add_theme_color_override("font_hover_color", G.GOLD)
	b.add_theme_color_override("font_pressed_color", G.GOLD)
	b.mouse_entered.connect(_hover.bind(b, true))
	b.mouse_exited.connect(_hover.bind(b, false))
	b.resized.connect(func(): b.pivot_offset = b.size * 0.5)
	b.pressed.connect(cb)
	_box.add_child(b)
	_btns.append(b)


func _hover(b: Button, in_: bool) -> void:
	b.pivot_offset = b.size * 0.5
	var tw := create_tween()
	tw.set_ease(Tween.EASE_OUT).set_trans(Tween.TRANS_CUBIC)
	tw.tween_property(b, "scale", Vector2.ONE * (1.08 if in_ else 1.0), 0.12)


func _relayout() -> void:
	if _box == null:
		return
	_box.queue_sort()
	await get_tree().process_frame
	var real := _box.get_combined_minimum_size()
	_box.size = real
	_box.position = ((size - real) * 0.5).round()
