# 《凤凰·逸剑风云决》 — 制作约定（契约文件）

> 本文件是**所有并行工作的唯一事实来源**。改动必须同步到这里。

## 0. 一句话定位

参考《凤凰》(Phoenixes) 的 **国风 SLG 叙事形态**，剧本借用《逸剑风云决》，
**核心玩法 = 只用对话推进**：没有「选 A 还是选 B」的剧情分支，
玩家推进剧情的方式是**搭话、追问、表态、出手** —— 姿态改变好感与道心，
但主线永远往前走，不会走丢。

## 1. 技术栈

| 项 | 值 |
|---|---|
| 引擎 | Godot 4.7.2 stable（`D:/Godot/Godot_v4.7.2-stable_win64_console.exe`） |
| 工程根 | `D:/DeepSeek Work/phoenix` |
| 主场景 | `res://scenes/Boot.tscn` |
| 设计分辨率 | **不写死** —— 由 `scripts/core/golden_geometry.gd` 按屏幕算（见 §2） |
| 2D 拉伸 | `canvas_items` + `expand`（UI 等比，HUD 不漂） |
| 逻辑语言 | GDScript（无 C++ 扩展，保证开箱即跑） |

## 2. 窗口几何（唯一来源：`GoldenUI`）

```
width  = round(屏幕宽 × 0.82)
height = round((屏幕高 − 任务栏) × 0.87)
x = (屏幕宽 − width) / 2
y = (可用高 − height) / 2
```

游戏 16:9 定比 → 在黄金框内**等比收缩**（shrink），窗口缩到框内居中。
窗口化基准：**2519×1417 @ +277+204**（本机 3072×1920 / 任务栏 96）。
全屏时用显示器原生分辨率，**不套** 0.82/0.87。

`0.82` 与 `0.87` 只允许出现在 `golden_geometry.gd` 一个文件里。

## 3. 美术规格

| 类别 | 尺寸 | 格式 | 说明 |
|---|---|---|---|
| 立绘 portrait | **640×800** | PNG，RGBA，底部对齐 | 半身，肩部以下自然出画；软羽化边缘 |
| 背景 bg | **1600×900** | PNG，RGB | 16:9，画面下方 1/3 留出对话框空间 |
| UI 九宫格 | 见 §3.1 | PNG，RGBA | 全部 9-patch |
| 图标 | 64×64 | PNG，RGBA | 好感/道心/物品 |

### 3.1 UI 资源命名与切片（全部由 `tools/gen_ui.py` 生成）

| 文件 | 尺寸 | patch_margin |
|---|---|---|
| `ui/panel.png` | 256×256 | 28 |
| `ui/panel_soft.png` | 256×256 | 28 |
| `ui/dialog_box.png` | 512×256 | 48 |
| `ui/btn_n.png` | 192×64 | 18 |
| `ui/btn_h.png` | 192×64 | 18 |
| `ui/bar_bg.png` | 256×20 | 9 |
| `ui/bar_fill.png` | 256×20 | 9 |
| `ui/vignette.png` | 512×288 | — |
| `ui/logo.png` | 512×512 | — |

### 3.2 画风锁

**统一为「厚涂感 + 干净线稿」的国风半写实立绘**（与已有 640×800 素材一致）：
- 人物：面部结构清晰、眼睛有明显高光与下眼线、发丝分组不碎
- 光：单主光偏左上，柔和轮廓光
- 色：低饱和青灰打底，朱红/青碧/金 作点缀
- 禁：Q 版、厚黑边、像素风、3D 渲染塑料感

## 4. 数据契约

### 4.1 剧本 `data/story/ch01.json`

```jsonc
{
  "id": "ch01",
  "title": "第一章 · 梧桐村",
  "acts": [
    {
      "id": "act_01_wake",
      "title": "破庙·雨夜",
      "bg": "shrine_night",
      "bgm": "rain",
      "nodes": [
        // 旁白（无 speaker）
        {"t": "n", "x": "雨声。一下，一下，砸在青石板上。"},
        // 对白（speaker 是角色 id）
        {"t": "d", "who": "yuwen_yi", "x": "……这里是？"},
        // 立绘：side ∈ L|R|C，fx ∈ fade|slide|none
        {"t": "ent", "who": "ahe", "side": "L", "fx": "slide"},
        {"t": "exit", "who": "ahe"},
        // 姿态（唯一互动）：三个都会继续，只改好感/道心 + 各自的回应
        {"t": "act", "opts": [
          {"key": "ask",   "label": "追问", "x": "到底发生了什么？", "aff": {"ahe": +2}, "dao": {"xia": +1}},
          {"key": "listen","label": "倾听", "x": "……你慢慢说。",   "aff": {"ahe": +4}, "dao": {"ren": +1}},
          {"key": "strike","label": "出手", "x": "（拔剑）",        "aff": {"ahe": -1}, "dao": {"kuang": +2}}
        ]},
        // 好感提示（飘字）
        {"t": "aff", "who": "ahe", "v": 2},
        // 解锁图鉴
        {"t": "codex", "who": "ahe"},
        // 场景变化
        {"t": "bg", "id": "village_day", "fx": "fade"},
        // 播放音效
        {"t": "sfx", "id": "door"},
        // 章节推进 / 结束
        {"t": "goto", "act": "act_02"},
        {"t": "end", "x": "第一章 · 完"}
      ]
    }
  ]
}
```

