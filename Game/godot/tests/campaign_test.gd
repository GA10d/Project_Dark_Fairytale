extends Node
## 整局通读（策划案 36）：从一个新存档开始，真的走一遍"安全屋 → 出征 → 梦的走廊 → 战斗 → 结算 → 破晓 → 领解锁"，连打好几夜。
## 走廊和结算都按真界面上的按钮点（随机挑），战斗在真的战斗场景里由自动玩家打（和 --test=auto 一样，带演出）。
## 找的是：脚本报错、卡死（界面不再往前走）、战斗打不完、存档 / 局外进度对不上。
## 每夜还轮流试一件"中途"的事：第 2 夜在走廊退出再读档、第 3 夜在战斗打到一半退出再读档（回放要和退出前一模一样）、第 4 夜从暂停菜单放弃回家。
## 运行：Godot --headless --path Game/godot res://tests/campaign_test.tscn -- [夜数=3] [种子=1] [战斗速度=8] [每场最多几轮=40]
## 报错用 Logger 截下来：每条脚本错误都算一次失败（下面 IGNORE 里的是测试自己故意造成的）。

const SAVE := "user://campaign_test_profile.json"
const IGNORE := ["Parse JSON failed", "局内存档读不了", "ObjectDB instances were leaked", "resources still in use at exit"]

var fails := 0
var errors: Array = []
var nights := 3
var speed := 8.0
var max_rounds := 40
var rng := RandomNumberGenerator.new()
var log_lines: Array = []
var special := ""            # 这一夜要试的中途操作：corridor_resume / battle_resume / abandon（做完清空）
var stats := {"battles": 0, "wins": 0, "events": 0, "shops": 0, "rooms": [], "results": [], "boss_wins": 0}

class ErrLog extends Logger:
	var owner_test
	var mutex := Mutex.new()
	func _log_error(function: String, file: String, line: int, code: String, rationale: String, _editor_notify: bool, error_type: int, _bt: Array) -> void:
		var msg := "%s %s:%d %s %s" % [["ERROR", "WARNING", "SCRIPT", "SHADER"][clampi(error_type, 0, 3)], file, line, code, rationale]
		if error_type == 1: return     # 警告不算
		mutex.lock()
		owner_test.errors.append(msg)
		mutex.unlock()
	func _log_message(_message: String, _error: bool) -> void:
		pass

func _ready() -> void:
	process_mode = PROCESS_MODE_ALWAYS
	var lg := ErrLog.new()
	lg.owner_test = self
	OS.add_logger(lg)
	var args := OS.get_cmdline_user_args()
	if args.size() > 0 and args[0].is_valid_int(): nights = int(args[0])
	var sd := int(args[1]) if args.size() > 1 and args[1].is_valid_int() else 1
	if args.size() > 2 and args[2].is_valid_float(): speed = float(args[2])
	if args.size() > 3 and args[3].is_valid_int(): max_rounds = int(args[3])
	rng.seed = sd
	seed(sd)      # Meta.start_run 用 randi() 定这一局的种子
	go.call_deferred()

func check(cond: bool, msg: String) -> bool:
	if not cond:
		fails += 1
		print("  FAIL ", msg)
	return cond

func note(s: String) -> void:
	print(s)

## 等到 cond 成立（按真实时间算超时）
func wait_until(cond: Callable, secs: float) -> bool:
	var t0 := Time.get_ticks_msec()
	while not cond.call():
		if Time.get_ticks_msec() - t0 > secs * 1000.0: return false
		await get_tree().process_frame
	return true

func frames(n := 2) -> void:
	for i in n: await get_tree().process_frame

## 一棵节点树里看得见、能按的按钮（text 里含 pat）
func buttons(root: Node, pat := "") -> Array:
	var out := []
	if root == null: return out
	var stack := [root]
	while stack.size():
		var n: Node = stack.pop_back()
		if n is Button and (n as Button).is_visible_in_tree() and not (n as Button).disabled and (pat == "" or (n as Button).text.contains(pat)):
			out.append(n)
		for c in n.get_children(): stack.append(c)
	out.sort_custom(func(a, b): return a.get_instance_id() < b.get_instance_id())
	return out

