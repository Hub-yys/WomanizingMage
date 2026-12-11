# -*- coding: utf-8 -*-
"""一把出全套资源 —— 入口脚本。

顺序很重要：
  1. UI（程序化，无依赖，先出）
  2. AI 立绘（网络，慢，可能失败 → 已存在就跳过）
  3. 立绘后处理（渐隐到深色 + 裁半身）
  4. 已有 HD 立绘（本地素材，走 --keep-alpha）
  5. 调色统一（grade）
  6. 剧本修补 + 校验
  7. Godot 资产导入

用法：
    python build_assets.py                # 全跑
    python build_assets.py --skip ai      # 跳过网络生成（离线可用）
    python build_assets.py --only grade   # 只重跑某一步
"""
import argparse
import os
import subprocess
import sys

ROOT = os.path.dirname(os.path.abspath(__file__))
PROJ = os.path.dirname(ROOT)
PY = sys.executable
GODOT = r"D:\Godot\Godot_v4.7.2-stable_win64_console.exe"

# 已有 HD 立绘（640x800，自带 alpha）→ 目标文件名
LEGACY = {
    "shenqingya_hd": "yuwen_yi",
    "liubo_hd": "liu_bo",
    "ahe_hd": "a_he",
    "laotie_hd": "lao_tie",
    "yaopo_hd": "yao_po",
    "xiaoer_hd": "xiao_er",
    "sunsao_hd": "sun_sao",
    "duyanbao_hd": "du_yan_bao",
    "enemy_shanzei_louluo_hd": "shan_zei",
}
LEGACY_DIR = r"D:\GitHub Project\WuxiaQDemo\godot\assets\portrait"


def run(cmd, label):
    print("\n=== %s ===" % label)
    r = subprocess.run(cmd, cwd=PROJ)
    if r.returncode != 0:
        print("  !! %s exited %d" % (label, r.returncode))
    return r.returncode


def step_ui():
    run([PY, "tools/gen_ui.py"], "UI 资源")


def step_ai_bg():
    run([PY, "tools/gen_art.py", "--what", "bg"], "AI 背景（缺失才生成）")


def step_ai_portrait():
    run([PY, "tools/gen_art.py", "--what", "portrait"], "AI 立绘（缺失才生成）")


def step_portraits():
    """AI 原图 → 640x800 RGBA 立绘；然后裁半身。"""
    raw = os.path.join(PROJ, "assets", "_raw")
    dst = os.path.join(PROJ, "assets", "portrait")
    os.makedirs(dst, exist_ok=True)
    if os.path.isdir(raw):
        run([PY, "tools/portrait_pipeline.py", "--batch", raw, dst,
             "--anchor", "0.36"], "AI 立绘后处理")


def step_legacy():
    """旧的 HD 立绘搬进来（自带 alpha，只缩尺寸）。"""
    dst = os.path.join(PROJ, "assets", "portrait")
    if not os.path.isdir(LEGACY_DIR):
        print("\n=== 旧 HD 立绘 ===\n  目录不存在，跳过：%s" % LEGACY_DIR)
        return
    os.makedirs(dst, exist_ok=True)
    for src_name, dst_name in LEGACY.items():
        src = os.path.join(LEGACY_DIR, src_name + ".png")
        out = os.path.join(dst, dst_name + ".png")
        if not os.path.exists(src):
            print("  [miss] %s" % src_name)
            continue
        if os.path.exists(out):
            print("  [skip] %s" % dst_name)
            continue
        run([PY, "tools/portrait_pipeline.py", "--keep-alpha",
             "--in", src, "--out", out], "旧立绘 %s" % dst_name)


def step_halfbody():
    """所有立绘裁到半身（AI 那批已经有柔边，这条对它们是幂等的）。"""
    run([PY, "tools/crop_halfbody.py", "--keep", "0.80"], "裁半身")


def step_grade():
    run([PY, "tools/grade.py", "--batch",
         os.path.join(PROJ, "assets", "portrait"),
         os.path.join(PROJ, "assets", "portrait")], "立绘调色统一")


def step_story():
    run([PY, "tools/patch_story.py"], "剧本修补 + 校验")


def step_import():
    if not os.path.exists(GODOT):
        print("\n=== Godot 导入 ===\n  找不到引擎，跳过")
        return
    run([GODOT, "--headless", "--path", PROJ, "--import"], "Godot 资产导入")


STEPS = {
    "ui": step_ui,
    "ai_bg": step_ai_bg,
    "ai_pt": step_ai_portrait,
    "portraits": step_portraits,
    "legacy": step_legacy,
    "halfbody": step_halfbody,
    "grade": step_grade,
    "story": step_story,
    "import": step_import,
}
ORDER = ["ui", "legacy", "ai_bg", "ai_pt", "portraits", "halfbody", "grade",
         "story", "import"]


def main():
    ap = argparse.ArgumentParser()
    ap.add_argument("--only", nargs="*", default=None)
    ap.add_argument("--skip", nargs="*", default=None)
    a = ap.parse_args()

    names = a.only if a.only else ORDER
    skip = set(a.skip or [])
    for n in names:
        if n in skip:
            continue
        fn = STEPS.get(n)
        if fn is None:
            print("unknown step: %s" % n)
            continue
        fn()

    print("\n=== 完成 ===")
    bg = os.path.join(PROJ, "assets", "bg")
    pt = os.path.join(PROJ, "assets", "portrait")
    nb = len([f for f in os.listdir(bg) if f.endswith(".png")]) if os.path.isdir(bg) else 0
    np_ = len([f for f in os.listdir(pt) if f.endswith(".png") and not f.startswith("_")]) if os.path.isdir(pt) else 0
    print("背景 %d 张 / 立绘 %d 张" % (nb, np_))


if __name__ == "__main__":
    main()
