extends Node
## 规则压力测试：随机打很多局，每一步之后检查状态是否合法，并检查"预览 = 实际结果"。
## 运行：Godot --headless --path Game/godot res://tests/fuzz.tscn -- [局数] [种子] [relics]
## 第三个参数写 relics：每局随机带 0~6 件遗物（不管前置条件），不变式必须全过。
## 第三个参数写 skills：每只怪物从技能池（12 第 3.7 节，10 个）随机挑 4 个当配装，新被动也一起压。
## 两个都要就写 relics+skills。第三个参数含 ups：携带的技能随机强化 / 升级（策划案 24）。
## 走的是和游戏一样的 Rules + Flow，不创建任何画面。

static var GROUNDS: Array = [""] + Rules.DB["terrain"].keys()   # 规则表里的所有地形（加新地形不用改这里）
var relic_mode := false
var skill_mode := false
var foes_mode := false       # 敌人模式：开局敌人和增援换成随机种类（所有 enemy_ai.json 里的敌人，15 的新敌人也在里面）
var hazard_mode := false      # 灾害模式（16 §3）：每局随机 1~2 种灾害（炸弹雨、冰雹……），一半的局爆炸回血 / 每回合回血
var ups_mode := false         # 强化 / 升级模式（24）：每只怪物携带的技能随机强化 0~2 次、一半升级
var terrain_mode := false     # 地形模式：开局在空地上随机撒地形批次 A（P4-B），看推动、坠落、推送的不变式
var device_mode := false      # 电器模式（客厅，31）：开局放一对雪花电视（会挪），一半的局加落地扇、插线板 + 电线
const BATCH_A := ["冰面", "毒冰", "冰刺", "水流↑", "水流→", "水流↓", "水流←", "熔蜡", "蜡块", "坑洞", "裂地板", "玩具轨道↑", "玩具轨道→", "玩具轨道↓", "玩具轨道←", "泥"]
var skill_use := {}           # 技能模式：每个技能被带了几次
var relic_use := {}           # 遗物模式：每件遗物被带了几局
const HEROES := ["fire01", "poison01", "water01", "elec01"]

var rng := RandomNumberGenerator.new()
var fails := 0
var stats := {}
var step_log: Array = []      # 当前这局的最近几步，出错时打印
var all_events := 0
var reactions := {}           # 统计触发过哪些反应 / 事件，看覆盖面
var ev_hash := HashingContext.new()   # 全部事件的指纹：重构前后对比，确认结果逐字节相同

func _ready() -> void:
	var args := OS.get_cmdline_user_args()
	var games := int(args[0]) if args.size() > 0 else 200
	var seed0 := int(args[1]) if args.size() > 1 else 1
	relic_mode = args.size() > 2 and "relics" in args[2]
	skill_mode = args.size() > 2 and "skills" in args[2]
	terrain_mode = args.size() > 2 and "terrain" in args[2]
	device_mode = args.size() > 2 and "devices" in args[2]
	ups_mode = args.size() > 2 and "ups" in args[2]
	foes_mode = args.size() > 2 and "foes" in args[2]
	hazard_mode = args.size() > 2 and "hazards" in args[2]
	var t0 := Time.get_ticks_msec()
	ev_hash.start(HashingContext.HASH_MD5)
	for gi in games:
		var sd := seed0 + gi
		rng.seed = sd
		var li := gi % Levels.LIST.size()
		var team := (HEROES + Profile.locked_pool()) if skill_mode else HEROES.duplicate()   # skills 模式带上要解锁的新怪物（策划案 20）
		_shuffle(team)
		team = team.slice(0, 3)
		var rel := []
		if relic_mode:
			var pool := Relics.all_ids()
			pool.sort()
			_shuffle(pool)
			rel = pool.slice(0, rng.randi_range(0, 6))
			for id in rel: relic_use[id] = relic_use.get(id, 0) + 1
		var res := _play(li, team, sd, rel)
		var key := "L%d" % (li + 1)
		if not stats.has(key): stats[key] = {"win": 0, "lose": 0, "timeout": 0, "error": 0}
		stats[key][res] += 1
	print("FUZZ games=%d seed0=%d time=%.1fs events=%d" % [games, seed0, (Time.get_ticks_msec() - t0) / 1000.0, all_events])
	for k in stats: print("  ", k, " ", stats[k])
	var keys := reactions.keys()
	keys.sort()
	print("  覆盖到的事件/反应：", ", ".join(keys.map(func(x): return "%s×%d" % [x, reactions[x]])))
	if relic_mode: print("  遗物覆盖：%d / %d 件被带过" % [relic_use.size(), Relics.all_ids().size()])
	if skill_mode:
		var total := 0
		for k in HEROES + Profile.locked_pool(): total += Profile.slot_ids(k).size()
		print("  技能覆盖：%d / %d 个占槽技能被带过" % [skill_use.size(), total])
	print("  事件指纹：", ev_hash.finish().hex_encode())
	print("FUZZ_RESULT ", "FAIL %d" % fails if fails > 0 else "PASS")
	get_tree().quit(1 if fails > 0 else 0)

