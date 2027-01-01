extends Node
## 剧本引擎 —— 把 JSON 节点流喂给表现层。
##
## 核心设计：**没有分支**。`act` 节点只改变好感/道心，剧本指针永远顺序前进。
## 表现层通过 signal 被动接收，引擎不直接碰任何 UI 节点。

signal line(text: String, who: String)          # 一句台词/旁白
signal enter(who: String, side: String, fx: String)
signal leave(who: String)
signal ask(opts: Array)                          # 姿态三选一
signal acting_done(hint: Dictionary)             # 玩家已选，带返回值给表现层继续
signal affinity_pop(who: String, v: int)
signal codex_pop(who: String)
signal item_pop(id: String)
signal bg_change(id: String, fx: String)
signal bgm_change(id: String)
signal sfx_play(id: String)
signal shake(v: float)
signal flash()
signal paused(ms: int)
signal act_ended(end_text: String)
signal chapter_finished()
signal progressed(chapter: String, act: String, node: int)
signal stage_clear()          # 载入新章 / 跳幕：表现层应清空立绘与姿态层

## 剧本包目录；由 G.pack_id 决定，换包即换整套剧情/人物
func _pack_dir() -> String:
	return "res://data/packs/%s/" % G.pack_id

var characters: Dictionary = {}
var chapters: Array = []
## 剧本包元数据（标题/副标题/标语），由 data/packs/<pack>/meta.json 提供
var meta: Dictionary = {}
## 图鉴数据源：道具 / 场景（角色在 characters）
var items: Dictionary = {}
var places: Dictionary = {}

var _chapter: Dictionary = {}
var _acts: Array = []
var _act_idx := 0
var _nodes: Array = []
var _node_idx := 0
var _running := false
var _waiting := false        # 等玩家点「继续」
var _waiting_act := false    # 等玩家选姿态
var _wait_ms := 0.0
var _playing := false


func _ready() -> void:
	load_data()


# --------------------------------------------------------------- 数据
func load_data() -> void:
	var base := _pack_dir()
	characters = {}
	var cp := base + "characters.json"
	if FileAccess.file_exists(cp):
		var d = JSON.parse_string(FileAccess.get_file_as_string(cp))
		if d is Dictionary:
			characters = d
		else:
			push_error("characters.json invalid: " + cp)
	else:
		push_error("characters.json missing: " + cp)
	meta = {}
	var mp := base + "meta.json"
	if FileAccess.file_exists(mp):
		var m = JSON.parse_string(FileAccess.get_file_as_string(mp))
		if m is Dictionary:
			meta = m
	items = _load_dict(base + "items.json")
	places = _load_dict(base + "places.json")
	chapters = []
	var chp := base + "chapters.json"
	if FileAccess.file_exists(chp):
		var c = JSON.parse_string(FileAccess.get_file_as_string(chp))
		if c is Array:
			chapters = c
		else:
			push_error("chapters.json invalid: " + chp)
	else:
		push_error("chapters.json missing: " + chp)


## 取剧本包元数据里的本地化字段；缺失时回退到给定默认值
func _load_dict(path: String) -> Dictionary:
	if not FileAccess.file_exists(path):
		return {}
	var d = JSON.parse_string(FileAccess.get_file_as_string(path))
	return d if d is Dictionary else {}


func meta_text(key: String, fallback: String = "") -> String:
	var row = meta.get(key)
	if typeof(row) != TYPE_DICTIONARY:
		return fallback
	var v = row.get(I18n.lang, row.get("zh", fallback))
	return String(v) if v != null else fallback


## 取角色「当前该用的立绘 id」。
## 支持 portrait_alt：剧情把 flag 置位后自动换另一版（丝碧的胎记→无瑕）。
func portrait_id(who: String) -> String:
	var cd := char_data(who)
	var alt := String(cd.get("portrait_alt", ""))
	if alt != "":
		var key := "portrait_alt_" + who
		if bool(GameState.flags.get(key, false)):
			return alt
	var base := String(cd.get("portrait", who))
	return base if base != "" else who


func item_name(id: String) -> String:
	return String(items.get(id, {}).get("name", id))


func place_name(id: String) -> String:
	return String(places.get(id, {}).get("name", id))


