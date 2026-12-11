# -*- coding: utf-8 -*-
"""画风统一器 v4 —— 只做**调色**，不量化、不分档、不碰 alpha。

## 为什么砍到这么少

v1/v2 抠图：AI 立绘的 alpha 抠不干净（发丝/浅色袍/半透明衣袖）。
v3 加了 k-means 量化：32 色把山峦压成色块，画面直接垮掉。
结论 —— **统一画风靠调色，不靠降色数**。这些东西才真的影响「像不像同一批图」：
    色温、对比度、饱和度、暗部密度、锐度。

管线：
    1. 白平衡到统一暖度（去 AI 图常见的偏青）
    2. 亮度百分位归一（只压极端值，中间调不动）
    3. 温和饱和度提升
    4. 暗部加一层冷色（国风青灰暗部）
    5. 轻微 S 曲线（提对比，不丢细节）

参数很保守，因为原图本身已经好看，改动大了反而坏。

用法：
    python grade.py --in A.png --out B.png
    python grade.py --batch IN_DIR OUT_DIR
"""
import argparse
import os
import sys

import numpy as np
from PIL import Image

SAT = 1.06            # 饱和度（克制）
WARM = (1.010, 1.000, 0.990)
SHADOW_MIX = 0.16     # 暗部冷色占比
SHADOW_COOL = (0.92, 0.97, 1.06)
CONTRAST = 0.10       # S 曲线强度


def _lum(a):
    return (a * np.array([0.299, 0.587, 0.114], dtype=np.float32)).sum(2, keepdims=True)


def grade(rgb01):
    a = np.clip(rgb01 * np.array(WARM, dtype=np.float32), 0.0, 1.0)

    # --- 亮度百分位归一（只压极端，中间调保持线性）
    lum = _lum(a)
    lo = float(np.percentile(lum, 0.5))
    hi = float(np.percentile(lum, 99.5))
    span = max(hi - lo, 1e-3)
    if span < 0.999:
        a = np.clip((a - lo) / span, 0.0, 1.0)
        lum = _lum(a)

    # --- 温和 S 曲线（x + k*x*(1-x)*(2x-1) 在两端拉开中间不动）
    a = np.clip(a + CONTRAST * a * (1.0 - a) * (2.0 * a - 1.0), 0.0, 1.0)

    # --- 饱和度
    lum2 = _lum(a)
    a = np.clip(lum2 + (a - lum2) * SAT, 0.0, 1.0)

    # --- 暗部加冷（混合，不是相乘；乘会把暗部压成洞）
    lum3 = _lum(a)
    shadow = np.clip((0.30 - lum3) / 0.30, 0.0, 1.0) ** 1.8
    cool = a * np.array(SHADOW_COOL, dtype=np.float32)
    a = np.clip(a * (1.0 - shadow * SHADOW_MIX) + cool * (shadow * SHADOW_MIX), 0.0, 1.0)

    return a


def process(im):
    im = im.convert("RGBA")
    arr = np.asarray(im, dtype=np.float32) / 255.0
    rgb = grade(arr[..., :3])
    out = np.dstack([(np.clip(rgb, 0, 1) * 255).astype(np.uint8),
                     (arr[..., 3] * 255).astype(np.uint8)])
    return Image.fromarray(out, "RGBA")


def main():
    ap = argparse.ArgumentParser()
    ap.add_argument("--in", dest="src")
    ap.add_argument("--out", dest="dst")
    ap.add_argument("--batch", nargs=2, metavar=("IN", "OUT"))
    a = ap.parse_args()

    if a.batch:
        sd, od = a.batch
        os.makedirs(od, exist_ok=True)
        for f in sorted(os.listdir(sd)):
            if not f.lower().endswith((".png", ".jpg", ".jpeg", ".webp")):
                continue
            out = process(Image.open(os.path.join(sd, f)))
            q = os.path.join(od, os.path.splitext(f)[0] + ".png")
            out.save(q)
            print("%-44s -> %s" % (f, os.path.basename(q)))
        return

    if not a.src or not a.dst:
        ap.print_help()
        sys.exit(2)
    out = process(Image.open(a.src))
    os.makedirs(os.path.dirname(os.path.abspath(a.dst)), exist_ok=True)
    out.save(a.dst)
    print(a.dst, out.size)


if __name__ == "__main__":
    main()
