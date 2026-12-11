# -*- coding: utf-8 -*-
"""立绘后处理 —— AI 生成的「无 alpha 立绘」→ 可直接进游戏的 RGBA 立绘。

## 为什么不是抠图

试过三条路，都失败在同一件事上：
  1. 按「到白色的距离」全局阈值 → 头发内、白袍上开洞
  2. 从四边区域生长 → 阈值松一点把人也吃掉，紧一点留着背景
  3. 纯软遮罩羽化 → 淡出处露出**源图的浅灰底**，在深色游戏里是一圈白边

结论：AI 立绘的 alpha 抠不干净。**换成"渐隐到深色"**：
    alpha 从 1 淡到 0 的同时，RGB 也一起压向游戏底色。
深色游戏背景上，这一圈读起来是「暗角/景深」，而不是「白边」。
这是摄影里 fade-to-black 的老办法，视觉上成立，且不会出现剪影锯齿。

## 管线

    等比缩放到目标画幅 → 内容按 alpha/亮度定锚 → 双软遮罩（椭圆+底部）
    → RGB 随 alpha 压暗 → 边缘羽化 → 输出 RGBA

用法：
    python portrait_pipeline.py --in A.png --out B.png --size 640x800
    python portrait_pipeline.py --batch IN_DIR OUT_DIR
    python portrait_pipeline.py --keep-alpha --in A.png --out B.png   # 已有 alpha 的走这条
"""
import argparse
import os
import sys

import numpy as np
from PIL import Image, ImageFilter

# 遮罩形状（相对画幅）
CORE_X, CORE_Y = 0.50, 0.40
RX, RY = 0.47, 0.50
BOTTOM_FADE = 0.16
TOP_FADE = 0.06
FEATHER = 22

# 淡出时压向的颜色：与游戏主题底色（#0e0f13 一族）一致
EDGE_DARK = np.array([0.055, 0.060, 0.070], dtype=np.float32)


def _fit_cover(im, tw, th, anchor=0.42):
    w, h = im.size
    s = max(tw / w, th / h)
    nw, nh = max(1, int(round(w * s))), max(1, int(round(h * s)))
    im = im.resize((nw, nh), Image.LANCZOS)
    ox = (nw - tw) // 2
    oy = int(round((nh - th) * anchor))
    oy = max(0, min(oy, nh - th))
    return im.crop((ox, oy, ox + tw, oy + th))


def soft_alpha(w, h):
    """渐隐遮罩。

    v1 用 smoothstep((1.10-d)/0.42)：alpha 在 d=1.10 处**突然归零**，
    在明亮背景上会露一圈清晰的灰环（因为源图的浅灰底还在半透明区里）。

    v2 改成**高斯式长尾**：alpha = exp(-k*d^2)，永远不到 0 但衰减极快，
    没有"边界"就没有环。配合 RGB 同步压暗，读起来是景深。
    """
    yy, xx = np.mgrid[0:h, 0:w].astype(np.float32)
    cx, cy = CORE_X * w, CORE_Y * h
    rx, ry = RX * w, RY * h
    d = np.sqrt(((xx - cx) / rx) ** 2 + ((yy - cy) / ry) ** 2)

    # 核心区完全实心，之后按幂次衰减。
    # 参数是实测调出来的：核心 0.74 / 过渡 0.30 / 尾部半径 0.86。
    # 更小 → 亮背景上出现"暗椭圆"；更大 → 露出源图的浅灰底（白边）。
    core = np.clip((0.74 - d) / 0.30, 0.0, 1.0)
    core = core * core * (3 - 2 * core)
    tail = np.exp(-((d / 0.86) ** 5) * 1.0)
    a = np.maximum(core, tail)

    # 底部：人物到画幅底就收（半身立绘不该拖到膝盖）
    fy = max(1.0, BOTTOM_FADE * h)
    y0 = h - fy
    lin = np.clip((yy - y0) / fy, 0.0, 1.0)
    a = np.minimum(a, 1.0 - lin * lin)

    # 顶部：轻收，避免发顶被齐平切断
    ty = max(1.0, TOP_FADE * h)
    a = np.minimum(a, np.clip(yy / ty, 0.0, 1.0))
    return np.clip(a, 0.0, 1.0)


def compose(im, tw=640, th=800, anchor=0.42, keep_alpha=False):
    im = im.convert("RGBA")

    if keep_alpha:
        # 源图已有 alpha（旧 HD 立绘）：只做尺寸，底部对齐
        w, h = im.size
        s = min(tw / w, th / h)
        nw, nh = max(1, int(round(w * s))), max(1, int(round(h * s)))
        small = im.resize((nw, nh), Image.LANCZOS)
        canvas = Image.new("RGBA", (tw, th), (0, 0, 0, 0))
        canvas.paste(small, ((tw - nw) // 2, th - nh), small)
        return canvas

    rgb = np.asarray(_fit_cover(im.convert("RGB"), tw, th, anchor),
                     dtype=np.float32) / 255.0
    a = soft_alpha(tw, th)

    # ★ 颜色跟着 alpha 一起压向深色，淡出处不留白边。
    #   指数 1.0 = 只在真正半透明的那一圈压暗；用 0.5 会把人物边缘也吃掉。
    k = (a[..., None])
    rgb = rgb * k + EDGE_DARK * (1.0 - k)

    # 羽化
    am = Image.fromarray((a * 255).astype(np.uint8)).filter(
        ImageFilter.GaussianBlur(FEATHER))
    a2 = np.asarray(am, dtype=np.float32) / 255.0
    rgb = np.clip(rgb, 0.0, 1.0)

    out = np.dstack([(rgb * 255).astype(np.uint8), (a2 * 255).astype(np.uint8)])
    return Image.fromarray(out, "RGBA")


def main():
    ap = argparse.ArgumentParser()
    ap.add_argument("--in", dest="src")
    ap.add_argument("--out", dest="dst")
    ap.add_argument("--size", default="640x800")
    ap.add_argument("--anchor", type=float, default=0.42)
    ap.add_argument("--keep-alpha", action="store_true")
    ap.add_argument("--batch", nargs=2, metavar=("IN", "OUT"))
    a = ap.parse_args()

    tw, th = [int(v) for v in a.size.lower().split("x")]

    if a.batch:
        sd, od = a.batch
        os.makedirs(od, exist_ok=True)
        for f in sorted(os.listdir(sd)):
            if not f.lower().endswith((".png", ".jpg", ".jpeg", ".webp")):
                continue
            out = compose(Image.open(os.path.join(sd, f)), tw, th,
                          a.anchor, a.keep_alpha)
            q = os.path.join(od, os.path.splitext(f)[0] + ".png")
            out.save(q)
            print("%-40s -> %s" % (f, os.path.basename(q)))
        return

    if not a.src or not a.dst:
        ap.print_help()
        sys.exit(2)
    out = compose(Image.open(a.src), tw, th, a.anchor, a.keep_alpha)
    os.makedirs(os.path.dirname(os.path.abspath(a.dst)) or ".", exist_ok=True)
    out.save(a.dst)
    print(a.dst, out.size)


if __name__ == "__main__":
    main()
