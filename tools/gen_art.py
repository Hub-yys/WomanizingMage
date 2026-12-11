# -*- coding: utf-8 -*-
"""背景 + 缺失立绘生成器（走 pollinations，免费、无需 key）。

设计：
  - 顺序请求 + 失败重试（并发会拿到 402）
  - 提示词统一前缀/后缀，保证 12 张背景是「同一个画师画的」
  - 出图后过 tools/grade.py 调色，再裁到目标尺寸
  - 已存在的文件默认跳过（--force 覆盖）

用法：
    python gen_art.py --what bg
    python gen_art.py --what portrait
    python gen_art.py --what bg --only village_day forest_autumn
"""
import argparse
import os
import sys
import time
import urllib.parse
import urllib.request

from PIL import Image

ROOT = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
BG_DIR = os.path.join(ROOT, "assets", "bg")
PT_DIR = os.path.join(ROOT, "assets", "portrait")
RAW_DIR = os.path.join(ROOT, "assets", "_raw")
API = "https://image.pollinations.ai/prompt/"

# 背景统一风格前缀
BG_PRE = ("digital painting, chinese wuxia game background, "
          "painterly brush texture, muted teal and warm ink palette, "
          "volumetric light, cinematic wide composition, "
          "no characters, no text, no watermark, 16:9, ")
BG_POST = ", highly detailed environment concept art, soft edges, depth of field"

# 立绘统一风格前缀（与已有 640x800 素材同族）
PT_PRE = ("chinese wuxia game character portrait, semi-realistic painterly anime style, "
          "detailed face, visible eye highlight, "
          "soft single key light from upper left, subtle rim light, "
          "muted palette, bust shot, plain neutral grey background, "
          "no text, no watermark, ")
PT_POST = ", high quality, masterpiece, detailed clothing folds"

BG = {
    "shrine_night": "a ruined small mountain shrine at night, collapsing tiled roof, "
                    "heavy rain, lightning glow through the broken window, "
                    "wet stone floor, scattered candles, dark and lonely",
    "village_day": "a quiet ancient chinese village in daytime, mud paths, "
                   "tiled roof cottages, stone lanterns, willow trees, "
                   "distant green hills, bright soft morning light",
    "village_dusk": "the same ancient chinese village at dusk, long orange shadows, "
                    "smoke rising from chimneys, lanterns being lit, "
                    "purple and gold sky, uneasy atmosphere",
    "forest_autumn": "an autumn forest behind a village, golden and amber maple leaves, "
                     "narrow dirt trail, mossy rocks, shafts of sunlight through branches",
    "inn_interior": "interior of an old chinese inn, wooden beams, long tables, "
                    "paper lanterns, a counter at the back, warm dim lamplight",
    "liubo_home": "interior of a village elder's small house, wooden walls, "
                  "a low table with tea, shelves of scrolls, single oil lamp",
    "smithy": "interior of a village blacksmith shop, glowing forge, hanging tools, "
              "anvil, sparks in the dark, orange light",
    "herb_hut": "interior of a herbal medicine hut, shelves of jars and dried herbs, "
                "hanging bundles, soft green light through paper windows",
    "mountain_path": "a steep mountain path above clouds, stone steps, ancient pines, "
                     "a distant taoist temple silhouette on the peak, dawn",
    "mountain_night": "the same mountain path at night, moonlight, mist, "
                      "cold blue tones, a single lantern on the steps",
    "title_valley": "vast misty mountain valley at sunrise, layers of peaks, "
                    "a winding river, tiny ancient chinese village far below, "
                    "a single red maple tree in the foreground, epic scale",
    "chapter_end": "an empty ink wash landscape, distant mountains fading into fog, "
                   "a single bird, minimal composition, large empty space",
}

