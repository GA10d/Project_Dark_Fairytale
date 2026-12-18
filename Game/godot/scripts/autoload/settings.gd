extends Node
## 玩家设置（策划案 23 §2）：音量、全屏、垂直同步、战斗速度、镜头震动、新手提示。
## 存 user://settings.cfg，不进存档；--profile=<路径> 时存到同目录的 <名字>_settings.cfg（测试不碰玩家的设置）。
## 改了立刻生效、立刻写盘。

signal changed(key: String)

const PATH := "user://settings.cfg"
const SPEEDS := [1.0, 1.5, 2.0, 3.0]
## 总线的基准音量（Audio 建总线时的值），设置在这个基础上乘
const BUS_BASE := {"Master": 0.0, "Music": -9.0, "SFX": -2.0}

const DEFAULTS := {
	"master": 1.0,
	"music": 0.8,
	"sfx": 1.0,
	"ui": 1.0,
	"fullscreen": false,
	"vsync": true,
	"battle_speed": 1.0,
	"shake": 1.0,
	"tips": true,
	"enemy_hp": 2.0,
}
## 敌人血量倍数（店主 2026-12-18：设置里自己调）：滑块的范围和步长
const ENEMY_HP_MIN := 0.5
const ENEMY_HP_MAX := 4.0
const ENEMY_HP_STEP := 0.25

var values := DEFAULTS.duplicate()
var path := PATH
## 现在是不是在战斗场景（战斗速度只在战斗里生效）
var in_battle := false

func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--profile="):
			var p := a.substr(10)
			path = p.get_base_dir().path_join(p.get_file().get_basename() + "_settings.cfg")
	load_settings()
	apply_all()

func load_settings() -> void:
	values = DEFAULTS.duplicate()
	var cf := ConfigFile.new()
	if cf.load(path) != OK: return
	for k in DEFAULTS:
		var v = cf.get_value("settings", k, DEFAULTS[k])
		if DEFAULTS[k] is bool: values[k] = bool(v)
		else: values[k] = float(v)
	values["battle_speed"] = _nearest_speed(values["battle_speed"])

func save() -> void:
	var cf := ConfigFile.new()
	for k in values: cf.set_value("settings", k, values[k])
	cf.save(path)

func get_value(key: String):
	return values.get(key, DEFAULTS.get(key))

func set_value(key: String, v) -> void:
	if not DEFAULTS.has(key): return
	if DEFAULTS[key] is bool: v = bool(v)
	else: v = float(v)
	if key == "battle_speed": v = _nearest_speed(v)
	elif key == "enemy_hp": v = clampf(snappedf(v, ENEMY_HP_STEP), ENEMY_HP_MIN, ENEMY_HP_MAX)
	elif not DEFAULTS[key] is bool: v = clampf(v, 0.0, 1.0)
	if values[key] == v: return
	values[key] = v
	_apply(key)
	save()
	changed.emit(key)

func apply_all() -> void:
	for k in values: _apply(k)

func _apply(key: String) -> void:
	match key:
		"master": _bus("Master", values["master"])
		"music": _bus("Music", values["music"])
		"sfx": _bus("SFX", values["sfx"])
		"fullscreen":
			if _has_window():
				DisplayServer.window_set_mode(DisplayServer.WINDOW_MODE_FULLSCREEN if values["fullscreen"] else DisplayServer.WINDOW_MODE_WINDOWED)
		"vsync":
			if _has_window():
				DisplayServer.window_set_vsync_mode(DisplayServer.VSYNC_ENABLED if values["vsync"] else DisplayServer.VSYNC_DISABLED)
		"battle_speed":
			if in_battle: Engine.time_scale = values["battle_speed"]

func _bus(bus_name: String, v: float) -> void:
	var i := AudioServer.get_bus_index(bus_name)
	if i < 0: return
	AudioServer.set_bus_mute(i, v <= 0.001)
	AudioServer.set_bus_volume_db(i, BUS_BASE.get(bus_name, 0.0) + linear_to_db(maxf(v, 0.001)))

func _has_window() -> bool:
	return DisplayServer.get_name() != "headless"

static func _nearest_speed(v: float) -> float:
	var best: float = SPEEDS[0]
	for s in SPEEDS:
		if absf(s - v) < absf(best - v): best = s
	return best

## 战斗场景开场 / 离开时调用：战斗速度只在战斗里生效
func enter_battle(on: bool) -> void:
	in_battle = on
	Engine.time_scale = values["battle_speed"] if on else 1.0

## 演出里的慢动作乘这个数，结束后回到它（不是回到 1×）
func battle_scale() -> float:
	return values["battle_speed"] if in_battle else 1.0

## 界面声的额外增益（dB），Audio.sfx 给 ui_ 开头的音效加上
func ui_db() -> float:
	return linear_to_db(maxf(values["ui"], 0.001)) if values["ui"] > 0.001 else -80.0

func shake_scale() -> float:
	return values["shake"]

## 敌人血量倍数（一局里的战斗开打时乘，见 Flow.scale_hp）
func enemy_hp_mult() -> float:
	return clampf(float(values.get("enemy_hp", DEFAULTS["enemy_hp"])), ENEMY_HP_MIN, ENEMY_HP_MAX)

func tips_on() -> bool:
	return values["tips"]
