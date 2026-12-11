# -*- coding: utf-8 -*-
"""Alpha 抠图 + 画风统一（v2）。

v1 的问题：按「到白色的距离」全局阈值抠图 → 头发内部、浅色衣服出现空洞。
v2 改为 **边缘洪水填充（flood fill from borders）**：
    背景 = 从图像四边出发、与相邻像素颜色差 < tol 的可达区域
    前景 = 其余部分（含被前景色包围的区域，天然保住头发高光与白袍）
再对 alpha 做形态学清理 + 1px 羽化，最后统一画风。

用法：
    python stylize.py --in IMG --out OUT [--mode cel|none] [--tol 26]
    python stylize.py --batch IN_DIR OUT_DIR [--mode cel]
"""
import argparse
import os
import sys
from collections import deque

import numpy as np
from PIL import Image, ImageFilter

OUTLINE_COL = (28, 30, 38)
PALETTE_K = 44


# ------------------------------------------------------------------ alpha
def chroma_alpha(rgb, key=(255, 0, 255), tol=48):
    """色键抠图：针对 **纯品红 / 纯绿** 背景，最稳的一条路。

    相比「从边缘生长」，色键只看颜色本身，不受光线渐变影响。
    生成立绘的 prompt 里已经要求 magenta background，这里直接按色距取 alpha。
    """
    k = np.array(key, dtype=np.float32) / 255.0
    dist = np.sqrt(((rgb - k) ** 2).sum(axis=2))
    a = np.clip((dist - 0.06) / 0.16, 0.0, 1.0)
    # 背景常被压缩成偏暗的品红，放宽一档
    if a.mean() < 0.25:
        a = np.clip((dist - 0.02) / 0.10, 0.0, 1.0)
    am = Image.fromarray((a * 255).astype(np.uint8))
    # 去背景碎片：先开后闭
    am = am.filter(ImageFilter.MinFilter(3)).filter(ImageFilter.MaxFilter(3))
    am = am.filter(ImageFilter.MaxFilter(5)).filter(ImageFilter.MinFilter(5))
    am = am.filter(ImageFilter.GaussianBlur(1))
    return np.asarray(am, dtype=np.float32) / 255.0


def flood_bg_alpha(rgb, tol=10, feather=1):
    """从四边做 **局部** 区域生长取背景，返回 alpha ∈ [0,1]。

    与「全局阈值」的差别：每一步只比较**相邻像素**，所以能顺着平滑渐变长过去，
    但在角色硬边缘处停住 —— AI 生成的浅灰底/渐变底就是靠这条才抠得干净。
    """
    h, w, _ = rgb.shape
    visited = np.zeros((h, w), dtype=bool)
    q = deque()
    for x in range(w):
        q.append((x, 0))
        q.append((x, h - 1))
    for y in range(h):
        q.append((0, y))
        q.append((w - 1, y))

    # 只从「像背景」的边像素出发；四边中位数太亮/太暗时也能兜住
    border = np.concatenate([
        rgb[0, :, :], rgb[-1, :, :], rgb[:, 0, :], rgb[:, -1, :]
    ], axis=0)
    seed = np.median(border, axis=0)

    t = tol / 255.0
    while q:
        x, y = q.popleft()
        if visited[y, x]:
            continue
        visited[y, x] = True
        for nx, ny in ((x - 1, y), (x + 1, y), (x, y - 1), (x, y + 1)):
            if nx < 0 or ny < 0 or nx >= w or ny >= h or visited[ny, nx]:
                continue
            # 双条件：局部色差小（能顺渐变走） + 与种子色不远（在角色处必然失败）
            if (np.abs(rgb[ny, nx] - rgb[y, x]).max() <= t
                    and np.abs(rgb[ny, nx] - seed).max() <= 0.45):
                q.append((nx, ny))

    alpha = (~visited).astype(np.float32)
    # 形态学：闭运算补小洞，开运算去毛刺
    am = Image.fromarray((alpha * 255).astype(np.uint8))
    am = am.filter(ImageFilter.MaxFilter(7)).filter(ImageFilter.MinFilter(7))
    am = am.filter(ImageFilter.MinFilter(3)).filter(ImageFilter.MaxFilter(3))
    if feather > 0:
        am = am.filter(ImageFilter.GaussianBlur(feather))
    return np.asarray(am, dtype=np.float32) / 255.0


# ------------------------------------------------------------------ style
def _sat(a, s):
    lum = (a * np.array([0.299, 0.587, 0.114], dtype=np.float32)).sum(2, keepdims=True)
    return np.clip(lum + (a - lum) * s, 0.0, 1.0)


