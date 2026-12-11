# -*- coding: utf-8 -*-
"""幻想包全身立绘生成器（v2）。

## 为什么重做

v1 生成的是**半身头像**（bust shot），只能当图鉴用，不能当立绘。
游戏里立绘要「站在场景里、和对话框一起构成画面」——那必须是**全身站绘**。

## 提示词的三条经验（每条都是实测出来的）

1. **颜色必须前置。** 写成 "a princess wearing an elegant floor length white
   gown with gold embroidery" 时，模型会把颜色丢掉（生成灰袍/红袍）。
   改成句首大写 "SILVER WHITE long hair, WHITE gold gown." 就能吃准。
2. **必须说 zoomed out + empty space above and below**，否则模型按默认构图
   从头顶裁到大腿 —— 脚永远不会进框。
3. **832×1216 是最稳的比例**。更竖（768×1344）反而让模型把身子拉长；
   更方（768×1024）必裁脚。

## 女性角色尺度

按用户要求「不用太保守」，允许：露肩、修身、开衩、贴身剪裁、
优美的身材线条。**不做**：露点、性暗示姿势、暴露内衣。这是角色设计图，
不是成人内容。

用法：
    python gen_fullbody.py                # 全部
    python gen_fullbody.py --only long_linger
"""
import argparse
import os
import sys
import time

ROOT = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
RAW = os.path.join(ROOT, "assets", "_full_raw")
sys.path.insert(0, os.path.join(ROOT, "tools"))
from gen_art import fetch, save  # noqa: E402

SIZE = (832, 1216)

PRE = ("full body shot, zoomed out, the entire body from top of head down to the shoes "
       "is completely inside the frame, empty space above the head and below the feet, "
       "standing upright, full length figure, "
       "western fantasy game character art, painterly anime illustration, "
       "beautiful detailed face, elegant silhouette, "
       "soft rim light from the side, plain dark grey studio backdrop, "
       "no text, no watermark, ")

POST = (", full length standing pose, complete costume, shoes touching the ground, "
        "masterpiece, high detail, professional character design")

# 角色设计表。女角色按「不保守但也健康」的尺度写：有曲线、有露肤、
# 但服装完整、姿态正常。
F = {
    # ---- 女主角们 ----
    "long_linger": (
        "SILVER WHITE very long hair, WHITE and GOLD floor length royal gown. "
        "a proud beautiful princess, tall slim graceful figure, "
        "the gown has a fitted corset bodice highlighting her waist, "
        "an off shoulder neckline, layered translucent skirt with a high side slit, "
        "delicate gold embroidery, a gold tiara, cold guarded expression"),
    "leng_youyou": (
        "BLACK hair, BLACK and DEEP PURPLE robe. "
        "a mysterious beautiful holy maiden, hourglass figure, "
        "a form fitted dark robe with silver runic embroidery, "
        "a long cape falling to the floor, a crescent pendant at her throat, "
        "pale skin, quiet dangerous gaze"),
    "luciya": (
        "PALE SILVER hair, GREEN and WHITE elven gown. "
        "an elegant elf princess, pointed ears, slender willowy figure, "
        "a layered leaf patterned elven dress with a fitted waist, "
        "bare shoulders with thin vine straps, flowing translucent skirt, "
        "gentle luminous green eyes, serene face"),
    "feng_ling": (
        "SHORT tousled BLACK hair, DARK NAVY academy uniform. "
        "a tomboyish athletic young woman with a lean strong figure, "
        "a fitted high collared academy jacket with silver buttons, "
        "short tailored skirt over fitted trousers, leather boots, "
        "sharp teasing grin, one eyebrow raised, confident stance"),
    "shui_ruoyan": (
        "DARK BLUE hair in a loose bun, NAVY instructor robe with WHITE trim. "
        "an elegant mature female mage instructor, tall slender figure, "
        "a form fitting long navy robe with a high collar and side slit, "
        "a silver belt cinching her waist, holding a slender staff, "
        "cool appraising gaze"),
    "xiao_yi": (
        "LONG PALE hair, WHITE and PALE BLUE dress. "
        "a delicate small framed young seer girl, "
        "a simple layered white dress with long sleeves, "
        "faint glowing runes floating around her body, "
        "solemn tiny face, large violet eyes"),
    "nangong_xiangyun": (
        "CHESTNUT BROWN hair in an elaborate braided updo, CREAM and ROSE dress. "
        "a haughty noble young lady, elegant curvaceous figure, "
        "a high waisted ball gown with lace bodice and puffed sleeves, "
        "silk gloves, pearl necklace, disdainful pursed lips"),
    # ---- 男性 ----
    "long_yi": (
        "SHORT BLACK hair, DARK BLUE mage coat. "
        "a young eastern man with a sharp confident face, lean athletic build, "
        "a long dark blue coat over a fitted black shirt and leather trousers, "
        "crackling faint blue lightning around one hand, calm smirk, scar on cheek"),
    "archmage_odin": (
        "LONG WHITE beard and hair, DEEP BLUE and GOLD robe. "
        "an ancient but upright grand archmage, tall imposing figure, "
        "heavy layered robes with gold trim and many rings, "
        "holding a tall carved staff, kind tired wise eyes"),
    "knight_gareth": (
        "SHORT DARK hair, SILVER PLATE armor with BLUE tabard. "
        "a stern disciplined knight captain, broad muscular build, "
        "full plate armor with pauldrons, a longsword at his hip, "
        "scarred jaw, cold expression"),
    "merchant_bob": (
        "BALDING head, COLORFUL PATCHED coat. "
        "a plump cheerful traveling merchant, round belly, "
        "a long patched coat over a vest, many gold rings, "
        "holding a ledger, warm sly smile"),
    "thug_leader": (
        "SHAVED head with tattoos, LEATHER vest. "
        "a brutal muscular thug, thick scarred arms, "
        "a black leather vest over bare chest, studded bracers, "
        "a huge cleaver on his shoulder, cruel grin, bent nose"),
}


def main():
    ap = argparse.ArgumentParser()
    ap.add_argument("--only", nargs="*", default=None)
    ap.add_argument("--force", action="store_true")
    a = ap.parse_args()
    os.makedirs(RAW, exist_ok=True)

    names = a.only if a.only else list(F.keys())
    ok = skip = bad = 0
    for i, name in enumerate(names):
        if name not in F:
            print("!! unknown:", name)
            bad += 1
            continue
        out = os.path.join(RAW, name + ".png")
        if os.path.exists(out) and not a.force:
            print("[skip]", name)
            skip += 1
            continue
        prompt = PRE + F[name] + POST
        print("[gen ]", name)
        done = False
        for attempt in range(4):
            try:
                d = fetch(prompt, SIZE[0], SIZE[1], seed=9700 + i * 53)
                save(d, out, SIZE)
                print("   ok", SIZE)
                ok += 1
                done = True
                break
            except Exception as e:  # noqa: BLE001
                print("   retry", attempt + 1, str(e)[:60])
                time.sleep(15)
        if not done:
            print("   FAIL", name)
            bad += 1
        time.sleep(2)

    print("\n== fullbody: ok=%d skip=%d fail=%d ==" % (ok, skip, bad))
    return 0 if bad == 0 else 1


if __name__ == "__main__":
    sys.exit(main())
