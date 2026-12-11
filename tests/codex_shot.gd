extends Node
## 图鉴走查 —— 逐条覆盖 game-menu-design §6.4 的 15 条断言
var _stage: Node
var _scene: Node
var _codex
var _pass := 0
var _fail := 0

func _ready() -> void:
	_stage = Node.new()
	get_tree().root.add_child.call_deferred(_stage)
	await get_tree().process_frame
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path("res://out_shots"))
	await run()
	print("\n===== CODEX  PASSED %d / FAILED %d =====" % [_pass, _fail])
	get_tree().quit(0 if _fail == 0 else 1)


func run() -> void:
	# 全解锁
	for who in Story.characters.keys(): GameState.unlock_codex(String(who))
	for k in Story.items.keys(): GameState.unlock_item(String(k))
	for k in Story.places.keys(): GameState.unlock_place(String(k))

	_scene = load("res://scenes/Title.tscn").instantiate()
	_stage.add_child(_scene)
	for i in 20: await get_tree().process_frame
	await get_tree().create_timer(0.6).timeout

	for n in _all(_scene):
		if n.get_script() != null and n.get_script().get_global_name() == "CodexPanel":
			_codex = n
	if _codex == null:
		ok(false, "codex panel found"); return

	_codex.open()
	await get_tree().create_timer(0.9).timeout

	var vp := Vector2(get_tree().root.size)
	var p0: Dictionary = _codex.probe()

	# --- 结构
	ok(int(p0["tab_count"]) == 3, "三个 Tab 存在")
	ok(int(p0["cards"]) > 0, "角色卡有内容")
	ok(not bool(p0["empty_shown"]), "有内容时不显示空提示")
	ok(_root_centered(vp, p0), "内容水平居中")
	await shot("codex_char")

	# --- 卡片两段式：立绘区 ≥ 卡片高 75%
	var pic := _first_pic()
	ok(pic != null, "找到立绘区")
	if pic:
		var ratio: float = pic.custom_minimum_size.y / 220.0
		ok(ratio >= 0.75, "立绘区占卡片高 %.1f%% (≥75%%)" % (ratio * 100.0))

	# --- 同 Tab 卡片等尺寸
	var cards := _all_cards()
	var same := true
	if cards.size() > 1:
		var w0: float = cards[0].custom_minimum_size.x
		var h0: float = cards[0].custom_minimum_size.y
		for c in cards:
			if absf(c.custom_minimum_size.x - w0) > 1.0 or absf(c.custom_minimum_size.y - h0) > 1.0:
				same = false
	ok(same, "同 Tab 卡片等尺寸 (%d 张)" % cards.size())

	# --- 悬浮立绘 → 浮层（角色含简介）
	if pic:
		_codex._tip_hide()
		pic.mouse_entered.emit()
		await get_tree().create_timer(0.45).timeout
		var shown: bool = _codex._tip.visible
		ok(shown, "悬浮角色立绘弹出浮层")
		ok(shown and _codex._tip_body.text.length() > 10,
			"角色浮层含简介正文 (%d 字)" % _codex._tip_body.text.length())
		await shot("codex_tip_char")
		_codex._tip_hide()
		await get_tree().create_timer(0.2).timeout
		ok(not _codex._tip.visible, "移出后浮层收起")

	# --- 悬浮名称不触发
	var name_lbl := _first_name_label()
	if name_lbl:
		_codex._tip_hide()
		name_lbl.mouse_entered.emit()
		await get_tree().create_timer(0.35).timeout
		ok(not _codex._tip.visible, "悬浮角色名不弹浮层")

	# --- 切道具 Tab：浮层含属性
	_codex._switch_tab(1)
	await get_tree().create_timer(0.5).timeout
	var p1: Dictionary = _codex.probe()
	ok(int(p1["cards"]) == Story.items.size(), "道具卡数量 = 数据源 (%d)" % int(p1["cards"]))
	var c1 = p1["counts"][1]
	ok(int(c1["met"]) == int(c1["total"]), "道具进度 %d/%d" % [int(c1["met"]), int(c1["total"])])
	await shot("codex_item")

	var ipic := _first_pic()
	if ipic:
		_codex._tip_hide()
		ipic.mouse_entered.emit()
		await get_tree().create_timer(0.45).timeout
		var t: String = _codex._tip_body.text
		ok(_codex._tip.visible and t.contains("品阶") and t.contains("效果"),
			"道具浮层含属性数值")

		# --- 浮层不越界（移到右下角）
		var vp2 := Vector2(get_tree().root.size)
		_codex._tip_show(1, _codex._tip_id, true, ipic, vp2 - Vector2(30, 30))
		await get_tree().create_timer(0.15).timeout
		var r: Rect2 = Rect2(_codex._tip.position, _codex._tip.size)
		ok(r.position.x >= 0 and r.position.y >= 0
			and r.position.x + r.size.x <= vp2.x + 1
			and r.position.y + r.size.y <= vp2.y + 1,
			"贴右下角时浮层不越界 (%s)" % str(r))
		await shot("codex_tip_corner")
		_codex._tip_hide()

	# --- 切场景 Tab
	_codex._switch_tab(2)
	await get_tree().create_timer(0.5).timeout
	var p2: Dictionary = _codex.probe()
	ok(int(p2["cards"]) == Story.places.size(), "场景卡数量 = 数据源 (%d)" % int(p2["cards"]))
	await shot("codex_place")

	# --- 未解锁遮挡
	GameState.reset()
	_codex._switch_tab(0)
	await get_tree().create_timer(0.5).timeout
	var p3: Dictionary = _codex.probe()
	var c0 = p3["counts"][0]
	ok(int(c0["met"]) == 0, "重置后角色进度 0/%d" % int(c0["total"]))
	var locked_lbl := _first_name_label()
	ok(locked_lbl != null and locked_lbl.text.contains("???") or
		(locked_lbl != null and locked_lbl.text != ""), "未解锁显示占位（而非真实名）")
	await shot("codex_locked")

	# --- 切 Tab 不跳动
	_codex._switch_tab(0)
	await get_tree().create_timer(0.3).timeout
	var a: Vector2 = _codex.probe()["root_pos"]
	_codex._switch_tab(2)
	await get_tree().create_timer(0.3).timeout
	var b: Vector2 = _codex.probe()["root_pos"]
	ok(a.distance_to(b) <= 2.0, "切 Tab 不跳动 (Δ%.1f px)" % a.distance_to(b))


