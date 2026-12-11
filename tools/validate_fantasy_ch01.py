# -*- coding: utf-8 -*-
"""校验 fantasy/story/ch01.json：结构 / 白名单 / act 契约 / 在场人数 / goto / 敏感词。"""
import json, re, sys, io

sys.stdout = io.TextIOWrapper(sys.stdout.buffer, encoding="utf-8", errors="replace")

P = r"D:/DeepSeek Work/phoenix/data/packs/fantasy/story/ch01.json"
CHARS = {"long_yi", "long_linger", "leng_youyou", "luciya", "feng_ling",
         "shui_ruoyan", "xiao_yi", "nangong_xiangyun", "archmage_odin",
         "knight_gareth", "merchant_bob", "thug_leader"}
BG = {"title_valley", "storm_cliff", "academy_gate", "academy_hall",
      "academy_class", "academy_library", "academy_courtyard", "academy_dorm",
      "city_street", "city_tavern", "royal_hall", "forest_elf", "ruins_arcane",
      "snow_pass", "chapter_end"}
SFX = {"door", "rain", "sword", "hit", "footstep", "wind", "bell", "flame", "heartbeat"}
BGM = {"main", "quiet", "tense", "battle", "sorrow", "none"}
TYPES = {"n", "d", "ent", "exit", "act", "aff", "codex", "bg", "sfx", "bgm",
         "shake", "flash", "wait", "goto", "end"}
ACT_KEYS = ["ask", "listen", "strike"]
DAO = {"xia", "ren", "kuang"}
EXPECT_ACTS = ["act_01_storm", "act_02_wake", "act_03_arrest", "act_04_prison",
               "act_05_escape", "act_06_academy", "act_07_class", "act_08_night"]

raw = open(P, "rb").read()
errs = []
warns = []

# ---------- 0. 编码 ----------
bom = raw[:3] == b"\xef\xbb\xbf"
text = raw.decode("utf-8")           # 非法 UTF-8 会直接抛异常
if bom:
    errs.append("UTF-8 BOM 存在")
if "\uFFFD" in text:
    errs.append("存在替换字符 U+FFFD（编码损坏）")

# ---------- 1. json.load ----------
try:
    d = json.load(open(P, encoding="utf-8"))
    loaded = True
except Exception as e:
    print("json.load: FAIL", e)
    raise

acts = d["acts"]
if d.get("id") != "ch01":
    errs.append("top id != ch01")
if [a.get("id") for a in acts] != EXPECT_ACTS:
    errs.append(f"幕 id/顺序不符: {[a.get('id') for a in acts]}")

counts, total = {}, 0
for a in acts:
    ns = a["nodes"]
    counts[a["id"]] = len(ns)
    total += len(ns)

# ---------- 2. 类型 / 白名单 ----------
watched_words = []
for a in acts:
    aid, ns = a["id"], a["nodes"]
    if a.get("bg") not in BG:
        errs.append(f"{aid}: act.bg {a.get('bg')}")
    if a.get("bgm") not in BGM:
        errs.append(f"{aid}: act.bgm {a.get('bgm')}")
    if not a.get("title"):
        errs.append(f"{aid}: 缺 title")
    for i, n in enumerate(ns):
        t = n.get("t")
        if t not in TYPES:
            errs.append(f"{aid}[{i}]: 非法节点类型 {t}")
            continue
        if t in ("d", "ent", "exit", "aff", "codex"):
            if n.get("who") not in CHARS:
                errs.append(f"{aid}[{i}]: who 不在白名单 {n.get('who')}")
        if t == "d" and not n.get("x"):
            errs.append(f"{aid}[{i}]: 台词为空")
        if t == "n" and not n.get("x"):
            errs.append(f"{aid}[{i}]: 旁白为空")
        if t == "bg" and n.get("id") not in BG:
            errs.append(f"{aid}[{i}]: bg id {n.get('id')}")
        if t == "bg" and n.get("fx") not in ("fade", "slide"):
            errs.append(f"{aid}[{i}]: bg fx {n.get('fx')}")
        if t == "sfx" and n.get("id") not in SFX:
            errs.append(f"{aid}[{i}]: sfx id {n.get('id')}")
        if t == "bgm" and n.get("id") not in BGM:
            errs.append(f"{aid}[{i}]: bgm id {n.get('id')}")
        if t == "ent":
            if n.get("side") not in ("L", "R"):
                errs.append(f"{aid}[{i}]: side {n.get('side')}")
            if n.get("fx") not in ("fade", "slide"):
                errs.append(f"{aid}[{i}]: ent fx {n.get('fx')}")
            if n.get("who") == "long_yi":
                errs.append(f"{aid}[{i}: 主角 long_yi 不允许 ent")
        if t == "shake" and not isinstance(n.get("v"), (int, float)):
            errs.append(f"{aid}[{i}]: shake v 非数值")
        if t == "wait" and not isinstance(n.get("ms"), int):
            errs.append(f"{aid}[{i}]: wait ms 非整数")
        if t == "goto":
            if n.get("act") not in EXPECT_ACTS:
                errs.append(f"{aid}[{i}]: goto 目标不存在 {n.get('act')}")
            if re.fullmatch(r"act_\d+", str(n.get("act"))):
                errs.append(f"{aid}[{i}]: goto 用了简称 {n.get('act')}")
        if t == "end" and n.get("x") != "第一章 · 完":
            errs.append(f"{aid}[{i}]: end 文案 {n.get('x')}")

