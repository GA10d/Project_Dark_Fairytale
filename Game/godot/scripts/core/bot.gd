class_name Bot
extends RefCounted
## 自动玩家（纯规则层，不碰画面）：遍历"走到哪 × 放什么 × 打哪"，在副本上结算后打分，挑最高的。
## 游戏里的自测（--test=...,auto:N）和无画面的平衡报告（tests/balance.gd）都用它。
##
## 评分：对敌伤害 +1/点，对守护目标 −12/点，对我方 −2/点；击杀 +5，我方倒下 −20；
## 每改变一次地形或状态 +1；走得越远略微扣分。
## 保命（15 §11）：算"敌人宣告的攻击下回合会打掉我方多少血"（danger），每少 1 点 +1，每少一个会被打死的 +14；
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

## 有多少条敌人意图会打到我方 / 守护目标（守护目标算 2）
static func threats(st: GState) -> int:
	var n := 0
	var r := Rules.new(st)
	for e in st.alive_units("enemy"):
		if e.intent.is_empty(): continue
		for c in r.intent_cells(e):
			var t := st.unit_at(c)
			if t and t.side != "enemy" and not Rules.obj_role(t) in ["destroy", "device"]: n += 2 if t.side == "target" else 1
	return n

## 敌人宣告的攻击下回合会打到我方多少：{dmg, lethal}（守护目标的伤害 ×2；摧毁目标、敌人不算）
static func danger(st: GState) -> Dictionary:
	var r := Rules.new(st)
	var hit := {}
	for e in st.alive_units("enemy"):
		if e.intent.is_empty(): continue
		var sk: String = e.intent.get("skill", "")
		for c in r.intent_cells(e):
			var t := st.unit_at(c)
			if t == null or t.side == "enemy" or Rules.obj_role(t) in ["destroy", "device"]: continue
			hit[t.uid] = int(hit.get(t.uid, 0)) + EnemyAI.dmg_on(t, sk)
	var dmg := 0
	var lethal := 0
	for uid in hit:
		var t := st.unit(uid)
		var d: int = hit[uid]
		dmg += d * (2 if t.side == "target" else 1)
		if d >= t.hp + t.shield and d > 0: lethal += 2 if t.side == "target" else 1
	return {"dmg": dmg, "lethal": lethal}

## 机制 Boss 里现在打不动的有几只（19 §3：有护符 / 太暗 / 站在草上）。让它变得打得动 = 解题，机器人按这个加分
static func guarded(st: GState) -> int:
	var r := Rules.new(st)
	return st.alive_units("enemy").filter(func(e): return e.boss and r.guard_why(e) != "").size()

static func danger_score(before: Dictionary, after: Dictionary) -> float:
	return 1.0 * (before["dmg"] - after["dmg"]) + 14.0 * (before["lethal"] - after["lethal"])

## 地形改造关：目标地形还有几格（clear 越少越好，cover 越多越好，返回"离目标还差多少"）
static func terraform_gap(st: GState, goal: Dictionary) -> int:
	if goal.is_empty(): return 0
	var grounds: Array = goal.get("ground", [])
	var cells: Array = goal.get("zone_cells", [])
	var n := 0
	if cells.is_empty():
		for c in st.ground:
			if st.ground[c] in grounds: n += 1
	else:
		for c in cells:
			if st.g(c) in grounds: n += 1
	return n if goal.get("mode", "clear") == "clear" else maxi(0, int(goal.get("need", 1)) - n)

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
			"ground", "status":
				score += 1
	return score

## 返回 {path, sk, t, score}（sk 为空 = 只走位）；没有可做的就返回 {}
## goal：地形改造关的 {mode, ground, need, zone_cells}（BattleSim 传 L），其他关传 {}
## legacy = true：旧的打分（只数会打到我方的意图条数 ×6，不会只走位），平衡报告对比用
static var legacy := false

static func best_plan(s: GState, h, noise := 0.0, rng: RandomNumberGenerator = null, goal := {}) -> Dictionary:
	if legacy: return _best_plan_v1(s, h, noise, rng)
	var best := {}
	var cells := {h.pos: []}
	if not h.moved:
		var rc := Rules.new(s).reachable(h)
		for c in rc: cells[c] = rc[c]
	var base := danger(s)
	var gap0 := terraform_gap(s, goal)
	var g0 := guarded(s)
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
		# 只走位（不放技能）：躲开宣告的攻击
		var stay: float = walk_score + danger_score(base, danger(sim)) - 4.0 + 8.0 * (g0 - guarded(sim))     # 只走位要比放技能多救一条命才值得；走过去照亮影子也算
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
				if noise > 0.0 and rng: score += rng.randf() * noise
				if score > best["score"]:
					best = {"path": cells[c], "sk": sk, "t": t, "score": score}
	return best

static func _best_plan_v1(s: GState, h, noise: float, rng: RandomNumberGenerator) -> Dictionary:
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