func char_name(who: String) -> String:
	var c: Dictionary = characters.get(who, {})
	return String(c.get("name", who))


func char_data(who: String) -> Dictionary:
	return characters.get(who, {})


## 该角色是否进图鉴。数据里 `in_codex: false` 的角色只在剧情里出场，不入图鉴。
func in_codex(who: String) -> bool:
	return bool(char_data(who).get("in_codex", true))


func chapter_list() -> Array:
	return chapters


func first_chapter_id() -> String:
	if chapters.is_empty():
		return "ch01"
	return String(chapters[0].get("id", "ch01"))


## 当前章的下一章 id；已是最后一章则返回空串
func next_chapter_id() -> String:
	var cur := chapter_id()
	for i in chapters.size():
		if String(chapters[i].get("id", "")) == cur:
			if i + 1 < chapters.size():
				return String(chapters[i + 1].get("id", ""))
			return ""
	return ""


func chapter_title_of(cid: String) -> String:
	for c in chapters:
		if String(c.get("id", "")) == cid:
			return String(c.get("title", ""))
	return ""


# --------------------------------------------------------------- 开始
## chapter_id 空 = 从头；传 act/node 用于读档续播
func start(chapter_id: String = "", at_act: String = "", at_node: int = -1) -> bool:
	var cid := chapter_id if chapter_id != "" else first_chapter_id()
	return load_chapter(cid, at_act, at_node)


func load_chapter(cid: String, at_act: String = "", at_node: int = -1) -> bool:
	var entry: Dictionary = {}
	for c in chapters:
		if String(c.get("id", "")) == cid:
			entry = c
			break
	if entry.is_empty():
		push_error("chapter not found: " + cid)
		return false

	var file := String(entry.get("file", ""))
	if not FileAccess.file_exists(file):
		# 允许按约定推导
		file = _pack_dir() + "story/%s.json" % cid
	if not FileAccess.file_exists(file):
		push_error("story file missing: " + file)
		return false

	var parsed = JSON.parse_string(FileAccess.get_file_as_string(file))
	if not (parsed is Dictionary):
		push_error("story json invalid: " + file)
		return false

	_chapter = parsed
	_acts = _chapter.get("acts", [])
	if _acts.is_empty():
		push_error("chapter has no acts: " + cid)
		return false

	_act_idx = 0
	_node_idx = 0
	if at_act != "":
		for i in _acts.size():
			if String(_acts[i].get("id", "")) == at_act:
				_act_idx = i
				break
	_load_act(_act_idx)
	if at_node >= 0:
		_node_idx = clampi(at_node, 0, max(_nodes.size() - 1, 0))

	_running = true
	GameState.set_progress(cid, String(_acts[_act_idx].get("id", "")), _node_idx)
	stage_clear.emit()
	_apply_act_header()
	_play()
	return true


func _load_act(i: int) -> void:
	var act: Dictionary = _acts[i]
	_nodes = act.get("nodes", [])
	_node_idx = 0


func chapter_id() -> String:
	return String(_chapter.get("id", ""))


func chapter_title() -> String:
	return String(_chapter.get("title", ""))


func act_title() -> String:
	if _act_idx < 0 or _act_idx >= _acts.size():
		return ""
	return String(_acts[_act_idx].get("title", ""))


func act_id() -> String:
	if _act_idx < 0 or _act_idx >= _acts.size():
		return ""
	return String(_acts[_act_idx].get("id", ""))


func node_index() -> int:
	return _node_idx


# --------------------------------------------------------------- 播放
func _apply_act_header() -> void:
	var act: Dictionary = _acts[_act_idx]
	if act.has("bg"):
		bg_change.emit(String(act["bg"]), "fade")
	if act.has("bgm"):
		bgm_change.emit(String(act["bgm"]))


