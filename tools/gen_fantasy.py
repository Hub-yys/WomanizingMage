# -*- coding: utf-8 -*-
"""幻想包美术生成 —— 立绘与背景的提示词表。

风格锁：**西幻 · 半写实厚涂 · 冷调魔法光**，与武侠包明确区分：
    · 配色：深蓝紫 + 青magic 光 + 少量金色
    · 光：多为侧逆光（魔法光源），有体积光
    · 人物：欧式奇幻服饰（学院袍、皮甲、长裙），不用汉服元素
    · 禁：Q 版、厚黑边、像素风、现代都市元素

用法：
    python gen_fantasy.py --what bg
    python gen_fantasy.py --what portrait
    python gen_fantasy.py --what bg --only academy_gate
"""
import argparse
import os
import sys
import time

ROOT = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
BG_DIR = os.path.join(ROOT, "assets", "fantasy", "bg")
PT_DIR = os.path.join(ROOT, "assets", "_raw_fantasy")
PACK = os.path.join(ROOT, "assets", "fantasy")

sys.path.insert(0, os.path.join(ROOT, "tools"))
from gen_art import fetch, save  # noqa: E402  复用同一个请求/保存逻辑

BG_PRE = ("digital painting, epic fantasy game background, western fantasy, "
          "arcane blue and violet palette with teal magic light, "
          "volumetric godrays, painterly brushwork, "
          "no characters, no text, no watermark, 16:9, ")
BG_POST = ", highly detailed environment concept art, cinematic, soft edges"

PT_PRE = ("western fantasy character portrait, semi-realistic painterly anime style, "
          "detailed face, visible eye highlight, "
          "cool arcane rim light from the side, muted dark palette, "
          "bust shot, plain neutral dark background, no text, no watermark, ")
PT_POST = ", high quality, masterpiece, detailed fabric folds, fantasy costume"

BG = {
    # --- 开篇 / 世界观
    "title_valley": "a vast fantasy kingdom at dusk seen from a high cliff, "
                    "a huge ancient academy city with silver towers and floating bridges, "
                    "purple sky with two moons, distant dragon silhouette",
    "storm_cliff": "a stormy rocky cliff at night, massive lightning bolt striking down, "
                   "purple electric arcs, shattered stone, rain, raw magical energy",
    "chapter_end": "an empty arcane starfield, drifting runes and faint constellations, "
                   "deep indigo and teal, minimal, large empty space",
    # --- 学院
    "academy_gate": "the gate of a grand magic academy, enormous arched stone doors "
                    "carved with glowing runes, banners, crows, evening mist",
    "academy_hall": "interior of a vast magic academy entrance hall, "
                    "soaring gothic arches, floating candles, stained glass, "
                    "a great spiral staircase, cool blue light",
    "academy_class": "a magic academy classroom, tiered stone desks, "
                     "chalkboard covered in runes, tall arched windows, "
                     "dust in sunbeams",
    "academy_library": "an immense arcane library, towering bookshelves vanishing upward, "
                       "floating books, ladder bridges, dim warm lamps among blue shadows",
    "academy_courtyard": "a magic academy courtyard at night, "
                         "stone colonnade, a fountain glowing faintly blue, "
                         "moonlight, training dummies",
    "academy_dorm": "a small dormitory room in a magic academy, narrow bed, "
                    "wooden desk with books and a candle, arched window showing night sky",
    # --- 城 / 野外
    "city_street": "a fantasy city street at night, half-timbered houses, "
                   "hanging lanterns, cobblestones wet with rain, "
                   "distant castle on the hill",
    "city_tavern": "interior of a fantasy tavern, heavy wooden beams, "
                   "a fireplace, hanging tankards, crowded benches, warm amber light",
    "royal_hall": "a grand royal throne hall, tall marble columns, "
                  "red and gold banners, long carpet, cold shafts of light",
    "forest_elf": "an ancient elven forest at twilight, "
                  "colossal trees with silver bark, glowing spores, "
                  "mossy roots, blue-green light",
    "ruins_arcane": "ancient ruins overgrown with vines, broken arcane circle on the floor, "
                    "still faintly glowing, collapsed pillars, mist",
    "snow_pass": "a snow-covered mountain pass, howling wind, "
                 "a narrow frozen road, distant keep, pale grey sky",
}

