extends Node
## 局外进度（Profile）和正在进行的这一局。换场景时保留。
##
## 一局 = 14 的结构（Expedition）：安全屋点门 → 出征三步 → start_run → 梦的走廊（选门、任务卡）⇄ 战斗 ……
## 通关、安稳度归零、或在暂停菜单里放弃 → end_run 结算 → 回安全屋（破晓）。
## 存档在三个栏位里（SaveSlots），Meta.use_slot 换栏位。命令行 --profile=<路径> 换存档位置（测试用，不碰玩家的存档）。

const SAFEHOUSE := "res://scenes/safehouse.tscn"
const BATTLE := "res://scenes/main.tscn"
const RUN := "res://scenes/run.tscn"

var profile: Profile
## 进行中的一局：{team, loadouts: {kind: [id]}, members: {kind: {battles, downs, hand_kills}}, room1_cleared}
var run := {}
## 刚结算完的一局（安全屋破晓、结算栏用）：{result, members: {kind: {sortie, unlocks, epilogues}}}
var last_settle := {}
## 读档时正在打的那一场（RunSave 的 battle），战斗场景开场时取走
var resume_battle := {}
## 测试 / 截图在跑（tests/ 下的场景或 --test=）：新手提示默认不弹，免得改到存档；--tips 打开（截图用）
var testing := false
var force_tips := false
## 这次启动游戏已经过了标题画面（23 §1：只在第一次进安全屋时出标题）
var title_done := false

func _ready() -> void:
	for a in OS.get_cmdline_args():
		if a.begins_with("res://tests/"): testing = true
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--test="): testing = true
		if a == "--tips": force_tips = true
	var save_path := ""
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--profile="): save_path = a.substr(10)
	if save_path != "":
		# 测试 / 截图：直接读这个文件；存档栏位换到旁边的 <名字>_slots/，不碰玩家的存档
		SaveSlots.root = save_path.get_basename() + "_slots"
		RunSave.path = save_path.get_basename() + "_run.json"
		profile = Profile.load_or_create(save_path)
		_dev_unlocks()
	else:
		use_slot(SaveSlots.current())

## 换到存档栏位 n（三个存档栏位，2026-12-18）：读它的局外存档，局内存档也指过去。
## 换完要重新进安全屋（屋里的怪物换了），标题画面会再出来一次
func use_slot(n: int) -> void:
	SaveSlots.set_current(n)
	SaveSlots.ensure(n)
	RunSave.path = SaveSlots.run_path(n)
	profile = Profile.load_or_create(SaveSlots.profile_path(n))
	run = {}
	last_settle = {}
	resume_battle = {}
	RunState.current = null
	title_done = false
	_dev_unlocks()

## 开发 / 截图用：--unlock=all 或 --unlock=frost01,wax01 让还没入住的怪物直接入住
func _dev_unlocks() -> void:
	for a2 in OS.get_cmdline_user_args():
		if a2.begins_with("--unlock="):
			var want := a2.substr(9).split(",")
			if want.has("all"): Progression.force_all = true     # 渐进解锁（34）也全开
			for k in Profile.locked_pool():
				if want.has("all") or want.has(k): profile.add_member(k, profile.runs_done, false)

func in_run() -> bool:
	return not run.is_empty()

## 出发：team 是出发顺序，loadouts 是每只的 4 个占槽技能
func start_run(team: Array, loadouts: Dictionary) -> void:
	var members := {}
	for k in team: members[k] = {"battles": 0, "downs": 0, "hand_kills": 0}
	run = {"team": team.duplicate(), "loadouts": loadouts.duplicate(true), "members": members, "room1_cleared": false}
	profile.last_team = team.duplicate()
	for k in team: profile.set_loadout(k, loadouts[k])
	last_settle = {}
	profile.save()
	var first := profile.runs_done == 0
	RunSave.clear()
	var spare := profile.kinds().filter(func(k): return not team.has(k))
	var asc := clampi(profile.asc_pick, 0, profile.asc_unlocked())     # 长夜（32）：第 ③ 步选的等级
	var info := {"spare": spare, "last_run": profile.last_result, "runs_done": profile.runs_done, "houses_beaten": profile.houses_beaten(),
		"ascension": asc, "asc_top": profile.asc_top, "recent": profile.recent.duplicate(true)}     # 最近见过的地图 / 事件降权（D108）
	if not profile.mechs_complete() and not Progression.force_all:
		info["mechs"] = profile.open_mechs()      # 渐进解锁（34）：这一局梦里出现哪些进阶机制；不写 = 全开
	Expedition.begin(RunState.start(randi()), team, first, info)     # 这一局的种子、遗物、金钱、安稳度、门（13、14）
	RunState.current.loadouts = loadouts.duplicate(true)     # 升级卡从携带的技能里抽（24）