## 敌人模式：关卡的开局敌人、增援全部换成随机种类
func _random_foes(L0: Dictionary) -> Dictionary:
	var L := L0.duplicate(true)
	var kinds: Array = EnemyAI.DB.get("units", {}).keys()
	kinds.sort()
	var afx: Array = Rules.AFFIX.keys().filter(func(k): return not str(k).begins_with("_"))   # 跳过 _doc
	afx.sort()
	var es := []
	for e in L.get("enemies", []):
		var ne: Array = [kinds[rng.randi_range(0, kinds.size() - 1)], e[1]]      # [种类, 位置, 额外]
		if rng.randf() < 0.3: ne.append({"elite": true, "affix": afx[rng.randi_range(0, afx.size() - 1)]})
		es.append(ne)
	L["enemies"] = es
	var waves: Dictionary = L.get("waves", {})
	for k in waves:
		var arr: Array = waves[k]
		for i in arr.size():
			var nk: String = kinds[rng.randi_range(0, kinds.size() - 1)]
			if not arr[i] is Dictionary: arr[i] = {"kind": nk}
			arr[i]["kind"] = nk
			if rng.randf() < 0.3:
				arr[i]["elite"] = true
				arr[i]["affix"] = afx[rng.randi_range(0, afx.size() - 1)]
	return L

func _shuffle(a: Array) -> void:
	for i in range(a.size() - 1, 0, -1):
		var j := rng.randi_range(0, i)
		var t = a[i]; a[i] = a[j]; a[j] = t

# ---------------------------------------------------------------- 一局
var s: GState
var flow: Flow
var globe_pos := {}
var cur := ""
var cur_ups := {}