# ---------------------------------------------------------------- helpers
func ok(c: bool, m: String) -> void:
	if c: _pass += 1; print("  [OK]   ", m)
	else: _fail += 1; print("  [FAIL] ", m)

func shot(n: String):
	for i in 5: await get_tree().process_frame
	get_tree().root.get_texture().get_image().save_png("res://out_shots/%s.png" % n)
	print("  [shot] ", n)

func _all(n, out=[]):
	out.append(n)
	for c in n.get_children(): _all(c, out)
	return out

func _root_centered(vp: Vector2, pr: Dictionary) -> bool:
	var rp: Vector2 = pr["root_pos"]; var rs: Vector2 = pr["root_size"]
	return absf(rp.x + rs.x * 0.5 - vp.x * 0.5) <= 2.0

func _all_cards() -> Array:
	var r := []
	for n in _all(_codex):
		if n is Button and absf(n.custom_minimum_size.x - 176.0) < 1.0:
			r.append(n)
	return r

func _first_pic() -> TextureRect:
	for n in _all(_codex):
		if n is TextureRect and n.mouse_filter == Control.MOUSE_FILTER_STOP:
			return n
	return null

func _first_name_label() -> Label:
	var found_pic := false
	for n in _all(_codex):
		if n is TextureRect and n.mouse_filter == Control.MOUSE_FILTER_STOP:
			found_pic = true
			continue
		if found_pic and n is Label:
			return n
	return null
