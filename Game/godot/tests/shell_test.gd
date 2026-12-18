extends Node
## 游戏外壳（策划案 23）的回归测试：设置读写、提示卡、第一场引导员、帮助页、标题菜单。
## 运行：Godot --headless --path Game/godot res://tests/shell_test.tscn -- --profile=/tmp/shell.json

var fails := 0
var passes := 0

func _ready() -> void:
	run.call_deferred()

func ok(cond: bool, what: String) -> bool:
	if cond: passes += 1
	else:
		fails += 1
		print("FAIL ", what)
	return cond

func run() -> void:
	test_settings()
	await test_tips()
	await test_coach()
	test_help()
	test_title()
	await test_abandon_recap()
	print("SHELL_TEST pass=%d fail=%d" % [passes, fails])
	print("SHELL_RESULT ", "FAIL" if fails > 0 else "PASS")
	get_tree().quit(1 if fails > 0 else 0)

func test_settings() -> void:
	ok(Settings.path.ends_with("_settings.cfg") or Settings.path == Settings.PATH, "settings path")
	Settings.set_value("music", 0.5)
	Settings.set_value("battle_speed", 1.7)
	ok(is_equal_approx(Settings.get_value("battle_speed"), 1.5), "speed snaps to 1.5")
	Settings.set_value("shake", 3.0)
	ok(is_equal_approx(Settings.get_value("shake"), 1.0), "shake clamped")
	Settings.load_settings()
	ok(is_equal_approx(Settings.get_value("music"), 0.5), "music persisted")
	var i := AudioServer.get_bus_index("Music")
	ok(i >= 0 and absf(AudioServer.get_bus_volume_db(i) - (-9.0 + linear_to_db(0.5))) < 0.01, "music bus volume")
	Settings.enter_battle(true)
	ok(is_equal_approx(Engine.time_scale, 1.5), "battle speed in battle")
	Settings.enter_battle(false)
	ok(is_equal_approx(Engine.time_scale, 1.0), "speed 1 outside battle")
	for k in Settings.DEFAULTS: Settings.set_value(k, Settings.DEFAULTS[k])

func layer() -> TipLayer:
	var old := get_tree().current_scene.get_node_or_null("TipLayer")
	if old: old.free()
	return TipLayer.install(get_tree().current_scene, Vector2(24, 100))

func test_tips() -> void:
	Meta.force_tips = true
	Meta.profile.reset_tips()
	ok(TipLayer.data().get("tips", []).size() >= 20, "tips data loaded")
	for t in TipLayer.data().get("tips", []):
		ok(Icons.tex(str(t.get("icon", ""))) != null, "tip icon exists: " + str(t.get("id")))
	var l := layer()
	TipLayer.tip("push")
	ok(l.card_id == "push" and Meta.profile.tip_seen("push"), "tip shows and is marked")
	TipLayer.tip("push")
	TipLayer.tip("fire")
	TipLayer.tip("calm")
	TipLayer.tip("shop")
	ok(l.queue == ["fire", "calm"], "queue keeps 2, no duplicates")
	for n in TipLayer.AUTO_CLOSE_ACTIONS: TipLayer.note("move")
	ok(l.card == null, "card closes after actions")
	await get_tree().create_timer(0.4).timeout
	ok(l.card_id == "fire", "next queued tip shows")
	l.close_card()
	await get_tree().create_timer(0.4).timeout
	l.close_card()
	Settings.set_value("tips", false)
	TipLayer.tip("event")
	ok(not Meta.profile.tip_seen("event"), "tips off: nothing shown or marked")
	Settings.set_value("tips", true)
	TipLayer.tip("nope_not_a_tip")
	ok(not Meta.profile.tip_seen("nope_not_a_tip"), "unknown id ignored")
	l.free()