func _play(li: int, team: Array, sd: int, rel := []) -> String:
	var L: Dictionary = Levels.LIST[li]
	if foes_mode: L = _random_foes(L)
	s = Levels.build_from(L, team, li, rel, sd)
	if skill_mode:
		for h in s.alive_units("hero"):
			var pool := Profile.slot_ids(h.kind)
			_shuffle(pool)
			var pick := pool.slice(0, 4)
			for sid in pick: skill_use[sid] = skill_use.get(sid, 0) + 1
			h.loadout = Profile.expand(h.kind, pick)
	if ups_mode:
		var rs: Dictionary = s.rs.duplicate(true)
		var sr := RunState.new()
		for h in s.alive_units("hero"):
			for x in (Bot.skills_of(h) if not h.loadout.is_empty() else Data.skills_of(h.kind)):
				var b := SkillUps.boost_of(x)
				for i in rng.randi_range(0, 2):
					if not b.is_empty(): SkillUps.take(sr, h.kind, x["name"], "boost")
				if rng.randf() < 0.5 and not SkillUps.up_of(x).is_empty(): SkillUps.take(sr, h.kind, x["name"], "up")
		for op in SkillUps.ops(sr): Relics._op(s, rs, op, "ups")
		s.rs = rs
		cur_ups = sr.skill_up
	if terrain_mode:
		for k in rng.randi_range(4, 10):
			var c := Vector2i(rng.randi_range(0, s.w - 1), rng.randi_range(0, s.h - 1))
			if s.blocked(c) or s.unit_at(c) != null or c in s.spawn_points or s.ground.has(c): continue
			var gname: String = BATCH_A[rng.randi_range(0, BATCH_A.size() - 1)]
			s.ground[c] = gname
			if s.has_dur(gname): s.gtime[c] = s.dur(gname)
	if device_mode: _add_devices()
	if hazard_mode:
		var ids: Array = Rules.MODS["hazards"].keys()
		ids.sort()
		for k in rng.randi_range(1, 2):
			s.hazard_rules.append({"id": ids[rng.randi_range(0, ids.size() - 1)], "n": rng.randi_range(2, 7), "from": rng.randi_range(1, 2), "every": rng.randi_range(1, 2)})
		for key in ["explode_heal", "hero_regen", "enemy_regen"]:
			if rng.randf() < 0.3: s.params[key] = 1
	flow = Flow.new(s, L)
	step_log = []
	globe_pos = {}
	for g in s.alive_units("target"): globe_pos[g.uid] = g.pos
	cur = "L%d seed %d team %s relics %s" % [li + 1, sd, "+".join(team), ",".join(rel)]
	if hazard_mode: cur += " hazards %s" % str(s.hazard_rules)
	if skill_mode: cur += " loadouts %s" % str(s.alive_units("hero").map(func(h): return h.loadout))
	if ups_mode: cur += " ups %s" % str(cur_ups)
	# 开局：遗物开战触发器，敌人原地宣告，排第一波增援
	_ev("开战", flow.battle_start())
	flow.begin_plan()
	for e in flow.enemies_in_order(): _ev("开局宣告", flow.plan_one(e, false))
	_ev("开局之后", flow.after_opening())
	flow.schedule_spawns()
	if not _check("开局"): return "error"
	for round_i in 12:
		# ---- 我方回合
		_ev("回合开始", Rules.new(s).start_player_turn())
		if not _check("回合开始"): return "error"
		var r0 := flow.result()
		if r0 != "": return r0
		var hs := s.alive_units("hero")
		_shuffle(hs)
		for h in hs:
			if not h.alive: continue
			var move_first := rng.randf() < 0.6
			if move_first and not _random_move(h): return "error"
			if flow.result() != "": return flow.result()
			if h.alive and rng.randf() < 0.9 and not _random_skill(h): return "error"
			if flow.result() != "": return flow.result()
			if h.alive and not move_first and rng.randf() < 0.5 and not _random_move(h): return "error"
			if flow.result() != "": return flow.result()
		# ---- 敌方回合
		_ev("DoT", Rules.new(s).dot_phase())
		if not _check("DoT"): return "error"
		if flow.result() != "": return flow.result()
		for e in flow.enemies_in_order():
			_ev("执行意图 %s#%d" % [e.kind, e.uid], flow.execute(e))
			if not _check("执行意图"): return "error"
			if flow.result() != "": return flow.result()
		flow.begin_plan()
		for e in flow.enemies_in_order():
			_ev("移动宣告 %s#%d" % [e.kind, e.uid], flow.plan_one(e, true))
			if not _check("移动宣告"): return "error"
		for sp in s.pending_spawns:
			_ev("增援 %s@%s" % [sp["kind"], sp["cell"]], flow.emerge_one(sp)["ev"])
		s.pending_spawns = []
		flow.plan_new()
		if not _check("增援"): return "error"
		if not _check_intents(): return "error"
		if flow.result() != "": return flow.result()
		# ---- 场景回合
		_ev("场景回合", flow.scene_round())
		if not _check("场景回合"): return "error"
		var r1 := flow.result()
		if r1 != "": return r1
		if flow.rounds_done(): return "win"
		flow.schedule_spawns()
		if not _check("排增援"): return "error"
	return "timeout"

func _random_move(h) -> bool:
	if h.moved: return true
	var reach := Rules.new(s).reachable(h)
	var keys := reach.keys().filter(func(c): return c != h.pos)
	if keys.is_empty(): return true
	var c: Vector2i = keys[rng.randi_range(0, keys.size() - 1)]
	var r := Rules.new(s)
	r.actor = h
	r.walk(h, reach[c])
	h.moved = true
	_ev("%s 移动到 %s" % [h.kind, c], r.ev)
	return _check("移动")

func _skills(h) -> Array:
	var out := []
	var r := Rules.new(s)
	for sk in (Bot.skills_of(h) if skill_mode else Data.skills_of(h.kind)):
		if r.skill_usable(h, sk): out.append(sk)
	return out

