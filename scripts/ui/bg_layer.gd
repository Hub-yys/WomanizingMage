class_name BgLayer
extends Control
## 背景层 —— 交叉淡入切场景。
##
## 两张 TextureRect 轮换：新的淡入、旧的在下面留着，淡完再换图。
## 这样切换永远没有黑场，符合「对话推进」的节奏（不该被切场景打断）。

const FADE := 0.55

var _a: TextureRect
var _b: TextureRect
var _front_is_a := true
var _cur := ""
var _tw: Tween


func _ready() -> void:
	set_anchors_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	_a = _mk()
	_b = _mk()
	_b.modulate.a = 0.0


func _mk() -> TextureRect:
	var t := TextureRect.new()
	t.set_anchors_preset(Control.PRESET_FULL_RECT)
	t.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	t.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_COVERED
	t.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(t)
	return t


func set_bg(id: String, fx := "fade") -> void:
	if id == _cur:
		return
	var first := _cur == ""
	_cur = id
	var tex := G.tex(G.P_BG() + id + ".png")
	if tex == null:
		# 没有这张背景：不黑屏，退回主题远景图，并明确记一条警告
		push_warning("bg missing: " + id)
		tex = G.tex(G.P_BG() + "title_valley.png")
	var front := _a if _front_is_a else _b
	var back := _b if _front_is_a else _a

	if tex == null:
		front.texture = null
		return

	back.texture = tex
	back.modulate.a = 0.0
	if fx == "none" or first:
		back.modulate.a = 1.0
		front.modulate.a = 0.0
	else:
		if _tw != null and _tw.is_valid():
			_tw.kill()
		_tw = create_tween().set_parallel(true)
		_tw.set_ease(Tween.EASE_IN_OUT)
		_tw.tween_property(back, "modulate:a", 1.0, FADE)
		_tw.tween_property(front, "modulate:a", 0.0, FADE)
	_front_is_a = not _front_is_a


func current() -> String:
	return _cur


## 震屏（打在背景层上；UI 不动，避免文字跟着抖影响阅读）
func shake(strength: float) -> void:
	var base := position
	var tw := create_tween()
	for i in 6:
		var d := Vector2(
			randf_range(-strength, strength),
			randf_range(-strength, strength)) * (1.0 - float(i) / 6.0)
		tw.tween_property(self, "position", base + d, 0.045)
	tw.tween_property(self, "position", base, 0.05)


## 闪白
func flash() -> void:
	var r := ColorRect.new()
	r.color = Color(1, 0.97, 0.90, 0.0)
	r.set_anchors_preset(Control.PRESET_FULL_RECT)
	r.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(r)
	var tw := create_tween()
	tw.tween_property(r, "color:a", 0.72, 0.10)
	tw.tween_property(r, "color:a", 0.0, 0.34)
	tw.tween_callback(r.queue_free)