PORTRAIT = {
    # 主角（玩家视角，不登场，但图鉴里要用）
    "long_yi": "a young eastern man with short black hair, sharp confident eyes, "
               "a scar on one cheek, dark blue mage coat over practical leather, "
               "crackling faint lightning at his fingertips, calm smirk",
    # 女主 / 重要角色
    "long_linger": "a proud beautiful princess with long silver-blonde hair, "
                   "white and gold royal dress with a high collar, "
                   "cold guarded eyes, a thin circlet",
    "leng_youyou": "a mysterious holy maiden of a dark order, "
                   "long straight black hair, black and deep purple robe "
                   "with silver embroidery, pale skin, quiet dangerous gaze, "
                   "a crescent pendant",
    "luciya": "an elf princess with very long pale silver hair, "
              "pointed ears, green and white elven dress with leaf ornaments, "
              "gentle luminous green eyes, serene expression",
    "feng_ling": "a tomboyish young woman disguised as a man, "
                 "short tousled dark hair, plain dark academy uniform with a high collar, "
                 "sharp teasing grin, one eyebrow raised",
    "shui_ruoyan": "an elegant academy instructor in her late twenties, "
                   "long dark blue hair in a loose bun, "
                   "fitted navy mage robe with silver trim and a high collar, "
                   "cool appraising eyes, holding a staff",
    "xiao_yi": "a delicate young girl with long pale hair and large violet eyes, "
               "white and pale blue attendant dress, "
               "faint glowing runes floating around her, solemn small face",
    "nangong_xiangyun": "a haughty noble young lady, "
                        "chestnut brown hair in an elaborate braided updo, "
                        "cream and rose noble dress with lace, "
                        "disdainful pursed lips",
    # 师长 / 配角
    "archmage_odin": "an old grand archmage, long white beard, "
                     "deep blue and gold robe with many rings, "
                     "kind but tired wise eyes, holding an ancient staff",
    "knight_gareth": "a stern knight captain in his thirties, "
                     "short cropped dark hair, scarred jaw, "
                     "heavy silver plate armor with a blue tabard, "
                     "cold disciplined expression",
    "merchant_bob": "a plump cheerful merchant, balding, "
                    "colorful patched coat, gold rings, "
                    "warm sly smile, holding a ledger",
    "thug_leader": "a brutal thug leader, shaved head with tattoos, "
                   "leather vest over bare scarred chest, "
                   "bent nose, cruel grin, a heavy cleaver",
}

RETRY = 5


def main():
    ap = argparse.ArgumentParser()
    ap.add_argument("--what", required=True, choices=["bg", "portrait"])
    ap.add_argument("--only", nargs="*", default=None)
    ap.add_argument("--force", action="store_true")
    a = ap.parse_args()

    os.makedirs(BG_DIR, exist_ok=True)
    os.makedirs(PT_DIR, exist_ok=True)

    from grade import process as grade

    table = BG if a.what == "bg" else PORTRAIT
    size = (1600, 900) if a.what == "bg" else (768, 1024)
    outdir = BG_DIR if a.what == "bg" else PT_DIR
    pre, post = (BG_PRE, BG_POST) if a.what == "bg" else (PT_PRE, PT_POST)

    names = a.only if a.only else list(table.keys())
    ok = skip = bad = 0
    for i, name in enumerate(names):
        if name not in table:
            print("!! unknown: %s" % name)
            bad += 1
            continue
        raw = os.path.join(outdir, name + ".png")
        if os.path.exists(raw) and not a.force:
            print("[skip] %s" % name)
            skip += 1
            continue
        prompt = pre + table[name] + post
        print("[gen ] %s" % name)
        try:
            data = fetch(prompt, size[0], size[1], seed=5000 + i * 41)
            im = save(data, raw, size)
            im = grade(im.convert("RGBA")).convert("RGB")
            im.save(raw)
            print("   ok %s" % (im.size,))
            ok += 1
        except Exception as e:  # noqa: BLE001
            print("   FAIL %s: %s" % (name, e))
            bad += 1
        time.sleep(2)

    print("\n== %s: ok=%d skip=%d fail=%d ==" % (a.what, ok, skip, bad))
    return 0 if bad == 0 else 1


if __name__ == "__main__":
    sys.exit(main())
