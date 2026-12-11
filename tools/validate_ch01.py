# -*- coding: utf-8 -*-
import json, sys, io

P = r"D:/DeepSeek Work/phoenix/data/story/ch01.json"
WHO = {"yuwen_yi","jiang_yinfeng","jiang_xiaotong","yao_ji","mo_wen","ouyang_xue",
       "qingxu","liu_bo","a_he","lao_tie","yao_po","xiao_er","sun_sao","du_yan_bao","shan_zei"}
BG = {"shrine_night","village_day","village_dusk","forest_autumn","inn_interior",
      "liubo_home","smithy","herb_hut","mountain_path","mountain_night","title_valley","chapter_end"}
SFX = {"door","rain","sword","hit","footstep","wind","bell","flame","heartbeat"}
BGM = {"main","quiet","tense","battle","sorrow","none"}
T = {"n","d","ent","exit","act","aff","codex","bg","sfx","bgm","shake","flash","wait","goto","end"}

d = json.load(open(P, encoding="utf-8"))
errs = []
total = 0
counts = {}
acts = d["acts"]
assert len(acts) == 8, len(acts)

for a in acts:
    ns = a["nodes"]
    counts[a["id"]] = len(ns)
    total += len(ns)
    if a["bg"] not in BG: errs.append(f"{a['id']} act.bg {a['bg']}")
    if a["bgm"] not in BGM: errs.append(f"{a['id']} act.bgm {a['bgm']}")
    for i, n in enumerate(ns):
        t = n.get("t")
        if t not in T: errs.append(f"{a['id']}[{i}] bad type {t}")
        if t in ("d","ent","exit","aff","codex"):
            w = n.get("who")
            if w not in WHO: errs.append(f"{a['id']}[{i}] bad who {w}")
        if t == "bg" and n.get("id") not in BG: errs.append(f"{a['id']}[{i}] bad bg {n.get('id')}")
        if t == "sfx" and n.get("id") not in SFX: errs.append(f"{a['id']}[{i}] bad sfx {n.get('id')}")
        if t == "bgm" and n.get("id") not in BGM: errs.append(f"{a['id']}[{i}] bad bgm {n.get('id')}")
        if t == "ent":
            if n.get("side") not in ("L","R"): errs.append(f"{a['id']}[{i}] bad side")
            if n.get("who") == "yuwen_yi": errs.append(f"{a['id']}[{i}] yuwen_yi must not ent")
        if t == "act":
            opts = n.get("opts", [])
            if len(opts) != 3: errs.append(f"{a['id']}[{i}] act opts != 3")
            if [o.get("key") for o in opts] != ["ask","listen","strike"]:
                errs.append(f"{a['id']}[{i}] act keys {[o.get('key') for o in opts]}")
            for o in opts:
                for k in o.get("aff", {}):
                    if k not in WHO: errs.append(f"{a['id']}[{i}] opt aff bad who {k}")
                for k in o.get("dao", {}):
                    if k not in ("xia","ren","kuang"): errs.append(f"{a['id']}[{i}] bad dao {k}")
            # response check: next 1-3 nodes must contain at least one d from affected char
            afft = [k for o in opts for k in o.get("aff", {})]
            nxt = ns[i+1:i+5]
            resp = [m for m in nxt if m.get("t")=="d" and m.get("who") in afft]
            if not resp: errs.append(f"{a['id']}[{i}] act no differentiated response after")
            # aff node must follow (allow up to 2 nodes after)
            if not any(m.get("t")=="aff" for m in ns[i+1:i+3]):
                errs.append(f"{a['id']}[{i}] no aff node right after act")

# split-line response: count how many distinct reply lines per act exist (must not be identical)
# verify aff after act matches opt aff values
for a in acts:
    ns = a["nodes"]
    for i, n in enumerate(ns):
        if n.get("t") == "act":
            vals = {o["aff"] and list(o["aff"].values())[0] for o in n["opts"]}
            affnode = next((m for m in ns[i+1:i+3] if m.get("t")=="aff"), None)
            if affnode and list(vals)[0] != affnode.get("v"):
                errs.append(f"{a['id']}[{i}] aff mismatch")

# codex presence: each who that speaks has a codex somewhere in file
cod = {n["who"] for a in acts for n in a["nodes"] if n.get("t")=="codex"}
spoken = {n["who"] for a in acts for n in a["nodes"] if n.get("t")=="d"} - {"yuwen_yi"}
missing = spoken - cod
if missing: errs.append(f"no codex for: {missing}")
# codex must not be for yuwen_yi
if "yuwen_yi" in cod: errs.append("codex for yuwen_yi")

print("json.load: OK")
print("acts:", len(acts))
for k, v in counts.items(): print(f"  {k}: {v}")
print("total nodes:", total)
nb = 160
print("nodes range 180-220:", "PASS" if 180 <= total <= 220 else "FAIL")
print("errors:", len(errs))
for e in errs[:40]: print("  -", e)
print("codex count:", len([1 for a in acts for n in a["nodes"] if n.get("t")=="codex"]))
print("act nodes:", sum(1 for a in acts for n in a["nodes"] if n.get("t")=="act"))
print("bom check:", open(P,"rb").read(3) != b"\xef\xbb\xbf")
