# -*- coding: utf-8 -*-
import json
P = r"D:/DeepSeek Work/phoenix/data/story/ch01.json"
d = json.load(open(P, encoding="utf-8"))

print("=== ACT 三姿态 + 差异化回应 ===")
for a in d["acts"]:
    ns = a["nodes"]
    for i, n in enumerate(ns):
        if n.get("t") != "act":
            continue
        who = list(n["opts"][0]["aff"].keys())[0]
        print(f"\n{a['id']} (node #{i}) 受影响角色={who}")
        for o in n["opts"]:
            print(f"  [{o['key']}] {o['label']}  aff={o['aff']}  dao={o['dao']}")
            print(f"      玩家: {o['x']}")
        aff = ns[i+1]
        print(f"  紧跟 aff 节点: who={aff['who']} v={aff['v']}  (与 opts 一致: {aff['v']==list(n['opts'][0]['aff'].values())[0]})")
        replies = [m for m in ns[i+2:i+2+len(n["opts"])] if m.get("t")=="d" and m.get("who")==who]
        print(f"  回应句数={len(replies)}  去重后={len(set(r['x'] for r in replies))}")
        for r in replies:
            print("      ->", r["x"][:46] + ("…" if len(r["x"])>46 else ""))
