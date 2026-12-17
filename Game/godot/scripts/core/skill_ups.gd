class_name SkillUps
extends RefCounted
## 技能强化和升级（14 §5.5、策划案 24、R18）：升级三选一里的"强化"卡和"升级"卡。
##
## - 强化：一个携带中的技能数值 +n（伤害 / 元素层数 / 心力 / 射程 / 效果数值），同一个技能能强化到 cap 次。
## - 升级：一个携带中、还没升级过的技能换形态（十字落点、3×3、出手后还能走、出手后护盾……），每个技能一局 1 次。
## 数据在 data/run/skill_ups.json（按技能名，技能名全游戏唯一）。表里没写的技能（以后新加的怪物）按技能数据推一个强化，没有升级。
##
## 一局里记在 run.skill_up = {怪物: {技能名: {boost: 次数, up: true}}}，进战斗时由 Expedition.level_of 变成
## patch_skill 积木（和遗物改技能同一条路：GState.rs.skill_mods → Rules.mod_skill），所以 BattleSim、读档回放、main 都一样。

const PATH := "res://data/run/skill_ups.json"
static var CFG: Dictionary = Expedition._read(PATH)

## 修饰词的显示（%d = 数值）。新修饰词在 Rules.mod_skill / Rules.cast 里实现，再在这里加一行
const TEXT := {
	"dmg": "伤害 +%d", "hits": "元素多叠 %d 层", "cost": "心力 −%d", "range": "射程 +%d", "fx_n": "效果数值 +%d",
	"push_dist": "推得更远（+%d 格）", "widen": "两头各加宽 %d 格", "broad": "直线变成 3 格宽", "extend": "往前多 %d 格",
	"square": "范围变成 3×3", "cross": "落点变成十字 5 格", "shield_self": "出手后自己 +%d 护盾", "move_after": "出手后还能再走 %d 格",
}

static func table() -> Dictionary:
	return CFG.get("skills", {})

static func entry(sname: String) -> Dictionary:
	return table().get(sname, {})

## 这个技能的强化：{mod, n, cap, text}；不能强化返回 {}
static func boost_of(sk: Dictionary) -> Dictionary:
	if sk.is_empty() or sk.get("kind") == "被动": return {}
	var e: Dictionary = entry(str(sk.get("name", "")))
	var b: Dictionary = e.get("boost", {}) if e.has("boost") else derive_boost(sk)
	if b.is_empty(): return {}
	var out := b.duplicate()
	out["n"] = int(out.get("n", 1))
	out["cap"] = int(out.get("cap", CFG.get("boost_cap", 2)))
	if not out.has("text"):
		out["text"] = mod_text(str(out["mod"]), int(out["n"]))
		var st: String = STATUS_OF.get(Data.elem_of(sk.get("tag", "")), "")
		if out["mod"] == "hits" and st != "": out["text"] = "%s多叠 %d 层" % [st, int(out["n"])]
	return out

const STATUS_OF := {"火": "燃烧", "毒": "中毒", "霜": "冰冷", "蜡": "蜡"}

## 这个技能的升级：{name, text, mods}；没有返回 {}
static func up_of(sk: Dictionary) -> Dictionary:
	if sk.is_empty() or sk.get("kind") == "被动": return {}
	var u: Dictionary = entry(str(sk.get("name", ""))).get("up", {})
	if u.is_empty(): return {}
	var out := u.duplicate(true)
	if not out.has("text"):
		var parts := []
		for m in out.get("mods", {}): parts.append(mod_text(m, int(out["mods"][m])))
		out["text"] = "，".join(parts)
	return out

static func mod_text(m: String, n: int) -> String:
	var t: String = TEXT.get(m, m)
	return t % n if t.contains("%d") else t

