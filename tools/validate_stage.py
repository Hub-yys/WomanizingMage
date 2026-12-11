# -*- coding: utf-8 -*-
import json
P = r"D:/DeepSeek Work/phoenix/data/story/ch01.json"
d = json.load(open(P, encoding="utf-8"))

for a in d["acts"]:
    stage = []   # list of (who, side)
    issues = []
    for i, n in enumerate(a["nodes"]):
        t = n.get("t")
        if t == "ent":
            w, s = n["who"], n["side"]
            if any(x[0] == w for x in stage):
                issues.append(f"[{i}] double-ent {w}")
            stage.append((w, s))
            if len(stage) > 2:
                issues.append(f"[{i}] stage>2 after ent {w}: {[x[0] for x in stage]}")
            sides = [x[1] for x in stage]
            if len(set(sides)) != len(sides):
                issues.append(f"[{i}] same side collision {stage}")
        elif t == "exit":
            w = n["who"]
            if not any(x[0] == w for x in stage):
                issues.append(f"[{i}] exit of absent {w}")
            stage = [x for x in stage if x[0] != w]
        elif t == "d":
            who = n["who"]
            if who != "yuwen_yi" and not any(x[0] == who for x in stage):
                issues.append(f"[{i}] speaks offstage {who}")
    if stage:
        issues.append(f"left on stage: {[x[0] for x in stage]}")
    print(a["id"], "->", "OK" if not issues else issues)