def _cel(a, levels=4, lo_pct=2.0, hi_pct=98.0):
    """cel 分层：按亮度百分位归一后**分档**，再把亮度差额按比例乘回颜色。

    关键：不是把亮度直接替换成档位值（那会让暗部塌成纯黑），
    而是算「档位亮度 / 原亮度」的比值，只调整明暗对比，保留颜色与暗部细节。
    """
    lum = (a * np.array([0.299, 0.587, 0.114], dtype=np.float32)).sum(2, keepdims=True)
    lo = np.percentile(lum, lo_pct)
    hi = np.percentile(lum, hi_pct)
    span = max(hi - lo, 1e-4)
    norm = np.clip((lum - lo) / span, 0.0, 1.0)
    steps = levels - 1
    step_idx = np.round(norm * steps) / steps              # 0 .. 1 分档
    # 档位亮度映射回真实亮度区间
    target = lo + step_idx * span
    # 只在「差值」上做文章，避免暗部被除爆
    delta = target - lum
    out = np.clip(a + delta * 0.75, 0.0, 1.0)
    return out


def _kmeans(a, k=PALETTE_K, iters=10, seed=0):
    h, w, _ = a.shape
    px = a.reshape(-1, 3)
    rng = np.random.default_rng(seed)
    if px.shape[0] > 240000:
        sub = px[rng.choice(px.shape[0], 240000, replace=False)]
    else:
        sub = px
    cen = sub[rng.choice(sub.shape[0], min(k, sub.shape[0]), replace=False)].copy()
    for _ in range(iters):
        d = ((sub[:, None, :] - cen[None, :, :]) ** 2).sum(2)
        lab = d.argmin(1)
        for i in range(cen.shape[0]):
            m = lab == i
            if m.any():
                cen[i] = sub[m].mean(0)
    d = ((px[:, None, :] - cen[None, :, :]) ** 2).sum(2)
    return cen[d.argmin(1)].reshape(h, w, 3)


def _edge_mask(alpha, r=2):
    """alpha 外缘 r px 的描边带。"""
    am = Image.fromarray((alpha * 255).astype(np.uint8))
    grown = np.asarray(am.filter(ImageFilter.MaxFilter(2 * r + 1)), dtype=np.float32) / 255.0
    inner = np.asarray(am.filter(ImageFilter.MinFilter(2 * r + 1)), dtype=np.float32) / 255.0
    return np.clip(grown - inner, 0.0, 1.0)


# ------------------------------------------------------------------ main
def stylize(im, mode="cel", tol=26, supersample=True):
    src = im.convert("RGB")
    w, h = src.size
    S = 2 if supersample else 1
    if S > 1:
        src = src.resize((w * S, h * S), Image.LANCZOS)
    rgb = np.asarray(src, dtype=np.float32) / 255.0

    alpha = flood_bg_alpha(rgb, tol=tol, feather=1 if S > 1 else 1)

    if mode == "cel":
        a = _sat(rgb, 1.10)
        a = _cel(a, levels=4)
        a = _kmeans(a, k=PALETTE_K)
        # 描边（压在前景内侧）
        e = _edge_mask(alpha, r=2 if S > 1 else 1)[..., None]
        oc = np.array(OUTLINE_COL, dtype=np.float32) / 255.0
        a = a * (1 - e) + oc * e
        rgb = np.clip(a, 0.0, 1.0)

    # 背景完全不透明处压掉颜色，避免边缘"白边"
    rgb = rgb * alpha[..., None]

    out = np.dstack([(rgb * 255).astype(np.uint8), (alpha * 255).astype(np.uint8)])
    img = Image.fromarray(out, "RGBA")
    if S > 1:
        img = img.resize((w, h), Image.LANCZOS)
    return img


def main():
    ap = argparse.ArgumentParser()
    ap.add_argument("--in", dest="src")
    ap.add_argument("--out", dest="dst")
    ap.add_argument("--mode", default="cel", choices=["cel", "none"])
    ap.add_argument("--tol", type=int, default=26)
    ap.add_argument("--batch", nargs=2, metavar=("IN", "OUT"))
    args = ap.parse_args()

    if args.batch:
        src_dir, out_dir = args.batch
        os.makedirs(out_dir, exist_ok=True)
        for f in sorted(os.listdir(src_dir)):
            if not f.lower().endswith((".png", ".jpg", ".jpeg", ".webp")):
                continue
            im = Image.open(os.path.join(src_dir, f))
            out = stylize(im, args.mode, args.tol)
            q = os.path.join(out_dir, os.path.splitext(f)[0] + ".png")
            out.save(q)
            print("%-42s -> %s %s" % (f, os.path.basename(q), out.size))
        return

    if not args.src or not args.dst:
        ap.print_help()
        sys.exit(2)
    out = stylize(Image.open(args.src), args.mode, args.tol)
    os.makedirs(os.path.dirname(os.path.abspath(args.dst)), exist_ok=True)
    out.save(args.dst)
    print(args.dst, out.size)


if __name__ == "__main__":
    main()
