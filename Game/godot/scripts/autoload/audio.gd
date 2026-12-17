extends Node
## 动态音乐 + 音效。
## 每个地方一首自己的曲子（策划案 33）：标题、安全屋、走廊、每个房子的战斗曲、Boss、终局 Boss。
## 一首曲子 = 一组分轨，长度完全一样（16 小节），同时播放，按战况淡入淡出：
##   强度 0 旋律 + 和声 → 1 加心跳/房间声 → 2 加低音 → 3 加紧张弦乐 → 4 加鼓。
## 每个英雄有自己的乐器分轨：行动时在下一拍"卡点"切进来，持续几小节后退出；火01 狂怒期间唢呐一直在。
## 换地方 = 换曲子：旧的一组淡出，新的一组从头淡入。哪里放哪首、各强度的音量写在 data/music.json。

const THEMES_PATH := "res://assets/audio/themes.json"
const CFG_PATH := "res://data/music.json"
const MUSIC_DIR := "res://assets/audio/music/"
const SFX_DIR := "res://assets/audio/sfx/"
const HERO_LAYER := {"fire01": "h_fire", "poison01": "h_poison", "water01": "h_water", "elec01": "h_elec", "frost01": "h_water", "wax01": "h_fire", "grass01": "h_poison", "wind01": "h_elec", "train01": "h_fire", "bubble01": "h_water", "tooth01": "h_elec", "doll01": "h_poison"}
## data/music.json 读不到时的兜底（和以前的摇篮曲分层一样）
const DEFAULT_LEVELS := [
	{"lead": 1.0, "pad": 0.75},
	{"lead": 0.85, "pad": 0.9, "pulse": 0.7},
	{"lead": 0.35, "pad": 0.8, "pulse": 0.9, "bass": 0.85},
	{"lead": 0.0, "pad": 0.7, "pulse": 1.0, "bass": 1.0, "high": 0.9},
	{"lead": 0.0, "pad": 0.6, "pulse": 1.0, "bass": 1.0, "high": 1.0, "drums": 1.0},
]

var themes := {}         # 曲名 -> {bpm, shift, stems: {分轨角色: 路径}}
var cfg := {}
var theme := ""          # 正在放的曲子
var theme_t0 := 0.0      # 它开始的时刻（clock）
var bpm := 90.0
var beat_len := 60.0 / 90.0
var shift := 0           # 这首曲子离 D 几个半音（一次性的 stinger 按它升降调）
var players := {}        # 分轨角色 -> AudioStreamPlayer（当前曲子）
var target := {}         # 分轨角色 -> 0..1
var cur := {}
var fading: Array = []   # 淡出中的旧曲子：[{players, cur, f}]
var hero_until := {}     # 分轨角色 -> 截止时间（秒）
var hero_hold := {}      # 分轨角色 -> 常驻（狂怒）
var intensity := 0
var master_music := 0.85
var duck := 0.0
var sfx_pool: Array = []
var cache := {}
var clock := 0.0
var started := false
var log_cues := false
var _rec: AudioEffectRecord

## 自测：把总线输出录成 WAV
func rec_start() -> void:
	if _rec == null:
		_rec = AudioEffectRecord.new()
		AudioServer.add_bus_effect(0, _rec, AudioServer.get_bus_effect_count(0))
	_rec.set_recording_active(true)
	print("REC start t=%.3f beat=%.4f" % [clock, beat_pos()])

func rec_stop(path: String) -> void:
	if _rec == null: return
	_rec.set_recording_active(false)
	var w := _rec.get_recording()
	if w: w.save_to_wav(path)

func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	_make_bus("Music", -9.0)
	_make_bus("SFX", -2.0)
	# 总线限幅：音乐、卡点乐句、打击音效叠在一起也不削波
	var lim := AudioEffectHardLimiter.new()
	lim.ceiling_db = -1.0
	lim.pre_gain_db = 0.0
	AudioServer.add_bus_effect(0, lim)
	_t0 = Time.get_ticks_usec() / 1000000.0
	_last = _t0
	themes = _json(THEMES_PATH).get("themes", {})
	cfg = _json(CFG_PATH)
	for i in 16:
		var p := AudioStreamPlayer.new()
		p.bus = "SFX"
		add_child(p)
		sfx_pool.append(p)

func _json(path: String) -> Dictionary:
	var f := FileAccess.open(path, FileAccess.READ)
	if f == null: return {}
	var d = JSON.parse_string(f.get_as_text())
	return d if d is Dictionary else {}

func _make_bus(bus_name: String, db: float) -> void:
	if AudioServer.get_bus_index(bus_name) != -1: return
	AudioServer.add_bus()
	var i := AudioServer.bus_count - 1
	AudioServer.set_bus_name(i, bus_name)
	AudioServer.set_bus_send(i, "Master")
	AudioServer.set_bus_volume_db(i, db)
	if bus_name == "Music":
		var comp := AudioEffectCompressor.new()
		comp.threshold = -14.0; comp.ratio = 3.0
		AudioServer.add_bus_effect(i, comp)

