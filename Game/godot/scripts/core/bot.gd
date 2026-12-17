class_name Bot
extends RefCounted
## 自动玩家（纯规则层，不碰画面）：遍历"走到哪 × 放什么 × 打哪"，在副本上结算后打分，挑最高的。
## 游戏里的自测（--test=...,auto:N）和无画面的平衡报告（tests/balance.gd）都用它。
##
## 评分：对敌伤害 +1/点，对守护目标 −12/点，对我方 −2/点；击杀 +5，我方倒下 −20；
## 每改变一次地形或状态 +1；每解除一条打到我方的敌人意图 +6；走得越远略微扣分。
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
			if t and t.side != "enemy" and Rules.obj_role(t) != "destroy": n += 2 if t.side == "target" else 1
	return n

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

## 返回 {path, sk, t, score}；没有可做的就返回 {}
static func best_plan(s: GState, h, noise := 0.0, rng: RandomNumberGenerator = null) -> Dictionary:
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
