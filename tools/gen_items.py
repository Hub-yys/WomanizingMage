# -*- coding: utf-8 -*-
"""道具图标生成 —— 纯程序化，不依赖 AI 生图。

道具图鉴要求「名称、图标、说明、效果数值、获取途径」，图标是硬需求。
用 AI 生成 8 个图标既慢又不同风格，不如直接画：形状简单、配色统一、
和 UI 同一套调色板（墨底 + 金色描边 + 一点强调色）。

尺寸 256×256（图鉴里缩放显示），4x 超采样保证边缘干净。

用法：
    python gen_items.py
"""
import math
import os

import numpy as np
from PIL import Image, ImageDraw, ImageFilter

OUT = os.path.join(os.path.dirname(os.path.dirname(os.path.abspath(__file__))),
                   "assets", "fantasy", "items")
SS = 3
S = 256

INK = (26, 29, 38)
INK2 = (44, 48, 60)
GOLD = (196, 164, 106)
GOLD_D = (128, 106, 68)
ZHU = (176, 62, 48)
QING = (86, 138, 140)
BAI = (232, 224, 208)
PURPLE = (140, 108, 190)


def canvas():
    im = Image.new("RGBA", (S * SS, S * SS), (0, 0, 0, 0))
    d = ImageDraw.Draw(im)
    # 圆角底板
    pad = 18 * SS
    d.rounded_rectangle([pad, pad, S * SS - pad, S * SS - pad],
                        radius=28 * SS, fill=(*INK2, 240),
                        outline=(*GOLD_D, 140), width=max(1, 2 * SS))
    return im, d


def down(im):
    return im.resize((S, S), Image.LANCZOS)