# ---------- 3. act 契约 ----------
act_count = {"ask": 0, "listen": 0, "strike": 0}
for a in acts:
    aid, ns = a["id"], a["nodes"]
    for i, n in enumerate(ns):
        if n.get("t") != "act":
            continue
        opts = n.get("opts", [])
        if len(opts) != 3:
            errs.append(f"{aid}[{i}]: opts 数量 {len(opts)} != 3")
        keys = [o.get("key") for o in opts]
        if keys != ACT_KEYS:
            errs.append(f"{aid}[{i}]: keys {keys} != {ACT_KEYS}")
        affs = []
        for o in opts:
            act_count[o.get("key")] = act_count.get(o.get("key"), 0) + 1
            if not o.get("x"):
                errs.append(f"{aid}[{i}][{o.get('key')}]: 玩家台词空")
            if not o.get("label"):
                errs.append(f"{aid}[{i}][{o.get('key')}]: label 空")
            rep = o.get("reply")
            if not isinstance(rep, list) or not (1 <= len(rep) <= 2):
                errs.append(f"{aid}[{i}][{o.get('key')}]: reply 数量 {0 if not rep else len(rep)} 不在 1~2")
            else:
                for r in rep:
                    if r.get("t") != "d":
                        errs.append(f"{aid}[{i}][{o.get('key')}]: reply 含非 d 节点 {r.get('t')}")
                    if r.get("who") not in CHARS or r.get("who") == "long_yi":
                        errs.append(f"{aid}[{i}][{o.get('key')}]: reply who {r.get('who')}")
                    if not r.get("x"):
                        errs.append(f"{aid}[{i}][{o.get('key')}]: reply 空句")
                # reply 必须与该 opt 的 aff 角色对应
                aff_keys = set((o.get("aff") or {}).keys())
                if aff_keys and not (aff_keys & {r.get("who") for r in rep}):
                    errs.append(f"{aid}[{i}][{o.get('key')}]: reply 角色与 aff 不一致")
            aff = o.get("aff") or {}
            if not aff:
                errs.append(f"{aid}[{i}][{o.get('key')}]: 缺 aff")
            for k, v in aff.items():
                if k not in CHARS:
                    errs.append(f"{aid}[{i}][{o.get('key')}]: aff 角色 {k}")
                if not isinstance(v, int):
                    errs.append(f"{aid}[{i}][{o.get('key')}]: aff 非整数 {v}")
                affs.append((tuple(sorted(aff.items()))))
            dao = o.get("dao") or {}
            for k, v in dao.items():
                if k not in DAO:
                    errs.append(f"{aid}[{i}][{o.get('key')}]: dao 键 {k}")
                if not isinstance(v, int):
                    errs.append(f"{aid}[{i}][{o.get('key')}]: dao 非整数 {v}")
        # 紧跟 aff 节点
        nxt = ns[i + 1] if i + 1 < len(ns) else None
        if not nxt or nxt.get("t") != "aff":
            errs.append(f"{aid}[{i}]: act 后未紧跟 aff 节点")
        else:
            v = nxt.get("v")
            who = nxt.get("who")
            if who not in CHARS:
                errs.append(f"{aid}[{i}]: 后续 aff who {who}")
            for o in opts:
                if (o.get("aff") or {}).get(who) != v:
                    errs.append(f"{aid}[{i}]: aff 节点 v={v} 与 opt[{o.get('key')}] aff={o.get('aff')} 不一致")
            if len({json.dumps(o.get("aff"), sort_keys=True) for o in opts}) != 1:
                warns.append(f"{aid}[{i}]: 三个 opt 的 aff 完全一致（差异化靠 reply/dao）")

