# 《风流大法师》— 异世界国风 SLG Demo

> 国风玄幻 SLG 的可玩 Demo，改编自网络小说《异世之风流大法师》的**世界观与开篇**。
> **核心玩法：只用对话推进剧情，没有选择题。**
> 玩家唯一的互动是「空格继续」和关键时刻的**姿态三选一**（追问 / 倾听 / 出手）。
>
> **已去掉原作中的色情内容。** 主角穿越醒来时，原主犯下的事已经发生；
> 龙一不继承这笔原罪，他要做的是**还账**。全篇只写责任、愧疚、愤怒与重建信任。

---

## 立刻能玩

```bat
run_demo.bat
```

或用 Godot 打开本目录：

```bat
"D:\Godot\Godot_v4.7.2-stable_win64.exe" --path "D:\GitHub Project\WomanizingMage"
```

| 键 | 作用 |
|---|---|
| `空格` / 鼠标左键 | 推进对话（打字中按住 = 立即整句） |
| `A` | 自动播放 |
| `L` | 回顾已读台词 |
| `F5` | 存档 |
| `Esc` | 菜单 |

### 在 IDE 里跑（推荐）

工程自带 `.idea/runConfigurations/_game.xml`，用 JetBrains IDE 打开本目录后，
右上角运行配置下拉里直接有这 9 项：

| 配置 | 作用 |
|---|---|
| **▶ 运行游戏** | 默认项：带窗口启动游戏 |
| ▶ 运行游戏（控制台） | 同上，但 `print` / 报错会打到 IDE 面板 |
| ⚙ 打开编辑器 | 启动 Godot 编辑器 |
| **⟳ 导入资源** | **首次打开项目必须先跑这个** |
| ✓ 验收 WalkTest (67) | 主流程 67 条断言 |
| ✓ 验收 CodexShot (19) | 图鉴 19 条断言 |
| ⌘ 检查脚本 | 只查语法，20 个 .gd 全过 |
| ⇩ 导入立绘 (Qoder) | 把 Qoder 出的图转成游戏立绘 |
| ⇩ 重生成 UI + 图标 | 重新生成九宫格与道具图标 |

> ⚠️ **首次打开项目，或者别人刚 clone 下来，必须先跑「⟳ 导入资源」。**
> 不做这一步，`.godot/` 里没有全局类缓存，所有 `class_name` 都会报
> `Could not find type "BgLayer"` 之类的假错误 —— 不是代码坏了。

---

## 第一章 · 苍澜学院

**8 幕 / 237 个剧情节点 / 约 40~50 分钟**

| 幕 | 标题 | 内容 | 姿态 |
|---|---|---|---|
| 01 | 雷击 | 龙组十三人围杀，触犯禁忌，巨雷劈下 | — |
| 02 | 醒来 | 顶着一张陌生的脸醒来，认识这个世界 | **①** |
| 03 | 入狱 | 加雷斯押解，公主龙灵儿当面质问 | **②** |
| 04 | 牢里 | 幽冥圣女冷幽幽深夜探监 | **③** |
| 05 | 越狱 | 精神力 + 古武 + 本世界魔法 | — |
| 06 | 圣魔学院 | 奥丁大法师收他入学 | — |
| 07 | 第一堂课 | 水若颜的理论课；风铃、南宫香芸登场 | **④** |
| 08 | 图书馆之夜 | 小依现身，说出「你活不过三个月」 | — |

---

## 玩法

**没有分支剧情。** 剧情永远往前走，玩家只需要做两件事：

1. **让文字走下去**（空格 / 单击 / 自动）
2. **在「姿态时刻」表个态**：追问 / 倾听 / 出手

三个姿态都把剧情推下去，但**回应完全不同**，并累积成三条道心（侠 / 忍 / 狂）与人物好感。

> 例：江吟风认出断水剑时
> - 追问 →「你问得对。可有些事，问了也还是那句话——欠下的，得我自己还。」
> - 倾听 →「……你肯听。这年头，肯听的人比肯拔剑的少。」
> - 出手 →「手别抖。剑不是这么握的——从掌根发力，别用腕。」

---

## 系统

| 系统 | 说明 |
|---|---|
| **好感** | 每角色 0..100，只由姿态与 `aff` 节点累积 |
| **道心** | 侠 / 忍 / 狂三条轴，决定结算页高亮与后续称号 |
| **图鉴** | **三类**：角色 12 / 道具 8 / 场景 16，未解锁显示剪影，鼠标悬停卡片图片区弹浮层 |
| **存档** | 单槽，续到上次那一句 |
| **设置** | 语言（简中/English）· 窗口模式（窗口/全屏）· 音量（含静音） |

---

## 剧本包机制

工程里同时保留两套内容，**切换只改一个值**（`scripts/core/g.gd` 的 `PACK_DEFAULT`）：

| 包 | 题材 | 内容 | 美术 |
|---|---|---|---|
| `fantasy`（默认） | 异世界国风玄幻 | 第一章 · 苍澜学院，237 节点 | 12 立绘 / 15 背景 / 8 道具图标 |
| `wuxia` | 国风武侠 | 第一章 · 梧桐村，220 节点 | 15 立绘 / 12 背景 |

目录约定：

```
assets/<pack>/portrait/          立绘 760x1140 RGBA
assets/<pack>/bg/                背景 1600x900
assets/<pack>/items/             道具图标 256x256
data/packs/<pack>/meta.json      标题 / 副标题 / logo 字
data/packs/<pack>/characters.json
data/packs/<pack>/items.json
data/packs/<pack>/places.json
data/packs/<pack>/chapters.json
data/packs/<pack>/story/ch01.json
```