PORTRAIT = {
    "jiang_yinfeng": "a chinese swordsman in his early forties, weary handsome face, "
                     "faint beard stubble, loose grey and dark blue robe, "
                     "a slender sword held at his side, calm sorrowful eyes, "
                     "unkempt long hair tied loosely",
    "jiang_xiaotong": "a lively eight-year-old chinese girl, twin buns with red ribbons, "
                      "pale yellow short hanfu, big bright dark eyes, "
                      "cheerful open smile, slightly dirty hands",
    "yao_ji": "a fierce beautiful young chinese woman, flowing long black hair, "
              "crimson red hanfu with gold embroidery, a red mark on her forehead, "
              "confident smirk, holding a curved blade at her shoulder",
    "mo_wen": "a calm young chinese swordsman in his late twenties, "
              "neat pale grey daoist robe with white sash, "
              "sharp observant eyes, composed expression, sword on his back, "
              "black hair in a tidy topknot",
    "ouyang_xue": "a gentle beautiful young chinese noblewoman, long straight black hair, "
                  "white and jade-green layered hanfu, small jade hairpin, "
                  "warm soft smile, elegant posture",
    "qingxu": "an old chinese taoist grandmaster, long white beard and eyebrows, "
              "grey and white daoist robe with a yin-yang symbol, "
              "deep kind wise eyes, weathered face, holding a horsetail whisk",
    "yuwen_yi": "a seventeen-year-old chinese swordsman, black hair in a topknot, "
                "white robe with deep cobalt blue sash and shoulder drape, "
                "determined young face, calm eyes, silver belt",
    "du_yan_bao": "a huge brutal bandit leader, wild black hair, black eyepatch, "
                  "thick beard, fur-trimmed black leather armor, red waist sash, "
                  "scarred muscular arms",
}

RETRY = 5
TIMEOUT = 180


def fetch(prompt, w, h, seed, model="sana"):
    q = urllib.parse.quote(prompt, safe="")
    url = ("%s%s?width=%d&height=%d&nologo=true&seed=%d&model=%s"
           % (API, q, w, h, seed, model))
    last = None
    for i in range(RETRY):
        try:
            req = urllib.request.Request(url, headers={"User-Agent": "phoenix/1.0"})
            with urllib.request.urlopen(req, timeout=TIMEOUT) as r:
                data = r.read()
            if len(data) < 8000:
                raise IOError("too small: %d bytes" % len(data))
            return data
        except Exception as e:      # noqa: BLE001
            last = e
            wait = 4 + i * 6
            print("    retry %d/%d (%s) sleep %ds" % (i + 1, RETRY, e, wait))
            time.sleep(wait)
    raise IOError("failed after %d tries: %s" % (RETRY, last))


def save(data, path, size=None, anchor=0.5, watermark=62):
    """保存：先**裁掉右下角 pollinations 水印**，再缩放裁切到目标尺寸。"""
    tmp = path + ".dl"
    with open(tmp, "wb") as f:
        f.write(data)
    im = Image.open(tmp).convert("RGB")
    wm = min(watermark, im.width // 6)
    im = im.crop((0, 0, im.width - wm, im.height - wm * 2 // 3))
    if size:
        tw, th = size
        s = max(tw / im.width, th / im.height)
        nw, nh = max(tw, int(round(im.width * s))), max(th, int(round(im.height * s)))
        im = im.resize((nw, nh), Image.LANCZOS)
        ox = (nw - tw) // 2
        oy = int(round((nh - th) * anchor))
        oy = max(0, min(oy, nh - th))
        im = im.crop((ox, oy, ox + tw, oy + th))
    im.save(path)
    os.remove(tmp)
    return im


def main():
    ap = argparse.ArgumentParser()
    ap.add_argument("--what", required=True, choices=["bg", "portrait"])
    ap.add_argument("--only", nargs="*", default=None)
    ap.add_argument("--force", action="store_true")
    a = ap.parse_args()

    os.makedirs(BG_DIR, exist_ok=True)
    os.makedirs(PT_DIR, exist_ok=True)
    os.makedirs(RAW_DIR, exist_ok=True)

    sys.path.insert(0, os.path.join(ROOT, "tools"))
    from grade import process as grade

    table = BG if a.what == "bg" else PORTRAIT
    size = (1600, 900) if a.what == "bg" else (768, 1024)
    outdir = BG_DIR if a.what == "bg" else RAW_DIR
    pre, post = (BG_PRE, BG_POST) if a.what == "bg" else (PT_PRE, PT_POST)

    names = a.only if a.only else list(table.keys())
    ok, skip, bad = 0, 0, 0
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
            data = fetch(prompt, size[0], size[1], seed=1000 + i * 37)
            im = save(data, raw, size)
            # 调色统一
            im = grade(im.convert("RGBA")).convert("RGB")
            im.save(raw)
            print("   ok %s %s" % (im.size, os.path.basename(raw)))
            ok += 1
        except Exception as e:      # noqa: BLE001
            print("   FAIL %s: %s" % (name, e))
            bad += 1
        time.sleep(2)

    print("\n== %s: ok=%d skip=%d fail=%d ==" % (a.what, ok, skip, bad))
    return 0 if bad == 0 else 1


if __name__ == "__main__":
    sys.exit(main())
