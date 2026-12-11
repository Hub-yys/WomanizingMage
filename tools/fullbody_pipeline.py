# -*- coding: utf-8 -*-
"""全身立绘后处理 v3 —— 不再抠图，改成「椭圆暗角出画」。

## 三次失败记录（每次都换了一条路）

1. **软遮罩矩形羽化** → 深灰底在画面上是一个明显的方盒子。
2. **二次曲面拟合背景 + 差值抠图** → AI 的底不是渐变，是**径向光晕**，
   拟合出来的 B 与真实背景差得很远，抠出来一块弧形色斑。
3. **绿幕 / 品红幕** → 模型会把背景色**染进衣服和头发**（绿幕出绿袍，
   品红幕出粉袍），比背景本身还难看。

结论：这个模型（sana）没有 "isolated on background" 的能力。
所以**不要在抠图上继续投入**。

## v3 的做法：让立绘自己"消失"在画面边缘

按**椭圆**做遮罩，中心完全不透明，向外快速衰减到 0。
配合同步的 fade-to-dark，人像从暗角里浮出来 —— 这是影楼的暗角人像打法，
视觉上成立，而且无论放在什么背景上都不出现硬边框。

参数是拿实际截图量出来的：
    · 椭圆中心 (0.5, 0.45)，半径 (0.52, 0.60) —— 覆盖到脚
    · 衰减指数 4.0 —— 边界软化但形状还在
    · 底边额外保留 —— 脚必须完整（之前吃过这个亏）

用法：
    python fullbody_pipeline.py --batch IN OUT
"""
import argparse
import os
import sys

import numpy as np
from PIL import Image, ImageFilter

EDGE_DARK = np.array([0.052, 0.058, 0.070], dtype=np.float32)
FEATHER = 26

CX, CY = 0.50, 0.46      # 椭圆中心
RX, RY = 0.46, 0.52      # 椭圆半径（相对画幅）
## 关键：半径必须 < 0.5，椭圆边界才落在**画布内**。
## 初版写成 0.54，边界跑到画布外 → 四边 alpha 永远不归零，
## 整块画布都是半透明实体，在游戏里就是一个灰方框。
SOFT = 1.26              # 衰减到 0 的半径倍数


def _edge_window(w, h, side=0.025, top=0.02, bottom=0.0):
    """强制画布边缘归零。底部为 0 表示**不裁** —— 脚要落在画布底。"""
    yy, xx = np.mgrid[0:h, 0:w].astype(np.float32)
    win = np.ones((h, w), dtype=np.float32)

    def ramp(dist, span):
        if span <= 0:
            return np.ones_like(dist)
        return np.clip(dist / (span * (w if span == side else h)), 0.0, 1.0)

    if side > 0:
        wx = np.clip(xx / (side * w), 0.0, 1.0)
        wr = np.clip((w - 1 - xx) / (side * w), 0.0, 1.0)
        win = np.minimum(win, np.minimum(wx, wr))
    if top > 0:
        win = np.minimum(win, np.clip(yy / (top * h), 0.0, 1.0))
    if bottom > 0:
        win = np.minimum(win, np.clip((h - 1 - yy) / (bottom * h), 0.0, 1.0))
    win = win * win * (3 - 2 * win)
    return win


def oval_alpha(w, h):
    """椭圆遮罩 + **画布边缘硬归零**。

    重要教训：AI 图的背景不是灰底，是**暗色光斑**（中间亮、四周暗）。
    任何"按色差裁内容"都会把整幅图判成内容 —— 裁不出来。
    所以不裁了：直接在遮罩上把边缘乘到 0，椭圆之外统统透明。
    这样无论背景有多花，画布边缘一定是干净的。
    """
    yy, xx = np.mgrid[0:h, 0:w].astype(np.float32)
    nx = (xx / w - CX) / RX
    ny = (yy / h - CY) / RY
    d = np.sqrt(nx * nx + ny * ny)          # 0 中心，1 椭圆边界
    t = np.clip((SOFT - d) / (SOFT - 0.78), 0.0, 1.0)
    a = t * t * (3 - 2 * t)
    a = a ** 1.05

    # 脚部补强：水平 0.50±0.26、竖直 >0.76 处给实心（脚不能被吃掉）
    x_ok = np.clip((0.26 - np.abs(xx / w - 0.5)) / 0.10, 0.0, 1.0)
    foot = np.clip((yy / h - 0.76) / 0.12, 0.0, 1.0)
    a = np.maximum(a, foot * x_ok)
    foot_zone = foot * x_ok

    # ★ 画布边缘硬归零（foot_zone 除外，让脚落到底）
    edge = np.ones((h, w), dtype=np.float32)
    sw, st, sb = 0.10, 0.06, 0.0
    wx = np.clip(np.minimum(xx / (sw * w), (w - 1 - xx) / (sw * w)), 0.0, 1.0)
    wt = np.clip(yy / (st * h), 0.0, 1.0)
    wb = np.clip((h - 1 - yy) / (max(sb, 0.02) * h), 0.0, 1.0)
    edge = np.minimum(np.minimum(wx, wt), wb)
    edge = edge * edge * (3 - 2 * edge)
    a = a * np.maximum(edge, foot_zone)

    return np.clip(a, 0.0, 1.0)


