extends Control
## Game —— 把剧本引擎接到表现层。
##
## 层级（从下往上）：
##   BgLayer → CastLayer → DialogueBox → Hud → 结算/回顾覆盖层
## 玩家操作：空格/单击推进、Auto、回顾、存档、Esc 菜单。

const AUTO_DELAY := 1.35

var _bg: BgLayer
var _cast: CastLayer
var _dbox: DialogueBox
var _hud: Hud
var _toast_layer: Control
var _review: Control
var _end_layer: Control
var _pause_menu: Control

var _auto := false
var _review_open := false
var _ended := false
var _pending_opts: Array = []


func _ready() -> void:
	set_anchors_preset(Control.PRESET_FULL_RECT)
	_build()
	_wire()
	I18n.lang_changed.connect(_on_lang_changed)
	# 读档 or 新开
	var resuming := GameState.chapter != ""
	if not resuming:
		GameState.reset()
	await get_tree().process_frame
	if resuming:
		Story.start(GameState.chapter, GameState.act, GameState.node)
	else:
		Story.start(Story.first_chapter_id())
	_hud.refresh_all()


func _build() -> void:
	_bg = BgLayer.new()
	_bg.set_anchors_preset(Control.PRESET_FULL_RECT)
	add_child(_bg)

	_cast = CastLayer.new()
	_cast.set_anchors_preset(Control.PRESET_FULL_RECT)
	add_child(_cast)

	_dbox = DialogueBox.new()
	_dbox.set_anchors_preset(Control.PRESET_FULL_RECT)
	add_child(_dbox)

	_hud = Hud.new()
	_hud.set_anchors_preset(Control.PRESET_FULL_RECT)
	add_child(_hud)

	_toast_layer = Control.new()
	_toast_layer.set_anchors_preset(Control.PRESET_FULL_RECT)
	_toast_layer.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(_toast_layer)

	_review = ReviewPanel.new()
	_review.set_anchors_preset(Control.PRESET_FULL_RECT)
	_review.visible = false
	add_child(_review)

	_end_layer = ChapterEnd.new()
	_end_layer.set_anchors_preset(Control.PRESET_FULL_RECT)
	_end_layer.visible = false
	add_child(_end_layer)


func _wire() -> void:
	Story.line.connect(_on_line)
	Story.enter.connect(_on_enter)
	Story.leave.connect(_on_leave)
	Story.ask.connect(_on_ask)
	Story.bg_change.connect(_on_bg)
	Story.bgm_change.connect(func(id: String): Audio.play_bgm(id))
	Story.sfx_play.connect(func(id: String): Audio.play_sfx(id))
	Story.shake.connect(func(v: float): _bg.shake(v))
	Story.flash.connect(func(): _bg.flash())
	Story.affinity_pop.connect(_on_aff_pop)
	Story.codex_pop.connect(_on_codex_pop)
	Story.item_pop.connect(_on_item_pop)
	Story.act_ended.connect(_on_act_ended)
	Story.chapter_finished.connect(_on_chapter_finished)

	_dbox.advanced.connect(_on_advanced)
	_dbox.act_chosen.connect(_on_act_chosen)

	_hud.sig_auto.connect(_toggle_auto)
	_hud.sig_save.connect(_do_save)
	_hud.sig_log.connect(_open_review)
	_hud.sig_menu.connect(_open_pause)

	_review.closed.connect(_close_review)
	_end_layer.sig_back.connect(_back_to_title)
	_end_layer.sig_next.connect(_goto_next_chapter)
	Story.stage_clear.connect(func(): _cast.clear_all())


# --------------------------------------------------------------- 剧本回调
func _on_line(text: String, who: String) -> void:
	_cast.set_speaker(who)
	_dbox.show_line(text, who)


func _on_enter(who: String, side: String, fx: String) -> void:
	_cast.enter(who, side, fx)


func _on_leave(who: String) -> void:
	_cast.leave(who)


func _on_ask(opts: Array) -> void:
	_pending_opts = opts
	_dbox.show_act(opts)
	# 姿态选完、层收起之后再补播被压住的飘字
	await get_tree().create_timer(0.25).timeout
	if not _dbox.is_waiting_act() and not _toast_queue.is_empty() and not _toast_busy:
		_drain_toasts()


