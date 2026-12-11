# -*- coding: utf-8 -*-
"""按 (act_id, 高索引) 顺序合并同源节点，把总节点数压进 200~230。"""
import json, io, sys

sys.stdout = io.TextIOWrapper(sys.stdout.buffer, encoding="utf-8", errors="replace")
P = r"D:/DeepSeek Work/phoenix/data/packs/fantasy/story/ch01.json"
d = json.load(open(P, encoding="utf-8"))

# act_id -> [(index_a, index_b, 合并后文本 or None)]
# 规则：b 节点被删除，其内容并入 a；文本已经在下面写死，逐条人工核对过语气。
MERGES = {
    "act_01_storm": [
        (7, 8, "规矩我认。人是我拽的，账算我的。但这条命，你们得自己过来拿。"),
        (5, 6, "没人答话。雨太大，或者他们根本不想答。三年前，你把一个人从那边拽了回来。"
                "禁术，全龙组只有那一页。你用了，因为他替你挡过一刀。回来的不是人：会走路，会吃饭，"
                "看见你会笑，就是不喊你的名字。你花了三年才承认，你拽回来的是一副空壳。"),
    ],
    "act_02_wake": [
        (20, 21, "你眼睛换了。以前的西门宇眼里只有他自己，你现在看人，像在看一个麻烦。"
                 "还有，那晚的事，城里传遍了。你打算怎么办。"),
        (7, 8, "解释没来。来的是记忆，不是你的，像一盆水从头顶浇下来：西门宇，狂龙帝国西门家的小儿子。"
               "父亲是公爵，母亲早死，两个哥哥嫌他丢人。还有三个词砸得最重：魔力。苍澜大陆。剑与魔法。"),
        (5, 6, "这谁啊。……镜子里那位，麻烦解释一下。"),
    ],
    "act_03_arrest": [
        (33, 34, "她恨你，恨得很有规矩。走吧。锁我亲自上。"),
        (5, 6, "西门宇。我奉命押你入殿。你可以跑。跑的话，我先砍腿，再问话。"),
    ],
    "act_04_prison": [
        (7, 8, "七天前，苍澜大陆北边落了一道雷。那道雷，不在天上的账本里。你身上的雷，不是这个世界的。"),
    ],
    "act_05_escape": [
        (11, 12, "他身后站起来五个人。看得出来不是练家子，但打过很多架。你抬手，精神力铺出去，"
                 "不是压，是拖——把他们的反应拖慢半拍。五个人同时顿住，像隔着水看人，有一个人连刀都举不稳。"
                 "你脚下走的是八卦步，这个世界的石板路，踩起来和青石板没什么两样。"),
    ],
    "act_07_class": [
        (43, 44, "古武是钥匙。这个世界的魔法，是锁。锁装在每扇门上，钥匙一直在我兜里。"),
        (30, 31, "……我不签。不是不签。是我不能替一个我不认的人签。"),
        (20, 21, "……你看出来了。你是？"),
        (3, 4, "今天讲魔力。在座各位，先把书合上。魔力不是力气。它是你向世界借的东西。"
              "借，要还。还得记住你借了什么。"),
    ],
    "act_08_night": [
        (26, 27, "你再抬头，书架中间已经没有她了。书页上多了一行字，不是印的，是写的，墨还是湿的："
                 "「账未清。三个月。」你把灯举高。整座图书馆静得像一口井。"),
    ],
}

by_id = {a["id"]: a for a in d["acts"]}
for aid, pairs in MERGES.items():
    ns = by_id[aid]["nodes"]
    for ia, ib, txt in pairs:
        a, b = ns[ia], ns[ib]
        assert b["t"] in ("n", "d"), (aid, ia, ib, b["t"])
        assert a["t"] == b["t"], (aid, ia, ib, a["t"], b["t"])
        if a["t"] == "d":
            assert a["who"] == b["who"], (aid, ia, ib)
        a["x"] = txt
        del ns[ib]

# 去掉 act_07 开头的 bell（与 act_06 的 bell 重复，且此处 ent 直接入场更干脆）
a7 = by_id["act_07_class"]["nodes"]
if a7[0]["t"] == "sfx" and a7[0]["id"] == "bell":
    del a7[0]

io.open(P, "w", encoding="utf-8", newline="\n").write(
    json.dumps(d, ensure_ascii=False, indent=1) + "\n"
)

total = sum(len(a["nodes"]) for a in d["acts"])
print("写入完成。总节点数:", total)
for a in d["acts"]:
    print(f"  {a['id']}: {len(a['nodes'])}")
