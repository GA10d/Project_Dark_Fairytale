extends Node
## 存档文件夹搬家（2026-12-17 定名"天亮以前 · Before the Light"）。
## 改名前存档在 <数据目录>/Godot/app_userdata/暗黑童话 · 白模 Demo/，改名后用固定的 user://（custom_user_dir_name = BeforeTheLight），
## 不再跟着项目名走。第一次启动时新文件夹里还没有存档，就把旧文件夹里的存档、局内存档、设置拷过来（旧的留着不删）。
## 然后把 user:// 下面的单个存档搬进三个存档栏位的栏位 1（SaveSlots，2026-12-18）。
## 必须是第一个自动加载：Settings、Meta 读存档之前就要搬好。

const OLD_NAME := "暗黑童话 · 白模 Demo"
const EXTS := ["json", "bak", "cfg"]

func _init() -> void:
	migrate()
	SaveSlots.migrate_legacy()

static func old_dirs() -> Array:
	var base := OS.get_data_dir()
	return [base.path_join("Godot/app_userdata").path_join(OLD_NAME), base.path_join("godot/app_userdata").path_join(OLD_NAME)]

## 返回拷了几个文件
static func migrate() -> int:
	if FileAccess.file_exists("user://profile.json") or DirAccess.dir_exists_absolute(OS.get_user_data_dir().path_join("slots")): return 0
	var to := OS.get_user_data_dir()
	for d in old_dirs():
		if d == to or not DirAccess.dir_exists_absolute(d): continue
		var n := 0
		for f in DirAccess.get_files_at(d):
			if not EXTS.has(f.get_extension()): continue
			if DirAccess.copy_absolute(d.path_join(f), to.path_join(f)) == OK: n += 1
		if n > 0:
			print("[UserDir] 从旧存档文件夹拷来 %d 个文件：%s" % [n, d])
			return n
	return 0
