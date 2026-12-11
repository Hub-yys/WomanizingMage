# -*- coding: utf-8 -*-
"""立绘出口统一处理 —— 把 640x800 的立绘裁到「半身」并压掉溢出的底边。

为什么需要这一步
----------------
`CastLayer` 的摆法是「底边贴对话框上沿、头顶出画」，这是半身立绘的标准摆法。
但源立绘是**到腰/到膝**的构图，直接贴底会把大腿和背景残影一起拖进对话框上方，
看起来像立绘在漏。实测：a_he / du_yan_bao / liu_bo / sun_sao / xiao_er 的
底边 alpha 均值 225~248 —— 那一整条是不透明的衣摆/背景。

做法
----
1. 从顶部保留 `KEEP_H`（默认 0.78）的高度，切掉下面的衣摆
2. 底部 12% 做线性淡出（羽化），保证没有硬切口
3. 内容按 alpha 包围盒**横向居中**，避免左右偏
4. 输出仍是 640x800（画布不变，只是内容位置变了），下游不用改

用法：
    python crop_halfbody.py                 # 处理 assets/portrait/
    python crop_halfbody.py --keep 0.80
"""
import argparse
import os

import numpy as np
from PIL import Image, ImageFilter

ROOT = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
PT = os.path.join(ROOT, "assets", "portrait")
OUT_W, OUT_H = 640, 800


def process(im, keep=0.78, fade=0.14):
    """把「到腰/到膝」的立绘裁成半身。

    只对**已经有干净 alpha** 的立绘有意义（旧 HD 那批）。
    AI 生成的那批已经在 portrait_pipeline 里做过渐隐到深色，
    再裁一次会在头顶切出一道硬线 —— 那种情况本函数直接跳过。

    判定：底部 4% 若已经基本透明（mean < 40），说明已经是柔边半身，跳过。
    """
    im = im.convert("RGBA")
    arr = np.asarray(im, dtype=np.float32) / 255.0
    h0 = arr.shape[0]
    if arr[-max(2, h0 // 25):, :, 3].mean() < 40 / 255.0:
        return im          # 已经处理过
    w, h = im.size
    alpha = arr[..., 3]

    # --- 1. 取内容包围盒（横向用 alpha 加权，抗噪）
    col = alpha.sum(axis=0)
    rows = alpha.sum(axis=1)
    xs = np.where(col > max(col.max() * 0.02, 1.0))[0]
    if xs.size == 0:
        return im
    x0, x1 = int(xs[0]), int(xs[-1])
    ys = np.where(rows > max(rows.max() * 0.02, 1.0))[0]
    y0 = int(ys[0]) if ys.size else 0

    # --- 2. 垂直裁到 keep 比例（从内容顶开始算）
    content_h = max(h - y0, 1)
    cut_y = y0 + int(content_h * keep)
    cut_y = min(cut_y, h)

    top = arr[:cut_y, :, :].copy()
    ch = top.shape[0]

    # --- 3. 底部羽化
    fade_h = max(2, int(ch * fade))
    ramp = np.ones((ch, 1), dtype=np.float32)
    ramp[-fade_h:, 0] = np.linspace(1.0, 0.0, fade_h) ** 0.85
    top[..., 3] *= ramp

    # --- 4. 横向居中到画布
    img = Image.fromarray((top * 255).astype(np.uint8), "RGBA")
    cw = x1 - x0 + 1
    mid = (x0 + x1) // 2
    canvas = Image.new("RGBA", (OUT_W, OUT_H), (0, 0, 0, 0))
    # 目标：内容水平中心落在画布中心
    dx = OUT_W // 2 - mid
    dy = OUT_H - ch          # 底对齐
    canvas.alpha_composite(img, (dx, max(dy, 0)))
    return canvas


def main():
    ap = argparse.ArgumentParser()
    ap.add_argument("--keep", type=float, default=0.78)
    ap.add_argument("--fade", type=float, default=0.14)
    ap.add_argument("--dir", default=PT)
    a = ap.parse_args()
    for f in sorted(os.listdir(a.dir)):
        if not f.endswith(".png") or f.startswith("_"):
            continue
        p = os.path.join(a.dir, f)
        im = Image.open(p)
        out = process(im, a.keep, a.fade)
        out.save(p)
        alpha = np.array(out)[..., 3]
        print("%-20s bottom_edge_mean=%3.0f  size=%s"
              % (f, alpha[-1, :].mean(), out.size))


if __name__ == "__main__":
    main()