引擎和 UI 完全不知道现在是哪个包——标题、logo、立绘、背景、剧本全由包提供。

---

## 技术

**Godot 4.7.2** / 纯 GDScript / 数据驱动

### 窗口尺寸不写死

启动时按屏幕算（`scripts/core/golden_geometry.gd` 是唯一允许出现 0.82/0.87 的地方）：

```
width  = round(屏幕宽 × 0.82)
height = round((屏幕高 − 任务栏) × 0.87)
```

16:9 在黄金框内等比收缩，漂移 < 1px。全屏用原生分辨率，不套 0.82/0.87。

本机 3072×1920 / 任务栏 96 → 窗口 2519×1417 @ +277+204。

### 层级

```
Game
 ├ BgLayer      背景（交叉淡入 + 震屏 + 闪白）
 ├ CastLayer    立绘（L/R 两人，说话者亮、其余压暗）
 ├ DialogueBox  对话框（打字机 + 名字牌 + 姿态层）
 ├ Hud          顶部章节条 + 功能键 + 道心/好感
 └ CodexPanel / ReviewPanel / ChapterEnd / PauseMenu   覆盖层
```

引擎（`Story`）只发 signal，不碰任何 UI 节点。

---

## 美术处理

### 立绘不做硬抠图

试过四条路：

| 方案 | 结果 |
|---|---|
| 矩形软遮罩 | 灰底在画面里是个方盒子 |
| 二次曲面拟合背景 + 抠图 | AI 的底是暗角光斑不是渐变，拟合失败 |
| 绿幕 / 品红幕 | 模型会把背景色染进衣服（绿幕出绿袍，品红幕出粉袍） |
| **椭圆暗角出画** ✅ | 成立 |

最终做法：**椭圆遮罩出画 + fade-to-black**。alpha 淡到 0 的同时 RGB 压向游戏底色，
深色背景上那圈读起来是暗角/景深，不是白边。

### 画风统一靠调色

不降色数（32 色量化会把山峦压成色块），而是：
白平衡 → 亮度百分位归一 → S 曲线 → 饱和度 +6% → 冷暗部。

### 字体

**仓库不分发商业字体。** `G._load_font()` 先找 `assets/fonts/`，
找不到就回落到系统已装字体（Noto Serif SC / 思源宋体 / 宋体 / 微软雅黑）。
想用自带字体，把 ttf 丢进 `assets/fonts/` 即可自动生效。

---

## 验收

```bat
"D:\Godot\Godot_v4.7.2-stable_win64_console.exe" --path . tests/WalkTest.tscn -- --shots res://out_shots
"D:\Godot\Godot_v4.7.2-stable_win64_console.exe" --path . tests/CodexShot.tscn
```

- **WalkTest：67 条断言** — 窗口几何基准算例、菜单居中 ≤2px、无卡片框、悬浮只 scale 不改字号、
  滑块数字联动、静音不重建控件、切语言整页刷新、对话框居中、每处姿态恰好 3 选项、
  姿态涨好感与道心、走到 end 节点、存档往返一致
- **CodexShot：11 条断言** — 三个 Tab 存在、切 Tab 不跳、未解锁遮挡、悬停浮层弹出与收起、
  进度数字与数据源一致

---

## 目录

```
WomanizingMage/
  project.godot
  run_demo.bat
  scenes/                 Boot / Title / Game
  scripts/core/           golden_geometry  g  game_state  story  save_sys  audio  i18n
  scripts/ui/             boot  title_menu  settings_panel  backdrop  dialogue_box
                          cast_layer  bg_layer  hud  review_panel  codex_panel
                          chapter_end  pause_menu
  scripts/scene/          game
  data/packs/fantasy/     meta  characters  items  places  chapters  story/ch01
  data/packs/wuxia/       （同上结构）
  assets/fantasy/         portrait/ bg/ items/
  assets/wuxia/           portrait/ bg/
  assets/ui/              程序化生成的九宫格
  tools/                  gen_ui  gen_art  gen_fantasy  gen_fullbody  gen_fullbody2
                          gen_items  fullbody_pipeline  grade  matte  patch_story
                          build_assets  check_scripts
  tests/                  walkthrough.gd  codex_shot.gd
  docs/                   DESIGN  CONTRACT  PROMPTS_JIMENG
```

---

## 重建资源

```bat
:: 全量（AI 生成部分需联网，已存在会跳过）
python tools\build_assets.py

:: 道具图标（纯程序化，离线可跑）
python tools\gen_items.py

:: UI 九宫格 + logo（按当前包的 logo_char）
set PHOENIX_PACK=fantasy && python tools\gen_ui.py

:: 立绘后处理（AI 原图 → 游戏用）
python tools\fullbody_pipeline.py --batch assets/_full_raw2 assets/_full_proc2
```

---

## 下一步

1. 国风立绘重制（提示词见 `docs/PROMPTS_JIMENG.md`，已与人物卡 `look` 字段逐字对齐）
2. 第二章：精灵森林（露茜娅立绘与 `forest_elf` 背景已就绪）
3. 语音 / BGM（`Audio` 接口已写好，缺失时静默不报错，丢文件即生效）

---

## 说明

本项目为**同人改编 Demo**，仅供学习交流，不作商业用途。
原作《异世之风流大法师》版权归作者所有。
