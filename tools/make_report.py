# -*- coding: utf-8 -*-
import json, io, collections, os

P = r"D:/DeepSeek Work/phoenix/data/story/ch01.json"
raw = open(P, "rb").read()
d = json.load(open(P, encoding="utf-8"))

WHO = {"yuwen_yi","jiang_yinfeng","jiang_xiaotong","yao_ji","mo_wen","ouyang_xue","qingxu",
       "liu_bo","a_he","lao_tie","yao_po","xiao_er","sun_sao","du_yan_bao","shan_zei"}
BG = {"shrine_night","village_day","village_dusk","forest_autumn","inn_interior","liubo_home",
      "smithy","herb_hut","mountain_path","mountain_night","title_valley","chapter_end"}
SFX = {"door","rain","sword","hit","footstep","wind","bell","flame","heartbeat"}
BGM = {"main","quiet","tense","battle","sorrow","none"}
T = {"n","d","ent","exit","act","aff","codex","bg","sfx","bgm","shake","flash","wait","goto","end"}

out = []
out.append("== 文件 ==")
out.append(P)
out.append(f"字节数={len(raw)}  BOM={raw[:3]==b'\\xef\\xbb\\xbf'}  UTF8解码={bool(raw.decode('utf-8'))}")
out.append("")
out.append("== 各幕节点数 ==")
total = 0
for a in d["acts"]:
    total += len(a["nodes"])
    out.append(f"{a['id']:<14} {a['title']:<8} bg={a['bg']:<15} bgm={a['bgm']:<6} nodes={len(a['nodes'])}")
out.append(f"总计 = {total}  (要求 180~220: {'PASS' if 180<=total<=220 else 'FAIL'})")
out.append("")

types = collections.Counter(n["t"] for a in d["acts"] for n in a["nodes"])
out.append("== 节点类型分布 ==")
for k, v in sorted(types.items(), key=lambda x: -x[1]):
    out.append(f"  {k:<8} {v}")
out.append(f"  choice 节点数 = {types.get('choice', 0)}  (必须为 0)")
out.append("")

errs = []
for a in d["acts"]:
    for i, n in enumerate(a["nodes"]):
        t = n.get("t")
        if t not in T: errs.append(f"{a['id']}[{i}] 非法类型 {t}")
        if t in ("d","ent","exit","aff","codex") and n.get("who") not in WHO:
            errs.append(f"{a['id']}[{i}] 非法 who {n.get('who')}")
        if t == "bg" and n.get("id") not in BG: errs.append(f"{a['id']}[{i}] 非法 bg")
        if t == "sfx" and n.get("id") not in SFX: errs.append(f"{a['id']}[{i}] 非法 sfx")
        if t == "bgm" and n.get("id") not in BGM: errs.append(f"{a['id']}[{i}] 非法 bgm")
        if t == "ent" and n.get("who") == "yuwen_yi": errs.append(f"{a['id']}[{i}] 主角不该有 ent")
out.append("== 白名单校验 ==")
out.append("  所有 who/bg/sfx/bgm 在白名单内: " + ("PASS" if not errs else "FAIL"))
out.append(f"  错误数 = {len(errs)}")
for e in errs: out.append("   - " + e)
out.append("")

out.append("== 三处 act 姿态（无分支） ==")
for a in d["acts"]:
    ns = a["nodes"]
    for i, n in enumerate(ns):
        if n.get("t") != "act": continue
        who = list(n["opts"][0]["aff"].keys())[0]
        affn = ns[i+1]
        replies = [m for m in ns[i+2:i+2+len(n["opts"])] if m.get("t")=="d" and m.get("who")==who]
        out.append(f"{a['id']} 节点#{i}  影响角色={who}")
        out.append(f"  opts 数={len(n['opts'])} keys={[o['key'] for o in n['opts']]}")
        for o, r in zip(n["opts"], replies):
            out.append(f"   [{o['key']}/{o['label']}] aff={o['aff']} dao={o['dao']}")
            out.append(f"      玩家: {o['x']}")
            out.append(f"      回应: {r['x']}")
        out.append(f"  紧跟 aff: who={affn['who']} v={affn['v']}  与 opts 数值一致={affn['v']==list(n['opts'][0]['aff'].values())[0]}")
        out.append(f"  差异化回应: 3 句互不相同 = {len(set(r['x'] for r in replies))==3}")
        out.append("")

out.append("== codex 覆盖 ==")
cod = [n["who"] for a in d["acts"] for n in a["nodes"] if n.get("t")=="codex"]
spoke = sorted({n["who"] for a in d["acts"] for n in a["nodes"] if n.get("t")=="d"} - {"yuwen_yi"})
out.append(f"  codex 总数={len(cod)}: {cod}")
out.append(f"  有台词的角色={len(spoke)}: {spoke}")
out.append(f"  未被 codex 覆盖的说话角色 = {sorted(set(spoke)-set(cod))}")
out.append("")

out.append("== 立绘调度（同时最多 2 人 L/R） ==")
for a in d["acts"]:
    stage, iss = [], []
    for i, n in enumerate(a["nodes"]):
        if n.get("t")=="ent":
            stage.append((n["who"], n["side"]))
            if len(stage) > 2: iss.append(f"#{i} 超过2人 {[x[0] for x in stage]}")
            if len({s for _, s in stage}) != len(stage): iss.append(f"#{i} 同侧冲突 {stage}")
        elif n.get("t")=="exit":
            stage = [x for x in stage if x[0] != n["who"]]
        elif n.get("t")=="d" and n["who"] != "yuwen_yi":
            if not any(x[0]==n["who"] for x in stage): iss.append(f"#{i} 未登场即说话 {n['who']}")
    out.append(f"  {a['id']}: " + ("OK" if not iss else str(iss)))

with io.open(r"D:/DeepSeek Work/phoenix/tools/ch01_report.txt", "w", encoding="utf-8") as f:
    f.write("\n".join(out))
print("report written")