## 一局中途加入的怪物（事件招募）：用它的当前预设
func join_run(kind: String) -> void:
	if not in_run() or run["team"].has(kind): return
	run["team"].append(kind)
	var m := profile.member(kind)
	var ps: Array = m.get("presets", [])
	run["loadouts"][kind] = ps[int(m.get("active_preset", 0))]["skills"].duplicate() if ps.size() else Profile.starter_ids(kind)
	if RunState.current: RunState.current.loadouts[kind] = run["loadouts"][kind].duplicate()
	run["members"][kind] = {"battles": 0, "downs": 0, "hand_kills": 0}

## 有没有没走完的一局（安全屋里问要不要继续）
func can_resume() -> bool:
	return not in_run() and RunSave.exists()

## 读局内存档继续：在打的那一场直接回到战斗（回放到最后一次操作之后），否则回到走廊
func resume() -> bool:
	var d := RunSave.load_save()
	if d.is_empty(): return false
	run = d["meta"]
	for key in ["team", "loadouts", "members"]:
		if not run.has(key): return false
	run["room1_cleared"] = bool(run.get("room1_cleared", false))
	last_settle = {}
	resume_battle = d["battle"]
	get_tree().change_scene_to_file(BATTLE if not resume_battle.is_empty() and not RunState.current.card.is_empty() else RUN)
	return true

## 放弃存档里的那一局：读回队伍和出场记录，再按"回家"结算（出征次数照算）
func resume_for_abandon() -> bool:
	var d := RunSave.load_save()
	if d.is_empty() or not d["meta"].has("team"): return false
	run = d["meta"]
	return true

## 战斗里用的配装（含附属技能）；不在一局里时返回空 = 全部技能（开发用的直接试玩）
func battle_loadout(kind: String) -> Array:
	if not in_run() or not run["loadouts"].has(kind): return []
	return Profile.expand(kind, run["loadouts"][kind])

## 一场战斗开始：上场的怪物各记 1 场
func note_battle(kinds: Array) -> void:
	if not in_run(): return
	for k in kinds:
		if run["members"].has(k): run["members"][k]["battles"] += 1

## 一场战斗结束：倒地的记一次；打赢第 1 个房间记下（放弃时的门槛）
func note_battle_end(room_index: int, win: bool, downed: Array) -> void:
	if not in_run(): return
	for k in downed:
		if run["members"].has(k): run["members"][k]["downs"] += 1
	if win and room_index == 0: run["room1_cleared"] = true

## 这一局新打败的 Boss 记进局外存档（打败即入住，BE、放弃也保留；策划案 20 §2）。返回新入住的怪物
func note_bosses() -> Array:
	var rs := RunState.current
	if rs == null: return []
	var out := []
	for b in rs.beaten:
		if b.get("noted", false): continue
		b["noted"] = true
		out += profile.beat_boss(str(b.get("house", "")), str(b.get("boss", "")))
	if out.size() or rs.beaten.size(): profile.save()
	return out

## 暂停菜单"放弃这一局，回家"：一局里先到走廊看一夜回顾（23 §6），再从那里回家结算；
## 直接试玩（不在一局结构里）照旧马上回家
func abandon_run() -> void:
	var rs := RunState.current
	if not in_run() or rs == null or not rs.expedition or rs.phase == "end":
		end_run("abandon")
		return
	Expedition.finish(rs, "abandon")
	RunSave.save(rs.to_dict(), run)      # 在回顾页退出游戏，下次读档回到回顾页，不会回到放弃的那一场
	Settings.enter_battle(false)
	get_tree().paused = false
	get_tree().change_scene_to_file(RUN)

## 结算并回安全屋。result：clear / be / abandon
func end_run(result: String) -> void:
	if in_run():
		note_bosses()
		var rs := RunState.current
		if rs and rs.expedition and rs.rooms.size() > 0 and rs.rooms[0].get("result", "") == "clear": run["room1_cleared"] = true
		profile.last_result = "win" if result == "clear" else "lose"
		var mechs_before: Array = rs.meta_info.get("mechs", Progression.mech_ids()) if rs else profile.open_mechs()
		if rs and rs.expedition: profile.recent = Expedition.note_recent(profile.recent, rs)     # 下一局少抽到这一局见过的地图和事件（D108）
		last_settle = {"result": result, "room1_cleared": run["room1_cleared"], "members": profile.settle(run, result)}
		var prog: Dictionary = Progression.settle_info(mechs_before, profile.open_mechs(), profile.nights)     # 渐进解锁（34）：梦里新出现的机制
		if prog["new"].size() or prog["secret"] or not prog["next"].is_empty(): last_settle["progress"] = prog
		if result == "clear" and rs and rs.expedition:
			last_settle["asc"] = profile.clear_ascension(rs.ascension, run["team"])     # 长夜（32）：解锁下一级、奖励、贴纸
		profile.save()
	run = {}
	RunState.current = null
	RunSave.clear()
	go_home()

func go_home() -> void:
	Settings.enter_battle(false)
	var tree := get_tree()
	tree.paused = false
	tree.change_scene_to_file(SAFEHOUSE)
