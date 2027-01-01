extends Node
## 剧本引擎级走查 —— 把每一章从头走到尾，断言每章都能到达 end 节点。
##
## 与 WalkTest 的区别：这里不驱动 UI，只驱动 Story 引擎。
## 目的是覆盖全部章节的每一个节点（姿态、goto、reply、item、codex），
## 而不是截图。8 章 1600+ 节点靠 UI 走查太慢，也不该靠人眼。
##
## 用法：
##   godot --headless --path . tests/StoryWalk.tscn

var _opts: Array = []
var _pass := 0
var _fail := 0
var _codex := 0
var _items := 0


func ok(cond: bool, msg: String) -> void:
	if cond:
		_pass += 1
	else:
		_fail += 1
		print("  [FAIL] ", msg)


func _ready() -> void:
	Story.ask.connect(func(o: Array): _opts = o)
	Story.codex_pop.connect(func(_w: String): _codex += 1)
	Story.item_pop.connect(func(_i: String): _items += 1)
	await get_tree().process_frame

	var total_steps := 0
	for ch in Story.chapters:
		var cid := String(ch.get("id", ""))
		var stances := 0
		_codex = 0
		_items = 0
		ok(Story.load_chapter(cid), "%s loads" % cid)
		var steps := 0
		while Story.is_running() and steps < 20000:
			steps += 1
			if Story.is_waiting_act():
				stances += 1
				ok(_opts.size() == 3, "%s stance #%d has 3 options" % [cid, stances])
				# 三个姿态轮换着选，覆盖 ask / listen / strike 三条 reply
				Story.choose_act((stances - 1) % 3, _opts)
			elif Story.is_waiting():
				Story.advance()
			else:
				break
		ok(not Story.is_running(), "%s reached its end (%d steps)" % [cid, steps])
		ok(steps < 20000, "%s did not loop" % cid)
		ok(stances >= 3, "%s has >=3 stances (%d)" % [cid, stances])
		total_steps += steps
		print("  [OK]   %-6s steps=%-5d stances=%d codex=%d items=%d" % [
			cid, steps, stances, _codex, _items])
		Story.stop()

	print("\n总推进 %d 步" % total_steps)
	# 丝碧的胎记→无瑕由 ch06 的 flag 节点触发，走完全书后应已切换
	ok(Story.portrait_id("sibi") == "sibi_pure", "sibi portrait switched to pure after ch06")
	print("\n===== STORYWALK  PASSED %d / FAILED %d =====" % [_pass, _fail])
	get_tree().quit(0 if _fail == 0 else 1)
