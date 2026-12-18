class_name Bonds
extends RefCounted
## 请战、羁绊、局内经验与升级（策划案 21，R15，D89）。纯规则，数据在 data/run/bonds.json。
##
## - 请战：每个战斗节点挑人之前，按种子 volunteer/{房间}/{节点} 掷一次（默认 10%）。抽中的怪物在挑人界面冒"我想上！"，
##   选它上场就拿到加成。结果只取决于种子和局状态，所以任务卡、挑人界面、读档回放、战后结算算出来都一样。
## - 羁绊：run.bonds = [{a, b, type}]，一只怪物最多一个。只有两只同时上场才生效。由事件结成（RunEvents 的 bond 效果）。
## - 经验：14 §5.5。亲手击杀 +2 给出手的；环境击杀上场的各 +1；师徒同时上场时，两只里谁亲手击杀两只都 +2。
##   升级在走廊上三选一属性（run.pending 的 levelup）。
##
## 战斗里的效果都经过 Expedition.level_of 写进关卡的 hero_mods / bonds，再由 Levels.build_from 放到单位上，
## BattleSim（自动玩家、读档回放）和 main.gd 走同一条路。

const PATH := "res://data/run/bonds.json"
static var CFG: Dictionary = Expedition._read(PATH)

static func vol_types() -> Dictionary:
	return CFG.get("volunteer", {}).get("types", {})

static func vol_def(type: String) -> Dictionary:
	return vol_types().get(type, {})

static func bond_def(type: String) -> Dictionary:
	return CFG.get("bonds", {}).get(type, {})

static func xp_cfg() -> Dictionary:
	return CFG.get("xp", {})

static func stat_def(id: String) -> Dictionary:
	return xp_cfg().get("stats", {}).get(id, {})

static func _name(kind: String) -> String:
	return HUD.HERO_NAME.get(kind, kind)

# ================================================================ 请战
## 这一场谁请战：{kind, type}；没有人请战返回 {}。首领战重打时同一个节点，结果不变
static func volunteer(run: RunState) -> Dictionary:
	if run == null or not run.expedition or run.room_index < 0: return {}
	var field := RunEvents.fieldable(run)
	if field.size() < 2: return {}            # 只有一两只能上场：本来就全上，请战没有意义
	var r := RunSeed.rng(run.seed_value, "volunteer/%d/%d" % [run.room_index, run.node_index])
	if r.randf() >= float(CFG.get("volunteer", {}).get("chance", 0.1)): return {}
	var kinds := field.duplicate()
	kinds.sort()                              # 不受队伍顺序影响
	var kind: String = kinds[r.randi_range(0, kinds.size() - 1)]
	var ids := []
	var ws := []
	var names := vol_types().keys()
	names.sort()
	for t in names:
		if not vol_eligible(run, kind, t): continue
		ids.append(t)
		ws.append(float(vol_def(t).get("weight", 1)))
	var i := RunSeed.pick_weighted(r, ws)
	if i < 0: return {}
	return {"kind": kind, "type": ids[i]}

static func vol_eligible(run: RunState, kind: String, type: String) -> bool:
	match str(vol_def(type).get("need", "")):
		"scarred": return int(run.scars.get(kind, 0)) > 0
		"downed_last": return run.last_downed.has(kind)
		"": return true
	return false

## 请战的一句话（挑人界面的气泡提示）
static func vol_text(v: Dictionary) -> String:
	if v.is_empty(): return ""
	var d := vol_def(str(v["type"]))
	return "%s：%s\n选它上场：%s" % [_name(str(v["kind"])), d.get("say", "我想上！"), d.get("text", "")]

# ================================================================ 羁绊
static func bond_of(run: RunState, kind: String) -> Dictionary:
	if run == null: return {}
	for b in run.bonds:
		if b["a"] == kind or b["b"] == kind: return b
	return {}

static func partner(b: Dictionary, kind: String) -> String:
	return str(b["b"]) if b["a"] == kind else str(b["a"])

## 还没有羁绊的怪物（按队伍顺序）
static func free_kinds(run: RunState) -> Array:
	return run.team.filter(func(k): return bond_of(run, k).is_empty())

## 事件要结羁绊的那一对：按种子 bond/{事件 id}/{房间} 从没有羁绊的怪物里抽两只。
## 师徒：a 是等级高的（同级按经验、再按队伍顺序），b 是徒弟。事件文字里的 {a}{b} 换成它们的名字
static func event_pair(run: RunState, ev_id: String, type := "") -> Array:
	var pool := free_kinds(run)
	if pool.size() < 2: return []
	var r := RunSeed.rng(run.seed_value, "bond/%s/%d" % [ev_id, run.room_index])
	pool.sort()
	RunSeed.shuffle(r, pool)
	var pair := pool.slice(0, 2)
	if type == "mentor" and _rank(run, pair[1]) > _rank(run, pair[0]): pair.reverse()
	return pair

