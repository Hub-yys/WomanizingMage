class_name CastLayer
extends Control
## 立绘调度层 —— 左 L / 右 R，最多两人。
##
## 规则（与剧本约定一致）：
##   · 主角（yuwen_yi）永远不登场：他是玩家视角，只出声
##   · 同一角色已在场再 ent 不重建，只确保可见
##   · 换人在同一侧时先退场再登场，不硬切
##   · 说话的人亮、不说话的人压暗并轻微缩小 —— 玩家一眼知道谁在说
##   · **没有立绘时不铺色块**：只放一根柔光柱，靠对话框上的名字牌交代是谁在说

const SIDE_X := {"L": 0.235, "R": 0.765}
## 立绘高度 / 画面高度。
## 全身站绘：0.97 —— 头顶留一点空，脚落到画面底（被对话框挡住一部分，
## 这是视觉小说的标准摆法：人物"站在"框后，而不是浮在框上）。
## 旧的半身图（武侠包）用 0.92 也成立，所以这里对两种都安全。
## 立绘高度 / 画面高。
## 之前 0.97 时人物几乎顶满画面，但对话框盖住下方 30%，
## 结果脸被压到对话框里（截图里冷幽幽只露出半张脸）。
## 0.84 让全身立绘的**头部**落在对话框上方的安全区，脚仍在框后。
const PORTRAIT_H_RATIO := 0.84
## 立绘底边相对画面底的比例。1.0 = 脚正好落在画面底。
## 底边位置：0.97 —— 脚刚好压在对话框上沿之后，不悬空也不被完全盖住
const BOTTOM_Y := 0.97
## 立绘宽度上限（相对画面宽），防止超宽人物挤掉另一侧
const MAX_W_RATIO := 0.34
const ACTIVE_TINT := Color(1, 1, 1)
const DIM_TINT := Color(0.62, 0.65, 0.72)
const ASPECT_DEFAULT := 0.8

var _slots: Dictionary = {}          # who -> Control（TextureRect 或柔光柱）
var _side_of: Dictionary = {}        # who -> "L"/"R"
var _active := ""


func _ready() -> void:
	set_anchors_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_IGNORE


func _side_used(side: String) -> String:
	for who in _side_of:
		if String(_side_of[who]) == side:
			return String(who)
	return ""


func enter(who: String, side: String, fx: String) -> void:
	var who_s := who
	if who_s == "" or who_s == "yuwen_yi":
		return
	if _slots.has(who_s):
		var c0: Control = _slots[who_s]
		var tw0 := create_tween()
		tw0.tween_property(c0, "modulate:a", 1.0, 0.15)
		_retint()
		return
	# 同侧有人 → 先请走
	var occupant := _side_used(side)
	if occupant != "":
		leave(occupant)

	var tex := G.tex(G.P_PORTRAIT() + Story.portrait_id(who_s) + ".png")
	var node: Control
	if tex != null:
		var tr := TextureRect.new()
		tr.texture = tex
		tr.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		tr.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT
		node = tr
	else:
		# 降级：一根竖着的柔光柱。刻意做成"氛围"而不是"缺失的图"，
		# 观众不会以为游戏坏了 —— 谁在说话由对话框名字牌交代。
		push_warning("portrait missing: " + who_s)
		var col := Color(String(Story.char_data(who_s).get("color", "#8899bb")))
		var glow := ColorRect.new()
		glow.color = Color(col.r, col.g, col.b, 0.055)
		node = glow
	node.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(node)
	_slots[who_s] = node
	_side_of[who_s] = side

	_layout_one(who_s, side)
	var target_x := node.position.x
	var from_dx := -90.0 if side == "R" else 90.0
	var y_off := 18.0
	if fx == "slide":
		node.position.x += from_dx
	node.position.y += y_off
	node.modulate.a = 0.0
	var tw := create_tween().set_parallel(true)
	tw.set_ease(Tween.EASE_OUT).set_trans(Tween.TRANS_CUBIC)
	tw.tween_property(node, "position:x", target_x, 0.34)
	tw.tween_property(node, "position:y", node.position.y - y_off, 0.34)
	tw.tween_property(node, "modulate:a", 1.0, 0.26)
	_retint()


func leave(who: String) -> void:
	if not _slots.has(who):
		return
	var node: Control = _slots[who]
	_slots.erase(who)
	_side_of.erase(who)
	if _active == who:
		_active = ""
	var tw := create_tween().set_parallel(true)
	tw.set_ease(Tween.EASE_IN).set_trans(Tween.TRANS_CUBIC)
	tw.tween_property(node, "modulate:a", 0.0, 0.22)
	tw.tween_property(node, "position:x", node.position.x + 40.0, 0.22)
	tw.chain().tween_callback(node.queue_free)
	_retint()


func clear_all() -> void:
	for who in _slots.keys():
		leave(String(who))
	_active = ""


## 谁在说话 —— 亮起来；其他人压暗
func set_speaker(who: String) -> void:
	_active = who
	_retint()


func _retint() -> void:
	for who in _slots:
		var node: Control = _slots[who]
		var is_active: bool = (String(who) == _active) or (_active == "")
		var target_tint: Color = ACTIVE_TINT if is_active else DIM_TINT
		var target_scale: float = 1.0 if is_active else 0.985
		node.pivot_offset = node.size * Vector2(0.5, 1.0)
		var tw := create_tween().set_parallel(true)
		tw.set_ease(Tween.EASE_OUT).set_trans(Tween.TRANS_SINE)
		tw.tween_property(node, "modulate", target_tint, 0.20)
		tw.tween_property(node, "scale", Vector2.ONE * target_scale, 0.20)


func _layout_one(who: String, side: String) -> void:
	var node: Control = _slots[who]
	var vw := size.x
	var vh := size.y
	if vw <= 1 or vh <= 1:
		return
	var ph := vh * PORTRAIT_H_RATIO
	var aspect := ASPECT_DEFAULT
	var tr := node as TextureRect
	if tr != null and tr.texture != null and tr.texture.get_height() > 0:
		aspect = float(tr.texture.get_width()) / float(tr.texture.get_height())
	var pw := ph * aspect
	# 宽度上限：再宽就把两人之间的对话框挤窄了
	var max_w := vw * MAX_W_RATIO
	if pw > max_w:
		pw = max_w
		ph = pw / aspect
	if tr == null:
		# 柔光柱：窄，且不吃满高度
		pw = vw * 0.16
		ph = vh * 0.62
	node.size = Vector2(pw, ph)
	var cx: float = vw * float(SIDE_X.get(side, 0.25))
	# 底边落在画面底 —— 全身站绘的脚踩在地上
	node.position = Vector2(cx - pw * 0.5, vh * BOTTOM_Y - ph)


func _relayout() -> void:
	for who in _slots:
		_layout_one(String(who), String(_side_of[who]))


func _notification(what: int) -> void:
	if what == NOTIFICATION_RESIZED:
		_relayout()


func present_count() -> int:
	return _slots.size()


func probe() -> Dictionary:
	var rows := []
	for who in _slots:
		var node: Control = _slots[who]
		rows.append({
			"who": who, "side": _side_of[who],
			"kind": "texture" if node is TextureRect else "glow",
			"pos": node.position, "size": node.size,
			"alpha": node.modulate.a,
		})
	return {"count": _slots.size(), "items": rows, "active": _active}