func _stream(path: String):
	if cache.has(path): return cache[path]
	var st = null
	if ResourceLoader.exists(path): st = load(path)
	cache[path] = st
	return st

## 音乐分轨不进 cache：换了曲子，旧的放完淡出就能释放
func _music_stream(path: String):
	if not ResourceLoader.exists(path): return null
	var st = load(path)
	if st is AudioStreamWAV:
		st.loop_mode = AudioStreamWAV.LOOP_FORWARD
		st.loop_begin = 0
		st.loop_end = int(round(st.get_length() * st.mix_rate))
	elif st is AudioStreamOggVorbis:
		st.loop = true
		st.loop_offset = 0.0
	return st

# ---------------------------------------------------------------- 选曲
## 地方 -> 曲名（data/music.json 的 places）：title / safehouse / corridor / battle / boss / final_boss
func theme_for_place(place: String) -> String:
	return str(cfg.get("places", {}).get(place, place))

## 一场战斗放哪首：房子的战斗曲；Boss 战放 Boss 曲，终局房间（后院/屋顶/门外的路）的 Boss 放终局曲；
## 故障房的 Boss 还是故障房的曲子
func theme_for_battle(L: Dictionary) -> String:
	var room := str(L.get("room_type", ""))
	var houses: Dictionary = cfg.get("houses", {})
	var boss: bool = str(L.get("goal", "")) == "boss" or str(L.get("id", "")).begins_with("boss_")
	if boss and not cfg.get("boss_keeps_house_theme", []).has(room):
		var final_room: bool = room != "" and bool(Expedition.ROOMS.get(room, {}).get("final", false))
		return theme_for_place("final_boss" if final_room else "boss")
	if houses.has(room): return str(houses[room])
	return theme_for_place("battle")

func play_place(place: String) -> void:
	play_theme(theme_for_place(place))

func play_battle(L: Dictionary) -> void:
	play_theme(theme_for_battle(L))

## 换曲：旧的一组淡出（刚开始放不到半秒的直接停，比如安全屋一进来就被标题盖掉），新的一组从头淡入
func play_theme(id: String) -> void:
	if not themes.has(id): id = theme_for_place("battle")
	if id == theme or not themes.has(id): return
	if not players.is_empty():
		if Time.get_ticks_usec() / 1000000.0 - _t0 - theme_t0 < 0.5:
			for p in players.values(): p.queue_free()
		else:
			fading.append({"players": players, "cur": cur, "f": 1.0})
	var T: Dictionary = themes[id]
	theme = id
	theme_t0 = Time.get_ticks_usec() / 1000000.0 - _t0
	bpm = float(T.get("bpm", 90)); beat_len = 60.0 / bpm
	shift = int(T.get("shift", 0))
	players = {}; target = {}; cur = {}
	for role in T.get("stems", {}):
		var st = _music_stream(str(T["stems"][role]))
		if st == null: continue
		var p := AudioStreamPlayer.new()
		p.stream = st
		p.bus = "Music"
		p.volume_db = -80.0
		add_child(p)
		players[role] = p
		target[role] = 0.0
		cur[role] = 0.0
	started = true
	for p in players.values(): p.play()
	set_intensity(intensity)

## 以前的入口：还没放任何曲子就放默认的战斗曲
func start_music() -> void:
	if theme == "": play_theme(theme_for_place("battle"))

var _t0 := 0.0
var _last := 0.0
func _process(_delta: float) -> void:
	var now := Time.get_ticks_usec() / 1000000.0
	var delta := now - _last
	_last = now
	clock = now - _t0
	duck = maxf(0.0, duck - delta * 1.2)
	var fade_in := maxf(0.1, float(cfg.get("fade_in", 1.6)))
	var fade_out := maxf(0.1, float(cfg.get("fade_out", 2.4)))
	var gain := master_music * (1.0 - 0.45 * duck)
	for n in players:
		var t: float = target[n]
		if n.begins_with("h_"):
			var on: bool = hero_hold.get(n, false) or clock < hero_until.get(n, -1.0)
			t = 1.0 if on else 0.0
			# 卡点：切进来要快（0.06 秒），退出要慢（两小节）
			var speed := 16.0 if t > cur[n] else 0.35
			cur[n] = move_toward(cur[n], t, delta * speed)
		else:
			cur[n] = move_toward(cur[n], t, delta * (1.0 / fade_in if cur[n] < t else 0.45))
		players[n].volume_db = linear_to_db(maxf(cur[n] * gain, 0.0001))
	for i in range(fading.size() - 1, -1, -1):
		var fs: Dictionary = fading[i]
		fs["f"] = maxf(0.0, fs["f"] - delta / fade_out)
		for n in fs["players"]:
			fs["players"][n].volume_db = linear_to_db(maxf(fs["cur"][n] * fs["f"] * fs["f"] * gain, 0.0001))
		if fs["f"] <= 0.0:
			for p in fs["players"].values(): p.queue_free()
			fading.remove_at(i)