func _on_bg(id: String, fx: String) -> void:
	_bg.set_bg(id, fx)
	_hud.set_place(id)
	# 到过即入册（场景图鉴）
	if GameState.unlock_place(id):
		_toast(I18n.t("place_unlocked") + "  " + Story.place_name(id), G.QING)


func _on_aff_pop(who: String, v: int) -> void:
	_hud.refresh_affinity()
	_toast("+" + str(v) + "  " + Story.char_name(who), G.GOLD)


func _on_codex_pop(who: String) -> void:
	if not Story.in_codex(who):
		return
	_toast(I18n.t("codex_unlocked") + "  " + Story.char_name(who), G.QING)


func _on_item_pop(id: String) -> void:
	_toast(I18n.t("item_unlocked") + "  " + Story.item_name(id), G.GOLD)


func _on_advanced() -> void:
	Story.advance()


## DialogueBox 只回传选中项；Story 需要完整 opts 来校验下标
func _on_act_chosen(i: int, _opt: Dictionary) -> void:
	Story.choose_act(i, _pending_opts)


func _on_act_ended(end_text: String) -> void:
	_ended = true
	_show_end(end_text)


func _on_chapter_finished() -> void:
	_ended = true
	_show_end("")


# --------------------------------------------------------------- 交互
## 按住 Ctrl 快进 —— 每 SKIP_INTERVAL 秒推进一步：
##   正在打字 → 先把这句补完；读完 → 立刻下一句。
## 遇到「姿态三选一」会停下（那是玩家要做的决定，不能替玩家选）；
## 回顾面板 / 暂停菜单 / 章节结算时也不生效。
const SKIP_INTERVAL := 0.04
var _skip_acc := 0.0


func _process(delta: float) -> void:
	_tick_fast_skip(delta, Input.is_key_pressed(KEY_CTRL))


func _tick_fast_skip(delta: float, held: bool) -> void:
	if _ended or _review_open:
		_skip_acc = 0.0
		return
	if _pause_menu != null and is_instance_valid(_pause_menu):
		_skip_acc = 0.0
		return
	if not held:
		_skip_acc = 0.0
		return
	if _dbox == null or _dbox.is_waiting_act():
		_skip_acc = 0.0
		return
	_skip_acc += delta
	if _skip_acc < SKIP_INTERVAL:
		return
	_skip_acc = 0.0
	_dbox.tap()


func _unhandled_input(e: InputEvent) -> void:
	if _ended:
		return
	if _review_open:
		if e.is_action_pressed("ui_cancel") or e.is_action_pressed("ui_accept"):
			_close_review()
			get_viewport().set_input_as_handled()
		return

	if e.is_action_pressed("ui_accept"):
		if _pause_menu != null and is_instance_valid(_pause_menu):
			return
		_dbox.tap()
		get_viewport().set_input_as_handled()
		return

	if e is InputEventMouseButton and e.pressed \
			and e.button_index == MOUSE_BUTTON_LEFT:
		if _pause_menu != null and is_instance_valid(_pause_menu):
			return
		if not _dbox.is_waiting_act():
			_dbox.tap()
			get_viewport().set_input_as_handled()
		return

	if e is InputEventKey and e.pressed and not e.echo:
		match e.keycode:
			KEY_A:
				_toggle_auto()
			KEY_L:
				_open_review()
			KEY_F5:
				_do_save()
			KEY_ESCAPE:
				_open_pause()


func _toggle_auto() -> void:
	_auto = not _auto
	_dbox.set_auto(_auto)
	_hud.set_auto(_auto)


func _do_save() -> void:
	if SaveSys.save_game(0):
		_toast(I18n.t("saved") + "  " + Story.act_title(), G.GOLD)


func _open_review() -> void:
	_review_open = true
	_review.open(_dbox.get_log())
	_dbox.set_auto(false)


func _close_review() -> void:
	_review_open = false
	_review.close()
	_dbox.set_auto(_auto)


