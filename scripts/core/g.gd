extends Node
## 全局单例 G —— 主题、字体、常量。所有 UI 从这里取，不各写一套。

# ---- 主题色（与 tools/gen_ui.py 的调色板一致）----
const INK := Color("#0e0f13")
const INK2 := Color("#181a21")
const INK3 := Color("#242730")
const LINE := Color("#4e4a3e")
const GOLD := Color("#c4a46a")
const GOLD_DIM := Color("#806a44")
const MI_BAI := Color("#e8e0d0")
const ZHU := Color("#b03e30")
const QING := Color("#568a8c")
const DIM := Color("#8d8a80")

# ---- 路径 ----
const P_UI := "res://assets/ui/"

## 剧本包 —— 每个包裹一套剧情、人物、立绘与背景。
## 换包只改 pack_id，引擎与 UI 一行都不用动。
## 包目录约定：assets/<pack>/portrait/  assets/<pack>/bg/
##           data/packs/<pack>/{characters,chapters}.json + story/*.json
const PACK_DEFAULT := "fantasy"
var pack_id := PACK_DEFAULT

func _pack_root(sub: String) -> String:
	return "res://assets/%s/%s/" % [pack_id, sub]

## 立绘目录（按当前包）
func P_PORTRAIT() -> String:
	return _pack_root("portrait")

## 背景目录（按当前包）
func P_BG() -> String:
	return _pack_root("bg")

## 道具图标目录（按当前包）
func P_ITEMS() -> String:
	return _pack_root("items")

## 字体：优先用工程内自带的（若存在），否则回落到系统已装字体。
## 仓库里**不分发**商业字体（华文行楷等有版权），所以默认路径留空 = 走系统。
## 本地开发想用自带字体时，把 ttf 丢进 assets/fonts/ 即可自动生效。
const P_FONT_SERIF := "res://assets/fonts/NotoSerifSC-VF.ttf"
const P_FONT_BRUSH := "res://assets/fonts/STXINGKA.TTF"

# ---- 字号（相对设计分辨率 1600x900，UI 用 canvas_items 拉伸）----
const FS_TITLE := 64
const FS_H1 := 40
const FS_H2 := 30
const FS_BODY := 26
const FS_SMALL := 20
const FS_TINY := 16

var _serif: Font
var _brush: Font
var _logo_tex: Texture2D
var _logo_failed := false


func _ready() -> void:
	_serif = _load_font(P_FONT_SERIF)
	_brush = _load_font(P_FONT_BRUSH)


func _load_font(p: String) -> Font:
	if ResourceLoader.exists(p):
		var f := load(p)
		if f is Font:
			return f
	var sys := SystemFont.new()
	sys.font_names = PackedStringArray(
		["Noto Serif SC", "Source Han Serif SC", "SimSun", "Microsoft YaHei"])
	return sys


func serif() -> Font:
	return _serif if _serif != null else ThemeDB.fallback_font


func brush() -> Font:
	return _brush if _brush != null else serif()


## 有 logo 用 logo，没有返回 null（调用方据此降级为纯文字，结构不变）
func logo_tex() -> Texture2D:
	if _logo_failed:
		return null
	if _logo_tex == null:
		var p := P_UI + "logo.png"
		if ResourceLoader.exists(p):
			_logo_tex = load(p)
		else:
			_logo_failed = true
	return _logo_tex


func tex(path: String) -> Texture2D:
	if ResourceLoader.exists(path):
		var t := load(path)
		if t is Texture2D:
			return t
	return null


## 九宫格 TextureRect / StyleBox 的通用工厂
func sb_panel(path: String, margin: int, tint := Color.WHITE) -> StyleBoxTexture:
	var t := tex(P_UI + path)
	var sb := StyleBoxTexture.new()
	if t != null:
		sb.texture = t
		sb.texture_margin_left = margin
		sb.texture_margin_top = margin
		sb.texture_margin_right = margin
		sb.texture_margin_bottom = margin
	sb.modulate_color = tint
	return sb


func sb_empty() -> StyleBoxEmpty:
	return StyleBoxEmpty.new()


## 一对「普通/悬浮」按钮样式
func style_button(b: Button, fs := FS_BODY) -> void:
	b.add_theme_font_override("font", serif())
	b.add_theme_font_size_override("font_size", fs)
	b.add_theme_color_override("font_color", MI_BAI)
	b.add_theme_color_override("font_hover_color", Color("#fff6e4"))
	b.add_theme_color_override("font_pressed_color", GOLD)
	b.add_theme_color_override("font_focus_color", MI_BAI)
	b.add_theme_color_override("font_disabled_color", DIM)
	var normal := sb_panel("btn_n.png", 18)
	var hover := sb_panel("btn_h.png", 18)
	b.add_theme_stylebox_override("normal", normal)
	b.add_theme_stylebox_override("hover", hover)
	b.add_theme_stylebox_override("pressed", hover)
	b.add_theme_stylebox_override("focus", normal)
	b.add_theme_stylebox_override("disabled", normal)
