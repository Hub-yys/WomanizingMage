# -*- coding: utf-8 -*-
"""UI 资源生成器 —— 全部程序化，无外部依赖。

产出的东西（尺寸与 patch_margin 见 docs/CONTRACT.md §3.1）：
    panel / panel_soft / dialog_box / btn_n / btn_h / bar_bg / bar_fill
    vignette / logo / icon / icon_aff / icon_dao

风格：深墨底 + 米白字 + 朱红强调，边角有细金线（国风，不是玻璃拟态）。
所有圆角/描边都在 4x 超采样下画，缩回来边缘是干净的。
"""
import math
import os

import numpy as np
from PIL import Image, ImageDraw, ImageFilter, ImageFont

OUT = os.path.join(os.path.dirname(os.path.dirname(os.path.abspath(__file__))),
                   "assets", "ui")
SS = 4          # 超采样倍率

# ---- 调色板（与 scripts/core/g.theme 保持一致）----
INK = (14, 15, 19)
INK2 = (24, 26, 33)
INK3 = (36, 39, 48)
LINE = (78, 74, 62)
GOLD = (196, 164, 106)
GOLD_DIM = (128, 106, 68)
MI_BAI = (232, 224, 208)
ZHU = (176, 62, 48)
QING = (86, 138, 140)


def _canvas(w, h):
    return Image.new("RGBA", (w * SS, h * SS), (0, 0, 0, 0))


def _down(im, w, h):
    return im.resize((w, h), Image.LANCZOS)


def _rr(d, box, r, fill=None, outline=None, width=1):
    d.rounded_rectangle([int(v * SS) for v in box], radius=int(r * SS),
                        fill=fill, outline=outline,
                        width=max(1, int(width * SS)))


def _noise(size, amp=5, seed=1):
    rng = np.random.default_rng(seed)
    n = rng.normal(0, amp, (size[1], size[0], 1))
    return n


def _grain(im, amp=4.0, seed=1):
    """给面板加一层极细颗粒，避免大面积纯色显得假。"""
    arr = np.asarray(im, dtype=np.float32)
    n = _noise(im.size, amp, seed)
    arr[..., :3] = np.clip(arr[..., :3] + n, 0, 255)
    return Image.fromarray(arr.astype(np.uint8), "RGBA")


# ------------------------------------------------------------------ panels
def panel(w=256, h=256, base=INK2, border=LINE, alpha=236, glow=False):
    im = _canvas(w, h)
    d = ImageDraw.Draw(im)
    _rr(d, (0, 0, w, h), 14, fill=(*base, alpha))
    # 内描边（细金线，靠里缩 6px）
    _rr(d, (6, 6, w - 6, h - 6), 10, outline=(*border, 150), width=1)
    # 左上角高光
    _rr(d, (8, 8, w - 8, h - 8), 9, outline=(255, 255, 255, 12), width=1)
    im = _down(im, w, h)
    if glow:
        pass
    return _grain(im, 3.0, seed=hash((w, h)) % 9999)


def dialog_box(w=512, h=256):
    """对话框：上方一条朱红细线 + 左下角淡墨角饰。"""
    im = _canvas(w, h)
    d = ImageDraw.Draw(im)
    _rr(d, (0, 0, w, h), 16, fill=(*INK2, 232))
    _rr(d, (5, 5, w - 5, h - 5), 12, outline=(*GOLD_DIM, 120), width=1)
    # 顶边朱红线（两端渐隐——用分段不透明度近似）
    n = 60
    for i in range(n):
        t = i / (n - 1)
        a = int(190 * math.sin(math.pi * t) ** 0.6)
        x0 = 26 + (w - 52) * t
        x1 = 26 + (w - 52) * ((i + 1) / (n - 1))
        d.line([(x0 * SS, 13 * SS), (x1 * SS, 13 * SS)],
               fill=(*ZHU, a), width=int(1.6 * SS))
    # 左下角墨角
    _rr(d, (16, h - 52, 74, h - 44), 3, fill=(*GOLD_DIM, 90))
    im = _down(im, w, h)
    return _grain(im, 3.0, seed=77)


# ------------------------------------------------------------------ buttons
def button(w=192, h=64, hot=False):
    im = _canvas(w, h)
    d = ImageDraw.Draw(im)
    if hot:
        _rr(d, (0, 0, w, h), 12, fill=(*ZHU, 205))
        _rr(d, (4, 4, w - 4, h - 4), 9, outline=(*GOLD, 210), width=1)
        # 左右两端的小三角装饰
        for x in (12, w - 12):
            d.polygon([(x * SS, (h / 2 - 7) * SS), (x * SS, (h / 2 + 7) * SS),
                       ((x + (7 if x < w / 2 else -7)) * SS, h / 2 * SS)],
                      fill=(*MI_BAI, 200))
    else:
        _rr(d, (0, 0, w, h), 12, fill=(*INK3, 190))
        _rr(d, (4, 4, w - 4, h - 4), 9, outline=(*GOLD_DIM, 130), width=1)
    im = _down(im, w, h)
    return _grain(im, 2.5, seed=11 + (1 if hot else 0))


