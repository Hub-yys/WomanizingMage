class_name Backdrop
extends Control
## 动态主题背景 —— 纯 _draw 绘制，不用 shader、不用贴图也能跑。
##
## 元素按题材选：本作是国风江湖，所以用
##   远山剪影（三层视差） + 雾带（缓慢横移） + 光柱（斜射） + 浮尘（上浮回绕）
## 有 title_valley.png 时叠在底上做底图，没有就纯渐变（降级路径）。
##
## 约束（game-menu-design §5.4）：只改 _t 与粒子位置，queue_redraw()，
## 不碰任何游戏状态。

const MOUNTAIN_LAYERS := [
	{"h": 0.60, "seed": 11, "color": Color(0.09, 0.13, 0.16, 0.95), "speed": 4.0},
	{"h": 0.47, "seed": 23, "color": Color(0.06, 0.09, 0.12, 0.95), "speed": 7.0},
	{"h": 0.35, "seed": 37, "color": Color(0.04, 0.06, 0.085, 0.95), "speed": 11.0},
]
const DUST_COUNT := 56
const MIST_COUNT := 4

var _t := 0.0
var _dust: Array = []
var _mist: Array = []
var _bg_tex: Texture2D
var _rng := RandomNumberGenerator.new()


func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	_bg_tex = G.tex(G.P_BG() + "title_valley.png")
	_rng.seed = 20261208
	for i in DUST_COUNT:
		_dust.append({
			"x": _rng.randf(), "y": _rng.randf(),
			"r": _rng.randf_range(0.8, 2.6),
			"v": _rng.randf_range(0.006, 0.024),
			"a": _rng.randf_range(0.10, 0.42),
		})
	for i in MIST_COUNT:
		_mist.append({
			"y": _rng.randf_range(0.45, 0.92),
			"x": _rng.randf(),
			"h": _rng.randf_range(0.04, 0.10),
			"v": _rng.randf_range(0.006, 0.016),
			"a": _rng.randf_range(0.05, 0.12),
		})


func _process(delta: float) -> void:
	_t += delta
	queue_redraw()


