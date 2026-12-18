class_name Bot
extends RefCounted
## 自动玩家（纯规则层，不碰画面）：遍历"走到哪 × 放什么 × 打哪"，在副本上结算后打分，挑最高的。
## 游戏里的自测（--test=...,auto:N）和无画面的平衡报告（tests/balance.gd）都用它。
##
## 评分：对敌伤害 +1/点，对守护目标 −12/点，对我方 −2/点；击杀 +5，我方倒下 −20；
## 每改变一次地形或状态 +1；走得越远略微扣分。
## 保命（15 §11 → 40）：按敌人的威胁范围估"下一个敌方回合会打掉我方多少血"（danger），每少 1 点 +1，每少一个会被打倒的 +14；
## 没有好技能可放时，也会只走位躲开。地形改造关：每少 / 多一格目标地形 ±5（goal 参数）。
## noise > 0 时给每个候选加一点随机分，让平衡报告能跑出不同的对局。

## 这个单位当前能用的主动技能（不含被动；火01 狂怒时普攻换成扑火）。
## 带了配装（u.loadout，含附属技能）就只给配装里的，按配装顺序。
static func skills_of(u) -> Array:
	var out := []
	var all: Array = Data.skills_of(u.kind)
	if not u.loadout.is_empty():
		all = []
		for sid in u.loadout:
			for sk in Data.skills_of(u.kind):
				if sk["id"] == sid: all.append(sk)
	for sk in all:
		if sk.get("kind") == "被动": continue
		if u.kind == "fire01":
			if sk["name"] == "扑火" and u.rage <= 0: continue
			if sk["name"] == "火蛾" and u.rage > 0: continue
		out.append(sk)
	return out

## 威胁范围的缓存（40）：同一次 best_plan 里，同一只敌人站在同一格时只算一次 EnemyAI.zone。每次 best_plan 开始清空
static var _zone_memo := {}

## 这只敌人在下一个敌方回合够得到的格子（{格: 伤害}）；冻住、逃跑、恐惧、傀儡的不打我方 → {}
static func _zone_of(st: GState, e) -> Dictionary:
	if e.frozen > 0 or e.flee or e.scared > 0 or e.charmed > 0: return {}
	var key := "%d@%d,%d/%d/%d" % [e.uid, e.pos.x, e.pos.y, e.clock, e.rooted]
	if not _zone_memo.has(key): _zone_memo[key] = EnemyAI.zone(st, e)["attack"]
	return _zone_memo[key]

## 敌人眼里的「我方」（摧毁目标、电器不算）
static func _foe(t) -> bool:
	return t.side == "hero" or (t.side == "target" and Rules.obj_role(t) in ["guard", "decoy"])

## 有几对「敌人 → 够得到的我方 / 守护目标」（守护目标算 2）
static func threats(st: GState) -> int:
	var n := 0
	for e in st.alive_units("enemy"):
		var z := _zone_of(st, e)
		if z.is_empty(): continue
		for t in st.units:
			if t.alive and _foe(t) and z.has(t.pos): n += 2 if t.side == "target" else 1
	return n

## 下一个敌方回合敌人大概会打掉我方多少：{dmg, lethal}（守护目标的伤害 ×2）。
## 40：敌人不预告，按每只敌人的威胁范围估——每只在它够得到的我方里挑一个（能打倒的优先，其次伤害高的），伤害记在那只身上
static func danger(st: GState) -> Dictionary:
	var hit := {}
	var es := st.alive_units("enemy")
	es.sort_custom(func(a, b): return a.uid < b.uid)
	for e in es:
		var z := _zone_of(st, e)
		if z.is_empty(): continue
		var sk := EnemyAI.skill_now(e)
		var best = null
		var bv := -1
		for t in st.units:
			if not t.alive or not _foe(t) or not z.has(t.pos): continue
			var d := EnemyAI.dmg_on(t, sk, st)
			if d <= 0: continue
			var left: int = t.hp + t.shield - int(hit.get(t.uid, 0))
			if left <= 0: continue
			var v := d + (100 if d >= left else 0) + (50 if t.side == "target" and Rules.obj_role(t) == "decoy" else 0)
			if v > bv: bv = v; best = t
		if best != null: hit[best.uid] = int(hit.get(best.uid, 0)) + EnemyAI.dmg_on(best, sk, st)
	var dmg := 0
	var lethal := 0
	for uid in hit:
		var t := st.unit(uid)
		if Rules.obj_role(t) == "decoy": continue      # 替身布偶挨打是好事
		var d: int = mini(int(hit[uid]), t.hp + t.shield)
		dmg += d * (2 if t.side == "target" else 1)
		if int(hit[uid]) >= t.hp + t.shield: lethal += 2 if t.side == "target" else 1
	return {"dmg": dmg, "lethal": lethal}

