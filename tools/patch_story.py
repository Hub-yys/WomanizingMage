# -*- coding: utf-8 -*-
"""剧本修补器 —— 把编剧产出的原稿修到引擎能吃。

三件事（每次重跑剧本都要执行，所以独立成脚本）：
  1. `goto.act` 用的是 act_02 / act_03 这种简称，补成 act_02_jiang 全名
  2. 每个 `act` 的每个 opt 补 `reply`（1~3 句该角色专属回应）
     —— 这是「三选一真的不一样」的落点，光改数字玩家感受不到
  3. 校验：JSON 合法、goto 目标存在、每幕在场人数 ≤ 2、who/bg/sfx/bgm 白名单

用法：
    python patch_story.py            # 修复 + 校验
    python patch_story.py --check    # 只校验，不写回
"""
import argparse
import json
import os
import sys

ROOT = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
STORY = os.path.join(ROOT, "data", "story", "ch01.json")
CHARS = os.path.join(ROOT, "data", "characters.json")

# 允许出现的 id（与 docs/CONTRACT.md 对齐）
BG_OK = {"shrine_night", "village_day", "village_dusk", "forest_autumn",
         "inn_interior", "liubo_home", "smithy", "herb_hut", "mountain_path",
         "mountain_night", "title_valley", "chapter_end"}
SFX_OK = {"door", "rain", "sword", "hit", "footstep", "wind", "bell",
          "flame", "heartbeat"}
BGM_OK = {"main", "quiet", "tense", "battle", "sorrow", "none"}

# 三处姿态的专属回应。写在这里而不是剧本里，是为了保证「同一段剧情、
# 三个姿态、三套不同的话」这条设计不会被后续改稿冲掉。
REPLIES = {
    "act_02_jiang": {
        "ask": [{"t": "d", "who": "jiang_yinfeng",
                 "x": "你问得对。可有些事，问了也还是那句话——欠下的，得我自己还。"}],
        "listen": [{"t": "d", "who": "jiang_yinfeng",
                    "x": "……你肯听。这年头，肯听的人比肯拔剑的少。"}],
        "strike": [{"t": "d", "who": "jiang_yinfeng",
                    "x": "手别抖。剑不是这么握的——从掌根发力，别用腕。"}],
    },
    "act_04_xiaotong": {
        "ask": [{"t": "d", "who": "jiang_xiaotong",
                 "x": "你老是问为什么。爹爹说，爱问为什么的人，心里还有光。"}],
        "listen": [{"t": "d", "who": "jiang_xiaotong",
                    "x": "你不说话也行呀。我说话，你点头，就够了。"}],
        "strike": [{"t": "d", "who": "jiang_xiaotong",
                    "x": "哇！一下就断了？教教我嘛——我保证不砍人！"}],
    },
    "act_07_jiu": {
        "ask": [{"t": "d", "who": "jiang_yinfeng",
                 "x": "别问了。剩下的路，得你自己问出来才算数。"}],
        "listen": [{"t": "d", "who": "jiang_yinfeng",
                    "x": "好。你听着，我这就把该说的都说完。"}],
        "strike": [{"t": "d", "who": "jiang_yinfeng",
                    "x": "对。就是这股劲。带着它，别丢。"}],
    },
}


def load_chars():
    with open(CHARS, encoding="utf-8") as f:
        return set(json.load(f).keys())


def fix_goto(story):
    ids = {a["id"] for a in story["acts"]}
    prefix = {}
    for i in ids:
        parts = i.split("_")
        if len(parts) >= 2:
            prefix["_".join(parts[:2])] = i      # act_02 -> act_02_jiang
    n = 0
    for a in story["acts"]:
        for nd in a["nodes"]:
            if nd.get("t") != "goto":
                continue
            tgt = nd.get("act", "")
            if tgt in ids:
                continue
            if tgt in prefix:
                nd["act"] = prefix[tgt]
                n += 1
    return n


def fix_reply(story):
    n = 0
    for a in story["acts"]:
        tbl = REPLIES.get(a["id"])
        if not tbl:
            continue
        for nd in a["nodes"]:
            if nd.get("t") != "act":
                continue
            for o in nd.get("opts", []):
                k = o.get("key")
                if k in tbl and "reply" not in o:
                    o["reply"] = tbl[k]
                    n += 1
    return n


