extends Node
## 局外进度（Profile）和正在进行的这一局。换场景时保留。
##
## 一局 = 14 的结构（Expedition）：安全屋点门 → 出征三步 → start_run → 梦的走廊（选门、任务卡）⇄ 战斗 ……
## 通关、安稳度归零、或在暂停菜单里放弃 → end_run 结算 → 回安全屋（破晓）。
## 命令行 --profile=<路径> 换存档位置（测试用，不碰玩家的存档）。

const SAFEHOUSE := "res://scenes/safehouse.tscn"
const BATTLE := "res://scenes/main.tscn"
const RUN := "res://scenes/run.tscn"

var profile: Profile
## 进行中的一局：{team, loadouts: {kind: [id]}, members: {kind: {battles, downs, hand_kills}}, room1_cleared}
var run := {}
## 刚结算完的一局（安全屋破晓、结算栏用）：{result, members: {kind: {sortie, unlocks, epilogues}}}
var last_settle := {}

func _ready() -> void:
	var save_path := Profile.SAVE_PATH
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--profile="): save_path = a.substr(10)
	profile = Profile.load_or_create(save_path)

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
	var spare := profile.kinds().filter(func(k): return not team.has(k))
	Expedition.begin(RunState.start(randi()), team, first, {"spare": spare, "last_run": profile.last_result})     # 这一局的种子、遗物、金钱、安稳度、门（13、14）

## 一局中途加入的怪物（事件招募）：用它的当前预设
func join_run(kind: String) -> void:
	if not in_run() or run["team"].has(kind): return
	run["team"].append(kind)
	var m := profile.member(kind)
	var ps: Array = m.get("presets", [])
	run["loadouts"][kind] = ps[int(m.get("active_preset", 0))]["skills"].duplicate() if ps.size() else Profile.starter_ids(kind)
	run["members"][kind] = {"battles": 0, "downs": 0, "hand_kills": 0}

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

## 结算并回安全屋。result：clear / be / abandon
func end_run(result: String) -> void:
	if in_run():
		var rs := RunState.current
		if rs and rs.expedition and rs.rooms.size() > 0 and rs.rooms[0].get("result", "") == "clear": run["room1_cleared"] = true
		profile.last_result = "win" if result == "clear" else "lose"
		last_settle = {"result": result, "room1_cleared": run["room1_cleared"], "members": profile.settle(run, result)}
		profile.save()
	run = {}
	RunState.current = null
	go_home()

func go_home() -> void:
	Engine.time_scale = 1.0
	var tree := get_tree()
	tree.paused = false
	tree.change_scene_to_file(SAFEHOUSE)