# ------------------------------------------------------------------ bars
def bar_fill(w=256, h=20, c1=ZHU, c2=(214, 118, 84)):
    im = _canvas(w, h)
    d = ImageDraw.Draw(im)
    # 横向渐变
    arr = np.zeros((h * SS, w * SS, 4), dtype=np.float32)
    for x in range(w * SS):
        t = x / max(w * SS - 1, 1)
        col = [c1[i] + (c2[i] - c1[i]) * t for i in range(3)]
        arr[:, x, 0] = col[0]
        arr[:, x, 1] = col[1]
        arr[:, x, 2] = col[2]
        arr[:, x, 3] = 235
    g = Image.fromarray(arr.astype(np.uint8), "RGBA")
    mask = Image.new("L", (w * SS, h * SS), 0)
    ImageDraw.Draw(mask).rounded_rectangle(
        [0, 0, w * SS - 1, h * SS - 1], radius=int(5 * SS), fill=255)
    g.putalpha(mask)
    # 顶部高光条
    ImageDraw.Draw(g).line([(int(4 * SS), int(3 * SS)),
                            (int((w - 4) * SS), int(3 * SS))],
                           fill=(255, 255, 255, 70), width=int(2 * SS))
    return _down(g, w, h)


def bar_bg(w=256, h=20):
    im = _canvas(w, h)
    d = ImageDraw.Draw(im)
    _rr(d, (0, 0, w, h), 5, fill=(10, 11, 15, 220))
    _rr(d, (0, 0, w, h), 5, outline=(*GOLD_DIM, 110), width=1)
    return _grain(_down(im, w, h), 2.0, seed=5)


# ------------------------------------------------------------------ decor
def vignette(w=512, h=288):
    """暗角：中心透明，四角压深。用径向距离近似。"""
    yy, xx = np.mgrid[0:h, 0:w].astype(np.float32)
    cx, cy = w / 2, h / 2
    r = np.sqrt(((xx - cx) / (w * 0.62)) ** 2 + ((yy - cy) / (h * 0.70)) ** 2)
    a = np.clip((r - 0.55) / 0.75, 0, 1) ** 1.5
    arr = np.zeros((h, w, 4), dtype=np.uint8)
    arr[..., 0] = 6
    arr[..., 1] = 7
    arr[..., 2] = 10
    arr[..., 3] = (a * 235).astype(np.uint8)
    return Image.fromarray(arr, "RGBA")


def logo(size=512, text="凤凰"):
    """印章形 logo：朱红方印 + 米白篆意字 + 金细边。

    text 是两个字的印章内容（竖排）。不同剧本包用不同的字，
    由 tools/build_assets.py 按 data/packs/<pack>/meta.json 的 logo_char 传入。
    """
    im = Image.new("RGBA", (size * SS, size * SS), (0, 0, 0, 0))
    d = ImageDraw.Draw(im)
    b = int(size * SS * 0.06)
    # 印底（略不规则的四边，像手刻）
    d.rounded_rectangle([b, b, size * SS - b, size * SS - b],
                        radius=int(size * SS * 0.055), fill=(*ZHU, 255))
    d.rounded_rectangle([b + 6 * SS, b + 6 * SS, size * SS - b - 6 * SS,
                         size * SS - b - 6 * SS],
                        radius=int(size * SS * 0.045),
                        outline=(255, 236, 214, 90), width=2 * SS)
    # 字
    font = None
    for cand in (r"C:\Windows\Fonts\STXINGKA.TTF",
                 r"C:\Windows\Fonts\STZHONGS.TTF",
                 r"C:\Windows\Fonts\simkai.ttf"):
        if os.path.exists(cand):
            try:
                font = ImageFont.truetype(cand, int(size * SS * 0.40))
                break
            except Exception:
                continue
    if font is None:
        font = ImageFont.load_default()
    chars = text[:2]
    n = len(chars)
    # 单字：放大居中；双字：竖排两行
    if n == 1:
        f1 = None
        for cand in (r"C:\Windows\Fonts\STXINGKA.TTF",
                     r"C:\Windows\Fonts\STZHONGS.TTF",
                     r"C:\Windows\Fonts\simkai.ttf"):
            if os.path.exists(cand):
                try:
                    f1 = ImageFont.truetype(cand, int(size * SS * 0.62))
                    break
                except Exception:
                    continue
        f1 = f1 or font
        tb = d.textbbox((0, 0), chars[0], font=f1)
        tw, th = tb[2] - tb[0], tb[3] - tb[1]
        d.text(((size * SS - tw) / 2 - tb[0],
                (size * SS - th) / 2 - tb[1]), chars[0],
               font=f1, fill=(252, 244, 232, 255))
    else:
        for i, ch in enumerate(chars):
            y = size * SS * (0.16 + i * 0.40)
            tb = d.textbbox((0, 0), ch, font=font)
            tw = tb[2] - tb[0]
            d.text(((size * SS - tw) / 2 - tb[0], y - tb[1]), ch,
                   font=font, fill=(252, 244, 232, 255))
    im = _down(im, size, size)
    return _grain(im, 2.2, seed=303)