## 表里没写的技能：伤害 > 0 → 伤害 +1；带元素的默认攻击 → 元素多叠 1 层；心力 ≥ 2 → 心力 −1；效果积木有数值 → +1
static func derive_boost(sk: Dictionary) -> Dictionary:
	var hits: Array = Data.hits_of(sk)
	if hits.size() and int(hits[0]) > 0: return {"mod": "dmg", "n": 1}
	var fx := Rules.fx_of(sk)
	if not fx.has("effects") and str(sk.get("tag", "")) != "": return {"mod": "hits", "n": 1}
	if sk.get("cost") == "心力" and int(sk.get("costAmount", 0)) >= 2: return {"mod": "cost", "n": 1}
	for op in fx.get("effects", []):
		for k in Rules.FX_N_KEYS:
			if op.get(k) is float or op.get(k) is int: return {"mod": "fx_n", "n": 1}
	return {}

## 修饰词对这个技能有没有意义（数据测试用）：没意义返回原因
static func why_invalid(sk: Dictionary, m: String, n: int) -> String:
	if not TEXT.has(m): return "未知修饰词 " + m
	var mode: String = sk.get("target", {}).get("mode", "格子")
	var fx := Rules.fx_of(sk)
	var cells: Array = sk.get("area", {}).get("cells", [])
	var default_attack: bool = not fx.has("effects") or fx["effects"].any(func(o): return str(o.get("op", "attack")) == "attack")
	match m:
		"dmg":
			var h: Array = Data.hits_of(sk)
			if h.is_empty() or int(h[0]) <= 0: return "没有伤害"
			if not default_attack and not fx["effects"].any(func(o): return str(o.get("op", "")) in ["surf", "shatter"]): return "伤害不走技能数据"
		"hits":
			if not default_attack: return "不是默认攻击"
			if str(sk.get("tag", "")) == "": return "没有元素"
		"cost":
			if sk.get("cost") != "心力" or int(sk.get("costAmount", 0)) < n: return "心力不够减"
		"range":
			if mode != "格子" or fx.has("target"): return "不是按格子选点"
			if sk.get("target", {}).get("cells", []).is_empty(): return "没有射程格"
		"fx_n":
			var any := false
			for op in fx.get("effects", []):
				for k in Rules.FX_N_KEYS:
					if op.get(k) is float or op.get(k) is int: any = true
			if not any: return "效果积木没有数值"
		"push_dist":
			if not cells.any(func(c): return str(c.get("move", "")) != ""): return "范围里没有推动格"
			if not default_attack: return "推动不走范围格"
		"widen":
			if not cells.any(func(c): return int(c["y"]) == 0 and int(c["x"]) != 0): return "范围不是横排"
		"broad":
			if mode != "方向" or cells.any(func(c): return int(c["x"]) != 0): return "不是正前方的直线"
		"extend":
			if cells.filter(func(c): return str(c.get("move", "")) == "").size() < 2: return "范围不是直线"
		"square":
			if mode != "格子" or not default_attack and not fx["effects"].any(func(o): return str(o.get("cells", "")) == "area"): return "不是落点范围"
		"cross":
			if cells.size() != 1 or mode != "格子": return "落点不是单格"
			if not default_attack: return "不是默认攻击"
	return ""

# ================================================================ 一局里
## 携带中的技能（含附属技能）：一局的配装；测试 / 没配装时用起始 4 个
static func carried(run: RunState, kind: String) -> Array:
	var ids: Array = run.loadouts.get(kind, [])
	if ids.is_empty(): ids = Profile.starter_ids(kind)
	var out := []
	for sid in Profile.expand(kind, ids):
		for s in Data.skills_of(kind):
			if s["id"] == sid: out.append(s)
	return out

static func state(run: RunState, kind: String, sname: String) -> Dictionary:
	return run.skill_up.get(kind, {}).get(sname, {})