func press(b: Button, why: String) -> void:
	if b == null: return
	log_lines.append("%s「%s」" % [why, b.text.replace("\n", " ").left(24)])
	b.pressed.emit()

func pick(arr: Array):
	return null if arr.is_empty() else arr[rng.randi_range(0, arr.size() - 1)]

func scene_kind() -> String:
	var sc := get_tree().current_scene
	if sc == null: return ""
	match sc.scene_file_path:
		Meta.SAFEHOUSE: return "home"
		Meta.RUN: return "run"
		Meta.BATTLE: return "battle"
	return sc.scene_file_path

# ================================================================ 主循环
func go() -> void:
	var tree := get_tree()
	var t0 := Time.get_ticks_msec()
	DirAccess.remove_absolute(ProjectSettings.globalize_path(SAVE))
	RunSave.path = "user://campaign_test_run.json"
	RunSave.clear()
	Meta.profile = Profile.create(SAVE)
	Meta.run = {}
	Meta.last_settle = {}
	tree.current_scene = null
	tree.change_scene_to_file(Meta.SAFEHOUSE)
	await tree.scene_changed
	for night in nights:
		note("== 第 %d 夜（新存档已经过了 %d 夜，房子里 %d 只怪物）" % [night + 1, Meta.profile.nights, Meta.profile.kinds().size()])
		special = ["", "corridor_resume", "battle_resume", "abandon"][night % 4]
		if not await home_step(night): break
		if not await play_run(night): break
		check(special == "", "第 %d 夜试过了中途操作（%s）" % [night + 1, special])
		if not check(scene_kind() == "home", "一局结束回到安全屋（现在 %s）" % scene_kind()): break
	await frames(4)
	var secs := (Time.get_ticks_msec() - t0) / 1000.0
	var errs := errors.filter(func(e): return not IGNORE.any(func(x): return str(e).contains(x)))
	var uniq := {}
	for e in errs: uniq[e] = uniq.get(e, 0) + 1
	for e in uniq: print("  报错 ×%d：%s" % [uniq[e], e])
	check(errs.is_empty(), "整局通读没有脚本报错（%d 条，%d 种）" % [errs.size(), uniq.size()])
	print("CAMPAIGN 夜数=%d 结果=%s 走到的房间=%s 战斗=%d 赢=%d Boss 赢=%d 事件=%d 商店=%d 用时=%.0fs" % [nights, stats["results"], stats["rooms"], stats["battles"], stats["wins"], stats["boss_wins"], stats["events"], stats["shops"], secs])
	print("CAMPAIGN 局外：夜=%d 怪物=%s 打败的房子=%d 开放机制=%s" % [Meta.profile.nights, Meta.profile.kinds(), Meta.profile.houses_beaten(), Meta.profile.open_mechs()])
	DirAccess.remove_absolute(ProjectSettings.globalize_path(SAVE))
	RunSave.clear()
	print("CAMPAIGN_RESULT ", "FAIL %d" % fails if fails else "PASS")
	tree.quit(1 if fails else 0)