def icon(size=64, kind="aff"):
    im = _canvas(size, size)
    d = ImageDraw.Draw(im)
    c = size / 2
    if kind == "aff":               # 心形（好感）
        pts = []
        for i in range(72):
            t = i / 72 * 2 * math.pi
            x = 16 * math.sin(t) ** 3
            y = -(13 * math.cos(t) - 5 * math.cos(2 * t)
                  - 2 * math.cos(3 * t) - math.cos(4 * t))
            pts.append((c + x * (size / 44), c + y * (size / 44)))
        d.polygon([(p[0] * SS, p[1] * SS) for p in pts], fill=(*ZHU, 255))
    elif kind == "dao":             # 剑
        d.polygon([(c * SS, 6 * SS), ((c + 4) * SS, 14 * SS),
                   ((c + 4) * SS, (size - 18) * SS), (c * SS, (size - 10) * SS),
                   ((c - 4) * SS, (size - 18) * SS), ((c - 4) * SS, 14 * SS)],
                  fill=(*GOLD, 255))
        d.rectangle([(c - 11) * SS, (size - 22) * SS,
                     (c + 11) * SS, (size - 17) * SS], fill=(*GOLD_DIM, 255))
    else:                           # 圆点
        d.ellipse([(c - 12) * SS, (c - 12) * SS, (c + 12) * SS, (c + 12) * SS],
                  fill=(*QING, 255))
    return _down(im, size, size)


def icon_app(size=128, ch="凤"):
    """应用图标：墨底 + 朱红印章。"""
    im = Image.new("RGBA", (size * SS, size * SS), (*INK, 255))
    d = ImageDraw.Draw(im)
    d.rounded_rectangle([0, 0, size * SS - 1, size * SS - 1],
                        radius=int(size * SS * 0.2), fill=(*INK, 255))
    b = int(size * SS * 0.2)
    d.rounded_rectangle([b, b, size * SS - b, size * SS - b],
                        radius=int(size * SS * 0.06), fill=(*ZHU, 255))
    font = None
    for cand in (r"C:\Windows\Fonts\STXINGKA.TTF",
                 r"C:\Windows\Fonts\STZHONGS.TTF"):
        if os.path.exists(cand):
            try:
                font = ImageFont.truetype(cand, int(size * SS * 0.44))
                break
            except Exception:
                pass
    if font:
        tb = d.textbbox((0, 0), ch, font=font)
        d.text(((size * SS - (tb[2] - tb[0])) / 2 - tb[0],
                (size * SS - (tb[3] - tb[1])) / 2 - tb[1]), ch,
               font=font, fill=(252, 244, 232, 255))
    return _down(im, size, size)


def dot(size=16):
    im = _canvas(size, size)
    d = ImageDraw.Draw(im)
    d.ellipse([3 * SS, 3 * SS, (size - 3) * SS, (size - 3) * SS],
              fill=(*MI_BAI, 220))
    return _down(im, size, size)


def arrow(size=28):
    """对话框右下角的「继续」小箭头。"""
    im = _canvas(size, size)
    d = ImageDraw.Draw(im)
    d.polygon([(6 * SS, 10 * SS), (14 * SS, 19 * SS), (22 * SS, 10 * SS),
               (22 * SS, 14 * SS), (14 * SS, 23 * SS), (6 * SS, 14 * SS)],
              fill=(*MI_BAI, 210))
    return _down(im, size, size)


def _pack_logo_char():
    """从当前剧本包的 meta.json 读 logo_char；读不到就用默认「凤」。"""
    import json
    root = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
    pack = os.environ.get("PHOENIX_PACK", "fantasy")
    p = os.path.join(root, "data", "packs", pack, "meta.json")
    try:
        with open(p, encoding="utf-8") as f:
            return str(json.load(f).get("logo_char", "凤")) or "凤"
    except Exception:
        return "凤"


def main():
    os.makedirs(OUT, exist_ok=True)
    jobs = {
        "panel.png": panel(),
        "panel_soft.png": panel(base=INK, alpha=200),
        "dialog_box.png": dialog_box(),
        "btn_n.png": button(hot=False),
        "btn_h.png": button(hot=True),
        "bar_bg.png": bar_bg(),
        "bar_fill.png": bar_fill(),
        "vignette.png": vignette(),
        "logo.png": logo(text=_pack_logo_char()),
        "icon_aff.png": icon(kind="aff"),
        "icon_dao.png": icon(kind="dao"),
        "icon.png": icon_app(ch=_pack_logo_char()),
        "dot.png": dot(),
        "arrow.png": arrow(),
    }
    for name, im in jobs.items():
        p = os.path.join(OUT, name)
        im.save(p)
        print("%-18s %s" % (name, im.size))


if __name__ == "__main__":
    main()
