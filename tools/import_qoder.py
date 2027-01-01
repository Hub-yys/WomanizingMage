# -*- coding: utf-8 -*-
"""Qoder 出图 → 游戏立绘 的导入管线。

## 这批图和之前 AI 生图的三点不同

1. **已经是国风玄幻厚绘**，不需要再过 `grade.py` 调色（调了反而破坏质感）
2. **深色背景**（左上角 RGB≈5），不是白底，抠图无意义 —— 正好用椭圆暗角出画
3. 水印已在 `fengliu_assets/_remove_watermark.py` 里去掉，这里不再裁角

## 流程

    等比缩放底对齐 → 椭圆暗角出画 → 输出 760×1140

## 与 `fullbody_pipeline.py` 的区别

那个是给"灰底/光斑底 + 需要 trim 判断"的图用的，判断逻辑在这批深色图上会误判
（背景本身就是黑的，色差判断把整张图都当内容）。这里改为**固定裁水印 + 固定椭圆**，
不做内容检测，结果稳定。

用法：
    python import_qoder.py --all
    python import_qoder.py --only sibi_birthmark
    python import_qoder.py --all --src "D:/AI WorkSpace/Qdoder/fengliu_assets"
"""
import argparse
import os
import sys

import numpy as np
from PIL import Image, ImageFilter

SRC_DEFAULT = r"D:\AI WorkSpace\Qdoder\fengliu_assets"
ROOT = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
DST = os.path.join(ROOT, "assets", "fantasy", "portrait")

OUT_W, OUT_H = 760, 1140
FEATHER = 24
FOOT_FADE = 10

# 椭圆遮罩（相对画幅）。半径必须 < 0.5，否则边界落在画布外、四边不归零 → 灰方框
CX, CY = 0.50, 0.46
RX, RY = 0.43, 0.49
SOFT = 1.22

# Qoder 文件名 → 游戏角色 id
MAP = {
    "longyi": "long_yi",
    "longlinger": "long_linger",
    "lengyouyou": "leng_youyou",
    "luqian": "luciya",            # 露茜娅
    "sibi_birthmark": "sibi",       # 默认用胎记版
    "sibi_pure": "sibi_pure",       # 无瑕版（剧情后期切换）
    "ximenwuhen": "ximen_wuhen",
    "wushuang": "wushuang",
    "yufeng": "yufeng",
    "fengling": "feng_ling",
    "shuiruoyan": "shui_ruoyan",
    "xiaoyi": "xiao_yi",
    "nangongxiangyun": "nangong_xiangyun",
    "odin": "archmage_odin",
    "gareth": "knight_gareth",
    "bob": "merchant_bob",
    "thugleader": "thug_leader",
    "elfqueen": "elf_queen",
    "yinyin": "yinyin",
    "beitangyu": "beitang_yu",
    "beisha": "beisha",
    "nalanruyue": "nalan_ruyue",
    "nalanrumeng": "nalan_rumeng",
    "liuli": "liuli",
    "muhanyan": "mu_hanyan",
    "mujingjing": "mu_jingjing",
    "shaman": "shaman",
    "mitier": "mitier",
    "lianxin": "lianxin",
    "velbella": "velbella",
    "siyan": "siyan",
    "mixini": "mixini",
    "moyun": "moyun",
    "xiya": "xiya",
    "nikai": "nikai",
    "xiaoqi": "xiao_qi",
    "liuxu": "liu_xu",
    "murongshuyu": "murong_shuyu",
    "dongfangkexin": "dongfang_kexin",
    "yuhongniang": "yu_hongniang",
    "anjila": "anjila",
    "naweiqi": "naweiqi",
    "yamei": "yamei",
    "masha": "masha",
    "fenghuangjiazhu": "fenghuang_jiazhu",
    "ruyu": "ruyu",
    "linna": "linna",
}