func _random_skill(h) -> bool:
	if h.acted: return true
	var list := _skills(h)
	if list.is_empty(): return true
	var sk: Dictionary = list[rng.randi_range(0, list.size() - 1)]
	var ts := Rules.new(s).targets(h, sk)
	if ts.is_empty():
		return _fail("skill_usable 为真但没有可选目标：%s" % sk["name"])
	var t: Dictionary = ts[rng.randi_range(0, ts.size() - 1)]
	var extra := {}
	if sk["name"] == "众口":
		extra["cells"] = [t["cell"]]
		for i in int(s.params["marks_max"]) - 1:
			extra["cells"].append(ts[rng.randi_range(0, ts.size() - 1)]["cell"])
	for k in t:
		if k != "cell" and k != "dir": extra[k] = t[k]   # 吸火 victim；传话、牵云 src / dist
	var heart_before := s.heart
	# 预览：在副本上结算
	var sim := s.clone()
	var pev := Rules.new(sim).cast(sim.unit(h.uid), sk, t["cell"], t["dir"], extra.duplicate(true))
	# 实际结算
	var ev := Rules.new(s).cast(h, sk, t["cell"], t["dir"], extra)
	_ev("%s 放 %s → %s" % [h.kind, sk["name"], t["cell"]], ev)
	var a := _dump(sim)
	var b := _dump(s)
	if a != b:
		return _fail("预览和实际结果不一致：%s\n预览：%s\n实际：%s" % [sk["name"], a, b])
	if pev.size() != ev.size():
		return _fail("预览和实际的事件数量不同：%s %d vs %d" % [sk["name"], pev.size(), ev.size()])
	var msk: Dictionary = Rules.new(s).mod_skill(sk)      # 遗物、强化改过的心力（24）
	var cost := int(msk.get("costAmount", 0)) if msk.get("cost") == "心力" else 0
	if cost > heart_before:
		return _fail("心力不够也放出来了：%s 需要 %d 只有 %d" % [sk["name"], cost, heart_before])
	# 枕套（20 §4.7）和"抢着上"（21）会把 acted 还回去：本回合还能再出手一次
	var again := ev.any(func(x): return (x["t"] == "relic" and x["id"] == "r_pillowcase") or (x["t"] == "passive" and x["name"] == "抢着上"))
	if not h.acted and h.alive and not again:
		return _fail("放完技能后 acted 没有置为 true：%s" % sk["name"])
	return _check("放技能 " + sk["name"])

# ---------------------------------------------------------------- 检查
func _ev(what: String, ev: Array) -> void:
	step_log.append(what)
	if step_log.size() > 12: step_log.pop_front()
	all_events += ev.size()
	if ev.size(): ev_hash.update(var_to_str(ev).to_utf8_buffer())
	for e in ev:
		if not e.has("t"):
			_fail("事件缺少类型字段：%s" % e); continue
		var k: String = e["t"]
		if k == "heart" and e.has("kind"): k = "反应:" + str(e["kind"])
		if k == "passive": k = "被动:" + str(e["name"])
		if k == "cast" and skill_mode: reactions["技能:" + str(e["skill"])] = reactions.get("技能:" + str(e["skill"]), 0) + 1
		reactions[k] = reactions.get(k, 0) + 1
		if e["t"] == "damage":
			var u := s.unit(e["uid"])
			if u == null: continue
			var kind: String = e["kind"]
			var bad := (u.kind == "fire01" and kind in ["火", "爆炸"]) or (u.kind == "water01" and kind == "水") \
				or (u.kind == "elec01" and kind == "电") or (u.kind == "poison01" and kind == "中毒")
			if bad and Rules.unit_immune(u, kind): _fail("免疫失效：%s 受到了 %s 伤害" % [u.kind, kind])
			if e["amount"] <= 0: _fail("出现了 0 或负数伤害事件：%s" % e)
		if e["t"] == "relic" and not (e["id"] in s.relics): _fail("没带的遗物发了生效事件：%s" % e["id"])

