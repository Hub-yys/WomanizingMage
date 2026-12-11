# -*- coding: utf-8 -*-
"""Alpha 抠图（纯 numpy，无外部依赖）。

## 为什么不能简单用"颜色差"

AI 生成的站绘背景是**摄影棚灰渐变**（上暗下亮的竖直渐变），不是纯色。
用「到某个背景色的距离」是一定失败的：画面下方接近白的地方全是"前景"，
画面顶部接近灰的地方全是"背景"。

## 做法：先建模背景，再取差

背景是一块**平滑曲面**，可以用边界像素拟合出来：
    1. 取图像四周 12px 宽的边框环，这些**必然是背景**
    2. 用 (x, y) 的二次多项式最小二乘拟合每个 RGB 通道
       —— 足以描述竖直渐变 + 轻微径向明暗
    3. 在全图上求预测背景 B(x,y)，实际像素 P(x,y)
    4. alpha = smoothstep(|P - B|, t0, t1)
    5. 形态学清边（Max/Min 滤波）+ 高斯羽化

这套对「灰渐变底的站绘」是稳的，而且完全不依赖 rembg / onnx。

## 已知局限

人物在地面的**投影**会被当成前景保留（它是真实色差）。
对视觉小说立绘来说这反而是好事——脚下有影子，人物才站得住。

用法：
    python matte.py --in A.png --out B.png
    python matte.py --batch IN OUT
"""
import argparse
import os
import sys

import numpy as np
from PIL import Image, ImageFilter

BORDER = 12          # 取样边框宽度
T0 = 14 / 255.0      # 开始变成前景的色差
T1 = 34 / 255.0      # 完全成为前景的色差
FEATHER = 1.2        # 高斯羽化 sigma


def _fit_bg(rgb, border=BORDER):
    """用边框像素拟合二次曲面背景，返回预测的 B (H,W,3)。"""
    h, w, _ = rgb.shape
    # 采样点：四条边框环
    ys, xs = np.mgrid[0:h, 0:w]
    ring = (ys < border) | (ys >= h - border) | (xs < border) | (xs >= w - border)
    yy = ys[ring].astype(np.float64) / h
    xx = xs[ring].astype(np.float64) / w
    samples = rgb[ring].astype(np.float64)          # (N,3)

    # 设计矩阵：1, x, y, x^2, y^2, xy, x^3, y^3
    A = np.stack([np.ones_like(xx), xx, yy, xx * xx, yy * yy, xx * yy,
                  xx ** 3, yy ** 3], axis=1)        # (N,8)

    # 每个通道单独最小二乘
    coef = np.linalg.lstsq(A, samples, rcond=None)[0]   # (8,3)

    Y, X = np.mgrid[0:h, 0:w].astype(np.float64)
    X /= w
    Y /= h
    Afull = np.stack([np.ones_like(X), X, Y, X * X, Y * Y, X * Y,
                      X ** 3, Y ** 3], axis=-1)         # (H,W,8)
    pred = Afull @ coef                                 # (H,W,3)
    return np.clip(pred, 0.0, 1.0)


def _smoothstep(x, e0, e1):
    t = np.clip((x - e0) / max(e1 - e0, 1e-6), 0.0, 1.0)
    return t * t * (3 - 2 * t)


def matte(im, t0=T0, t1=T1, border=BORDER):
    im = im.convert("RGB")
    rgb = np.asarray(im, dtype=np.float64) / 255.0
    bg = _fit_bg(rgb, border)
    diff = np.abs(rgb - bg).max(axis=2)
    a = _smoothstep(diff, t0, t1)

    # 形态学清边：先闭（补小洞）再开（去毛刺）
    am = Image.fromarray((a * 255).astype(np.uint8))
    am = am.filter(ImageFilter.MaxFilter(7)).filter(ImageFilter.MinFilter(7))
    am = am.filter(ImageFilter.MinFilter(3)).filter(ImageFilter.MaxFilter(3))
    if FEATHER > 0:
        am = am.filter(ImageFilter.GaussianBlur(FEATHER))
    a = np.asarray(am, dtype=np.float32) / 255.0

    # 半透明区域的颜色"去背景污染"：把像素往纯前景颜色拉
    # P = a*F + (1-a)*B  ->  F = (P - (1-a)*B) / a
    aa = np.maximum(a, 0.02)[..., None]
    fc = (rgb - (1 - aa) * bg) / aa
    fc = np.clip(fc, 0.0, 1.0)
    # 全透明处保持原色（看不见）
    rgb = np.where(a[..., None] > 0.01, fc, rgb)

    out = np.dstack([(rgb * 255).astype(np.uint8),
                     (a * 255).astype(np.uint8)])
    return Image.fromarray(out, "RGBA")


def main():
    ap = argparse.ArgumentParser()
    ap.add_argument("--in", dest="src")
    ap.add_argument("--out", dest="dst")
    ap.add_argument("--t0", type=float, default=T0 * 255)
    ap.add_argument("--t1", type=float, default=T1 * 255)
    ap.add_argument("--batch", nargs=2, metavar=("IN", "OUT"))
    a = ap.parse_args()

    if a.batch:
        sd, od = a.batch
        os.makedirs(od, exist_ok=True)
        for f in sorted(os.listdir(sd)):
            if not f.lower().endswith((".png", ".jpg", ".jpeg", ".webp")):
                continue
            out = matte(Image.open(os.path.join(sd, f)),
                        a.t0 / 255.0, a.t1 / 255.0)
            q = os.path.join(od, os.path.splitext(f)[0] + ".png")
            out.save(q)
            arr = np.array(out)[..., 3]
            print("%-24s -> %s  不透明占比 %.1f%%"
                  % (f, os.path.basename(q), (arr > 200).mean() * 100))
        return

    if not a.src or not a.dst:
        ap.print_help()
        sys.exit(2)
    out = matte(Image.open(a.src), a.t0 / 255.0, a.t1 / 255.0)
    os.makedirs(os.path.dirname(os.path.abspath(a.dst)) or ".", exist_ok=True)
    out.save(a.dst)
    print(a.dst, out.size)


if __name__ == "__main__":
    main()