## 还能强化的携带技能名（按配装顺序）
static func boostable(run: RunState, kind: String) -> Array:
	var out := []
	for s in carried(run, kind):
		var b := boost_of(s)
		if b.is_empty(): continue
		var done := int(state(run, kind, s["name"]).get("boost", 0))
		if done >= int(b["cap"]): continue
		if b["mod"] == "cost" and int(s.get("costAmount", 0)) - done * int(b["n"]) - _up_cost(s, run, kind) < int(b["n"]): continue
		out.append(s["name"])
	return out

## 还能升级的携带技能名
static func upgradable(run: RunState, kind: String) -> Array:
	var out := []
	for s in carried(run, kind):
		if up_of(s).is_empty() or state(run, kind, s["name"]).get("up", false): continue
		out.append(s["name"])
	return out

static func _up_cost(s: Dictionary, run: RunState, kind: String) -> int:
	if not state(run, kind, s["name"]).get("up", false): return 0
	return int(up_of(s).get("mods", {}).get("cost", 0))

static func take(run: RunState, kind: String, sname: String, what: String) -> void:
	var per: Dictionary = run.skill_up.get(kind, {})
	var st: Dictionary = per.get(sname, {})
	if what == "boost": st["boost"] = int(st.get("boost", 0)) + 1
	else: st["up"] = true
	per[sname] = st
	run.skill_up[kind] = per

static func untake(run: RunState, kind: String, sname: String, what: String) -> void:
	var per: Dictionary = run.skill_up.get(kind, {})
	var st: Dictionary = per.get(sname, {})
	if what == "boost": st["boost"] = int(st.get("boost", 0)) - 1
	else: st.erase("up")
	if int(st.get("boost", 0)) <= 0: st.erase("boost")
	if st.is_empty(): per.erase(sname)
	else: per[sname] = st
	if per.is_empty(): run.skill_up.erase(kind)
	else: run.skill_up[kind] = per

## 进战斗：所有怪物的强化 / 升级变成 patch_skill 积木（技能名唯一，没上场的怪物的积木不影响任何人）
static func ops(run: RunState) -> Array:
	var out := []
	if run == null: return out
	var kinds: Array = run.skill_up.keys()
	kinds.sort()
	for k in kinds:
		var names: Array = run.skill_up[k].keys()
		names.sort()
		for nm in names:
			var st: Dictionary = run.skill_up[k][nm]
			var sk: Dictionary = Data.skill(k, nm, true)
			if sk.is_empty(): continue
			var n := int(st.get("boost", 0))
			if n > 0:
				var b := boost_of(sk)
				if not b.is_empty():
					out.append({"op": "patch_skill", "skill": nm, "mod": b["mod"], "value": int(b["n"]) * n})
					out.append({"op": "patch_skill", "skill": nm, "mod": "lv_boost", "value": n})
			if st.get("up", false):
				var u := up_of(sk)
				for m in u.get("mods", {}):
					out.append({"op": "patch_skill", "skill": nm, "mod": m, "value": int(u["mods"][m])})
				out.append({"op": "patch_skill", "skill": nm, "mod": "lv_up", "value": 1})
	return out

## HUD：技能名后面的标记和说明
static func badge(sk: Dictionary) -> String:
	var m: Dictionary = sk.get("_mod", {})
	var t := ""
	if int(m.get("lv_up", 0)) > 0: t += "★"
	if int(m.get("lv_boost", 0)) > 0: t += "+".repeat(int(m["lv_boost"]))
	return t

static func describe(kind: String, sk: Dictionary) -> String:
	var m: Dictionary = sk.get("_mod", {})
	var lines := []
	if int(m.get("lv_up", 0)) > 0:
		var u := up_of(sk)
		lines.append("★ 升级「%s」：%s" % [u.get("name", ""), u.get("text", "")])
	if int(m.get("lv_boost", 0)) > 0:
		var b := boost_of(sk)
		lines.append("强化 ×%d：%s" % [int(m["lv_boost"]), b.get("text", "")])
	return "\n".join(lines)