def check(story, chars):
    errs = []
    warns = []
    acts = story.get("acts", [])
    if not acts:
        errs.append("no acts")
        return errs, warns, 0, 0
    ids = {a["id"] for a in acts}
    total = 0
    acts_count = 0
    for a in acts:
        live = set()
        sides = {}
        for i, nd in enumerate(a["nodes"]):
            total += 1
            t = nd.get("t")
            if t == "goto" and nd.get("act") not in ids:
                errs.append("%s[%d] goto -> %s (missing)" % (a["id"], i, nd.get("act")))
            if t == "bg" and nd.get("id") not in BG_OK:
                errs.append("%s[%d] bg %s (not in whitelist)" % (a["id"], i, nd.get("id")))
            if t == "sfx" and nd.get("id") not in SFX_OK:
                warns.append("%s[%d] sfx %s (silently skipped at runtime)"
                             % (a["id"], i, nd.get("id")))
            if t == "bgm" and nd.get("id") not in BGM_OK:
                warns.append("%s[%d] bgm %s (silently skipped)" % (a["id"], i, nd.get("id")))
            w = nd.get("who")
            if w and w not in chars:
                errs.append("%s[%d] who %s (unknown)" % (a["id"], i, w))
            if t == "ent":
                # 同侧换人：CastLayer 会自动把原来那位淡出，所以是**提示**不是错误
                for other, s in list(sides.items()):
                    if s == nd.get("side", "L") and other != w and other in live:
                        warns.append("%s[%d] %s takes %s side from %s (auto-exit)"
                                     % (a["id"], i, w, s, other))
                        live.discard(other)
                        sides.pop(other, None)
                live.add(w)
                sides[w] = nd.get("side", "L")
                if w == "yuwen_yi":
                    errs.append("%s[%d] protagonist has ent node" % (a["id"], i))
                if len(live) > 2:
                    errs.append("%s[%d] more than 2 on stage: %s" % (a["id"], i, live))
            elif t == "exit":
                live.discard(w)
                sides.pop(w, None)
            elif t == "act":
                acts_count += 1
                opts = nd.get("opts", [])
                if len(opts) != 3:
                    errs.append("%s[%d] act has %d opts (want 3)" % (a["id"], i, len(opts)))
                keys = [o.get("key") for o in opts]
                if keys != ["ask", "listen", "strike"]:
                    errs.append("%s[%d] act keys %s" % (a["id"], i, keys))
                for o in opts:
                    if "reply" not in o:
                        errs.append("%s[%d] opt %s missing reply" % (a["id"], i, o.get("key")))
                    aff = o.get("aff", {})
                    for who in aff:
                        if who not in chars:
                            errs.append("%s[%d] opt aff unknown %s" % (a["id"], i, who))
                    dao = o.get("dao", {})
                    for k in dao:
                        if k not in ("xia", "ren", "kuang"):
                            errs.append("%s[%d] opt dao key %s" % (a["id"], i, k))
    if acts_count < 1:
        errs.append("no act nodes")
    return errs, warns, total, acts_count


def main():
    ap = argparse.ArgumentParser()
    ap.add_argument("--check", action="store_true")
    a = ap.parse_args()
    with open(STORY, encoding="utf-8") as f:
        story = json.load(f)
    chars = load_chars()

    if not a.check:
        g = fix_goto(story)
        r = fix_reply(story)
        print("patched: goto=%d reply=%d" % (g, r))
        with open(STORY, "w", encoding="utf-8") as f:
            json.dump(story, f, ensure_ascii=False, indent=1)
            f.write("\n")

    errs, warns, total, nacts = check(story, chars)
    print("nodes=%d acts=%d stance_moments=%d" % (total, len(story["acts"]), nacts))
    for a2 in story["acts"]:
        print("  %-18s %4d nodes  bg=%-14s bgm=%s" %
              (a2["id"], len(a2["nodes"]), a2.get("bg", "-"), a2.get("bgm", "-")))
    if warns:
        print("\nNOTES (%d) — 非致命，运行时已优雅降级：" % len(warns))
        for w in warns[:20]:
            print("  ·", w)
    if errs:
        print("\nERRORS (%d):" % len(errs))
        for e in errs[:40]:
            print("  -", e)
        return 1
    print("\nALL CHECKS PASSED")
    return 0


if __name__ == "__main__":
    sys.exit(main())