## 推进到下一个「需要玩家看」的节点。中间的即时节点（aff/codex/bg/...）一次跑完。
func _play() -> void:
	if not _running:
		return
	_playing = true
	while _node_idx < _nodes.size():
		var n: Dictionary = _nodes[_node_idx]
		var t := String(n.get("t", ""))
		match t:
			"n":
				_waiting = true
				_emit_progress()
				line.emit(String(n.get("x", "")), "")
				_playing = false
				return
			"d":
				_waiting = true
				_emit_progress()
				line.emit(String(n.get("x", "")), String(n.get("who", "")))
				_playing = false
				return
			"ent":
				enter.emit(String(n.get("who", "")),
					String(n.get("side", "L")),
					String(n.get("fx", "fade")))
			"exit":
				leave.emit(String(n.get("who", "")))
			"act":
				_waiting_act = true
				_emit_progress()
				ask.emit(n.get("opts", []))
				_playing = false
				return
			"aff":
				GameState.add_affinity(String(n.get("who", "")), int(n.get("v", 0)))
				affinity_pop.emit(String(n.get("who", "")), int(n.get("v", 0)))
			"codex":
				if GameState.unlock_codex(String(n.get("who", ""))):
					codex_pop.emit(String(n.get("who", "")))
			"item":
				if GameState.unlock_item(String(n.get("id", ""))):
					item_pop.emit(String(n.get("id", "")))
			"flag":
				GameState.flags[String(n.get("k", ""))] = n.get("v", true)
			"bg":
				bg_change.emit(String(n.get("id", "")), String(n.get("fx", "fade")))
			"bgm":
				bgm_change.emit(String(n.get("id", "")))
			"sfx":
				sfx_play.emit(String(n.get("id", "")))
			"shake":
				shake.emit(float(n.get("v", 8.0)))
			"flash":
				flash.emit()
			"wait":
				paused.emit(int(n.get("ms", 400)))
			"goto":
				_goto_act(String(n.get("act", "")))
				continue
			"end":
				_running = false
				_playing = false
				act_ended.emit(String(n.get("x", "")))
				return
			_:
				push_warning("unknown node type: " + t)
		_node_idx += 1
	_playing = false
	# 幕结束：自动进下一幕，否则章节结束
	if _act_idx + 1 < _acts.size():
		_act_idx += 1
		_load_act(_act_idx)
		GameState.set_progress(chapter_id(), act_id(), 0)
		_apply_act_header()
		_play()
	else:
		_running = false
		chapter_finished.emit()


func _goto_act(id: String) -> void:
	for i in _acts.size():
		if String(_acts[i].get("id", "")) == id:
			_act_idx = i
			_load_act(i)
			GameState.set_progress(chapter_id(), act_id(), 0)
			_apply_act_header()
			return
	push_warning("goto target missing: " + id)
	_node_idx += 1


func _emit_progress() -> void:
	GameState.set_progress(chapter_id(), act_id(), _node_idx)
	progressed.emit(chapter_id(), act_id(), _node_idx)


## 玩家点了「继续」
func advance() -> void:
	if not _running or not _waiting:
		return
	_waiting = false
	_node_idx += 1
	_play()


## 玩家选了姿态
## opt 里可以带 `reply`（数组，元素与普通节点同构）：先播完这段专属回应，
## 再回到主线的下一节点。这样三选一才有真正的差异化，而不是只改数字。
var _reply_queue: Array = []


func choose_act(index: int, opts: Array) -> void:
	if not _running or not _waiting_act:
		return
	if index < 0 or index >= opts.size():
		return
	var o: Dictionary = opts[index]
	var aff: Dictionary = o.get("aff", {})
	for who in aff:
		GameState.add_affinity(String(who), int(aff[who]))
		affinity_pop.emit(String(who), int(aff[who]))
	var dao: Dictionary = o.get("dao", {})
	for k in dao:
		GameState.add_dao(String(k), int(dao[k]))
	_waiting_act = false
	acting_done.emit(o)

	# 专属回应：插到主线前面播，播完自动回主线
	var reply: Array = o.get("reply", [])
	if not reply.is_empty():
		_nodes = _splice(_nodes, _node_idx + 1, reply)
	_node_idx += 1
	_play()


func _splice(src: Array, at: int, ins: Array) -> Array:
	var out := []
	out.append_array(src.slice(0, at))
	out.append_array(ins)
	out.append_array(src.slice(at))
	return out


func is_waiting() -> bool:
	return _waiting


func is_waiting_act() -> bool:
	return _waiting_act


func is_running() -> bool:
	return _running


func stop() -> void:
	_running = false
	_waiting = false
	_waiting_act = false
