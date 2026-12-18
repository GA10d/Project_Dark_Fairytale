class_name SaveSlots
extends RefCounted
## 三个存档栏位（2026-12-18 主人要求："三个存档栏位，相当于三个号，可以删除"）。
## 每个栏位一个文件夹：<root>/<n>/profile.json（局外存档）+ run_save.json（局内存档，.bak/.tmp 也在里面）。
## 现在用哪个栏位记在 <root>/slots.cfg。设置（音量、全屏……）是这台电脑的，不分栏位，还在 user://settings.cfg。
## 旧版本的 user://profile.json / run_save.json 第一次启动时搬进栏位 1（UserDir.migrate 调 migrate_legacy）。
##
## 测试 / 截图用 --profile=<x.json> 时，Meta 直接读那个文件，栏位根目录换成 <x>_slots/，不碰玩家的存档。

const COUNT := 3
const NAMES := ["一", "二", "三"]

static var root := "user://slots"

static func dir(n: int) -> String:
	return root.path_join(str(n))

static func profile_path(n: int) -> String:
	return dir(n).path_join("profile.json")

static func run_path(n: int) -> String:
	return dir(n).path_join("run_save.json")

static func cfg_path() -> String:
	return root.path_join("slots.cfg")

static func label(n: int) -> String:
	return "存档" + NAMES[clampi(n, 1, COUNT) - 1]

## 现在用的栏位（1..3）；没记过 = 1
static func current() -> int:
	var c := ConfigFile.new()
	if c.load(cfg_path()) != OK: return 1
	return clampi(int(c.get_value("slots", "current", 1)), 1, COUNT)

static func set_current(n: int) -> void:
	_mkdir(root)
	var c := ConfigFile.new()
	c.load(cfg_path())
	c.set_value("slots", "current", clampi(n, 1, COUNT))
	c.save(cfg_path())

## 栏位文件夹建好（Profile.save / RunSave.save 写之前要有文件夹）
static func ensure(n: int) -> void:
	_mkdir(dir(n))

static func is_empty(n: int) -> bool:
	return not FileAccess.file_exists(profile_path(n))

static func has_run(n: int) -> bool:
	var p := run_path(n)
	return FileAccess.file_exists(p) or FileAccess.file_exists(p + ".bak")

## 存档卡上显示的东西：{empty, kinds, nights, runs, asc_top, houses, in_run, time}
static func summary(n: int) -> Dictionary:
	if is_empty(n): return {"empty": true, "in_run": false}
	var p := Profile.load_or_create(profile_path(n))
	return {"empty": false, "kinds": p.kinds(), "nights": p.nights, "runs": p.runs_done, "asc_top": p.asc_top,
		"houses": p.houses_beaten(), "in_run": has_run(n), "time": FileAccess.get_modified_time(profile_path(n))}

## 删掉一个栏位的全部文件（局外 + 局内存档）。不能撤销
static func delete(n: int) -> void:
	var d := dir(n)
	if not DirAccess.dir_exists_absolute(_abs(d)): return
	for f in DirAccess.get_files_at(d):
		DirAccess.remove_absolute(_abs(d.path_join(f)))
	DirAccess.remove_absolute(_abs(d))

## 旧版本只有一个存档（user:// 下面）：搬进栏位 1。返回搬了几个文件
static func migrate_legacy(base := "user://") -> int:
	var old := base.path_join("profile.json")
	if not FileAccess.file_exists(old) or not is_empty(1): return 0
	ensure(1)
	var n := 0
	for f in ["profile.json", "run_save.json", "run_save.json.bak", "run_save.json.tmp"]:
		var from := base.path_join(f)
		if not FileAccess.file_exists(from): continue
		var to := dir(1).path_join(f)
		if DirAccess.rename_absolute(_abs(from), _abs(to)) != OK:
			if DirAccess.copy_absolute(_abs(from), _abs(to)) != OK: continue
			DirAccess.remove_absolute(_abs(from))
		n += 1
	if n > 0:
		set_current(1)
		print("[SaveSlots] 旧存档搬进了栏位 1（%d 个文件）" % n)
	return n

## "12月18日 13:05"（本地时间）
static func time_text(unix: int) -> String:
	if unix <= 0: return ""
	var bias := int(Time.get_time_zone_from_system().get("bias", 0)) * 60
	var d := Time.get_datetime_dict_from_unix_time(unix + bias)
	return "%d月%d日 %02d:%02d" % [d["month"], d["day"], d["hour"], d["minute"]]

static func _mkdir(p: String) -> void:
	if not DirAccess.dir_exists_absolute(_abs(p)): DirAccess.make_dir_recursive_absolute(_abs(p))

static func _abs(p: String) -> String:
	return ProjectSettings.globalize_path(p) if p.begins_with("user://") or p.begins_with("res://") else p
