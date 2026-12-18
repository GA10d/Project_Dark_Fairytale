extends Node
## 三个存档栏位（SaveSlots、Meta.use_slot、存档页）：旧存档搬进栏位 1、栏位互不相干、删除、换栏位后局内存档跟着走。
## 运行：Godot --headless --path Game/godot res://tests/save_slots_test.tscn -- --profile=user://slots_test_profile.json
## （--profile 让栏位根目录落在 user://slots_test_profile_slots/，不碰玩家的存档）

const BASE := "user://slots_test_legacy"

var fails := 0
var passes := 0

func _ready() -> void:
	var root0 := SaveSlots.root
	SaveSlots.root = "user://slots_test_root"
	_wipe(SaveSlots.root)
	_wipe(BASE)
	test_migrate()
	test_slots_apart()
	test_delete()
	await test_panel()
	_wipe(SaveSlots.root)
	_wipe(BASE)
	SaveSlots.root = root0
	print("SLOTS_TEST pass=%d fail=%d" % [passes, fails])
	print("SLOTS_RESULT ", "FAIL" if fails > 0 else "PASS")
	get_tree().quit(1 if fails > 0 else 0)

func ok(cond: bool, what: String) -> void:
	if cond: passes += 1
	else:
		fails += 1
		print("FAIL ", what)

func _wipe(d: String) -> void:
	var a := ProjectSettings.globalize_path(d)
	if not DirAccess.dir_exists_absolute(a): return
	for sub in DirAccess.get_directories_at(a): _wipe(d.path_join(sub))
	for f in DirAccess.get_files_at(a): DirAccess.remove_absolute(a.path_join(f))
	DirAccess.remove_absolute(a)

func _write(p: String, txt: String) -> void:
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(p.get_base_dir()))
	var f := FileAccess.open(p, FileAccess.WRITE)
	f.store_string(txt)
	f.close()

## 旧版本的单个存档（profile + 局内存档 + .bak）整个搬进栏位 1；再跑一次不做事
func test_migrate() -> void:
	ok(SaveSlots.migrate_legacy(BASE) == 0, "没有旧存档：不搬")
	var old := Profile.create(BASE.path_join("profile.json"))
	old.nights = 5
	old.runs_done = 6
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(BASE))
	old.save()
	_write(BASE.path_join("run_save.json"), "{\"schema\": 1}")
	_write(BASE.path_join("run_save.json.bak"), "{\"schema\": 1}")
	ok(SaveSlots.migrate_legacy(BASE) == 3, "搬了 profile / run_save / .bak")
	ok(not FileAccess.file_exists(BASE.path_join("profile.json")), "旧位置的存档不在了（不会再搬一次）")
	ok(not SaveSlots.is_empty(1), "栏位 1 有存档")
	ok(SaveSlots.has_run(1), "没走完的一夜也搬过去了")
	ok(SaveSlots.current() == 1, "现在用栏位 1")
	var s := SaveSlots.summary(1)
	ok(int(s["nights"]) == 5 and int(s["runs"]) == 6, "栏位 1 的进度是旧存档的")
	ok(s["kinds"].size() == 4, "四只初始怪物")
	ok(SaveSlots.summary(2)["empty"] and SaveSlots.summary(3)["empty"], "栏位 2、3 是空的")
	# 栏位 1 已经有存档时，旧位置又冒出一个存档：不覆盖
	_write(BASE.path_join("profile.json"), "{}")
	ok(SaveSlots.migrate_legacy(BASE) == 0, "栏位 1 有存档就不搬")
	ok(SaveSlots.summary(1)["nights"] == 5, "栏位 1 没被覆盖")

## 换栏位：局外存档和局内存档都换过去，互不影响
func test_slots_apart() -> void:
	Meta.use_slot(2)
	ok(SaveSlots.current() == 2, "记下现在用栏位 2")
	ok(Meta.profile.path == SaveSlots.profile_path(2), "局外存档写栏位 2")
	ok(RunSave.path == SaveSlots.run_path(2), "局内存档写栏位 2")
	ok(Meta.profile.nights == 0 and Meta.profile.runs_done == 0, "栏位 2 是新存档")
	ok(not Meta.can_resume(), "栏位 2 没有没走完的一夜")
	Meta.profile.nights = 2
	Meta.profile.save()
	ok(SaveSlots.summary(2)["nights"] == 2, "栏位 2 存下来了")
	Meta.use_slot(1)
	ok(Meta.profile.nights == 5, "回到栏位 1，进度还是 5 夜")
	ok(Meta.can_resume(), "栏位 1 的没走完的一夜还在")
	ok(SaveSlots.summary(2)["nights"] == 2, "栏位 2 没被改")
	ok(not Meta.title_done, "换栏位后标题再出来一次")

func test_delete() -> void:
	SaveSlots.delete(2)
	ok(SaveSlots.summary(2)["empty"], "删掉栏位 2")
	ok(not SaveSlots.is_empty(1), "栏位 1 还在")
	SaveSlots.delete(3)     # 空栏位：不出错
	ok(SaveSlots.summary(3)["empty"], "删空栏位没事")

## 存档页：三张卡；删除要确认；删掉正在用的栏位 → 发 switched
func test_panel() -> void:
	var p := SlotsPanel.new()
	add_child(p)
	await get_tree().process_frame
	ok(p.cards.size() == 3, "三张存档卡")
	var sizes := p.cards.map(func(c): return c.size)
	p.confirming = 1
	p._build()
	await get_tree().process_frame
	ok(_has_text(p.cards[0], "撕掉") and _has_text(p.cards[0], "留着"), "删除先出确认")
	ok(p.cards.map(func(c): return c.size) == sizes, "确认时卡的大小不变")
	ok(not SaveSlots.is_empty(1), "确认前没删")
	ok(p.cancel() and p.confirming == -1, "Esc 取消确认")
	var got := {"n": -1}
	p.switched.connect(func(n): got["n"] = n)
	Meta.use_slot(1)
	p._delete(1)
	ok(SaveSlots.is_empty(1), "删掉正在用的栏位 1")
	ok(got["n"] == 1, "删掉正在用的栏位：重新进这个（空白的）栏位")
	p.queue_free()

func _has_text(n: Node, txt: String) -> bool:
	for c in n.find_children("*", "", true, false):
		if (c is Label or c is Button) and c.text == txt: return true
	return false