## 机制 Boss 里现在打不动的有几只（19 §3：有护符 / 太暗 / 站在草上）。让它变得打得动 = 解题，机器人按这个加分
static func guarded(st: GState) -> int:
	var r := Rules.new(st)
	return st.alive_units("enemy").filter(func(e): return e.boss and r.guard_why(e) != "").size()

## 我方身上的持续伤害有多糟（中毒每回合掉 1 血、不会自己消；燃烧掉血量上限；中毒还会传给相邻的队友）。
## 修 2026-12-17 难度第二轮：旧打分把"给队友上毒"也算成 +1，平衡报告里九成的倒地是自己毒的
static func hero_status_cost(st: GState) -> float:
	var cost := 0.0
	var r := Rules.new(st)
	for h in st.alive_units("hero"):
		var pz: bool = h.poison > 0 and not Rules.unit_immune(h, "中毒")
		if pz: cost += 4.0 + 0.5 * h.poison
		if h.burn > 0 and not Rules.unit_immune(h, "燃烧"): cost += 3.0 + h.burn
		if h.poison > 0:
			for n in r.links(h.pos):
				var o = st.unit_at(n)
				if o and o != h and o.side == "hero" and o.poison == 0 and not Rules.unit_immune(o, "中毒"): cost += 2.0
	return cost

## 逃跑者离出口远了一步 +3；少一只下回合就逃掉的 +25（逃掉 = 这一场输）
static func flee_score(before: Dictionary, after: Dictionary) -> float:
	return 3.0 * (after["dist"] - before["dist"]) + 25.0 * (before["out"] - after["out"])

## 自动玩家有多看重自己的血：少挨 1 点（估计的）伤害值多少分、少一个会被打倒的值多少分（平衡报告可以改来对比）
static var w_dmg := 1.0
static var w_lethal := 14.0
static var w_status := 1.0      # 0 = 旧行为（看不见我方身上的毒和火）
static var pick_order := true   # 每一步挑分最高的怪物先动（false = 按上场顺序，新手那样）

## 两档自动玩家（难度第二轮，30 §2）：expert = 默认（会躲、会挑谁先动）；
## novice = 模拟第一次玩的人：不太看敌人够不够得到（躲伤害几乎不加分，只有要被打倒时才想躲），按上场顺序一只一只动
static func set_level(level: String) -> void:
	match level:
		"novice":
			w_dmg = 0.25; w_lethal = 5.0; pick_order = false
		_:
			w_dmg = 1.0; w_lethal = 14.0; pick_order = true

static func danger_score(before: Dictionary, after: Dictionary) -> float:
	return w_dmg * (before["dmg"] - after["dmg"]) + w_lethal * (before["lethal"] - after["lethal"])

## 地形改造关：目标地形还有几格（clear 越少越好，cover 越多越好，返回"离目标还差多少"）
static func terraform_gap(st: GState, goal: Dictionary) -> int:
	var grounds: Array = goal.get("ground", [])
	if grounds.is_empty(): return 0
	var cells: Array = goal.get("zone_cells", [])
	var n := 0
	if cells.is_empty():
		for c in st.ground:
			if st.ground[c] in grounds: n += 1
	else:
		for c in cells:
			if st.g(c) in grounds: n += 1
	return n if goal.get("mode", "clear") == "clear" else maxi(0, int(goal.get("need", 1)) - n)

