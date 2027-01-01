extends Node
## 自动化走查 —— 驱动真实场景、截图、断言。
##
## 用法：
##   godot --path . tests/WalkTest.tscn -- --shots res://out_shots
##
## 为什么不用 change_scene_to_file：
##   走查脚本本身要活过场景切换，而 change_scene 会释放 current_scene。
##   所以这里自己当"舞台"：把待测场景 instantiate 成自己的子节点，
##   换场景 = 先 free 旧的再 add 新的。断言全部打在真实节点上，不 mock。

const TITLE := "res://scenes/Title.tscn"
const GAME := "res://scenes/Game.tscn"

var _out_dir := "res://out_shots"
var _pass := 0
var _fail := 0
var _stage: Node
var _scene: Node


func _ready() -> void:
	_stage = Node.new()
	_stage.name = "Stage"
	get_tree().root.add_child.call_deferred(_stage)
	await get_tree().process_frame

	var args := OS.get_cmdline_user_args()
	for i in args.size():
		if args[i] == "--shots" and i + 1 < args.size():
			_out_dir = args[i + 1]
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(_out_dir))

	await run()
	print("\n===== WALKTHROUGH  PASSED %d / FAILED %d =====" % [_pass, _fail])
	get_tree().quit(0 if _fail == 0 else 1)


# --------------------------------------------------------------- harness
func ok(cond: bool, msg: String) -> void:
	if cond:
		_pass += 1
		print("  [OK]   ", msg)
	else:
		_fail += 1
		print("  [FAIL] ", msg)


func near(a: float, b: float, tol: float) -> bool:
	return absf(a - b) <= tol


func frames(n := 2) -> void:
	for i in n:
		await get_tree().process_frame


func shot(name: String) -> void:
	await frames(4)
	var img := get_tree().root.get_texture().get_image()
	if img == null:
		print("  [warn] no image for ", name)
		return
	img.save_png(_out_dir + "/" + name + ".png")
	print("  [shot] ", name, " ", img.get_width(), "x", img.get_height())


func _wait(sec: float) -> void:
	await get_tree().create_timer(sec).timeout


## 载入待测场景（作为 _stage 的子节点），等它 ready 且 _relayout 走完
func _load_scene(path: String) -> Node:
	if _scene != null and is_instance_valid(_scene):
		_stage.remove_child(_scene)
		_scene.queue_free()
		await get_tree().process_frame
	var ps: PackedScene = load(path)
	_scene = ps.instantiate()
	_stage.add_child(_scene)
	for i in 20:
		await get_tree().process_frame
		if _scene.is_node_ready():
			break
	await frames(4)
	return _scene


func _walk(n: Node, out: Array = []) -> Array:
	out.append(n)
	for c in n.get_children():
		_walk(c, out)
	return out


func _find(root: Node, cls: String) -> Node:
	for n in _walk(root):
		if n.get_script() != null:
			var s: Script = n.get_script()
			if s.get_global_name() == cls:
				return n
	return null


# --------------------------------------------------------------- 走查
func _geo_checks() -> void:
	# 规范里的基准算例，逐条对答案
	var cases := [
		# screen, taskbar, expect_w, expect_h
		[Vector2i(1920, 1080), 40, 1574, 905],
		[Vector2i(2560, 1440), 48, 2099, 1211],
		[Vector2i(1366, 768), 40, 1120, 633],
		[Vector2i(3072, 1920), 96, 2519, 1587],
	]
	for c in cases:
		var box: Dictionary = GoldenUI.compute(c[0], c[1])
		var scr := "%dx%d" % [c[0].x, c[0].y]
		ok(int(box["width"]) == int(c[2]) and int(box["height"]) == int(c[3]),
			"golden box %s-%d = %dx%d (want %dx%d)"
			% [scr, c[1], box["width"], box["height"], c[2], c[3]])
		# 居中：左右留白相等，底边不压任务栏
		var sw := float(c[0].x)
		var avail := float(c[0].y - c[1])
		var lx: float = float(box["x"])
		var rx: float = sw - float(box["x"]) - float(box["width"])
		ok(absf(lx - rx) <= 1.0, "  %s horizontally centered (L%.0f/R%.0f)" % [scr, lx, rx])
		ok(float(box["y"]) + float(box["height"]) <= avail,
			"  %s bottom edge above taskbar" % scr)

	# 16:9 收缩：宽高比误差 < 1px
	var b2: Dictionary = GoldenUI.compute(Vector2i(3072, 1920), 96)
	var fit: Dictionary = GoldenUI.fit_aspect(b2, GoldenUI.GAME_ASPECT)
	var w := float(fit["width"])
	var h := float(fit["height"])
	var ar := w / h
	var drift := absf(w - h * GoldenUI.GAME_ASPECT)
	ok(drift < 1.0, "16:9 fit drift %.2f px (<1)" % drift)
	ok(w <= float(b2["width"]) and h <= float(b2["height"]),
		"fit stays inside golden box")
	# 基准：1574x905 → 1574x885
	var b3: Dictionary = GoldenUI.compute(Vector2i(1920, 1080), 40)
	var f3: Dictionary = GoldenUI.fit_aspect(b3, GoldenUI.GAME_ASPECT)
	ok(int(f3["width"]) == 1574 and int(f3["height"]) == 885,
		"1920x1080 reference fit = %dx%d (want 1574x885)"
		% [f3["width"], f3["height"]])


