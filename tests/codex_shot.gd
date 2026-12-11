extends Node
## 图鉴三分类走查 + 截图
var _stage: Node
var _scene: Node
var _pass := 0
var _fail := 0

func _ready() -> void:
	_stage = Node.new()
	get_tree().root.add_child.call_deferred(_stage)
	await get_tree().process_frame
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path("res://out_shots"))

	# 解锁全部（角色 + 道具 + 场景），看完整图鉴
	for who in Story.characters.keys():
		GameState.unlock_codex(String(who))
	for k in Story.items.keys():
		GameState.unlock_item(String(k))
	for k in Story.places.keys():
		GameState.unlock_place(String(k))

	var ps: PackedScene = load("res://scenes/Title.tscn")
	_scene = ps.instantiate()
	_stage.add_child(_scene)
	for i in 20: await get_tree().process_frame
	await get_tree().create_timer(0.6).timeout

	var codex = null
	for n in _all(_scene):
		if n.get_script() != null and n.get_script().get_global_name() == "CodexPanel":
			codex = n
	if codex == null:
		print("[FAIL] codex panel not found"); get_tree().quit(1); return

	codex.open()
	await get_tree().create_timer(0.9).timeout

	var pr: Dictionary = codex.probe()
	ok(int(pr["tab_count"]) == 3, "三个 Tab 存在 (%d)" % int(pr["tab_count"]))
	ok(int(pr["tab"]) == 0, "默认停在角色分类")
	ok(int(pr["cards"]) > 0, "角色卡有内容 (%d)" % int(pr["cards"]))
	ok(not bool(pr["empty_shown"]), "有内容时不显示空提示")
	await shot("codex_char")

	# 居中
	var vp := Vector2(get_tree().root.size)
	var rp: Vector2 = pr["root_pos"]; var rs: Vector2 = pr["root_size"]
	var cx := rp.x + rs.x * 0.5
	ok(absf(cx - vp.x * 0.5) <= 2.0, "图鉴内容水平居中 (偏移 %+.1f)" % (cx - vp.x * 0.5))

	# 切到道具
	codex._switch_tab(1)
	await get_tree().create_timer(0.5).timeout
	var p2: Dictionary = codex.probe()
	ok(int(p2["cards"]) == Story.items.size(), "道具卡数量 = 数据源 (%d)" % int(p2["cards"]))
	var counts2 = p2["counts"][1]
	ok(int(counts2["met"]) == int(counts2["total"]), "道具进度 %d/%d" % [int(counts2["met"]), int(counts2["total"])])
	await shot("codex_item")

	# 切到场景
	codex._switch_tab(2)
	await get_tree().create_timer(0.5).timeout
	var p3: Dictionary = codex.probe()
	ok(int(p3["cards"]) == Story.places.size(), "场景卡数量 = 数据源 (%d)" % int(p3["cards"]))
	await shot("codex_place")

	# 悬停浮层（道具卡）
	codex._switch_tab(1)
	await get_tree().create_timer(0.4).timeout
	var first_pic: TextureRect = null
	for n in _all(codex):
		if n is TextureRect and n.mouse_filter == Control.MOUSE_FILTER_STOP:
			first_pic = n; break
	if first_pic != null:
		first_pic.mouse_entered.emit()
		await get_tree().create_timer(0.4).timeout
		ok(codex._tip.visible, "悬停图片区弹出浮层")
		await shot("codex_tip")
		first_pic.mouse_exited.emit()
		await get_tree().create_timer(0.2).timeout
		ok(not codex._tip.visible, "移出后浮层收起")
	else:
		ok(false, "找到可悬停的图片区")

	# 未解锁遮挡
	GameState.reset()
	codex._switch_tab(0)
	await get_tree().create_timer(0.4).timeout
	var p4: Dictionary = codex.probe()
	var c0 = p4["counts"][0]
	ok(int(c0["met"]) == 0, "重置后角色进度 0/%d" % int(c0["total"]))
	await shot("codex_locked")

	print("\n===== CODEX  PASSED %d / FAILED %d =====" % [_pass, _fail])
	get_tree().quit(0 if _fail == 0 else 1)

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