## 逃跑者（击杀逃跑者关、阁楼鼠王）：每只下回合按 Flow._flee 的走法能走到离出口多近；
## 返回 {dist: 各逃跑者剩余步数之和, out: 下回合就会逃掉的只数}。我方单位挡路会让它绕远（reachable 不穿过敌对单位）
static func flee_gap(st: GState, exits: Array) -> Dictionary:
	var res := {"dist": 0, "out": 0}
	if exits.is_empty(): return res
	var fl := st.alive_units("enemy").filter(func(u): return u.flee)
	if fl.is_empty(): return res
	var dist := {}
	var q: Array = []
	for c in exits:
		dist[c] = 0; q.append(c)
	var i := 0
	while i < q.size():
		var c: Vector2i = q[i]
		i += 1
		for d in Rules.D4:
			var n: Vector2i = c + d
			if not st.in_bounds(n) or st.blocked(n) or dist.has(n): continue
			dist[n] = dist[c] + 1
			q.append(n)
	var r := Rules.new(st)
	var danger := r.danger_cells()
	for e in fl:
		var best: int = dist.get(e.pos, 30)
		if not (e.frozen > 0 or e.rooted > 0 or st.gprop(st.g(e.pos), "snare")):
			var reach := r.reachable(e)
			for c in reach:
				var d: int = dist.get(c, 30)
				if danger.has(c) and d > 0: continue
				best = mini(best, d)
		res["dist"] += best
		if best == 0: res["out"] += 1
	return res

## 走近目标（17 步 7 加的）：离"该去打的东西"最近还有几格。sweep / boss / 摧毁 / 逃跑者关才用；生存、守护、地形关返回 0
static func approach_gap(st: GState, c: Vector2i, goal: Dictionary) -> int:
	var kind: String = goal.get("type", "")
	if not kind in ["sweep", "boss", "destroy", "assassinate"]: return 0
	var best := 99
	for u in st.units:
		if not u.alive: continue
		var want := false
		match kind:
			"destroy": want = Rules.obj_role(u) == "destroy"
			"assassinate": want = u.flee
			"boss": want = u.boss
			_: want = u.side == "enemy"
		if want: best = mini(best, absi(u.pos.x - c.x) + absi(u.pos.y - c.y))
	if best == 99:     # 没有专门目标（Boss 有护符等）：退回最近的敌人
		for u in st.alive_units("enemy"): best = mini(best, absi(u.pos.x - c.x) + absi(u.pos.y - c.y))
	return 0 if best == 99 else maxi(0, best - 1)

## 技能需要的额外参数（众口要两格，吸火要选中的敌人）
static func extra_for(sk: Dictionary, t: Dictionary) -> Dictionary:
	var ex := {}
	if sk["name"] == "众口": ex["cells"] = [t["cell"], t["cell"] + Vector2i(1, 0)]
	for k in t:
		if k != "cell" and k != "dir": ex[k] = t[k]   # 吸火的 victim；传话、牵云的 src / dist
	return ex

static func score_events(s: GState, ev: Array) -> int:
	var score := 0
	for e in ev:
		match e["t"]:
			"damage":
				var vu := s.unit(e["uid"])
				if vu:
					var role := Rules.obj_role(vu)
					if role == "destroy": score += 6 * e["amount"]       # 摧毁目标：打它就是在完成主目标
					elif vu.flee: score += 4 * e["amount"]              # 逃跑者：主目标
					else: score += (e["amount"] if vu.side == "enemy" else (-12 if vu.side == "target" else -2) * e["amount"])
			"death":
				var du := s.unit(int(e.get("uid", -1)))
				if du and (Rules.obj_role(du) == "destroy" or du.flee): score += 15
				else: score += 5 if e["side"] == "enemy" else -20
			"ground":
				score += 1
			"status":     # 我方身上的状态不在这里算（hero_status_cost 按前后差算，给队友上毒是扣分不是加分）
				var su = s.unit(int(e.get("uid", -1)))
				if su == null or su.side == "enemy": score += 1
	return score

## 返回 {path, sk, t, score}（sk 为空 = 只走位）；没有可做的就返回 {}
## goal：地形改造关的 {mode, ground, need, zone_cells}（BattleSim 传 L），其他关传 {}
## legacy = true：旧的打分（只数会打到我方的意图条数 ×6，不会只走位），平衡报告对比用
static var legacy := false