# ================================================================ 安全屋：关掉破晓面板、领解锁、出征
func home_step(night: int) -> bool:
	var tree := get_tree()
	var home = tree.current_scene
	if not check(scene_kind() == "home", "第 %d 夜从安全屋出发" % (night + 1)): return false
	await tree.create_timer(0.4).timeout
	var p: Profile = Meta.profile
	if night > 0:
		check(p.nights == night, "过了 %d 夜（存档记 %d）" % [night, p.nights])
		check(home.dawn, "回家是破晓")
	if not check(home.views.size() == p.kinds().size(), "屋里的怪物（%d）= 名册（%d）" % [home.views.size(), p.kinds().size()]): return false
	for i in 4:
		if home.ui.is_modal(): home.ui.close_modal()
		await frames(2)
	# 领解锁：点怪物进解锁仪式，随机挑一个候选
	for k in p.kinds():
		var guard := 0
		while p.pending(k) > 0 and guard < 6:
			guard += 1
			home.focus_monster(k)
			await frames(2)
			var cands: Array = p.candidates(k)
			if not check(cands.size() > 0, "%s 有待领取的解锁就有候选" % k): break
			var before := p.unlocked(k).size()
			p.claim_unlock(k, pick(cands))
			check(p.unlocked(k).size() == before + 1, "%s 领到一个新技能" % k)
			if home.ui.is_modal(): home.ui.close_modal()
			await frames(2)
	# 出征：点门打开出征流程；配装随机换进新解锁的技能
	home.activate({"id": "door"})
	await frames(3)
	check(home.ui.is_modal(), "点门打开出征流程")
	var team: Array = p.kinds()
	var tmax := mini(int(Profile.cfg("team_max", 5)), team.size())
	team.shuffle()
	team = team.slice(0, tmax)
	var lo := {}
	for k in team:
		var un: Array = p.unlocked(k).filter(func(s): return not Profile.entry(k, s).is_empty())
		var l: Array = p.loadout(k)
		if un.size() > 4 and rng.randf() < 0.7:
			un.shuffle()
			var cand: Array = un.slice(0, 4)
			if p.valid_loadout(k, cand): l = cand
		lo[k] = l
	home.ui.close_modal(false)
	home.ui.depart.emit(team, lo)
	await tree.scene_changed
	await frames(2)
	if not check(Meta.in_run() and RunState.current != null and RunState.current.expedition, "出发进走廊"): return false
	var run := RunState.current
	note("  队伍 %s，开局安稳度 %d，金 %d，第一局=%s，开放机制=%s" % [team, run.calm, run.gold, run.first_run, run.meta_info.get("mechs", "全开")])
	if night == 0:
		var sr := Expedition.script_room(run, 0)
		check(run.first_run and run.door_offer.size() == (1 if sr.size() else 2), "账号第一局：写死的流程 1 扇门（否则 2 扇）")
		check(run.calm == Expedition.calm_start(), "第一局开局安稳度 = calm_start（%d）" % run.calm)
	return true