## 当前处在第几拍（浮点）
func beat_pos() -> float:
	for n in players:
		var p: AudioStreamPlayer = players[n]
		if p.playing:
			return (p.get_playback_position() + AudioServer.get_time_since_last_mix() - AudioServer.get_output_latency()) / beat_len
	return clock / beat_len

func time_to_beat(div := 1.0) -> float:
	var b := beat_pos() * div
	var t: float = (ceil(b + 0.02) - b) / div * beat_len
	return t

## 这首曲子各强度的音量表（data/music.json：theme_levels 里有就用它的，没有用通用的 levels）
func levels() -> Array:
	var tl: Dictionary = cfg.get("theme_levels", {})
	if tl.has(theme): return tl[theme]
	return cfg.get("levels", DEFAULT_LEVELS)

func set_intensity(level: int) -> void:
	var LV := levels()
	intensity = clampi(level, 0, 4)
	var L: Dictionary = LV[mini(intensity, LV.size() - 1)]
	for n in players:
		if not n.begins_with("h_"):
			target[n] = float(L.get(n, 0.0))

## 直接给常驻分轨定音量（按分轨角色：lead / pad / color ...）；没写的分轨淡出。set_intensity 会盖掉它
func set_mix(mix: Dictionary) -> void:
	for n in players:
		if not n.begins_with("h_"):
			target[n] = float(mix.get(n, 0.0))

## 英雄行动：下一拍切进它的乐器，持续 bars 小节（这首曲子没有英雄分轨就什么也不做）
func hero_cue(kind: String, bars := 4.0) -> void:
	var n: String = HERO_LAYER.get(kind, "")
	if n == "" or not players.has(n): return
	_cue_on_beat(n, bars, 0)

## 等到下一拍再进；如果卡顿让计时器晚到了（离拍点超过 0.08 拍），就再等下一拍
func _cue_on_beat(n: String, bars: float, tries: int) -> void:
	var wait := time_to_beat()
	get_tree().create_timer(wait, true, false, true).timeout.connect(func():
		var b := beat_pos()
		var off: float = b - round(b)
		if absf(off) > 0.08 and tries < 3:
			_cue_on_beat(n, bars, tries + 1)
			return
		if log_cues: print("CUE hero ", n, " t=%.3f beat=%.3f" % [clock, b])
		hero_until[n] = maxf(hero_until.get(n, 0.0), clock + bars * 4.0 * beat_len))

func hero_hold_layer(kind: String, on: bool) -> void:
	var n: String = HERO_LAYER.get(kind, "")
	if n != "": hero_hold[n] = on

## 卡点音效：quantize>0 时等到下一个 1/quantize 拍
func stinger(stinger_name: String, quantize := 0.0, vol_db := 0.0) -> void:
	var st = _stream(MUSIC_DIR + stinger_name + ".wav")
	if st == null: return
	var fire := func():
		duck = 1.0
		if log_cues: print("CUE stinger ", stinger_name, " t=%.3f beat=%.3f" % [clock, beat_pos()])
		_play(st, vol_db, pow(2.0, shift / 12.0))
	if quantize > 0.0:
		var w := time_to_beat(quantize)
		if w > 0.02:
			get_tree().create_timer(w, true, false, true).timeout.connect(fire)
			return
	fire.call()

func sfx(sfx_name: String, vol_db := 0.0, pitch_var := 0.06, pitch := 1.0) -> void:
	var st = _stream(SFX_DIR + sfx_name + ".wav")
	if st == null: return
	# 分类音量：音效都是 -1 dBFS 峰值，界面声要压低
	var cat := 0.0
	if sfx_name.begins_with("ui_") or sfx_name == "intent_tick": cat = -12.0 + Settings.ui_db()
	elif sfx_name.begins_with("step_"): cat = -6.0
	_play(st, vol_db + cat, pitch * (1.0 + randf_range(-pitch_var, pitch_var)))

func _play(st, vol_db: float, pitch: float) -> void:
	for p in sfx_pool:
		if not p.playing:
			p.stream = st; p.volume_db = vol_db; p.pitch_scale = pitch
			p.play()
			return
	var p: AudioStreamPlayer = sfx_pool[0]
	p.stream = st; p.volume_db = vol_db; p.pitch_scale = pitch
	p.play()

## 循环音效（火焰、雷雨）：返回播放器，调用者负责释放
func loop_sfx(sfx_name: String, parent: Node, vol_db := -8.0) -> AudioStreamPlayer3D:
	var st = _stream(SFX_DIR + sfx_name + ".wav")
	if st == null: return null
	if st is AudioStreamWAV and st.loop_mode == AudioStreamWAV.LOOP_DISABLED:
		st = st.duplicate()
		st.loop_mode = AudioStreamWAV.LOOP_FORWARD
		st.loop_end = int(st.get_length() * st.mix_rate)
	var p := AudioStreamPlayer3D.new()
	p.stream = st; p.volume_db = vol_db; p.bus = "SFX"
	p.unit_size = 4.0; p.max_db = 0.0
	parent.add_child(p)
	if p.is_inside_tree(): p.play(randf() * 2.0)
	else: p.autoplay = true
	return p