func _open_pause() -> void:
	if _pause_menu != null and is_instance_valid(_pause_menu):
		return
	_pause_menu = PauseMenu.new()
	_pause_menu.set_anchors_preset(Control.PRESET_FULL_RECT)
	_pause_menu.sig_resume.connect(func():
		_pause_menu.queue_free()
		_pause_menu = null)
	_pause_menu.sig_save.connect(_do_save)
	_pause_menu.sig_title.connect(_back_to_title)
	add_child(_pause_menu)


func _back_to_title() -> void:
	Story.stop()
	get_tree().change_scene_to_file("res://scenes/Title.tscn")


# --------------------------------------------------------------- 章末
func _show_end(end_text: String) -> void:
	_dbox.set_auto(false)
	# 结算页是全屏的「终」页：游戏内的对话框 / HUD / 立绘 / 飘字都要让位。
	# 之前只盖了一层半透明底，正文和 HUD 从底下透出来，字压字读不清。
	_dbox.visible = false
	_hud.visible = false
	_cast.clear_all()
	_toast_layer.visible = false
	_end_layer.open(end_text, GameState.to_dict(), Story)


func _on_lang_changed(_l: String) -> void:
	_hud.refresh_text()


## 章末「下一章」：好感 / 道心 / 图鉴全部带走，只换剧本。
## 结算页盖住的那几层要还原，否则下一章是瞎的。
func _goto_next_chapter() -> void:
	var nid := Story.next_chapter_id()
	if nid == "":
		return
	_end_layer.visible = false
	_dbox.visible = true
	_hud.visible = true
	_toast_layer.visible = true
	_toast_queue.clear()
	_ended = false
	Story.load_chapter(nid)
	_hud.refresh_all()
	_dbox.set_auto(_auto)


# --------------------------------------------------------------- 飘字
## 飘字要「排队」而不是「叠印」：同一时刻最多一条在飞，新的接在后面往上顶。
## 之前 codex_pop 与 affinity_pop 挨着触发，两行字直接压成一团。
var _toast_queue: Array = []
var _toast_busy := false


func _toast(text: String, col: Color) -> void:
	# 姿态层出现时，飘字会让位（两者都在画面上半部，会撞）
	if _dbox != null and _dbox.is_waiting_act():
		return
	_toast_queue.append({"text": text, "col": col})
	if not _toast_busy:
		_drain_toasts()


func _drain_toasts() -> void:
	if _toast_queue.is_empty():
		_toast_busy = false
		return
	# 姿态层在场时暂缓：两者都占画面上半部，硬挤会字压字
	if _dbox != null and _dbox.is_waiting_act():
		_toast_busy = false
		return
	_toast_busy = true
	var item: Dictionary = _toast_queue.pop_front()

	var l := Label.new()
	l.text = String(item["text"])
	l.add_theme_font_override("font", G.serif())
	l.add_theme_font_size_override("font_size", G.FS_SMALL)
	l.add_theme_color_override("font_color", item["col"])
	l.add_theme_color_override("font_shadow_color", Color(0, 0, 0, 0.85))
	l.add_theme_constant_override("shadow_offset_x", 2)
	l.add_theme_constant_override("shadow_offset_y", 2)
	l.add_theme_constant_override("shadow_outline_size", 6)
	l.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_toast_layer.add_child(l)
	await get_tree().process_frame
	l.position = Vector2(size.x * 0.5 - l.size.x * 0.5, size.y * 0.055)
	l.modulate.a = 0.0
	var tw := create_tween().set_parallel(true)
	tw.tween_property(l, "modulate:a", 1.0, 0.16)
	tw.tween_property(l, "position:y", l.position.y - 22.0, 0.75)
	await tw.finished
	await get_tree().create_timer(0.10).timeout
	var tw2 := create_tween()
	tw2.tween_property(l, "modulate:a", 0.0, 0.28)
	await tw2.finished
	l.queue_free()
	_drain_toasts()


# --------------------------------------------------------------- 自检
func probe() -> Dictionary:
	return {
		"bg": _bg.current(),
		"cast": _cast.probe(),
		"dialogue": _dbox.probe(),
		"affinity": GameState.affinity.duplicate(),
		"dao": GameState.dao.duplicate(),
		"act": Story.act_id(),
		"chapter": Story.chapter_id(),
		"node": Story.node_index(),
		"ended": _ended,
	}