func _draw() -> void:
	var w := size.x
	var h := size.y
	if w <= 1 or h <= 1:
		return

	# ---- 底：垂直渐变（降级也用这一层）
	draw_polygon(
		PackedVector2Array([Vector2(0, 0), Vector2(w, 0), Vector2(w, h), Vector2(0, h)]),
		PackedColorArray([
			Color(0.055, 0.075, 0.095), Color(0.050, 0.068, 0.088),
			Color(0.028, 0.036, 0.048), Color(0.020, 0.026, 0.034)]))

	# ---- 主题底图（有就用；用图片本身替代远山剪影的层次）
	if _bg_tex != null:
		var tex_aspect := float(_bg_tex.get_width()) / float(_bg_tex.get_height())
		var view_aspect := w / h
		var dw := w
		var dh := h
		if view_aspect > tex_aspect:
			dh = w / tex_aspect
		else:
			dw = h * tex_aspect
		# 极慢的推近，几乎察觉不到，但画面是"活"的
		var k := 1.0 + 0.02 * sin(_t * 0.06)
		dw *= k
		dh *= k
		draw_texture_rect(_bg_tex,
			Rect2((w - dw) * 0.5, (h - dh) * 0.5, dw, dh), false,
			Color(1, 1, 1, 0.92))
		# 顶部/底部压暗，保证菜单文字可读
		draw_polygon(
			PackedVector2Array([Vector2(0, 0), Vector2(w, 0),
				Vector2(w, h * 0.42), Vector2(0, h * 0.42)]),
			PackedColorArray([
				Color(0.02, 0.03, 0.04, 0.55), Color(0.02, 0.03, 0.04, 0.55),
				Color(0.02, 0.03, 0.04, 0.0), Color(0.02, 0.03, 0.04, 0.0)]))
		draw_polygon(
			PackedVector2Array([Vector2(0, h * 0.62), Vector2(w, h * 0.62),
				Vector2(w, h), Vector2(0, h)]),
			PackedColorArray([
				Color(0.01, 0.015, 0.02, 0.0), Color(0.01, 0.015, 0.02, 0.0),
				Color(0.01, 0.015, 0.02, 0.72), Color(0.01, 0.015, 0.02, 0.72)]))
	else:
		# 降级：程序化远山剪影
		for layer in MOUNTAIN_LAYERS:
			_draw_ridge(w, h, layer)

	# ---- 雾带（从右往左缓慢横移，出屏回绕）
	for m in _mist:
		m["x"] = fposmod(m["x"] - m["v"] * get_process_delta_time(), 1.4) - 0.2
		var my: float = m["y"] * h
		var mh: float = m["h"] * h
		var cx: float = m["x"] * w
		draw_polygon(
			PackedVector2Array([
				Vector2(cx - w * 0.42, my), Vector2(cx + w * 0.42, my),
				Vector2(cx + w * 0.52, my + mh), Vector2(cx - w * 0.34, my + mh)]),
			PackedColorArray([
				Color(0.55, 0.62, 0.68, 0.0), Color(0.55, 0.62, 0.68, 0.0),
				Color(0.55, 0.62, 0.68, m["a"]), Color(0.55, 0.62, 0.68, m["a"])]))

	# ---- 斜射光柱（很淡，两条，慢慢呼吸）
	for i in 2:
		var ph := _t * 0.10 + float(i) * 1.7
		var a := 0.030 + 0.018 * sin(ph)
		var x0 := w * (0.62 + 0.06 * float(i))
		draw_polygon(
			PackedVector2Array([
				Vector2(x0, -h * 0.1), Vector2(x0 + w * 0.10, -h * 0.1),
				Vector2(x0 - w * 0.22, h * 1.05), Vector2(x0 - w * 0.40, h * 1.05)]),
			PackedColorArray([
				Color(0.95, 0.92, 0.80, a), Color(0.95, 0.92, 0.80, a * 0.6),
				Color(0.95, 0.92, 0.80, 0.0), Color(0.95, 0.92, 0.80, 0.0)]))

	# ---- 浮尘（上浮，出顶回底）
	for d in _dust:
		d["y"] = fposmod(d["y"] - d["v"] * get_process_delta_time(), 1.0)
		var px: float = d["x"] * w + sin(_t * 0.4 + d["y"] * 12.0) * 6.0
		var py: float = d["y"] * h
		var rr: float = d["r"]
		draw_circle(Vector2(px, py), rr, Color(0.86, 0.80, 0.66, d["a"]))


func _draw_ridge(w: float, h: float, layer: Dictionary) -> void:
	"""三层山脊，各层用不同 seed 的确定性折线，视差速度不同。"""
	var n := 22
	var pts := PackedVector2Array()
	var base: float = h * float(layer["h"])
	var speed: float = float(layer["speed"])
	var off := _t * speed
	pts.append(Vector2(-20, h))
	for i in range(n + 1):
		var t := float(i) / float(n)
		var x := t * (w + 40) - 20
		# 用两层正弦叠出山形，不用随机数（每帧必须一致）
		var s := sin((t * 6.2 + float(layer["seed"]) * 0.11)) * 0.5 \
			+ sin((t * 13.7 + float(layer["seed"]) * 0.29)) * 0.28 \
			+ sin((t * 2.3 - off * 0.0012)) * 0.22
		var y := base - s * (h * 0.10)
		pts.append(Vector2(x, y))
	pts.append(Vector2(w + 20, h))
	var col: Color = layer["color"]
	draw_colored_polygon(pts, col)


## 供外部（图鉴 / 结算）复用的静态渐变底
static func gradient_panel(w: float, h: float) -> Control:
	var c := Control.new()
	c.custom_minimum_size = Vector2(w, h)
	return c