def _glow(im, box, color, radius=26):
    """在指定区域加一层柔光。"""
    layer = Image.new("RGBA", im.size, (0, 0, 0, 0))
    ImageDraw.Draw(layer).ellipse([v * SS for v in box], fill=(*color, 90))
    layer = layer.filter(ImageFilter.GaussianBlur(radius * SS // 3))
    im.alpha_composite(layer)
    return im


# ------------------------------------------------------------------ 图标
def wand():
    """裂缝魔杖：木杖 + 铜丝 + 杖头微光。"""
    im, d = canvas()
    im = _glow(im, (150, 52, 214, 116), QING, 30)
    d = ImageDraw.Draw(im)
    # 杖身（斜的）
    d.line([(96 * SS, 216 * SS), (168 * SS, 74 * SS)],
           fill=(*GOLD_D, 255), width=11 * SS)
    d.line([(96 * SS, 216 * SS), (168 * SS, 74 * SS)],
           fill=(*GOLD, 255), width=6 * SS)
    # 裂缝
    d.line([(120 * SS, 168 * SS), (128 * SS, 150 * SS), (122 * SS, 134 * SS)],
           fill=(*INK, 255), width=3 * SS)
    # 铜丝缠头
    for i in range(4):
        y = (78 + i * 9) * SS
        d.arc([142 * SS, (y - 12) * SS, 196 * SS, (y + 12) * SS],
              200, 340, fill=(214, 150, 84, 255), width=3 * SS)
    # 杖头宝石
    d.ellipse([160 * SS, 52 * SS, 190 * SS, 82 * SS], fill=(*QING, 255))
    d.ellipse([166 * SS, 58 * SS, 178 * SS, 70 * SS], fill=(200, 240, 240, 255))
    return down(im)


def pouch():
    """赊账钱袋：鼓囊囊的布袋 + 金绳。"""
    im, d = canvas()
    # 袋身
    d.ellipse([78 * SS, 112 * SS, 190 * SS, 214 * SS], fill=(*GOLD_D, 255))
    d.ellipse([74 * SS, 108 * SS, 186 * SS, 206 * SS], fill=(204, 160, 108, 255))
    # 袋口收束
    d.polygon([(104 * SS, 118 * SS), (160 * SS, 118 * SS),
               (150 * SS, 88 * SS), (114 * SS, 88 * SS)], fill=(186, 142, 96, 255))
    # 金绳
    d.line([(108 * SS, 92 * SS), (156 * SS, 92 * SS)],
           fill=(*GOLD, 255), width=5 * SS)
    d.ellipse([126 * SS, 98 * SS, 138 * SS, 110 * SS], fill=(*GOLD, 255))
    # 家徽（歪的）
    d.polygon([(126 * SS, 146 * SS), (142 * SS, 158 * SS), (136 * SS, 178 * SS),
               (116 * SS, 178 * SS), (110 * SS, 158 * SS)],
              outline=(*ZHU, 230), width=3 * SS)
    # 露出的金币
    for dx, dy in ((96, 122), (166, 126), (130, 210)):
        d.ellipse([(dx - 12) * SS, (dy - 6) * SS, (dx + 12) * SS, (dy + 6) * SS],
                  fill=(*GOLD, 255), outline=(*GOLD_D, 255))
    return down(im)


def bread():
    """一袋面包：布包 + 露出两条面包。"""
    im, d = canvas()
    # 面包
    d.rounded_rectangle([78 * SS, 74 * SS, 128 * SS, 176 * SS], radius=20 * SS,
                        fill=(206, 160, 96, 255), outline=(160, 116, 62, 255),
                        width=2 * SS)
    d.rounded_rectangle([124 * SS, 82 * SS, 178 * SS, 180 * SS], radius=20 * SS,
                        fill=(222, 178, 112, 255), outline=(160, 116, 62, 255),
                        width=2 * SS)
    # 划口
    for y in (110, 140):
        d.line([(88 * SS, y * SS), (120 * SS, (y + 6) * SS)],
               fill=(150, 104, 56, 255), width=3 * SS)
        d.line([(134 * SS, (y + 2) * SS), (170 * SS, (y + 8) * SS)],
               fill=(150, 104, 56, 255), width=3 * SS)
    # 布袋
    d.polygon([(64 * SS, 148 * SS), (196 * SS, 148 * SS),
               (186 * SS, 224 * SS), (74 * SS, 224 * SS)],
              fill=(*BAI, 245), outline=(160, 150, 130, 255))
    d.line([(64 * SS, 152 * SS), (196 * SS, 152 * SS)],
           fill=(150, 140, 120, 255), width=4 * SS)
    return down(im)


def sword():
    """无锋断剑：缺角的剑身 + 旧布缠柄。"""
    im, d = canvas()
    # 剑身（钝头，刻意没刃）
    d.polygon([(128 * SS, 44 * SS), (146 * SS, 96 * SS),
               (146 * SS, 166 * SS), (110 * SS, 166 * SS),
               (110 * SS, 96 * SS)],
              fill=(178, 184, 196, 255), outline=(120, 126, 140, 255),
              width=2 * SS)
    # 缺角
    d.polygon([(128 * SS, 44 * SS), (140 * SS, 66 * SS), (128 * SS, 74 * SS),
               (116 * SS, 62 * SS)], fill=(*INK2, 255))
    # 血槽
    d.line([(128 * SS, 84 * SS), (128 * SS, 158 * SS)],
           fill=(140, 146, 160, 255), width=3 * SS)
    # 护手
    d.rounded_rectangle([86 * SS, 166 * SS, 170 * SS, 182 * SS], radius=6 * SS,
                        fill=(*GOLD_D, 255))
    # 缠布剑柄
    d.rounded_rectangle([116 * SS, 182 * SS, 140 * SS, 230 * SS], radius=6 * SS,
                        fill=(170, 96, 82, 255))
    for y in range(188, 228, 8):
        d.line([(116 * SS, y * SS), (140 * SS, (y + 4) * SS)],
               fill=(130, 68, 58, 255), width=2 * SS)
    return down(im)


def cleaver():
    """厚背短刀：刀背很厚，刃口发暗。"""
    im, d = canvas()
    # 刀身
    d.polygon([(112 * SS, 56 * SS), (186 * SS, 72 * SS),
               (176 * SS, 176 * SS), (112 * SS, 190 * SS)],
              fill=(150, 158, 172, 255), outline=(104, 110, 124, 255),
              width=2 * SS)
    # 厚刀背（深色条）
    d.polygon([(112 * SS, 56 * SS), (186 * SS, 72 * SS),
               (184 * SS, 88 * SS), (112 * SS, 74 * SS)],
              fill=(84, 90, 104, 255))
    # 刃口高光
    d.line([(112 * SS, 188 * SS), (176 * SS, 174 * SS)],
           fill=(206, 212, 224, 255), width=3 * SS)
    # 缺口
    d.arc([150 * SS, 110 * SS, 178 * SS, 134 * SS], 180, 330,
          fill=(*INK2, 255), width=4 * SS)
    # 刀柄
    d.rounded_rectangle([100 * SS, 190 * SS, 124 * SS, 238 * SS], radius=5 * SS,
                        fill=(92, 66, 48, 255))
    for y in range(196, 234, 7):
        d.line([(100 * SS, y * SS), (124 * SS, (y + 3) * SS)],
               fill=(*ZHU, 220), width=2 * SS)
    return down(im)


def pendant():
    """新月坠：银月 + 细链。"""
    im, d = canvas()
    im = _glow(im, (86, 96, 174, 184), GOLD, 26)
    d = ImageDraw.Draw(im)
    # 链
    d.arc([86 * SS, 44 * SS, 170 * SS, 120 * SS], 200, 340,
          fill=(178, 184, 196, 255), width=3 * SS)
    # 外月
    d.ellipse([84 * SS, 100 * SS, 172 * SS, 188 * SS], fill=(206, 212, 224, 255))
    d.ellipse([108 * SS, 92 * SS, 184 * SS, 172 * SS], fill=(*INK2, 255))
    # 内高光
    d.arc([92 * SS, 108 * SS, 164 * SS, 180 * SS], 110, 250,
          fill=(255, 255, 255, 200), width=3 * SS)
    return down(im)


def badge():
    """学院徽章：七系环 + 中心。"""
    im, d = canvas()
    cx, cy = 128, 128
    # 外环
    d.ellipse([(cx - 64) * SS, (cy - 64) * SS, (cx + 64) * SS, (cy + 64) * SS],
              outline=(*GOLD, 255), width=5 * SS)
    # 七系小圆
    for i in range(7):
        a = -math.pi / 2 + i * 2 * math.pi / 7
        x = cx + math.cos(a) * 46
        y = cy + math.sin(a) * 46
        col = [QING, ZHU, GOLD, PURPLE, (120, 180, 110),
               (200, 140, 80), (150, 150, 170)][i]
        d.ellipse([(x - 9) * SS, (y - 9) * SS, (x + 9) * SS, (y + 9) * SS],
                  fill=(*col, 255))
    # 中心
    d.ellipse([(cx - 20) * SS, (cy - 20) * SS, (cx + 20) * SS, (cy + 20) * SS],
              fill=(*GOLD, 255), outline=(*GOLD_D, 255), width=2 * SS)
    return down(im)


def chain():
    """符文锁链：三节链环 + 符文。"""
    im, d = canvas()
    for i in range(3):
        y = 62 + i * 62
        d.rounded_rectangle([88 * SS, y * SS, 168 * SS, (y + 46) * SS],
                            radius=20 * SS, outline=(150, 156, 170, 255),
                            width=7 * SS)
    # 符文刻痕
    for i, y in enumerate((84, 146, 208)):
        d.line([(112 * SS, y * SS), (128 * SS, (y + 12) * SS)],
               fill=(*QING, 220), width=2 * SS)
        d.line([(128 * SS, (y + 12) * SS), (144 * SS, y * SS)],
               fill=(*QING, 220), width=2 * SS)
    return down(im)


ICONS = {
    "cracked_wand": wand,
    "gold_pouch": pouch,
    "bread": bread,
    "broken_sword": sword,
    "iron_cleaver": cleaver,
    "crescent_pendant": pendant,
    "academy_badge": badge,
    "runed_chain": chain,
}


def main():
    os.makedirs(OUT, exist_ok=True)
    for name, fn in ICONS.items():
        im = fn()
        p = os.path.join(OUT, name + ".png")
        im.save(p)
        print("%-20s %s" % (name, im.size))


if __name__ == "__main__":
    main()