# ================================================================ 一局
func play_run(night: int) -> bool:
	var tree := get_tree()
	var same := 0
	var last_sig := ""
	var shop_acts := 0
	var steps := 0
	while true:
		steps += 1
		if steps > 600:
			check(false, "一局走了 600 步还没结束")
			return false
		var k := scene_kind()
		if k == "home":
			note("  回家：%s，走到房间 %d" % [stats["results"][-1] if stats["results"].size() else "?", stats["rooms"][-1] if stats["rooms"].size() else 0])
			return true
		if k == "battle":
			if not await play_battle(tree.current_scene): return false
			continue
		if k != "run":
			check(false, "未知场景 %s" % k)
			return false
		var cor = tree.current_scene
		await frames(3)
		if scene_kind() != "run": continue
		var run: RunState = cor.run
		var sig := "%s|%d|%d|%d|%s|%s|%d|%d" % [run.phase, run.room_index, run.node_index, run.pending.size(), cor.event_report.is_empty(), JSON.stringify(cor.event_pick), run.gold, run.relics.size()]
		same = same + 1 if sig == last_sig else 0
		last_sig = sig
		if same >= 30:
			check(false, "走廊卡住：%s（最后几步 %s）" % [sig, log_lines.slice(-6)])
			return false
		if cor.busy:
			await tree.create_timer(0.2).timeout
			continue
		# 战后奖励：遗物 / 契约三选一在 HUD 上，招募和升级在主区域
		if run.pending.size() and run.phase != "end" and cor.event_report.is_empty():
			var pk := str(run.pending[0].get("kind", ""))
			if pk in ["recruit", "levelup"]:
				var bs := buttons(cor.body)
				if pk == "recruit": bs = bs.filter(func(b): return not b.text.contains("算了")) if rng.randf() < 0.7 else bs
				press(pick(bs), pk)
			else:
				var hb := buttons(cor.hud)
				var take := hb.filter(func(b): return not b.text.contains("跳过") and not b.text.contains("不要"))
				press(pick(take) if take.size() and rng.randf() < 0.9 else pick(hb), "遗物")
			await frames(2)
			continue
		if not cor.event_report.is_empty():
			press(pick(buttons(cor.body, "继续")), "事件继续")
			continue
		if run.room_index >= 1 and run.phase == "cards" and special == "corridor_resume":
			special = ""
			if not await quit_and_resume("走廊"): return false
			var r2 := RunState.current
			check(r2 != run and r2.room_index == run.room_index and r2.node_index == run.node_index and r2.phase == "cards" and r2.calm == run.calm and r2.gold == run.gold \
				and JSON.stringify(r2.card_offer) == JSON.stringify(run.card_offer) and r2.relics == run.relics, "走廊读档：房间、节点、任务卡、安稳度、金、遗物都一样")
			continue
		if run.room_index >= 1 and run.phase == "cards" and special == "abandon":
			special = ""
			check(cor.pause_menu.room1_cleared, "打完第 1 个房间：暂停菜单知道")
			cor.pause_menu.home_requested.emit()
			await tree.scene_changed
			await frames(3)
			if not check(scene_kind() == "run" and RunState.current.phase == "end" and RunState.current.result == "abandon", "放弃：先到走廊的一夜回顾"): return false
			continue
		match run.phase:
			"doors":
				var ds := buttons(cor.body)
				if check(ds.size() == run.door_offer.size(), "门都能点（%d/%d）" % [ds.size(), run.door_offer.size()]):
					press(pick(ds), "门")
					note("  房间 %d：%s" % [run.room_index + 1, run.rooms[-1].get("type", "?") if run.rooms.size() else "?"])
					shop_acts = 0
			"cards":
				var want: Array = Expedition.script_room(run).get("cards", {}).get(str(run.node_index), [])
				if want.size(): check(run.card_offer.map(func(c): return c["map"]) == want.map(func(e): return e["map"]), "第一局写死的任务卡（房间 %d 节点 %d）" % [run.room_index + 1, run.node_index + 1])
				press(pick(buttons(cor.body, "接下这一夜")), "任务卡")
				await tree.create_timer(0.6).timeout
			"node":
				var nb := buttons(cor.body)
				press(pick(nb), "出发")
				await tree.create_timer(0.6).timeout
			"event":
				if same == 0 and cor.event_pick.is_empty(): stats["events"] += 1
				press(pick(buttons(cor.body)), "事件 " + run.event)
			"shop":
				if shop_acts == 0: stats["shops"] += 1
				shop_acts += 1
				var sb := buttons(cor.body).filter(func(b): return not b.text.contains("离开") and not b.text.contains("刷新"))
				if shop_acts > 4 or sb.is_empty() or rng.randf() < 0.35:
					press(pick(buttons(cor.body, "离开商店")), "离开商店")
				else:
					press(pick(sb), "商店")
			"end":
				await tree.create_timer(0.3).timeout
				stats["rooms"].append(run.room_index + 1)
				stats["results"].append(run.result)
				var hb2 := buttons(cor.body, "回安全屋")
				if not check(hb2.size() == 1, "回顾页有回安全屋（%s）" % run.result): return false
				press(hb2[0], "回家")
				await tree.scene_changed
				await frames(2)
	return true

# ================================================================ 中途退出再读档
## 像关掉游戏再打开：内存里的这一局清掉，回安全屋，从局内存档读回来
func quit_and_resume(where: String) -> bool:
	var tree := get_tree()
	Engine.time_scale = 1.0
	Settings.enter_battle(false)
	Meta.run = {}
	RunState.current = null
	Meta.resume_battle = {}
	tree.change_scene_to_file(Meta.SAFEHOUSE)
	await tree.scene_changed
	await frames(3)
	if not check(Meta.can_resume(), "%s退出以后有局内存档" % where): return false
	var home = tree.current_scene
	if home.ui.is_modal(): home.ui.close_modal()
	if not check(Meta.resume(), "%s读档成功" % where): return false
	await tree.scene_changed
	await frames(4)
	note("    （%s退出再读档）" % where)
	return true