**节点类型全表**：`n` 旁白 / `d` 对白 / `ent` 登场 / `exit` 退场 / `act` 姿态 / `aff` 好感 /
`codex` 图鉴 / `bg` 背景 / `sfx` 音效 / `bgm` 音乐 / `shake` 震屏 / `flash` 闪白 /
`wait` 停顿 / `goto` 跳幕 / `end` 章末。

> **没有 `choice`（分支）节点。** 剧情永不因玩家选择而分叉。

### 4.2 角色 `data/characters.json`

```jsonc
{
  "yuwen_yi": {
    "name": "宇文逸", "title": "关外少年",
    "portrait": "yuwen_yi", "color": "#E8DCC8",
    "faction": "未入门", "age": "十七",
    "codex": "辽城走镖少年。首次走镖便被天龙帮伏击……",
    "affinity": false            // 主角不进好感表
  }
}
```

### 4.3 章节表 `data/chapters.json`

```jsonc
[{"id": "ch01", "title": "第一章 · 梧桐村", "subtitle": "雨夜醒来",
  "file": "res://data/story/ch01.json", "shows": ["雨夜", "破庙"]}]
```

## 5. 系统

### 5.1 好感 / 道心

| 值 | 范围 | 来源 | 作用 |
|---|---|---|---|
| 好感 affinity | 0..100 每角色 | `act` 姿态匹配度 | 解锁专属对话、章节末结算 |
| 道心 dao | 侠 xia / 忍 ren / 狂 kuang 各 0..100 | `act` | 决定结局称号与最终战演出 |

**姿态 → 好感** 规则（写在 `scripts/core/game_state.gd`）：
- 三个姿态里**只有一个**是该角色当下想要的（由剧本 `act` 节点给出 `aff`）
- 好感变化 = 该角色 `aff` 值；道心按 `dao` 累加
- `aff` 缺失时按 0 处理并打警告（防止剧本写漏）

### 5.2 存档

`user://save_<slot>.json`，字段：
```jsonc
{"ver": 1, "chapter": "ch01", "act": "act_02", "node": 17,
 "affinity": {"ahe": 4}, "dao": {"xia": 1, "ren": 0, "kuang": 0},
 "codex": ["ahe"], "ts": 1765000000, "playtime": 812}
```

### 5.3 设置

`user://settings.cfg` — `lang`(zh/en) / `window_mode`(窗口/全屏) / `volume`(0..1) / `mute`。

## 6. 主菜单（严格照 `game-menu-design`）

- **无卡片框**，内容整体居中
- 第一行：`logo` + 游戏名（logo 缺失则自动降级为纯文字，结构不变）
- 菜单项：开始游戏 / 继续行程 / 人物图鉴 / 设置 / 退出江湖
- 悬浮：`scale 1.08` + 变强调色，**不改 font_size**
- 返回也是内容流中的一项
- 居中用 `get_combined_minimum_size()`，不是期望宽度
- 设置页三行等宽：语言 / 窗口模式 / 音量（喇叭可点静音，滑块数字实时联动，**静音不重建**）

## 7. 目录

```
phoenix/
  project.godot
  scenes/        Boot.tscn  Title.tscn  Game.tscn
  scripts/core/  golden_geometry.gd  g.gd  story.gd  save_sys.gd  audio.gd  i18n.gd
  scripts/ui/    title_menu.gd  settings_panel.gd  dialogue_box.gd  hud.gd  codex.gd
  scripts/scene/ game.gd  bg_layer.gd  cast_layer.gd
  data/          characters.json  chapters.json  story/*.json  i18n.json
  assets/        portrait/ bg/ ui/ fonts/
  tools/         gen_ui.py  gen_bg.py  grade.py  portrait_pipeline.py  gen_portraits.py
  docs/          CONTRACT.md  DESIGN.md  ART.md
```
