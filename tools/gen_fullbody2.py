# -*- coding: utf-8 -*-
"""全身立绘生成 v2 —— 每角色独立提示词。

## v1 为什么全军覆没

v1 用统一前缀 + 结构化短句（"SILVER WHITE hair, WHITE gold gown."），结果：
  · 颜色被丢弃 —— 龙灵儿的银白长发变黑发、白金礼服变黑裙
  · 性别被抹平 —— 龙一(男)、加雷斯(男)画成女性；奥丁(147 岁老人)画出少女
  · 画面高度重复 —— 11 张里 8 张同一个"黑长直侧身黑裙"模板
  · 全部侧身 —— 游戏立绘必须面向玩家

根因：统一前缀里的 "beautiful detailed face" + "elegant silhouette" 把模型
拉向「美女」先验，压过了角色本身的性别与年龄信息；而结构化短句让模型只
抓到了"裙子"这个大类，丢掉了颜色与体型。

## v2 的做法

1. **性别用标签锁死**：`1boy` / `1girl` / `1man` / `1old man`（这类模型认 danbooru 风格标签）
2. **性别标签放在最前**，颜色紧随其后，服装最后
3. **每张独立写**，不复用统一前缀里的风格词
4. **朝向单独写**：`facing the camera, looking at viewer, front view`
5. **年龄体型明确**：teen / young man / middle aged / elderly / plump / muscular

用法：
    python gen_fullbody2.py --only long_yi archmage_odin    # 先验最难的两张
    python gen_fullbody2.py                                 # 量产
"""
import argparse
import os
import sys
import time

ROOT = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
RAW = os.path.join(ROOT, "assets", "_full_raw2")
sys.path.insert(0, os.path.join(ROOT, "tools"))
from gen_art import fetch, save  # noqa: E402

SIZE = (832, 1216)

# 风格尾巴（不含性别/年龄，避免污染角色设定）
TAIL = (" full body shot, full length standing pose, the complete figure including "
        "shoes is inside the frame, facing the camera, looking at viewer, front view, "
        "plain dark grey studio background, soft rim light, "
        "semi realistic painterly anime illustration, no text, no watermark, "
        "masterpiece, highly detailed")

P = {
    # ---------------- 男性 ----------------
    "long_yi": (
        "1boy, male, a young man age 25, short messy BLACK hair, "
        "lean athletic build, handsome sharp face with a small scar on one cheek, "
        "wearing a long DARK BLUE coat over a fitted black shirt and leather trousers, "
        "blue lightning sparks crackling around his right hand, confident smirk"),
    "archmage_odin": (
        "1old man, elderly male age 80, very long WHITE beard reaching his chest, "
        "long white hair, tall slightly stooped figure, weathered wrinkled face, "
        "wearing deep BLUE and GOLD heavy layered wizard robes, "
        "holding a tall wooden staff with a gem, kind wise tired eyes"),
    "knight_gareth": (
        "1man, male, a stern muscular knight age 36, short cropped DARK hair, "
        "scarred jaw, broad shoulders, "
        "wearing full SILVER plate armor with a BLUE tabard over it, "
        "a longsword sheathed at his hip, cold disciplined expression"),
    "merchant_bob": (
        "1man, male, a plump middle aged merchant age 45, balding with a round face, "
        "short stout round belly body, warm sly smile, "
        "wearing a COLORFUL patched long coat over a brown vest, many gold rings, "
        "holding a ledger book"),
    "thug_leader": (
        "1man, male, a brutal muscular thug age 30, shaved head with tattoos on the scalp, "
        "thick scarred bare arms, heavy build, bent broken nose, cruel grin, "
        "wearing a black LEATHER vest over a bare chest, studded bracers, "
        "a huge iron cleaver resting on his shoulder"),
    # ---------------- 女性 ----------------
    "long_linger": (
        "1girl, female, a beautiful proud princess age 18, "
        "very long SILVER WHITE hair, tall slender graceful figure, "
        "wearing an elegant floor length WHITE and GOLD royal gown, "
        "fitted bodice, long sleeves, full flowing skirt, gold tiara, "
        "cold guarded expression"),
    "leng_youyou": (
        "1girl, female, a mysterious holy maiden age 20, "
        "long straight BLACK hair, pale skin, slim figure, "
        "wearing a form fitted BLACK and DEEP PURPLE long robe with silver rune embroidery, "
        "a long cape falling to the floor, crescent pendant, quiet dangerous gaze"),
    "luciya": (
        "1girl, female, an elf princess, pointed ears, "
        "very long PALE SILVER hair, slender willowy figure, "
        "wearing a full length GREEN and WHITE elven dress, "
        "long skirt reaching the ankles, opaque silk fabric with leaf embroidery, "
        "fitted waist, gentle luminous green eyes"),
    "feng_ling": (
        "1girl, adult woman age 19, mature young woman body proportions, "
        "short tousled DARK BROWN hair, lean athletic tomboy figure, "
        "wearing a DARK NAVY academy uniform jacket with silver buttons, "
        "short skirt over fitted trousers, knee high leather boots, teasing grin"),
    "shui_ruoyan": (
        "1girl, female, an elegant instructor age 27, "
        "long DARK BLUE hair tied in a loose bun, tall slender figure, "
        "wearing a NAVY formal mage robe with WHITE trim and a high collar, "
        "a silver belt at her waist, holding a slender staff, cool appraising gaze"),
    "xiao_yi": (
        "1girl, female, a delicate small seer girl age 15, petite frame, "
        "very long PALE LILAC hair, large violet eyes, solemn small face, "
        "wearing a simple WHITE and PALE BLUE layered dress with long sleeves, "
        "faint glowing runes floating in the air around her"),
    "nangong_xiangyun": (
        "1girl, female, a haughty noble young lady age 18, "
        "CHESTNUT BROWN hair in an elaborate braided updo, graceful figure, "
        "wearing a CREAM and ROSE high waisted ball gown with lace bodice, "
        "silk gloves, pearl necklace, disdainful expression"),
}


def gen_one(name, seed, tries=4):
    out = os.path.join(RAW, name + ".png")
    p = P[name] + TAIL
    for attempt in range(tries):
        try:
            print("  try", attempt + 1)
            d = fetch(p, SIZE[0], SIZE[1], seed=seed)
            save(d, out, SIZE)
            print("  ok")
            return True
        except Exception as e:  # noqa: BLE001
            print("  fail", str(e)[:60])
            time.sleep(15)
    return False


def main():
    ap = argparse.ArgumentParser()
    ap.add_argument("--only", nargs="*", default=None)
    ap.add_argument("--force", action="store_true")
    a = ap.parse_args()
    os.makedirs(RAW, exist_ok=True)

    names = a.only if a.only else list(P.keys())
    ok = skip = bad = 0
    for i, name in enumerate(names):
        if name not in P:
            print("!! unknown", name)
            bad += 1
            continue
        out = os.path.join(RAW, name + ".png")
        if os.path.exists(out) and not a.force:
            print("[skip]", name)
            skip += 1
            continue
        print("[gen ]", name)
        if gen_one(name, 12000 + i * 71):
            ok += 1
        else:
            bad += 1
        time.sleep(2)

    print("\n== v2: ok=%d skip=%d fail=%d ==" % (ok, skip, bad))
    return 0 if bad == 0 else 1


if __name__ == "__main__":
    sys.exit(main())