## 战斗里比对用的状态：轮数、每个单位的种类、位置、血、状态、地面
func snapshot(game) -> String:
	var st = game.s
	var us := []
	for u in st.units:
		if u.alive: us.append([u.kind, u.side, u.pos, u.hp, u.burn, u.poison, u.wet])
	us.sort_custom(func(a, b): return str(a) < str(b))
	var gs := []
	for c in st.ground: gs.append([c, st.ground[c]])
	gs.sort_custom(func(a, b): return str(a) < str(b))
	return JSON.stringify([st.turn_no, us, gs, RunState.current.calm])

# ================================================================ 一场战斗（真场景 + 自动玩家）
func play_battle(game) -> bool:
	var tree := get_tree()
	var run := RunState.current
	var card := run.card
	var ri := run.room_index
	var ni := run.node_index
	stats["battles"] += 1
	if not await wait_until(func(): return game.phase == "select", 20.0):
		check(false, "战斗场景没进选人（phase=%s）" % game.phase)
		return false
	await frames(2)
	var go_b := buttons(game.hud, "进入房间")
	if not check(go_b.size() == 1, "选人界面有进入房间"): return false
	press(go_b[0], "进入房间")
	Engine.time_scale = speed
	game.show.speed = speed
	var t0 := Time.get_ticks_msec()
	var rounds := 0
	while not game.over:
		if Time.get_ticks_msec() - t0 > 600000:
			check(false, "一场战斗打了 10 分钟（%s，phase=%s，第 %d 轮）" % [card.get("map", ""), game.phase, game.s.turn_no if game.s else -1])
			return false
		if game.phase == "deploy":
			await tree.create_timer(0.3).timeout
			game.deploy_done.emit()
			await frames(2)
			continue
		if game.phase != "player":
			await tree.create_timer(0.1).timeout
			continue
		rounds += 1
		if rounds > max_rounds:
			check(false, "战斗 %d 轮还没结束（%s，目标 %s，敌人 %d）" % [max_rounds, card.get("map", ""), card["goal"]["type"], game.s.alive_units("enemy").size()])
			return false
		if rounds == 3 and special == "battle_resume" and game.phase == "player":
			special = ""
			var snap := snapshot(game)
			if not await quit_and_resume("战斗"): return false
			game = tree.current_scene
			if not check(scene_kind() == "battle", "战斗读档回到战斗场景"): return false
			if not await wait_until(func(): return game.phase == "player" or game.over, 30.0):
				check(false, "战斗读档以后没回到我方回合（phase=%s）" % game.phase)
				return false
			Engine.time_scale = speed
			game.show.speed = speed
			var snap2 := snapshot(game)
			check(snap2 == snap, "战斗读档回放和退出前一样（%s）\n  退出前 %s\n  读档后 %s" % [card.get("map", ""), snap, snap2])
			continue
		await game._test_step("auto:1", "")
	await frames(2)
	var win: bool = bool(run.last_report.get("win", false))
	if win: stats["wins"] += 1
	if win and card.get("boss", false): stats["boss_wins"] += 1
	note("    房间 %d 节点 %d %s %s%s：%s 第 %d 轮，倒地 %d，安稳度 %d" % [ri + 1, ni + 1, card.get("map", ""), card["goal"]["type"], "（Boss）" if card.get("boss", false) else "", "赢" if win else "输", game.s.turn_no, int(game.s.stats.get("hero_downs", 0)), run.calm])
	if not await wait_until(func(): return buttons(game.hud, "回到走廊").size() + buttons(game.hud, "结算").size() > 0, 30.0):
		check(false, "战斗结束没出结果面板（%s）" % card.get("map", ""))
		return false
	var rb := buttons(game.hud, "回到走廊") + buttons(game.hud, "结算")
	press(rb[0], "战斗结果")
	await tree.scene_changed
	Engine.time_scale = 1.0
	await frames(2)
	return true
