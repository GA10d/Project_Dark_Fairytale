extends Node
## 动态音乐 + 音效。
## 所有循环分轨同时播放、长度完全一样（16 小节，90 BPM），按战况淡入淡出：
##   强度 0 摇篮曲 → 1 加心跳 → 2 加低音 → 3 加紧张弦乐 → 4 加大鼓。
## 每个英雄有自己的乐器分轨：行动时在下一拍"卡点"切进来，持续几小节后退出；火01 狂怒期间唢呐一直在。

const MUSIC_DIR := "res://assets/audio/music/"
const SFX_DIR := "res://assets/audio/sfx/"
const LOOPS := ["m_lullaby", "m_pad", "m_pulse", "m_bass", "m_strings", "m_drums", "h_fire", "h_poison", "h_water", "h_elec"]
const HERO_LAYER := {"fire01": "h_fire", "poison01": "h_poison", "water01": "h_water", "elec01": "h_elec", "frost01": "h_water", "wax01": "h_fire", "grass01": "h_poison", "wind01": "h_elec", "train01": "h_fire", "bubble01": "h_water", "tooth01": "h_elec", "doll01": "h_poison"}
const LEVELS := [
	{"m_lullaby": 1.0, "m_pad": 0.75},
	{"m_lullaby": 0.85, "m_pad": 0.9, "m_pulse": 0.7},
	{"m_lullaby": 0.35, "m_pad": 0.8, "m_pulse": 0.9, "m_bass": 0.85},
	{"m_lullaby": 0.0, "m_pad": 0.7, "m_pulse": 1.0, "m_bass": 1.0, "m_strings": 0.9},
	{"m_lullaby": 0.0, "m_pad": 0.6, "m_pulse": 1.0, "m_bass": 1.0, "m_strings": 1.0, "m_drums": 1.0},
]

var bpm := 90.0
var beat_len := 60.0 / 90.0
var players := {}        # 分轨名 -> AudioStreamPlayer
var target := {}         # 分轨名 -> 0..1
var cur := {}
var hero_until := {}     # 分轨名 -> 截止时间（秒）
var hero_hold := {}      # 分轨名 -> 常驻（狂怒）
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
	var mf := FileAccess.open("res://assets/audio/manifest.json", FileAccess.READ)
	if mf:
		var m = JSON.parse_string(mf.get_as_text())
		if m is Dictionary: bpm = float(m.get("bpm", 90)); beat_len = 60.0 / bpm
	for n in LOOPS:
		var st = _stream(MUSIC_DIR + n + ".wav")
		if st == null: continue
		if st is AudioStreamWAV:
			st.loop_mode = AudioStreamWAV.LOOP_FORWARD
			st.loop_begin = 0
			st.loop_end = int(round(st.get_length() * st.mix_rate))
		var p := AudioStreamPlayer.new()
		p.stream = st
		p.bus = "Music"
		p.volume_db = -80.0
		add_child(p)
		players[n] = p
		target[n] = 0.0
		cur[n] = 0.0
	for i in 16:
		var p := AudioStreamPlayer.new()
		p.bus = "SFX"
		add_child(p)
		sfx_pool.append(p)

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

func start_music() -> void:
	if started: return
	started = true
	for n in players: players[n].play()
	clock = 0.0

var _t0 := -1.0
var _last := 0.0
func _process(_delta: float) -> void:
	var now := Time.get_ticks_usec() / 1000000.0
	if _t0 < 0.0: _t0 = now; _last = now
	var delta := now - _last
	_last = now
	clock = now - _t0
	duck = maxf(0.0, duck - delta * 1.2)
	for n in players:
		var t: float = target[n]
		if n.begins_with("h_"):
			var on: bool = hero_hold.get(n, false) or clock < hero_until.get(n, -1.0)
			t = 1.0 if on else 0.0
			# 卡点：切进来要快（0.06 秒），退出要慢（两小节）
			var speed := 16.0 if t > cur[n] else 0.35
			cur[n] = move_toward(cur[n], t, delta * speed)
		else:
			cur[n] = move_toward(cur[n], t, delta * 0.45)
		var v: float = cur[n] * master_music * (1.0 - 0.45 * duck)
		players[n].volume_db = linear_to_db(maxf(v, 0.0001))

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

func set_intensity(level: int) -> void:
	intensity = clampi(level, 0, LEVELS.size() - 1)
	var L: Dictionary = LEVELS[intensity]
	for n in players:
		if not n.begins_with("h_"):
			target[n] = L.get(n, 0.0)

## 直接给常驻分轨定音量（标题画面只留八音盒）；没写的分轨淡出。set_intensity 会盖掉它
func set_mix(mix: Dictionary) -> void:
	for n in players:
		if not n.begins_with("h_"):
			target[n] = float(mix.get(n, 0.0))

## 英雄行动：下一拍切进它的乐器，持续 bars 小节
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
		_play(st, vol_db, 1.0)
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
