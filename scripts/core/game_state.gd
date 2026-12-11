extends Node
## 游戏状态 —— 好感 / 道心 / 图鉴 / 进度。
## 纯数据，不碰 UI。UI 通过 signals 被动刷新。

signal affinity_changed(who: String, value: int)
signal dao_changed(key: String, value: int)
signal codex_unlocked(who: String)
signal item_seen(id: String)
signal place_seen(id: String)
signal act_changed(chapter: String, act: String, node: int)

const AFF_MAX := 100
const DAO_KEYS := ["xia", "ren", "kuang"]

var chapter := ""
var act := ""
var node := 0
var playtime := 0.0

var affinity: Dictionary = {}     # who -> int
var dao: Dictionary = {"xia": 0, "ren": 0, "kuang": 0}
var codex: Array[String] = []
## 图鉴另两类：道具 / 场景。规则同角色 —— 见过即解锁
var items_seen: Array[String] = []
var places_seen: Array[String] = []
var flags: Dictionary = {}        # 剧本自定义标记

var _tick := 0.0


func _process(delta: float) -> void:
	_tick += delta
	if _tick >= 1.0:
		_tick = 0.0
		playtime += 1.0


func reset() -> void:
	chapter = ""
	act = ""
	node = 0
	playtime = 0.0
	affinity.clear()
	dao = {"xia": 0, "ren": 0, "kuang": 0}
	codex.clear()
	items_seen.clear()
	places_seen.clear()
	flags.clear()


# --------------------------------------------------------------- 好感
func add_affinity(who: String, v: int) -> void:
	if v == 0:
		return
	var cur: int = int(affinity.get(who, 0))
	var nxt: int = clampi(cur + v, 0, AFF_MAX)
	affinity[who] = nxt
	affinity_changed.emit(who, nxt)


func get_affinity(who: String) -> int:
	return int(affinity.get(who, 0))


## 好感档位（用于台词颜色与章节末评级）
func aff_tier(who: String) -> int:
	var v := get_affinity(who)
	if v >= 70:
		return 3
	if v >= 40:
		return 2
	if v >= 15:
		return 1
	return 0


# --------------------------------------------------------------- 道心
func add_dao(key: String, v: int) -> void:
	if not DAO_KEYS.has(key) or v == 0:
		return
	var cur: int = int(dao.get(key, 0))
	dao[key] = clampi(cur + v, 0, AFF_MAX)
	dao_changed.emit(key, int(dao[key]))


## 当前主导道心（侠 / 忍 / 狂）
func dominant_dao() -> String:
	var best := "xia"
	var bv := -1
	for k in DAO_KEYS:
		var v: int = int(dao.get(k, 0))
		if v > bv:
			bv = v
			best = k
	return best


func dao_title() -> String:
	var d := dominant_dao()
	match d:
		"xia": return I18n.t("dao_xia")
		"ren": return I18n.t("dao_ren")
		"kuang": return I18n.t("dao_kuang")
	return ""


# --------------------------------------------------------------- 图鉴
func unlock_codex(who: String) -> bool:
	if who == "" or codex.has(who):
		return false
	codex.append(who)
	codex_unlocked.emit(who)
	return true


func has_codex(who: String) -> bool:
	return codex.has(who)


## ---------- 道具图鉴 ----------
func unlock_item(id: String) -> bool:
	if id == "" or items_seen.has(id):
		return false
	items_seen.append(id)
	item_seen.emit(id)
	return true


func has_item(id: String) -> bool:
	return items_seen.has(id)


## ---------- 场景图鉴 ----------
func unlock_place(id: String) -> bool:
	if id == "" or places_seen.has(id):
		return false
	places_seen.append(id)
	place_seen.emit(id)
	return true


func has_place(id: String) -> bool:
	return places_seen.has(id)


# --------------------------------------------------------------- 进度
func set_progress(ch: String, ac: String, nd: int) -> void:
	chapter = ch
	act = ac
	node = nd
	act_changed.emit(ch, ac, nd)


func to_dict() -> Dictionary:
	return {
		"chapter": chapter, "act": act, "node": node,
		"affinity": affinity.duplicate(),
		"dao": dao.duplicate(),
		"codex": Array(codex),
		"items_seen": Array(items_seen),
		"places_seen": Array(places_seen),
		"flags": flags.duplicate(),
		"playtime": playtime,
	}


func from_dict(d: Dictionary) -> void:
	chapter = String(d.get("chapter", ""))
	act = String(d.get("act", ""))
	node = int(d.get("node", 0))
	playtime = float(d.get("playtime", 0.0))
	affinity.clear()
	var aff: Dictionary = d.get("affinity", {})
	for k in aff:
		affinity[String(k)] = int(aff[k])
	dao = {"xia": 0, "ren": 0, "kuang": 0}
	var ddao: Dictionary = d.get("dao", {})
	for k in DAO_KEYS:
		if ddao.has(k):
			dao[k] = int(ddao[k])
	codex.clear()
	var cx: Array = d.get("codex", [])
	for c in cx:
		codex.append(String(c))
	items_seen.clear()
	for c in d.get("items_seen", []):
		items_seen.append(String(c))
	places_seen.clear()
	for c in d.get("places_seen", []):
		places_seen.append(String(c))
	flags.clear()
	var fl: Dictionary = d.get("flags", {})
	for k in fl:
		flags[String(k)] = fl[k]