func _check(where: String) -> bool:
	var seen := {}
	for u in s.units:
		if not u.alive: continue
		if seen.has(u.pos): return _fail("%s：两个单位站在同一格 %s" % [where, u.pos])
		seen[u.pos] = true
		if not s.in_bounds(u.pos): return _fail("%s：单位出界 %s#%d %s" % [where, u.kind, u.uid, u.pos])
		if s.props.has(u.pos): return _fail("%s：单位站在障碍上 %s#%d %s" % [where, u.kind, u.uid, u.pos])
		if s.blocked(u.pos): return _fail("%s：单位站在阻挡地形上 %s#%d %s %s" % [where, u.kind, u.uid, u.pos, s.g(u.pos)])
		if s.gprop(s.g(u.pos), "fall") and not (u.elite or u.boss or u.side == "target") and not Rules.unit_has_prop(u, "flying"):
			return _fail("%s：单位站在坑洞上没有掉下去 %s#%d %s" % [where, u.kind, u.uid, u.pos])
		if u.hp < 1 or u.hp > u.max_hp: return _fail("%s：血量不合法 %s#%d hp=%d/%d" % [where, u.kind, u.uid, u.hp, u.max_hp])
		if u.shield < 0 or u.burn < 0: return _fail("%s：护盾或燃烧为负 %s#%d" % [where, u.kind, u.uid])
		var burst_at := int(s.params["poison_burst_at"])
		if u.poison < 0 or u.poison >= burst_at: return _fail("%s：中毒层数不合法 %s#%d poison=%d（满 %d 应该毒爆）" % [where, u.kind, u.uid, u.poison, burst_at])
		if u.rage < 0 or u.rage > int(s.params["rage_turns"]): return _fail("%s：狂怒回合数不合法 %d" % [where, u.rage])
		if u.burn > 0 and "火" in Rules.unit_rule(u).get("reaction_immune", []): return _fail("%s：%s 免疫燃烧（灯下）却身上有燃烧" % [where, u.kind])
		if u.side == "target":
			# 目标物只吃 accept 里的元素（D58）：蛛丝茧、替身布偶（20 §4.8）会被点燃
			if (u.burn > 0 and not Rules.obj_accepts(u, "火")) or u.poison > 0 or u.wet: return _fail("%s：玻璃球吃到了状态（违反 D58）" % where)
			if globe_pos.get(u.uid, u.pos) != u.pos and Rules.obj_role(u) != "device": return _fail("%s：玻璃球被移动了" % where)
			if u.kind == "tv" and (u.link < 0 or s.units.filter(func(o): return o.uid == u.link and o.alive and o.link == u.uid).size() != 1):
				return _fail("%s：电视 #%d 没有配好对" % [where, u.uid])
		if u.side != "hero" and u.rage > 0: return _fail("%s：非我方单位有狂怒" % where)
	for u in s.units:
		if not u.alive and u.hp > 0 and u.max_hp > 0: return _fail("%s：%s#%d 标记死亡但血量 %d" % [where, u.kind, u.uid, u.hp])
	if s.heart < 0 or s.heart > int(s.params["heart_cap"]): return _fail("%s：心力越界 %d" % [where, s.heart])
	if s.heart_gain < 0 or s.heart_gain > int(s.params["heart_gain_per_turn"]): return _fail("%s：本回合反应心力超过上限：%d" % [where, s.heart_gain])
	for c in s.ground:
		if not s.in_bounds(c): return _fail("%s：地形在界外 %s" % [where, c])
		if s.props.has(c): return _fail("%s：地形长在障碍上 %s" % [where, c])
		if not (s.ground[c] in GROUNDS): return _fail("%s：未知地形 %s" % [where, s.ground[c]])
		if s.ground[c] == "": return _fail("%s：空字符串地形残留 %s" % [where, c])
	for c in s.gtime:
		if s.ground.has(c) and s.gtime[c] < 1 and s.has_dur(s.ground[c]): return _fail("%s：持续时间到了地形还在 %s %s" % [where, c, s.ground[c]])
	for m in s.marks:
		if not s.in_bounds(m): return _fail("%s：众口标记在界外 %s" % [where, m])
	if s.marks.size() > int(s.params["marks_max"]): return _fail("%s：众口标记超过上限 %d 个" % [where, s.marks.size()])
	var hz_seen := {}
	for hz in s.hazards:
		var hc: Vector2i = hz["cell"]
		if hz_seen.has(hc): return _fail("%s：同一格落了两个灾害 %s" % [where, hc])
		hz_seen[hc] = true
		if not s.in_bounds(hc) or s.props.has(hc): return _fail("%s：灾害落在界外或障碍上 %s" % [where, hc])
		if Rules.hazard_def(str(hz["id"])).is_empty(): return _fail("%s：未知灾害 %s" % [where, hz["id"]])
	if s.bounty_uid >= 0 and (s.unit(s.bounty_uid) == null or s.unit(s.bounty_uid).side != "enemy"): return _fail("%s：碎镜子标记的不是敌人" % where)
	return true

