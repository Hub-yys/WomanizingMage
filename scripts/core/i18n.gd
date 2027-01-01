extends Node
## 双语（简中 / English）。一张字典 + 一个当前语言变量，不引入整套本地化系统。
## 漏翻直接暴露 key，不静默返回空白。

signal lang_changed(lang: String)

const STRINGS := {
	# --- 主菜单
	"menu_start": {"zh": "开始游戏", "en": "New Game"},
	"menu_continue": {"zh": "继续旅程", "en": "Continue"},
	"menu_continue_wuxia": {"zh": "继续行程", "en": "Continue"},
	"menu_codex": {"zh": "人物图鉴", "en": "Codex"},
	"menu_settings": {"zh": "设置", "en": "Settings"},
	"menu_quit": {"zh": "退出游戏", "en": "Quit"},
	"menu_quit_wuxia": {"zh": "退出江湖", "en": "Quit"},
	"menu_back": {"zh": "返回", "en": "Back"},
	"menu_empty_save": {"zh": "尚无可续的行程", "en": "No journey to resume"},
	# --- 标题
	"game_title": {"zh": "凤凰", "en": "PHOENIX"},
	"game_sub": {"zh": "逸剑风云决", "en": "Wandering Sword"},
	"game_tagline": {"zh": "一入江湖，风雨皆身", "en": "Enter the jianghu, and the storm is yours"},
	# --- 设置
	"set_language": {"zh": "语言", "en": "Language"},
	"set_window": {"zh": "窗口模式", "en": "Window Mode"},
	"set_windowed": {"zh": "窗口", "en": "Windowed"},
	"set_fullscreen": {"zh": "全屏", "en": "Fullscreen"},
	"set_volume": {"zh": "音量", "en": "Volume"},
	"set_heading": {"zh": "设置", "en": "Settings"},
	# --- 游戏内
	"hud_affinity": {"zh": "好感", "en": "Bond"},
	"hud_dao": {"zh": "道心", "en": "Dao"},
	"hud_chapter": {"zh": "章节", "en": "Chapter"},
	"hud_menu": {"zh": "菜单", "en": "Menu"},
	"hud_save": {"zh": "存档", "en": "Save"},
	"hud_auto": {"zh": "自动", "en": "Auto"},
	"hud_log": {"zh": "回顾", "en": "Log"},
	"hint_continue": {"zh": "空格 / 单击 继续 · 按住 Ctrl 快进", "en": "Space / Click · Hold Ctrl to skip"},
	"hint_auto_on": {"zh": "自动播放中", "en": "Auto playing"},
	"act_choose": {"zh": "你要如何回应？", "en": "How do you respond?"},
	"act_ask": {"zh": "追问", "en": "Press"},
	"act_listen": {"zh": "倾听", "en": "Listen"},
	"act_strike": {"zh": "出手", "en": "Strike"},
	# --- 道心
	"dao_xia": {"zh": "侠", "en": "Chivalry"},
	"dao_ren": {"zh": "忍", "en": "Endurance"},
	"dao_kuang": {"zh": "狂", "en": "Fury"},
	# --- 结算
	"end_title": {"zh": "本章终", "en": "Chapter End"},
	"end_dao": {"zh": "道心所向", "en": "Path Taken"},
	"end_aff": {"zh": "羁绊", "en": "Bonds"},
	"end_back": {"zh": "返回主菜单", "en": "Back to Title"},
	"end_next": {"zh": "下一章", "en": "Next Chapter"},
	"end_continue_hint": {"zh": "后续章节制作中", "en": "Further chapters in production"},
	# --- 图鉴
	"codex_title": {"zh": "人物图鉴", "en": "Character Codex"},
	"codex_locked": {"zh": "尚未相识", "en": "Not yet met"},
	"codex_count": {"zh": "已识 %d / %d", "en": "Met %d / %d"},
	"codex_aff": {"zh": "好感", "en": "Bond"},
	"codex_faction": {"zh": "门派", "en": "Faction"},
	"codex_age": {"zh": "年岁", "en": "Age"},
	# --- 图鉴（三分类）
	"codex_tab_char": {"zh": "角色", "en": "Characters"},
	"codex_tab_item": {"zh": "道具", "en": "Items"},
	"codex_tab_place": {"zh": "场景", "en": "Places"},
	"codex_empty": {"zh": "尚未收集任何条目", "en": "Nothing collected yet"},
	"codex_locked_hint": {"zh": "继续推进剧情，才能翻阅这一页。", "en": "Advance the story to unlock."},
	"codex_rarity": {"zh": "品阶", "en": "Rarity"},
	"codex_effect": {"zh": "效果", "en": "Effect"},
	"codex_source": {"zh": "来历", "en": "Source"},
	"codex_chapter": {"zh": "章节", "en": "Chapter"},
	"codex_item_type_weapon": {"zh": "武器", "en": "Weapon"},
	"codex_item_type_armor": {"zh": "防具", "en": "Armor"},
	"codex_item_type_accessory": {"zh": "饰品", "en": "Accessory"},
	"codex_item_type_consumable": {"zh": "消耗品", "en": "Consumable"},
	"codex_item_type_money": {"zh": "货币", "en": "Currency"},
	"codex_item_type_key": {"zh": "关键物", "en": "Key Item"},
	"codex_item_type_misc": {"zh": "杂物", "en": "Misc"},
	"item_unlocked": {"zh": "收录入册", "en": "Item recorded"},
	"place_unlocked": {"zh": "足迹新增", "en": "New place recorded"},
	# --- 通用
	"common_ok": {"zh": "确定", "en": "OK"},
	"common_yes": {"zh": "是", "en": "Yes"},
	"common_no": {"zh": "否", "en": "No"},
	"saved": {"zh": "已存档", "en": "Saved"},
	"loaded": {"zh": "已读档", "en": "Loaded"},
	"codex_unlocked": {"zh": "人物入册", "en": "Added to codex"},
	"newgame_confirm": {"zh": "重新开始将覆盖当前进度，确定？", "en": "Start over? Current progress will be lost."},
}

var lang := "zh"


func _ready() -> void:
	# 默认跟随系统；读不到就简中
	var sys_loc := OS.get_locale_language()
	if sys_loc != "" and sys_loc != "zh":
		lang = "en"


func set_lang(l: String) -> void:
	if l == lang:
		return
	lang = l
	lang_changed.emit(lang)


func toggle_lang() -> void:
	set_lang("en" if lang == "zh" else "zh")


## 漏翻 -> 返回 key 本身（一眼能看出哪句没翻）
func t(key: String) -> String:
	var row = STRINGS.get(key)
	if typeof(row) != TYPE_DICTIONARY:
		return key
	return String(row.get(lang, key))


## 带格式化的版本
func tf(key: String, a) -> String:
	return t(key) % a