# ---------- 4. codex：首次登场后 1~2 句内 ----------
seen, codex_map = set(), {}
for a in acts:
    ns = a["nodes"]
    for i, n in enumerate(ns):
        if n.get("t") == "ent" and n.get("who") not in seen:
            who = n["who"]
            # 从下一个节点起，最多跨 2 个 d/n 节点
            gap = 0
            for m in ns[i + 1: i + 6]:
                if m.get("t") == "d" or m.get("t") == "n":
                    gap += 1
                if m.get("t") == "codex" and m.get("who") == who:
                    codex_map[who] = gap
                    break
            else:
                errs.append(f"{a['id']}[{i}]: {who} 首次登场后未见 codex")
            seen.add(who)
for who, gap in codex_map.items():
    if gap > 2:
        errs.append(f"codex 距 {who} 登场 {gap} 句 > 2")
if "long_yi" in seen:
    errs.append("long_yi 出现了 ent")

# ---------- 5. 在场人数模拟 ----------
stage_report = []
for a in acts:
    aid = a["id"]
    stage = []  # [(who, side)]
    issues = []
    for i, n in enumerate(a["nodes"]):
        t = n.get("t")
        if t == "ent":
            w, s = n["who"], n["side"]
            if any(x[0] == w for x in stage):
                issues.append(f"[{i}] 重复 ent {w}")
            if len([x for x in stage if x[1] == s]) > 0:
                issues.append(f"[{i}] {s} 侧已有 {[x[0] for x in stage if x[1] == s]}，换人需先 exit")
            stage.append((w, s))
            if len(stage) > 2:
                issues.append(f"[{i}] 在场 {len(stage)}>2 {[x[0] for x in stage]}")
        elif t == "exit":
            w = n["who"]
            if not any(x[0] == w for x in stage):
                issues.append(f"[{i}] exit 不在场 {w}")
            stage = [x for x in stage if x[0] != w]
        elif t == "d":
            w = n["who"]
            if w != "long_yi" and not any(x[0] == w for x in stage):
                issues.append(f"[{i}] {w} 不在场却说台词")
        elif t == "codex":
            w = n["who"]
            if w != "long_yi" and not any(x[0] == w for x in stage):
                issues.append(f"[{i}] codex {w} 不在场")
    if stage:
        issues.append(f"幕末仍有在场: {[x[0] for x in stage]}")
    stage_report.append((aid, issues))
    for msg in issues:
        errs.append(f"{aid}: {msg}")

# ---------- 6. 敏感词 ----------
# 覆盖：性/情欲/身体暧昧/器官/触碰，逐词在全文出现次数为 0 才算通过
SENSITIVE = [
    # 情欲与性行为
    "做爱", "性交", "上床", "床事", "床笫", "云雨", "交欢", "苟合", "奸", "淫",
    "情欲", "欲望", "肉体", "肉欲", "亲密", "暧昧", "色情", "春药", "媚药",
    "下药", "迷倒", "迷药", "催情", "处女", "贞", "失身", "占便宜", "非礼",
    "抚摸", "摩挲", "亲吻", "嘴唇", "舌尖", "咽口水", "喘息", "娇喘", "呻吟",
    "颤抖的身子", "柔软的身体", "怀中", "搂", "拥抱", "吻", "胸", "乳", "臀",
    "腿间", "大腿", "腰肢", "肌肤", "皮肤", "赤裸", "裸露", "衣服下", "褪去",
    # 物化 / 后宫暗示
    "后宫", "收服", "玩玩", "女人都是", "妻妾", "纳妾", "风流",
    # 其他越线
    "怀孕", "床单", "夜里那些", "那一夜",
]
hits = []
low = text.lower()
for w in SENSITIVE:
    c = low.count(w.lower())
    if c:
        # 找出所在节点，便于定位
        ctx = []
        for a in acts:
            for i, n in enumerate(a["nodes"]):
                blob = json.dumps(n, ensure_ascii=False)
                if w.lower() in blob.lower():
                    ctx.append(f"{a['id']}[{i}]")
                for o in n.get("opts", []) or []:
                    if w.lower() in json.dumps(o, ensure_ascii=False).lower():
                        ctx.append(f"{a['id']}[{i}].{o.get('key')}")
        hits.append((w, c, ctx[:5]))