func test_coach() -> void:
	Meta.profile.reset_tips()
	var l := layer()
	l.start_coach()
	ok(l.coach_active() and l.coach_step == 0 and TipLayer.suppress, "coach starts")
	TipLayer.tip("fire")
	ok(l.card == null, "no tip cards while coaching")
	TipLayer.note("select")
	ok(l.coach_step == 1, "select -> move step")
	TipLayer.note("skill")      # 先出手：走路这步一起算完成
	ok(l.coach_step == 3, "skill skips ahead to intent step")
	TipLayer.note("select")
	ok(l.coach_step == 3, "auto select does not advance intent step")
	TipLayer.note("move")
	ok(l.coach_step == 4, "any action advances intent step")
	TipLayer.note("end_turn")
	ok(not l.coach_active() and Meta.profile.coach_done and not TipLayer.suppress, "end turn finishes coach")
	ok(Meta.profile.tip_seen("intent"), "coach covers intent tip")
	l.free()
	await get_tree().process_frame

func test_help() -> void:
	Meta.profile.reset_tips()
	Meta.profile.mark_tip("push")
	var h := HelpPanel.new()
	add_child(h)
	var buttons := h.list.get_children().filter(func(c): return c is Button)
	ok(buttons.size() == 1 + TipLayer.data()["tips"].size(), "help lists controls + every tip")
	ok(buttons.filter(func(b): return not b.disabled).size() == 2, "only seen tips open")
	ok(h.body.get_child_count() > 1, "controls page filled")
	h.free()

func test_title() -> void:
	var t := TitleScreen.new()
	add_child(t)
	var items := t.menu.get_children().map(func(b): return b.text.strip_edges())
	# 没拉 LFS / 没导入音频时分轨加载不到（players 为空），只查选了哪首曲子；分轨本身由 music_test 管
	ok(Audio.theme == "title" and (Audio.players.is_empty() or Audio.target.get("lead", 0.0) == 1.0), "title music: the slow lullaby")
	ok(items == ["进入梦境", "存档", "设置", "帮助", "制作人员", "退出"] if not Meta.can_resume() else items[0] == "继续这一夜", "title menu " + str(items))
	ok(t.slot_cap.text.contains(SaveSlots.label(SaveSlots.current())), "title shows which save slot is in use")
	t._open_credits()
	ok(t.sub_page != null and not t.column.visible, "credits page")
	t._close_sub()
	ok(t.sub_page == null and t.column.visible, "back to menu")
	var was_done := Meta.title_done
	t.enter()
	Meta.title_done = was_done
	ok(Audio.theme == "safehouse" and (Audio.players.is_empty() or Audio.target.get("pad", 0.0) > 0.0), "safe-house music after title")
	t.free()

## 一局里放弃：先到走廊的一夜回顾，再回家结算（23 §6）
func test_abandon_recap() -> void:
	var tree := get_tree()
	tree.current_scene = null         # 换场景时测试节点不跟着被释放
	RunSave.path = "/tmp/shell_test_run.json"
	var team: Array = Meta.profile.kinds()
	var lo := {}
	for k in team: lo[k] = Meta.profile.loadout(k)
	Meta.start_run(team, lo)
	var run := RunState.current
	Expedition.choose_door(run, 0)
	run.stats["kills_by"] = {team[1]: 3}
	Meta.abandon_run()
	await tree.scene_changed
	ok(tree.current_scene.scene_file_path == Meta.RUN and run.phase == "end" and run.result == "abandon", "abandon goes to recap")
	var raw = JSON.parse_string(FileAccess.get_file_as_string(RunSave.path))     # 不用 load_save：它会替换 RunState.current
	ok(raw is Dictionary and str(raw["run"].get("phase", "")) == "end", "recap state saved")
	await tree.create_timer(0.3).timeout
	var txt := _texts(tree.current_scene)
	ok(txt.contains("本局最佳") and txt.contains("提前回家") and txt.contains("这一夜的大家"), "recap shows title, team and MVP")
	var b := _button(tree.current_scene, "回安全屋")
	ok(b != null, "home button")
	if b:
		b.pressed.emit()
		await tree.scene_changed
		ok(tree.current_scene.scene_file_path == Meta.SAFEHOUSE and not Meta.in_run(), "back home settled")
	RunSave.clear()

func _texts(n: Node) -> String:
	var out := ""
	if n is Label: out += (n as Label).text + "\n"
	for c in n.get_children(): out += _texts(c)
	return out

func _button(n: Node, txt: String) -> Button:
	if n is Button and (n as Button).text == txt: return n
	for c in n.get_children():
		var r := _button(c, txt)
		if r: return r
	return null