func run() -> void:
	# ---- 0. 窗口几何（纯算式，不依赖屏幕）
	print("\n========== 0. Golden geometry ==========")
	_geo_checks()

	print("\n========== 1. Title ==========")
	var title: Node = await _load_scene(TITLE)
	var vp := Vector2(get_tree().root.size)
	ok(title != null, "title scene loaded (%dx%d)" % [vp.x, vp.y])

	# --- 结构：没有裸 Panel 包住菜单内容
	var bare_panel := false
	for n in _walk(title):
		if n is Panel and not (n is PanelContainer):
			bare_panel = true
	ok(not bare_panel, "no bare Panel wrapping menu content")

	# --- 居中：用实际最小尺寸量像素中心
	var box: VBoxContainer = _find(title, "") as VBoxContainer
	for n in _walk(title):
		if n is VBoxContainer and n.get_child_count() >= 4:
			box = n
			break
	ok(box != null, "content root box found")
	if box != null:
		var c: Vector2 = box.position + box.size * 0.5
		var dx: float = c.x - vp.x * 0.5
		var dy: float = c.y - vp.y * 0.5
		ok(near(dx, 0, 2.0), "content centered horizontally (dx=%+.1f px)" % dx)
		ok(near(dy, 0, 2.0), "content centered vertically (dy=%+.1f px)" % dy)

	# --- 返回在内容流里
	# 注意：图鉴面板里也有一个「返回」，所以必须**只在内容流里**找，不能全场景扫。
	var back: Button = null
	if box != null:
		for n in box.get_children():
			if n is Button and n.text == I18n.t("menu_back"):
				back = n
	ok(back != null, "back button exists in content flow")
	ok(back != null and back.get_parent() == box,
		"back button lives in content flow (not pinned to bottom)")
	if back != null:
		ok(not back.visible, "back hidden on main page")

	# --- logo：有贴图，或已降级隐藏（结构不变）
	var logo: TextureRect = null
	for n in _walk(title):
		if n is TextureRect and n.custom_minimum_size == Vector2(96, 96):
			logo = n
	ok(logo != null, "logo node present in title row")
	if logo != null:
		ok(logo.texture != null or not logo.visible,
			"logo has texture OR is hidden (graceful degradation)")

	await shot("01_title")

	# --- 悬浮放大（scale，不改 font_size）
	var first_btn: Button = null
	for n in box.get_children():
		if n is Button:
			first_btn = n
			break
	ok(first_btn != null, "first menu item found")
	if first_btn != null:
		var fs_before: int = first_btn.get_theme_font_size("font_size")
		first_btn.mouse_entered.emit()
		await _wait(0.40)
		var s_after: float = first_btn.scale.x
		var fs_after: int = first_btn.get_theme_font_size("font_size")
		ok(s_after > 1.01, "hover scales up (x=%.3f)" % s_after)
		ok(fs_after == fs_before, "hover does NOT change font_size (no reflow)")
		await shot("02_hover")
		first_btn.mouse_exited.emit()
		await _wait(0.40)
		ok(first_btn.scale.x < 1.01, "hover resets on exit")

	# --- 设置
	print("\n========== 2. Settings ==========")
	var clicked := false
	for n in _walk(title):
		if n is Button and n.text == I18n.t("menu_settings"):
			n.pressed.emit()
			clicked = true
			break
	ok(clicked, "settings menu item is clickable")
	await frames(14)
	var sp = _find(title, "SettingsPanel")
	ok(sp != null, "settings panel exists")
	if sp != null:
		ok(sp.visible, "settings page shown")
		var p0: Dictionary = sp.probe()

		sp._vol_slider.value = 0.35
		await frames(2)
		ok(String(sp.probe()["vol_text"]) == "35%",
			"slider 0.35 -> label %s" % sp.probe()["vol_text"])

		var inst_before: int = int(sp.probe()["slider_instance"])
		sp._mute_btn.pressed.emit()
		await frames(2)
		var pm: Dictionary = sp.probe()
		ok(near(float(pm["volume"]), 0.0, 0.001), "mute zeroes the slider")
		ok(String(pm["vol_text"]) == "0%", "mute shows 0%")
		ok(int(pm["slider_instance"]) == inst_before,
			"mute does NOT rebuild controls (same instance id)")

		sp._mute_btn.pressed.emit()
		await frames(2)
		ok(near(float(sp.probe()["volume"]), 0.35, 0.02),
			"unmute restores pre-mute value (%.2f)" % float(sp.probe()["volume"]))
		await shot("03_settings")

		var before_lang: String = String(sp.probe()["label_text"])
		sp._lang_opt.select(1)
		sp._lang_opt.item_selected.emit(1)
		await frames(8)
		var after_lang: String = String(sp.probe()["label_text"])
		ok(after_lang != before_lang,
			"language switch relabels page (%s -> %s)" % [before_lang, after_lang])
		await shot("04_settings_en")
		sp._lang_opt.select(0)
		sp._lang_opt.item_selected.emit(0)
		await frames(6)
		ok(String(sp.probe()["label_text"]) == before_lang, "switching back restores zh")

	# --- 游戏
	print("\n========== 3. Game ==========")
	GameState.reset()
	var game: Node = await _load_scene(GAME)
	ok(game != null, "game scene loaded")

	var dbox = _find(game, "DialogueBox")
	ok(dbox != null, "dialogue box present")
	if dbox != null:
		var pr: Dictionary = dbox.probe()
		var bpos: Vector2 = pr["box"]["pos"]
		var bsize: Vector2 = pr["box"]["size"]
		var cx: float = bpos.x + bsize.x * 0.5
		ok(near(cx, vp.x * 0.5, 2.0), "dialogue box centered (offset=%+.1f)" % (cx - vp.x * 0.5))
		ok(bpos.y > vp.y * 0.55, "dialogue box in lower area (y=%.0f of %.0f)" % [bpos.y, vp.y])

	var advanced := 0
	var acts_seen := 0
	var aff_history := []

	# --- Ctrl 快进：按住时每 SKIP_INTERVAL 秒推进一步，遇到姿态选择要停下
	var node_before: int = int(game.probe()["node"])
	var skip_ticks := 0
	for i in 400:
		game._tick_fast_skip(0.05, true)
		skip_ticks += 1
		if dbox.is_waiting_act():
			break
	ok(int(game.probe()["node"]) > node_before,
		"Ctrl 快进推进剧情 (%d → %d)" % [node_before, int(game.probe()["node"])])
	ok(dbox.is_waiting_act(), "Ctrl 快进在姿态选择处停下")
	# 松手后不再自动推进
	var node_at_pause: int = int(game.probe()["node"])
	for i in 10:
		game._tick_fast_skip(0.05, false)
	ok(int(game.probe()["node"]) == node_at_pause, "松开 Ctrl 后停止推进")

	# 步数预算要盖住「最长章 × 每句两拍（打字 + 推进）」。
	# 第一章扩到 600+ 节点后 900 步走不到章末，这里给到 2400。
	for step in 2400:
		var pr2: Dictionary = dbox.probe()
		if bool(pr2["act_visible"]) and int(pr2["act_count"]) > 0:
			acts_seen += 1
			ok(int(pr2["act_count"]) == 3,
				"stance moment #%d offers exactly 3 choices" % acts_seen)
			await shot("1%d_stance_%d" % [acts_seen, acts_seen])
			var aff_before := GameState.affinity.duplicate()
			var dao_before := GameState.dao.duplicate()
			var pick := (acts_seen - 1) % 3     # 依次试 ask / listen / strike
			dbox._pick(pick)
			await frames(12)
			var grew_aff := false
			for k in GameState.affinity:
				if int(GameState.affinity[k]) > int(aff_before.get(k, 0)):
					grew_aff = true
			var grew_dao := false
			for k in GameState.dao:
				if int(GameState.dao[k]) > int(dao_before.get(k, 0)):
					grew_dao = true
			ok(grew_aff, "stance #%d raises affinity" % acts_seen)
			ok(grew_dao, "stance #%d raises dao" % acts_seen)
			aff_history.append(GameState.affinity.duplicate())
			# 姿态之后必须有那句专属回应
			await frames(3)
			var after: Dictionary = dbox.probe()
			ok(String(after["full"]) != "", "stance #%d leads into a follow-up line" % acts_seen)
			continue
		if bool(pr2["typing"]):
			dbox.tap()
			await frames(2)
			continue
		if advanced in [1, 6, 20, 60]:
			await shot("2%d_game_%03d" % [advanced % 10, advanced])
		dbox.tap()
		advanced += 1
		await frames(2)
		if game.probe()["ended"]:
			break

	var st: Dictionary = game.probe()
	ok(bool(st["ended"]), "chapter reached its end node")
	# 姿态点数量随剧本变（武侠 3 个 / 幻想 4 个），断言「至少 3 个且全部走通」
	ok(acts_seen >= 3, "stance moments reached (%d, want >=3)" % acts_seen)
	ok(int(st["node"]) > 0, "story advanced through nodes")
	# 结算页有 0.45s 淡入，截图前等它走完，否则截到半透明的中间态
	await _wait(0.9)
	await shot("30_chapter_end")

	# --- 下一章入口：结算页必须能把玩家送进下一章，且好感/道心带走
	var next_id: String = Story.next_chapter_id()
	ok(next_id != "", "next chapter registered (%s)" % next_id)
	if next_id != "":
		var aff_snap := GameState.affinity.duplicate()
		var dao_snap := GameState.dao.duplicate()
		game._end_layer.sig_next.emit()
		await frames(6)
		ok(Story.chapter_id() == next_id, "advanced into %s" % next_id)
		ok(not bool(game.probe()["ended"]), "end flag cleared on next chapter")
		ok(game.probe()["dialogue"]["full"] != "", "next chapter shows a line")
		var kept := true
		for k in aff_snap:
			if int(GameState.affinity.get(k, -1)) != int(aff_snap[k]):
				kept = false
		for k in dao_snap:
			if int(GameState.dao.get(k, -1)) != int(dao_snap[k]):
				kept = false
		ok(kept, "affinity + dao carried into next chapter")
		await shot("31_next_chapter")
		Story.stop()

	# 道心：断言「至少一条被选中过」而不是「不全相等」——
	# 若玩家把 ask/listen/strike 各选一遍，三条必然相等，那是对的。
	var dao: Dictionary = GameState.dao
	var vals := [int(dao.get("xia", 0)), int(dao.get("ren", 0)), int(dao.get("kuang", 0))]
	ok(vals.max() > 0, "dao accumulated after choices %s" % str(vals))

	# --- 存档往返
	print("\n========== 4. Save / Load ==========")
	ok(SaveSys.save_game(0), "save wrote a file")
	var snap := GameState.affinity.duplicate()
	var snap_dao := GameState.dao.duplicate()
	GameState.reset()
	ok(GameState.affinity.is_empty(), "reset clears memory")
	ok(SaveSys.load_game(0), "load succeeded")
	var same := true
	for k in snap:
		if int(GameState.affinity.get(k, -1)) != int(snap[k]):
			same = false
	for k in snap_dao:
		if int(GameState.dao.get(k, -1)) != int(snap_dao[k]):
			same = false
	ok(same, "affinity + dao round-tripped through save")

	print("\n  affinity=%s" % str(GameState.affinity))
	print("  dao=%s" % str(GameState.dao))
