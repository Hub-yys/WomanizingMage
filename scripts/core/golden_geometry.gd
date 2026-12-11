# -*- coding: utf-8 -*-
"""GoldenUI —— 窗口几何的唯一来源。

规则（design-golden-ui）：
    width  = round(SW * 0.82)
    height = round((SH - TB) * 0.87)
    横向按整屏居中，纵向按「可用区域」居中（不压任务栏）
游戏是 16:9 定比：在黄金框内等比收缩（shrink），窗口本身缩到框内。
全屏时用显示器原生分辨率，不套 0.82 / 0.87。

本文件是**唯一**允许出现 0.82 / 0.87 的地方。
"""
class_name GoldenUI
extends RefCounted

const RATIO_W := 0.82
const RATIO_H := 0.87
const MIN_W := 960
const MIN_H := 540
const GAME_ASPECT := 16.0 / 9.0


static func _rhalf(x: float) -> int:
	# 四舍五入（.5 进位）。Godot 的 roundi 对负数不是 .5 进位，自己不碰负数。
	return int(floor(x + 0.5))


## 返回 {width,height,x,y,screen,taskbar,available,clamped}
static func compute(screen: Vector2i, taskbar: int) -> Dictionary:
	var sw := float(screen.x)
	var sh := float(screen.y)
	var tb: int = maxi(taskbar, 0)
	var avail := sh - float(tb)
	if sw <= 0.0 or avail <= 0.0:
		# 探测失败：退到一个安全值，并让调用方记录日志
		return {
			"width": 1600, "height": 900, "x": 80, "y": 60,
			"screen": screen, "taskbar": tb, "available": avail,
			"clamped": true, "fallback": true,
		}
	var w := _rhalf(sw * RATIO_W)
	var h := _rhalf(avail * RATIO_H)
	var clamped := false
	if w < MIN_W:
		w = MIN_W
		clamped = true
	if h < MIN_H:
		h = MIN_H
		clamped = true
	if float(w) > sw:
		w = int(sw)
		clamped = true
	if float(h) > avail:
		h = int(avail)
		clamped = true
	var x := _rhalf((sw - float(w)) * 0.5)
	var y := _rhalf((avail - float(h)) * 0.5)
	return {
		"width": w, "height": h, "x": x, "y": y,
		"screen": screen, "taskbar": tb, "available": avail,
		"clamped": clamped, "fallback": false,
	}


## 在黄金框内按 16:9 收缩；返回 {width,height,x,y,bars}
## 收缩后的边长用**四舍五入**（不是 floor）：2519/1.7778 = 1416.94 → 1417。
## 用 floor 会少 1px，画面区宽高比就偏成 1.7790（误差 1.2px），
## 规范要求 <1px，所以这里必须 .5 进位。
static func fit_aspect(box: Dictionary, aspect: float) -> Dictionary:
	var W := float(box["width"])
	var H := float(box["height"])
	var cw := W
	var ch := H
	if W / H > aspect:
		ch = H
		cw = float(_rhalf(H * aspect))
	else:
		cw = W
		ch = float(_rhalf(W / aspect))
	var wx := int(box["x"]) + _rhalf((W - cw) * 0.5)
	var wy := int(box["y"]) + _rhalf((H - ch) * 0.5)
	return {
		"width": int(cw), "height": int(ch), "x": wx, "y": wy,
		"bars": {
			"left": _rhalf((W - cw) * 0.5),
			"right": int(ceil((W - cw) * 0.5)),
			"top": _rhalf((H - ch) * 0.5),
			"bottom": int(ceil((H - ch) * 0.5)),
		},
	}