static func _rank(run: RunState, kind: String) -> int:
	return level(run, kind) * 1000 + int(run.xp.get(kind, 0))

## 事件说的是哪一对（文字里的 {a}{b}、效果里的 $a $b）：
## 事件的 pair = "free"（从没有羁绊的怪物里抽，bond_type 决定师徒谁是师父）/ "existing"（已有的羁绊，pair_types 限定类型）
static func pair_for_event(run: RunState, ev: Dictionary) -> Array:
	match str(ev.get("pair", "")):
		"free": return event_pair(run, str(ev.get("id", "")), str(ev.get("bond_type", "")))
		"existing": return existing_pair(run, ev.get("pair_types", []))
	return []

## 事件里已经结成的那一对（吵架类事件用）：第一个羁绊，或指定类型的第一个
static func existing_pair(run: RunState, types: Array = []) -> Array:
	for b in run.bonds:
		if types.is_empty() or types.has(b["type"]): return [str(b["a"]), str(b["b"])]
	return []

static func add_bond(run: RunState, a: String, b: String, type: String) -> bool:
	if a == b or a == "" or b == "" or bond_def(type).is_empty(): return false
	if not bond_of(run, a).is_empty() or not bond_of(run, b).is_empty(): return false
	run.bonds.append({"a": a, "b": b, "type": type})
	return true

static func remove_bond(run: RunState, a: String, b: String) -> Dictionary:
	for i in run.bonds.size():
		var x: Dictionary = run.bonds[i]
		if (x["a"] == a and x["b"] == b) or (x["a"] == b and x["b"] == a):
			run.bonds.remove_at(i)
			return x
	return {}

## 羁绊的一句话
static func bond_text(b: Dictionary) -> String:
	var d := bond_def(str(b["type"]))
	var t: String = d.get("text", "")
	if t.contains("%d"): t = t % int(d.get("share_xp", 2))
	return "%s · %s和%s：%s" % [d.get("name", b["type"]), _name(str(b["a"])), _name(str(b["b"])), t]

## 这一组上场的怪物里，两只都在场的羁绊
static func active(bonds: Array, heroes: Array) -> Array:
	return bonds.filter(func(b): return heroes.has(b["a"]) and heroes.has(b["b"]))

# ================================================================ 战斗（Levels.build_from 调用）
## 请战和等级的加成写进 hero_mods（只对上场的那只生效）；羁绊整份放进关卡，等知道谁上场了再看
static func level_mods(run: RunState, out: Dictionary) -> void:
	if run == null: return
	for k in run.lv_stats:
		var st: Dictionary = run.lv_stats[k]
		var d: Dictionary = out.get(k, {})
		if int(st.get("hp", 0)) > 0: d["max_hp"] = int(d.get("max_hp", 0)) + int(st["hp"])
		if int(st.get("move", 0)) > 0: d["move"] = int(d.get("move", 0)) + int(st["move"])
		if int(st.get("shield", 0)) > 0: d["shield"] = int(d.get("shield", 0)) + int(st["shield"])
		if not d.is_empty(): out[k] = d
	var v := volunteer(run)
	if v.is_empty(): return
	var vd := vol_def(str(v["type"]))
	var d: Dictionary = out.get(v["kind"], {})
	for key in ["shield", "dmg_up", "extra_acts"]:
		if int(vd.get(key, 0)) > 0: d[key] = int(d.get(key, 0)) + int(vd[key])
	out[v["kind"]] = d

## 上场的怪物确定以后：两只都在场的羁绊放到单位和棋盘上
static func apply_battle(s: GState, bonds: Array) -> void:
	var heroes := s.alive_units("hero").map(func(u): return u.kind)
	for b in active(bonds, heroes):
		var d := bond_def(str(b["type"]))
		match str(b["type"]):
			"lovers":
				for u in s.alive_units("hero"):
					if u.kind == b["a"] or u.kind == b["b"]: u.dmg_up += int(d.get("dmg_up", 1))
			"rivals":
				s.rivals.append([str(b["a"]), str(b["b"])])

## 宿敌：kind 这回合不能打的敌人 uid（对方这回合已经打过的）
static func banned_targets(s: GState, kind: String) -> Array:
	var out := []
	for pr in s.rivals:
		var other := ""
		if pr[0] == kind: other = pr[1]
		elif pr[1] == kind: other = pr[0]
		if other == "": continue
		for uid in s.hit_turn:
			if s.hit_turn[uid].has(other) and not out.has(uid): out.append(uid)
	return out

