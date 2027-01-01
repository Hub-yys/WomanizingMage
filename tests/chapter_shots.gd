extends Node
## 章节截图 —— 每章载入后截一张，再推进若干节点截一张，用来肉眼核对背景/立绘/对话框。
##
## 用法：
##   godot --path . tests/ChapterShots.tscn -- --shots res://out_shots

const GAME := "res://scenes/Game.tscn"

var _out := "res://out_shots"
var _stage: Node
var _scene: Node


func _ready() -> void:
	_stage = Node.new()
	get_tree().root.add_child.call_deferred(_stage)
	await get_tree().process_frame
	var args := OS.get_cmdline_user_args()
	for i in args.size():
		if args[i] == "--shots" and i + 1 < args.size():
			_out = args[i + 1]
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(_out))

	var ps: PackedScene = load(GAME)
	_scene = ps.instantiate()
	_stage.add_child(_scene)
	await get_tree().process_frame
	await get_tree().process_frame

	for ch in Story.chapters:
		var cid := String(ch.get("id", ""))
		Story.load_chapter(cid)
		await _frames(70)
		await _shot(cid + "_a")
		# 推进到本章第一个姿态之前，截一张有立绘的
		var dbox = _scene.get_node_or_null("DialogueBox")
		for i in 40:
			if Story.is_waiting_act():
				break
			if Story.is_waiting():
				Story.advance()
			await _frames(2)
		await _frames(20)
		await _shot(cid + "_b")
		Story.stop()

	print("\n===== CHAPTER SHOTS DONE =====")
	get_tree().quit(0)


func _frames(n: int) -> void:
	for i in n:
		await get_tree().process_frame


func _shot(name: String) -> void:
	await _frames(4)
	var img := get_tree().root.get_texture().get_image()
	if img == null:
		return
	img.save_png(_out + "/ch_" + name + ".png")
	print("  [shot] ", name)
