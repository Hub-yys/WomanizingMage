extends Node
## 音频 —— 不加载任何音频文件也能跑（缺失音源时全部静默，不报错）。
## 现在还没有 BGM/SFX 素材，但这层必须先把接口钉死，后面丢文件进来就出声。

const BGM_DIR := "res://assets/audio/bgm/"
const SFX_DIR := "res://assets/audio/sfx/"

const BGM_NAMES := ["main", "quiet", "tense", "battle", "sorrow"]
const SFX_NAMES := ["door", "rain", "sword", "hit", "footstep",
	"wind", "bell", "flame", "heartbeat", "click"]

var _bgm: AudioStreamPlayer
var _sfx_pool: Array[AudioStreamPlayer] = []
var _bgm_cache: Dictionary = {}
var _sfx_cache: Dictionary = {}
var _cur_bgm := ""
var _fade_tween: Tween


func _ready() -> void:
	_bgm = AudioStreamPlayer.new()
	_bgm.bus = "Master"
	add_child(_bgm)
	for i in 6:
		var p := AudioStreamPlayer.new()
		p.bus = "Master"
		add_child(p)
		_sfx_pool.append(p)
	_scan()


func _scan() -> void:
	var exts: Array[String] = [".ogg", ".wav", ".mp3"]
	for n in BGM_NAMES:
		for ext in exts:
			var p: String = BGM_DIR + n + ext
			if ResourceLoader.exists(p):
				_bgm_cache[n] = load(p)
				break
	for n in SFX_NAMES:
		for ext in exts:
			var p: String = SFX_DIR + n + ext
			if ResourceLoader.exists(p):
				_sfx_cache[n] = load(p)
				break


func has_bgm(id: String) -> bool:
	return _bgm_cache.has(id)


func has_sfx(id: String) -> bool:
	return _sfx_cache.has(id)


func count() -> Vector2i:
	return Vector2i(_bgm_cache.size(), _sfx_cache.size())


# --------------------------------------------------------------- 播放
func play_bgm(id: String, fade := 0.8) -> void:
	if id == _cur_bgm:
		return
	if id == "none" or id == "":
		stop_bgm(fade)
		return
	if not has_bgm(id):
		# 没有素材：静默换标记，不报错
		_cur_bgm = id
		_bgm.stop()
		return
	_cur_bgm = id
	if _fade_tween != null and _fade_tween.is_valid():
		_fade_tween.kill()
	if _bgm.playing:
		_fade_tween = create_tween()
		_fade_tween.tween_property(_bgm, "volume_db", -40.0, fade * 0.5)
		_fade_tween.tween_callback(func():
			_bgm.stream = _bgm_cache[id]
			_bgm.volume_db = -40.0
			_bgm.play())
		_fade_tween.tween_property(_bgm, "volume_db", _target_db(), fade * 0.5)
	else:
		_bgm.stream = _bgm_cache[id]
		_bgm.volume_db = _target_db()
		_bgm.play()


func stop_bgm(fade := 0.8) -> void:
	_cur_bgm = ""
	if not _bgm.playing:
		return
	if _fade_tween != null and _fade_tween.is_valid():
		_fade_tween.kill()
	_fade_tween = create_tween()
	_fade_tween.tween_property(_bgm, "volume_db", -40.0, fade)
	_fade_tween.tween_callback(_bgm.stop)


func play_sfx(id: String, pitch := 1.0) -> void:
	if not has_sfx(id):
		return
	for p in _sfx_pool:
		if not p.playing:
			p.stream = _sfx_cache[id]
			p.pitch_scale = pitch
			p.volume_db = _target_db()
			p.play()
			return


func _target_db() -> float:
	if bool(SaveSys.settings.get("mute", false)):
		return -80.0
	var v := float(SaveSys.settings.get("volume", 1.0))
	if v <= 0.001:
		return -80.0
	return linear_to_db(v)


## 音量/静音变化后调用
func refresh_volume() -> void:
	if _bgm.playing:
		_bgm.volume_db = _target_db()
	for p in _sfx_pool:
		if p.playing:
			p.volume_db = _target_db()