# ================================================================ 经验与升级（14 §5.5）
static func level(run: RunState, kind: String) -> int:
	return int(run.level.get(kind, 1))

static func level_for(xp: int) -> int:
	var lv := 1
	for t in xp_cfg().get("thresholds", []):
		if xp >= int(t): lv += 1
	return lv

## 下一级要的累计经验（满级返回 -1）
static func next_xp(run: RunState, kind: String) -> int:
	var th: Array = xp_cfg().get("thresholds", [])
	var lv := level(run, kind)
	return int(th[lv - 1]) if lv - 1 < th.size() else -1

## 一场打完（赢输都算，14 §1.4"本场已经拿到的经验保留"）：
## party = 上场的怪物；kills_by = {kind: 亲手击杀数}；env = 环境击杀数。返回结算行，升级放进 run.pending
static func award_xp(run: RunState, party: Array, kills_by: Dictionary, env: int) -> Array:
	var lines := []
	if party.is_empty(): return lines
	var hand := int(xp_cfg().get("hand_kill", 2))
	var gain := {}
	for k in party: gain[k] = env * int(xp_cfg().get("env_kill", 1))
	for k in kills_by:
		if gain.has(k): gain[k] += int(kills_by[k]) * hand
	# 师徒：两只都上场时，谁亲手击杀两只都 +2（不叠加：出手的那只本来就拿到了）
	var shared := 0
	for b in active(run.bonds, party):
		if b["type"] != "mentor": continue
		var per := int(bond_def("mentor").get("share_xp", 2))
		var ka := int(kills_by.get(b["a"], 0))
		var kb := int(kills_by.get(b["b"], 0))
		gain[b["a"]] += kb * per
		gain[b["b"]] += ka * per
		shared += (ka + kb) * per
	var parts := []
	for k in party:
		var g := int(gain[k])
		if g <= 0: continue
		parts.append("%s +%d" % [_name(k), g])
		lines.append_array(add_xp(run, k, g))
	if parts.size(): lines.push_front(["star", "经验：" + "，".join(parts) + ("（师徒分到 %d）" % shared if shared > 0 else ""), "dim"])
	return lines

## 一次击杀当场给谁多少经验（战斗画面上弹 +经验 用；和 award_xp 的算法一致，一场所有击杀加起来 = award_xp 的结果）。
## death = Rules.kill 的 death 事件：xp_by = 亲手击杀的怪物，xp_env = 环境击杀。返回 {kind: 经验}
static func kill_xp(party: Array, bonds: Array, death: Dictionary) -> Dictionary:
	var out := {}
	if death.get("xp_env", false):
		var per := int(xp_cfg().get("env_kill", 1))
		if per > 0:
			for k in party: out[k] = per
		return out
	var by := str(death.get("xp_by", ""))
	if by == "" or not party.has(by): return out
	out[by] = int(xp_cfg().get("hand_kill", 2))
	for b in active(bonds, party):
		if b["type"] != "mentor": continue
		var share := int(bond_def("mentor").get("share_xp", 2))
		var other := str(b["b"]) if b["a"] == by else (str(b["a"]) if b["b"] == by else "")
		if other != "" and share > 0: out[other] = int(out.get(other, 0)) + share
	return out

## 加经验；跨过的每一级都放一个升级三选一进 run.pending。返回升级的结算行
static func add_xp(run: RunState, k: String, g: int) -> Array:
	var lines := []
	if g <= 0 or not run.team.has(k): return lines
	var before := level(run, k)
	run.xp[k] = int(run.xp.get(k, 0)) + g
	var after := level_for(int(run.xp[k]))
	for lv in range(before + 1, after + 1):
		run.level[k] = lv
		lines.append(["star", "%s 升到 %d 级" % [_name(k), lv], "good"])
		var ids := levelup_choices(run, k, lv)
		if ids.size(): run.pending.append({"kind": "levelup", "unit": k, "ids": ids, "level": lv,
			"title": "%s 升到 %d 级" % [_name(k), lv], "sub": "选一项，这一局一直有效"})
	return lines