def oval_alpha(w, h):
    """椭圆暗角 + 画布边缘归零 + 脚部补强。"""
    yy, xx = np.mgrid[0:h, 0:w].astype(np.float32)
    nx = (xx / w - CX) / RX
    ny = (yy / h - CY) / RY
    d = np.sqrt(nx * nx + ny * ny)
    t = np.clip((SOFT - d) / (SOFT - 0.78), 0.0, 1.0)
    a = t * t * (3 - 2 * t)
    a = a ** 1.05

    # 脚部：水平 0.5±0.26、竖直 >0.76 给实心，避免脚被椭圆吃掉
    x_ok = np.clip((0.26 - np.abs(xx / w - 0.5)) / 0.10, 0.0, 1.0)
    foot = np.clip((yy / h - 0.76) / 0.12, 0.0, 1.0)
    foot_zone = foot * x_ok
    a = np.maximum(a, foot_zone)

    # 画布边缘硬归零（foot_zone 除外）
    sw, st = 0.10, 0.06
    wx = np.clip(np.minimum(xx / (sw * w), (w - 1 - xx) / (sw * w)), 0.0, 1.0)
    wt = np.clip(yy / (st * h), 0.0, 1.0)
    wb = np.clip((h - 1 - yy) / (0.02 * h), 0.0, 1.0)
    edge = np.minimum(np.minimum(wx, wt), wb)
    edge = edge * edge * (3 - 2 * edge)
    a = a * np.maximum(edge, foot_zone)
    return np.clip(a, 0.0, 1.0)


def compose(src_path, dst_path):
    """保留 Qoder 原图的背景，只让边缘渐隐成透明 —— 不压黑、不裁切。

    两个极端都不对：
      v1 椭圆遮罩 + 渐隐到纯黑 → 人物四周一圈黑边
      v2 直接整张原图矩形贴进去 → 四四方方一块，和场景背景打架
    现在的做法：**alpha 只做「透明度渐隐」，RGB 原样保留**。
    原图自带的场景底（紫雾、光晕、地面）跟着人物一起淡出，不会再发黑。
    """
    im = Image.open(src_path).convert("RGB")
    # 源图 1024x1536 与目标 760x1140 同为 2:3，直接缩放
    im = im.resize((OUT_W, OUT_H), Image.LANCZOS)
    rgb = np.asarray(im, dtype=np.float32) / 255.0

    a = oval_alpha(OUT_W, OUT_H)
    am = Image.fromarray((a * 255).astype(np.uint8)).filter(
        ImageFilter.GaussianBlur(FEATHER))
    a = np.asarray(am, dtype=np.float32) / 255.0

    # 注意：这里**不再把颜色乘向黑色**。只改 alpha，原图背景色原样保留。
    out = np.dstack([(np.clip(rgb, 0, 1) * 255).astype(np.uint8),
                     (a * 255).astype(np.uint8)])
    img = Image.fromarray(out, "RGBA")
    os.makedirs(os.path.dirname(dst_path), exist_ok=True)
    img.save(dst_path)
    return img


def main():
    ap = argparse.ArgumentParser()
    ap.add_argument("--src", default=SRC_DEFAULT)
    ap.add_argument("--only", nargs="*", default=None)
    ap.add_argument("--all", action="store_true")
    a = ap.parse_args()

    if not os.path.isdir(a.src):
        print("源目录不存在:", a.src)
        return 1

    names = a.only if a.only else list(MAP.keys())
    ok = 0
    for name in names:
        if name not in MAP:
            print("!! 未知:", name)
            continue
        src = os.path.join(a.src, name + "_full.png")
        if not os.path.exists(src):
            print("[miss]", name, "->", src)
            continue
        dst = os.path.join(DST, MAP[name] + ".png")
        img = compose(src, dst)
        print("%-16s -> %-14s %s" % (name, os.path.basename(dst), img.size))
        ok += 1

    print("\n== 导入 %d 张 ==" % ok)
    return 0 if ok else 1


if __name__ == "__main__":
    sys.exit(main())