def trim(im, tol=40):
    """裁掉 AI 图四周的多余留白。

    踩过的坑：初版 tol=22 太小，灰渐变背景的细微变化被判成"内容"，
    结果整张图一字不裁 —— 人物之外那一大片灰底全部进了画布，
    游戏里就是一个灰方框。

    这里改为**按列/行的前景像素**判断，并要求一行/列至少有 4% 的像素
    明显偏离背景色，才认为它属于人物。人物本身是深色的，灰底再暗也暗不到
    这个程度，所以判得开。
    """
    rgb = np.asarray(im.convert("RGB"), dtype=np.float32)
    h, w, _ = rgb.shape
    border = np.concatenate([rgb[0, :], rgb[-1, :], rgb[:, 0], rgb[:, -1]], axis=0)
    bg = np.median(border, axis=0)
    diff = np.abs(rgb - bg).max(axis=2)
    mask = diff > tol

    cols = mask.sum(axis=0) / max(h, 1)
    rows = mask.sum(axis=1) / max(w, 1)
    cx = np.where(cols > 0.04)[0]
    cy = np.where(rows > 0.04)[0]
    if cx.size == 0 or cy.size == 0:
        return im
    return im.crop((int(cx[0]), int(cy[0]), int(cx[-1]) + 1, int(cy[-1]) + 1))


def compose(im, tw=760, th=1140):
    im = trim(im.convert("RGBA"))

    # 底对齐，脚贴画布底（留 1% 呼吸）
    pad = int(th * 0.01)
    s = min(tw / im.width, (th - pad) / im.height)
    nw = max(1, int(round(im.width * s)))
    nh = max(1, int(round(im.height * s)))
    body = im.resize((nw, nh), Image.LANCZOS)

    canvas = Image.new("RGBA", (tw, th), (0, 0, 0, 0))
    canvas.alpha_composite(body, ((tw - nw) // 2, th - pad - nh))

    arr = np.asarray(canvas, dtype=np.float32) / 255.0
    rgb = arr[..., :3].copy()
    base_a = arr[..., 3]

    a = np.minimum(oval_alpha(tw, th), base_a)
    am = Image.fromarray((a * 255).astype(np.uint8)).filter(
        ImageFilter.GaussianBlur(FEATHER))
    a = np.asarray(am, dtype=np.float32) / 255.0
    # 羽化后重新保证脚不被切
    a[-pad - 3:, :] = np.maximum(a[-pad - 3:, :], base_a[-pad - 3:, :])

    # 颜色随 alpha 压向深色；指数 1.0 = 只压半透明的那圈
    k = a[..., None]
    rgb = np.clip(rgb * k + EDGE_DARK * (1.0 - k), 0.0, 1.0)

    out = np.dstack([(rgb * 255).astype(np.uint8), (a * 255).astype(np.uint8)])
    return Image.fromarray(out, "RGBA")


def main():
    ap = argparse.ArgumentParser()
    ap.add_argument("--in", dest="src")
    ap.add_argument("--out", dest="dst")
    ap.add_argument("--w", type=int, default=760)
    ap.add_argument("--h", type=int, default=1140)
    ap.add_argument("--batch", nargs=2, metavar=("IN", "OUT"))
    a = ap.parse_args()

    if a.batch:
        sd, od = a.batch
        os.makedirs(od, exist_ok=True)
        for f in sorted(os.listdir(sd)):
            if not f.lower().endswith((".png", ".jpg", ".jpeg", ".webp")):
                continue
            out = compose(Image.open(os.path.join(sd, f)), a.w, a.h)
            q = os.path.join(od, os.path.splitext(f)[0] + ".png")
            out.save(q)
            print("%-24s -> %s %s" % (f, os.path.basename(q), out.size))
        return

    if not a.src or not a.dst:
        ap.print_help()
        sys.exit(2)
    out = compose(Image.open(a.src), a.w, a.h)
    os.makedirs(os.path.dirname(os.path.abspath(a.dst)) or ".", exist_ok=True)
    out.save(a.dst)
    print(a.dst, out.size)


if __name__ == "__main__":
    main()