if hits:
    for w, c, ctx in hits:
        errs.append(f"敏感词命中：{w} ×{c} @ {ctx}")

# 公主事件相关：只允许责任/愤怒/不信任类表述，禁止任何身体描写
# 抽查：凡是提到那晚的句子，不得同时出现身体词（已由上面的词表覆盖）

# ---------- 7. 结构完整性 ----------
if acts[-1]["nodes"][-1].get("t") != "end":
    errs.append("最后一幕最后一个节点不是 end")
end_nodes = [(a["id"], i) for a in acts for i, n in enumerate(a["nodes"]) if n.get("t") == "end"]
if len(end_nodes) != 1:
    errs.append(f"end 节点数量 {len(end_nodes)} != 1")
goto_nodes = [(a["id"], n.get("act")) for a in acts for n in a["nodes"] if n.get("t") == "goto"]
# 非末幕必须以 goto 收尾且指向下一幕
for idx, a in enumerate(acts):
    if idx < len(acts) - 1:
        last = a["nodes"][-1]
        if last.get("t") != "goto":
            errs.append(f"{a['id']}: 非末幕结尾不是 goto")
        elif last.get("act") != EXPECT_ACTS[idx + 1]:
            errs.append(f"{a['id']}: goto {last.get('act')} != 下一幕 {EXPECT_ACTS[idx + 1]}")

# ---------- 8. 字数 / 体量 ----------
chars = sum(len(n.get("x", "")) for a in acts for n in a["nodes"])
dialogue = sum(1 for a in acts for n in a["nodes"] if n.get("t") == "d")

# ---------- 输出 ----------
print("=" * 60)
print("文件:", P)
print("json.load:", "PASS" if loaded else "FAIL")
print("UTF-8 BOM:", "无（PASS）" if not bom else "有（FAIL）")
print("顶层键:", list(d.keys()))
print("标题:", d.get("title"), "/", d.get("subtitle"))
print("幕数:", len(acts))
for a in acts:
    print(f"  {a['id']:<16} bg={a['bg']:<16} bgm={a['bgm']:<7} nodes={counts[a['id']]}")
print("总节点数:", total, "-> 目标 200~230:", "PASS" if 200 <= total <= 230 else "FAIL(超范围)")
print("正文字数:", chars, "| 台词条数:", dialogue)
print("act 节点数:", len([1 for a in acts for n in a["nodes"] if n.get("t") == "act"]),
      "| 姿态分布:", act_count, "| 每个键均出现:", "PASS" if all(v >= 4 for v in act_count.values()) else "FAIL")
print("codex:", len([1 for a in acts for n in a["nodes"] if n.get("t") == "codex"]),
      "| 首次登场距离:", codex_map)
print("ent:", len([1 for a in acts for n in a["nodes"] if n.get("t") == "ent"]),
      "| exit:", len([1 for a in acts for n in a["nodes"] if n.get("t") == "exit"]),
      "| goto:", len(goto_nodes))
print("shake/flash 次数:",
      len([1 for a in acts for n in a["nodes"] if n.get("t") == "shake"]), "/",
      len([1 for a in acts for n in a["nodes"] if n.get("t") == "flash"]))
print("在场人数各幕结论:")
for aid, issues in stage_report:
    print(f"  {aid}: {'OK' if not issues else issues}")
print("敏感词表（共 %d 个），命中 %d 个:" % (len(SENSITIVE), len(hits)))
print("  检查词:", "、".join(SENSITIVE))
for w, c, ctx in hits:
    print(f"  命中: {w} ×{c} @ {ctx}")
print("警告:", len(warns))
for w in warns:
    print("  -", w)
print("错误:", len(errs))
for e in errs:
    print("  !", e)
print("=" * 60)
print("结论:", "全部通过" if not errs else f"{len(errs)} 项未通过")