static func best_plan(s: GState, h, noise := 0.0, rng: RandomNumberGenerator = null, goal := {}) -> Dictionary:
	if legacy: return _best_plan_v1(s, h, noise, rng)
	_zone_memo = {}
	var best := {}
	var cells := {h.pos: []}
	if not h.moved:
		var rc := Rules.new(s).reachable(h)
		for c in rc: cells[c] = rc[c]
	var base := danger(s)
	var gap0 := terraform_gap(s, goal)
	var g0 := guarded(s)
	var exits: Array = goal.get("exits", [])
	var f0 := flee_gap(s, exits)
	var hc0 := hero_status_cost(s)
	for c in cells:
		var sim := s.clone()
		var su := sim.unit(h.uid)
		var r0 := Rules.new(sim)
		if c != h.pos:
			r0.actor = su
			r0.walk(su, cells[c])     # 真的走过去：路上的地形照常结算（荆棘、火……）
		su.moved = true
		if not su.alive: continue
		var walk_score: float = float(score_events(s, r0.ev)) - cells[c].size() / 4.0
		walk_score -= 0.5 * approach_gap(sim, c, goal)       # 没事做的时候往目标那边走（不然一直站着等）
		var hc_walk := hero_status_cost(sim)
		# 只走位（不放技能）：躲出敌人够得到的范围
		var stay: float = walk_score + danger_score(base, danger(sim)) - 4.0 + 8.0 * (g0 - guarded(sim))     # 只走位要比放技能多救一条命才值得；走过去照亮影子也算
		stay -= w_status * (hc_walk - hc0)
		if exits.size(): stay += flee_score(f0, flee_gap(sim, exits))     # 走过去挡住逃跑者的路
		if noise > 0.0 and rng: stay += rng.randf() * noise
		if best.is_empty() or stay > best["score"]:
			best = {"path": cells[c], "sk": {}, "t": {}, "score": stay}
		for sk in skills_of(su):
			if not r0.skill_usable(su, sk): continue
			for t in r0.targets(su, sk):
				var sim2 := sim.clone()
				var ev := Rules.new(sim2).cast(sim2.unit(h.uid), sk, t["cell"], t["dir"], extra_for(sk, t))
				var score: float = walk_score + float(score_events(s, ev))
				score += danger_score(base, danger(sim2))
				score += 5.0 * (gap0 - terraform_gap(sim2, goal))
				score += 8.0 * (g0 - guarded(sim2))
				if exits.size(): score += flee_score(f0, flee_gap(sim2, exits))
				score -= w_status * (hero_status_cost(sim2) - hc0)
				if noise > 0.0 and rng: score += rng.randf() * noise
				if score > best["score"]:
					best = {"path": cells[c], "sk": sk, "t": t, "score": score}
	return best

static func _best_plan_v1(s: GState, h, noise: float, rng: RandomNumberGenerator) -> Dictionary:
	_zone_memo = {}
	var best := {}
	var cells := {h.pos: []}
	if not h.moved:
		var rc := Rules.new(s).reachable(h)
		for c in rc: cells[c] = rc[c]
	var base_threat := threats(s)
	for c in cells:
		var sim := s.clone()
		var su := sim.unit(h.uid)
		su.pos = c
		su.moved = true
		var r0 := Rules.new(sim)
		for sk in skills_of(su):
			if not r0.skill_usable(su, sk): continue
			for t in r0.targets(su, sk):
				var sim2 := sim.clone()
				var ev := Rules.new(sim2).cast(sim2.unit(h.uid), sk, t["cell"], t["dir"], extra_for(sk, t))
				var score := float(score_events(s, ev))
				score += 6 * (base_threat - threats(sim2))
				score -= cells[c].size() / 4
				if noise > 0.0 and rng: score += rng.randf() * noise
				if best.is_empty() or score > best["score"]:
					best = {"path": cells[c], "sk": sk, "t": t, "score": score}
	return best

## 固定一个技能，挑最好的目标（自测步骤 skill:...:best 用）
static func best_target(s: GState, h, sk: Dictionary):
	_zone_memo = {}
	var best = null
	var best_score := -999999
	var base_threat := threats(s)
	for t in Rules.new(s).targets(h, sk):
		var sim := s.clone()
		var ev := Rules.new(sim).cast(sim.unit(h.uid), sk, t["cell"], t["dir"], extra_for(sk, t))
		var score := score_events(s, ev) + 6 * (base_threat - threats(sim))
		if score > best_score:
			best_score = score; best = t
	return best