## 升级三选一（14 §5.5、24）：强化卡（随机 1 个还能强化的携带技能）、升级卡（随机 1 个还没升级的携带技能，
## 没有就换成第二张强化）、属性卡（随机 1 项没到上限的属性）。种子 levelup/{怪物}/{等级}，读档不变。
## id：属性直接写属性名（hp / move / shield），技能写 boost:技能名 / up:技能名。一张都凑不出来就只给属性。
static func levelup_choices(run: RunState, kind: String, lv := 0) -> Array:
	var r := RunSeed.rng(run.seed_value, "levelup/%s/%d" % [kind, lv if lv > 0 else level(run, kind)])
	var out := []
	var boosts := SkillUps.boostable(run, kind)
	var ups := SkillUps.upgradable(run, kind)
	if boosts.size():
		var i := r.randi_range(0, boosts.size() - 1)
		out.append("boost:" + boosts[i])
		boosts.remove_at(i)
	if ups.size(): out.append("up:" + ups[r.randi_range(0, ups.size() - 1)])
	elif boosts.size(): out.append("boost:" + boosts[r.randi_range(0, boosts.size() - 1)])
	var stats := stat_choices(run, kind)
	if stats.size():
		if out.size() >= 2: out.append(stats[r.randi_range(0, stats.size() - 1)])
		else:
			RunSeed.shuffle(r, stats)
			out.append_array(stats.slice(0, 3 - out.size()))
	return out

## 没到上限的属性（按数据的顺序）
static func stat_choices(run: RunState, kind: String) -> Array:
	var st: Dictionary = run.lv_stats.get(kind, {})
	var out := []
	for id in xp_cfg().get("stats", {}):
		if id.begins_with("_"): continue
		if int(st.get(id, 0)) < int(stat_def(id).get("cap", 1)): out.append(id)
	return out

## 升级卡的显示：{kind: stat / boost / up, name, text, skill}
static func choice_info(id: String) -> Dictionary:
	if id.begins_with("boost:") or id.begins_with("up:"):
		var what := id.get_slice(":", 0)
		var nm := id.substr(what.length() + 1)
		var sk := _skill_by_name(nm)
		if what == "boost":
			var b := SkillUps.boost_of(sk)
			return {"kind": "boost", "skill": nm, "name": "强化 · %s" % nm, "text": b.get("text", "")}
		var u := SkillUps.up_of(sk)
		return {"kind": "up", "skill": nm, "name": "升级 · %s" % nm, "sub": str(u.get("name", "")), "text": u.get("text", "")}
	var sd := stat_def(id)
	return {"kind": "stat", "name": sd.get("name", id), "text": sd.get("text", "")}

static func _skill_by_name(nm: String) -> Dictionary:
	for k in Data.units:
		var s := Data.skill(k, nm, true)
		if not s.is_empty(): return s
	return {}

static func take_levelup(run: RunState, p: Dictionary, id: String) -> void:
	if id == "" or not p.get("ids", []).has(id): return
	var k: String = p["unit"]
	_apply_pick(run, k, id, 1)
	run.lv_hist.append({"unit": k, "level": int(p.get("level", 0)), "ids": p["ids"].duplicate(), "pick": id,
		"title": p.get("title", ""), "sub": p.get("sub", "")})

static func _apply_pick(run: RunState, k: String, id: String, sign: int) -> void:
	if id.begins_with("boost:") or id.begins_with("up:"):
		var what := id.get_slice(":", 0)
		var nm := id.substr(what.length() + 1)
		if sign > 0: SkillUps.take(run, k, nm, what)
		else: SkillUps.untake(run, k, nm, what)
		return
	var st: Dictionary = run.lv_stats.get(k, {})
	st[id] = int(st.get(id, 0)) + sign
	if int(st[id]) <= 0: st.erase(id)
	run.lv_stats[k] = st

## 商店"重修"（14 §5.5）：撤销最近一次升级，同一组三张卡重新排进奖励（不重新抽）
static func respec(run: RunState) -> bool:
	if run.lv_hist.is_empty(): return false
	var h: Dictionary = run.lv_hist.pop_back()
	_apply_pick(run, str(h["unit"]), str(h["pick"]), -1)
	run.pending.push_front({"kind": "levelup", "unit": h["unit"], "ids": h["ids"].duplicate(), "level": int(h.get("level", 0)),
		"title": str(h.get("title", "重修")), "sub": "重修：同一组三张卡，重新选一张"})
	return true

# ================================================================ 战后（Expedition.battle_done 调用）
## 请战的战后效果（不服输：赢了伤痕全好）；记下这一场倒下的怪物（下一场"憋着一口气"用）
static func after_battle(run: RunState, party: Array, win: bool, downed: Array, vol: Dictionary) -> Array:
	var lines := []
	if not vol.is_empty() and party.has(vol["kind"]):
		var vd := vol_def(str(vol["type"]))
		if win and vd.get("heal_scars", false) and int(run.scars.get(vol["kind"], 0)) > 0:
			run.scars.erase(vol["kind"])
			lines.append(["bandaid", "%s说到做到：伤痕全部愈合" % _name(str(vol["kind"])), "good"])
	run.last_downed = downed.duplicate()
	return lines