func _check_intents() -> bool:
	var r := Rules.new(s)
	var on_target := {}
	for e in s.alive_units("enemy"):
		if e.intent.is_empty(): continue
		if not EnemyAI.is_skill(e.intent.get("skill", "")) and not (e.intent.get("mimic", false) and Glitch.copyable(Data.skill(str(e.intent.get("as", "")), str(e.intent["skill"]), true))):
			return _fail("未知的敌人意图：%s" % e.intent)     # 复制者（26 §4）的意图是我方的技能
		if s.spawn_points.has(e.pos) and false: pass
		var cells := r.intent_cells(e)
		var t = s.unit_at(cells[0]) if cells.size() else null
		# 替身布偶本来就是让敌人去打的，不算在守护目标的瞄准上限里
		if t and t.side == "target" and Rules.OBJ.get(t.kind, {}).get("role", "") != "decoy": on_target[t.uid] = on_target.get(t.uid, 0) + 1
	for k in on_target:
		if on_target[k] > 2: return _fail("玻璃球同时被 %d 个敌人瞄准（上限 2）" % on_target[k])
	return true

func _fail(msg: String) -> bool:
	fails += 1
	if fails <= 15:
		print("FAIL [%s] %s" % [cur, msg])
		print("     最近几步：", " | ".join(step_log))
	return false

## 把状态写成字符串，用来比对预览和实际
func _dump(st: GState) -> String:
	var parts := []
	for u in st.units:
		parts.append("%d:%s:%s:%s:%d/%d:sh%d:b%d:p%d:w%s:r%d:%s:%s:%s" % [u.uid, u.kind, u.side, u.pos, u.hp, u.max_hp, u.shield, u.burn, u.poison, u.wet, u.rage, u.alive, u.acted, u.intent])
	var gk := st.ground.keys()
	gk.sort()
	for c in gk: parts.append("%s=%s(%s)" % [c, st.ground[c], st.gtime.get(c, "-")])
	parts.append("heart=%d gain=%d marks=%s" % [st.heart, st.heart_gain, st.marks])
	return ";".join(parts)

## 电器模式：空地上放一对电视（屏幕朝棋盘里面、随机挪动方向），一半的局再放落地扇、插线板 + 一串电线
func _free_cell() -> Vector2i:
	for i in 40:
		var c := Vector2i(rng.randi_range(0, s.w - 1), rng.randi_range(0, s.h - 1))
		if s.in_bounds(c) and not s.blocked(c) and s.unit_at(c) == null and not (c in s.spawn_points) and not s.ground.has(c): return c
	return Vector2i(-1, -1)

func _inward(c: Vector2i) -> Vector2i:
	var opts := [Vector2i(1, 0), Vector2i(-1, 0), Vector2i(0, 1), Vector2i(0, -1)].filter(func(d): return s.in_bounds(c + d))
	return opts[rng.randi_range(0, opts.size() - 1)]

func _add_devices() -> void:
	var a := _free_cell()
	var b := _free_cell()
	if a.x >= 0 and b.x >= 0 and a != b:
		var t1 := s.add_unit("tv", "target", a); t1.facing = _inward(a)
		var t2 := s.add_unit("tv", "target", b); t2.facing = _inward(b)
		t1.link = t2.uid; t2.link = t1.uid
		if rng.randf() < 0.6: t1.drift = [Vector2i(1, 0), Vector2i(0, 1)][rng.randi_range(0, 1)]
	if rng.randf() < 0.5:
		var f := _free_cell()
		if f.x >= 0:
			var fan := s.add_unit("floorfan", "target", f); fan.facing = _inward(f)
			if rng.randf() < 0.5: fan.drift = _inward(f)
	if rng.randf() < 0.5:
		var p := _free_cell()
		if p.x >= 0:
			s.ground[p] = "插线板"
			var c := p
			var d := _inward(p)
			for i in rng.randi_range(2, 5):
				c += d
				if not s.in_bounds(c) or s.blocked(c) or s.ground.has(c): break
				s.ground[c] = "电线"
