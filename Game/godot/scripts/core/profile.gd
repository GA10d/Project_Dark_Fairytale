class_name Profile
extends RefCounted
## 局外存档（策划案 12 第 3、4 节）：名册、每只怪物的已解锁技能、预设、待领取的解锁、剧情碎片进度。
## 纯数据，不碰画面。安全屋、出征界面、结算和测试都走这里。
##
## 技能池读 res://data/skill_pools.json；剧情碎片读 res://data/lore/<kind>.json。
## 存档默认写 user://profile.json（测试可以换路径）。

const POOLS_PATH := "res://data/skill_pools.json"
const LORE_DIR := "res://data/lore/"
const SAVE_PATH := "user://profile.json"
const SCHEMA := 1

static var DB: Dictionary = _load_json(POOLS_PATH)
static var _lore := {}

var roster := {}          # kind -> 见 _new_member
var last_team: Array = [] # 上一次在安全屋确认出发的队伍（第 ① 步的默认）
var runs_done := 0        # 已结算的局数（"新"气泡用）
var last_result := ""     # 上一局：win / lose（事件"它认出了你"读）
var beaten := {}          # 打败过的 Boss：房子 -> [Boss id]（新怪物的解锁条件，策划案 20 §2）
var tips_seen: Array = []  # 看过的提示卡 id（策划案 23 §4）
var coach_done := false   # 第一场战斗的引导做完 / 跳过了（23 §3）
var asc_top := -1          # 长夜（32）：通关过的最高等级；-1 = 还没通关过，0 = 普通难度通关过
var asc_pick := 0          # 上次出征选的长夜等级（第 ③ 步的默认）
var asc_best := {}         # 怪物 -> 带着它通关过的最高长夜等级（"贴纸"，32 §4）
var nights := 0           # 渐进解锁（34）：算出征的局数（打完、梦碎、打完第 1 个房间再放弃）
var recent := {}          # 最近见过的地图和事件（D108）：{maps: {房子: [最近一次到访见过的 {地图: 打的目标}…]}, events: [[上一局的事件]…]}，Expedition.note_recent 写
var path := SAVE_PATH

# ---------------------------------------------------------------- 静态：技能池
static func _load_json(p: String) -> Dictionary:
	var f := FileAccess.open(p, FileAccess.READ)
	if f == null:
		push_error("读不到 " + p)
		return {}
	var v = JSON.parse_string(f.get_as_text())
	return v if v is Dictionary else {}

static func cfg(key: String, default = null):
	var v = DB.get(key, default)
	return int(v) if v is float else v

static func pool(kind: String) -> Array:
	return DB.get("units", {}).get(kind, {}).get("skills", [])

## 池里的一项（含没开放的新技能）
static func entry(kind: String, sid: String) -> Dictionary:
	for e in pool(kind):
		if e["id"] == sid: return e
	return {}

## 依赖的功能开关都开了吗（第 3.9 节）
static func enabled(e: Dictionary) -> bool:
	var feats: Array = DB.get("features", [])
	for r in e.get("requires", []):
		if not feats.has(r): return false
	return true

static func tier(e: Dictionary) -> int:
	return int(e.get("tier", 0))

## 占槽技能 id（按池子里的顺序）；enabled_only = 只要已开放的
static func slot_ids(kind: String, enabled_only := true) -> Array:
	var out := []
	for e in pool(kind):
		if enabled_only and not enabled(e): continue
		out.append(e["id"])
	return out

static func starter_ids(kind: String) -> Array:
	return pool(kind).filter(func(e): return tier(e) == 0).map(func(e): return e["id"])

static func attached_of(kind: String, sid: String) -> Array:
	return entry(kind, sid).get("attached", [])

## 战斗里用的完整配装：占槽技能 + 它们的附属技能
static func expand(kind: String, loadout: Array) -> Array:
	var out := loadout.duplicate()
	for sid in loadout:
		for a in attached_of(kind, sid):
			if not out.has(a): out.append(a)
	return out

## 技能的显示数据：已有技能读技能配置（Data），新技能读池子里的占位字段
static func skill_info(kind: String, sid: String) -> Dictionary:
	for s in Data.skills_of(kind):
		if s["id"] == sid: return s
	var e := entry(kind, sid)
	if e.is_empty(): return {}
	return {"id": sid, "name": e.get("name", "？"), "kind": e.get("kind", "主动"), "cost": e.get("cost", ""),
		"costAmount": 0, "effect": e.get("effect", ""), "planned": true}

static func lore(kind: String) -> Dictionary:
	if not _lore.has(kind): _lore[kind] = _load_json(LORE_DIR + kind + ".json")
	return _lore[kind]

# ---------------------------------------------------------------- 新存档 / 读写
static func create(save_path := SAVE_PATH) -> Profile:
	var p := Profile.new()
	p.path = save_path
	for k in DB.get("starters", []):
		p.add_member(k, 0, true)
	p.last_team = DB.get("starters", []).duplicate()
	return p

## 读存档；没有或读不了就新建（不立刻写盘）
static func load_or_create(save_path := SAVE_PATH) -> Profile:
	if not FileAccess.file_exists(save_path): return create(save_path)
	var f := FileAccess.open(save_path, FileAccess.READ)
	var v = JSON.parse_string(f.get_as_text()) if f else null
	if not v is Dictionary:
		push_warning("存档读不了，新建一份：" + save_path)
		return create(save_path)
	var p := Profile.new()
	p.path = save_path
	p.from_dict(v)
	return p

func save() -> void:
	var f := FileAccess.open(path, FileAccess.WRITE)
	if f == null:
		push_error("写不了存档：" + path)
		return
	f.store_string(JSON.stringify(to_dict(), " "))

func to_dict() -> Dictionary:
	return {"schema": SCHEMA, "roster": roster.duplicate(true), "last_team": last_team.duplicate(), "runs_done": runs_done, "last_result": last_result, "beaten": beaten.duplicate(true), "tips_seen": tips_seen.duplicate(), "coach_done": coach_done,
		"asc_top": asc_top, "asc_pick": asc_pick, "asc_best": asc_best.duplicate(), "nights": nights, "recent": recent.duplicate(true)}

func from_dict(d: Dictionary) -> void:
	roster = {}
	var r: Dictionary = d.get("roster", {})
	for k in r:
		if pool(k).is_empty(): continue        # 数据里已经没有的怪物：丢掉
		var m := _new_member(k, 0, true)
		for key in r[k]: m[key] = r[k][key]
		_normalize(k, m)
		roster[k] = m
		_fold_pending(k)
	for k in DB.get("starters", []):
		if not roster.has(k): add_member(k, 0, true)
	last_team = Array(d.get("last_team", [])).filter(func(k): return roster.has(k))
	runs_done = int(d.get("runs_done", 0))
	last_result = str(d.get("last_result", ""))
	beaten = {}
	var bt: Dictionary = d.get("beaten", {})
	for h in bt: beaten[str(h)] = Array(bt[h]).map(func(x): return str(x))
	tips_seen = Array(d.get("tips_seen", [])).map(func(x): return str(x))
	coach_done = bool(d.get("coach_done", false))
	asc_top = clampi(int(d.get("asc_top", -1)), -1, Ascension.max_level())
	asc_pick = clampi(int(d.get("asc_pick", 0)), 0, asc_unlocked())
	asc_best = {}
	var ab: Dictionary = d.get("asc_best", {})
	for k in ab: asc_best[str(k)] = int(ab[k])
	# 渐进解锁（34）：老存档没有 nights、又打过局 = 已经见过所有东西，直接全开
	nights = int(d["nights"]) if d.has("nights") else (Progression.full_nights() if runs_done > 0 else 0)
	recent = d.get("recent", {}) if d.get("recent", {}) is Dictionary else {}
	check_unlocks()

## 设置里"重新看一遍"：提示卡和第一场引导都再来一次
func reset_tips() -> void:
	tips_seen = []
	coach_done = false

func tip_seen(id: String) -> bool:
	return tips_seen.has(id)

func mark_tip(id: String) -> void:
	if not tips_seen.has(id): tips_seen.append(id)

## JSON 读回来的数字是浮点、数组是无类型的；顺手清掉数据里已经不存在的技能
func _normalize(kind: String, m: Dictionary) -> void:
	for key in ["joined_run", "sorties", "pending_unlocks", "pending_epilogues", "active_preset"]:
		m[key] = int(m.get(key, 0))
	var valid := slot_ids(kind, false)
	m["unlocked"] = Array(m.get("unlocked", [])).filter(func(x): return valid.has(x))
	for sid in starter_ids(kind):
		if not m["unlocked"].has(sid): m["unlocked"].append(sid)
	m["new_skills"] = Array(m.get("new_skills", [])).filter(func(x): return m["unlocked"].has(x))
	var ps: Array = m.get("presets", [])
	var out := []
	for i in int(cfg("presets", 3)):
		var p: Dictionary = ps[i] if i < ps.size() and ps[i] is Dictionary else {"name": "预设 %d" % (i + 1), "skills": []}
		p["skills"] = Array(p.get("skills", [])).filter(func(x): return m["unlocked"].has(x))
		out.append(p)
	m["presets"] = out
	m["active_preset"] = clampi(m["active_preset"], 0, out.size() - 1)
	for key in ["lore", "last_run", "stats"]:
		var base: Dictionary = _new_member(kind, 0, true)[key]
		var cur: Dictionary = m.get(key, {})
		for kk in base:
			if not cur.has(kk): cur[kk] = base[kk]
			elif base[kk] is int: cur[kk] = int(cur[kk])
			elif base[kk] is bool: cur[kk] = bool(cur[kk])
		m[key] = cur

func _new_member(kind: String, joined: int, starter: bool) -> Dictionary:
	var st := starter_ids(kind)
	var presets := []
	for i in int(cfg("presets", 3)):
		presets.append({"name": "预设 %d" % (i + 1), "skills": st.duplicate() if i == 0 else []})
	return {
		"joined_run": joined, "starter": starter, "unlocked": st.duplicate(), "sorties": 0,
		"pending_unlocks": 0, "pending_epilogues": 0, "new_skills": [],
		"presets": presets, "active_preset": 0,
		"lore": {"intro_read": false, "chapters_played": 0, "epilogues_played": 0, "unread": []},
		"last_run": {"brought": false, "battles": 0, "downs": 0, "hand_kills": 0},
		"stats": {"runs_brought": 0, "battles": 0, "downs": 0},
	}

func add_member(kind: String, joined: int, starter := false) -> void:
	if roster.has(kind) or pool(kind).is_empty(): return
	roster[kind] = _new_member(kind, joined, starter)

# ---------------------------------------------------------------- 新怪物入住（策划案 20 §2，D12）
## 解锁条件 {house, bosses}；初始怪物返回 {}
static func unlock_of(kind: String) -> Dictionary:
	return DB.get("units", {}).get(kind, {}).get("unlock", {})

static func display_name(kind: String) -> String:
	return str(DB.get("names", {}).get(kind, kind))

## 还没入住的怪物的条件，给画墙的空画框用："打败厨房的 1 个 Boss"
static func unlock_text(kind: String) -> String:
	var u := unlock_of(kind)
	if u.is_empty(): return ""
	var house: String = str(Expedition.ROOMS.get(str(u["house"]), {}).get("name", u["house"]))
	var n := int(u.get("bosses", 1))
	return "打败%s的 Boss" % house if n <= 1 else "打败%s的 %d 个不同的 Boss" % [house, n]

## 所有可解锁的怪物（数据顺序）
static func locked_pool() -> Array:
	var out := []
	for k in DB.get("units", {}):
		if not unlock_of(k).is_empty(): out.append(k)
	return out

## 记下一次打败 Boss，返回因此入住的新怪物
func beat_boss(house: String, boss_id: String) -> Array:
	if house == "": return []
	var arr: Array = beaten.get(house, [])
	var id := boss_id if boss_id != "" else "?"
	if not arr.has(id): arr.append(id)
	beaten[house] = arr
	return check_unlocks()

## 打败过 Boss 的房子有几个（开局安稳度的局外成长，Expedition.calm_start）
func houses_beaten() -> int:
	return beaten.keys().filter(func(h): return h != "" and beaten[h].size() > 0).size()

## 条件满足、还没入住的怪物入住（joined_run = 已结算的局数）
func check_unlocks() -> Array:
	var out := []
	for k in locked_pool():
		if roster.has(k): continue
		var u := unlock_of(k)
		if beaten.get(str(u["house"]), []).size() >= int(u.get("bosses", 1)):
			add_member(k, runs_done, false)
			out.append(k)
	return out

## 名册里的怪物，按数据里的顺序（初始怪物在前）
func kinds() -> Array:
	var order: Array = DB.get("units", {}).keys()
	var out := order.filter(func(k): return roster.has(k))
	for k in roster:
		if not out.has(k): out.append(k)
	return out

func member(kind: String) -> Dictionary:
	return roster.get(kind, {})

# ---------------------------------------------------------------- 解锁（第 3.2 节）
func unlocked(kind: String) -> Array:
	return member(kind).get("unlocked", [])

## 还没解锁、已经开放的技能，按（层，层内顺序）排好
func remaining(kind: String) -> Array:
	var have := unlocked(kind)
	var rest := pool(kind).filter(func(e): return enabled(e) and not have.has(e["id"]))
	rest.sort_custom(func(a, b):
		if tier(a) != tier(b): return tier(a) < tier(b)
		return int(a.get("order", 0)) < int(b.get("order", 0)))
	return rest.map(func(e): return e["id"])

## 下一次解锁的候选（确定性：只由已解锁的技能决定）。只剩 1 个时只有 1 个
func candidates(kind: String) -> Array:
	var rest := remaining(kind)
	if rest.size() <= 1: return rest
	# 渐进解锁（34）：用到还没在梦里出现的元素的技能（噤声婆的封口 = 蜡、溺水童灵的冻雨 = 霜）往后排，别的都解锁完了才轮到
	var open := open_mechs()
	var later := rest.filter(func(sid): return Progression.skill_needs(kind, sid).any(func(m): return not open.has(m)))
	if later.size() and later.size() < rest.size():
		rest = rest.filter(func(sid): return not later.has(sid)) + later
	var from_pool := unlocked(kind).filter(func(sid): return tier(entry(kind, sid)) > 0).size()
	var out := []
	for sid in rest:
		if out.size() >= 2: break
		if from_pool < 3 and tier(entry(kind, sid)) >= 3: continue   # 门槛：解锁不到 3 个时 L3 不进候选
		out.append(sid)
	for sid in rest:   # 门槛把候选挤得不够 2 个时，往后补
		if out.size() >= 2: break
		if not out.has(sid): out.append(sid)
	return out

func pending(kind: String) -> int:
	var m := member(kind)
	return int(m.get("pending_unlocks", 0)) + int(m.get("pending_epilogues", 0))

func any_pending() -> bool:
	return roster.keys().any(func(k): return pending(k) > 0)

## 领取一次解锁：sid 必须是当前的候选。返回播放的章节号（从 1 开始），失败返回 0
func claim_unlock(kind: String, sid: String) -> int:
	var m := member(kind)
	if m.is_empty() or int(m["pending_unlocks"]) <= 0: return 0
	if not candidates(kind).has(sid): return 0
	m["unlocked"].append(sid)
	m["new_skills"].append(sid)
	m["pending_unlocks"] -= 1
	var lo: Dictionary = m["lore"]
	lo["chapters_played"] = int(lo["chapters_played"]) + 1
	var ch := int(lo["chapters_played"])
	if not lo["unread"].has(ch): lo["unread"].append(ch)
	return ch

## 池子空了还有待领的解锁（比如数据改过）：改成尾声
func _fold_pending(kind: String) -> void:
	var m := member(kind)
	if int(m["pending_unlocks"]) > 0 and remaining(kind).is_empty():
		var left := epilogues_left(kind)
		m["pending_epilogues"] += mini(int(m["pending_unlocks"]), left)
		m["pending_unlocks"] = 0

func epilogues_left(kind: String) -> int:
	var m := member(kind)
	return maxi(0, int(cfg("epilogues", 3)) - int(m["lore"]["epilogues_played"]) - int(m["pending_epilogues"]))

## 播一段尾声。返回尾声序号（从 1 开始），没有待播的返回 0
func claim_epilogue(kind: String) -> int:
	var m := member(kind)
	if m.is_empty() or int(m["pending_epilogues"]) <= 0: return 0
	m["pending_epilogues"] -= 1
	m["lore"]["epilogues_played"] = int(m["lore"]["epilogues_played"]) + 1
	return int(m["lore"]["epilogues_played"])

func mark_seen(kind: String, sid: String) -> void:
	var m := member(kind)
	if m.has("new_skills"): m["new_skills"].erase(sid)

# ---------------------------------------------------------------- 配置（第 2.3 节）
func preset(kind: String, i := -1) -> Dictionary:
	var m := member(kind)
	if m.is_empty(): return {}
	return m["presets"][m["active_preset"] if i < 0 else i]

func set_active_preset(kind: String, i: int) -> void:
	var m := member(kind)
	m["active_preset"] = clampi(i, 0, m["presets"].size() - 1)

## 当前预设的 4 个技能；预设空着或不完整时，用已解锁的技能按池子顺序补满（只读，不改存档）
func loadout(kind: String) -> Array:
	var cur: Array = preset(kind).get("skills", []).duplicate()
	if cur.size() >= int(cfg("slots", 4)): return cur
	for sid in slot_ids(kind, false):
		if cur.size() >= int(cfg("slots", 4)): break
		if unlocked(kind).has(sid) and not cur.has(sid): cur.append(sid)
	return cur

## 改当前预设（改动立刻生效，不需要"保存"）。返回是否合法
func set_loadout(kind: String, skills: Array) -> bool:
	if not valid_loadout(kind, skills, true): return false
	preset(kind)["skills"] = skills.duplicate()
	return true

## partial = 允许没装满（编辑中）
func valid_loadout(kind: String, skills: Array, partial := false) -> bool:
	var n := int(cfg("slots", 4))
	if skills.size() > n or (not partial and skills.size() != n): return false
	var seen := {}
	for sid in skills:
		if seen.has(sid) or not unlocked(kind).has(sid): return false
		seen[sid] = true
	return true

# ---------------------------------------------------------------- 结算（第 3.3、3.4 节，D69）
## run = {"members": {kind: {"battles": n, "downs": n, "hand_kills": n}}, "room1_cleared": bool}
## result = "clear"（通关）/ "be"（失败）/ "abandon"（放弃）
## 返回每只成员的结算：{kind: {"sortie": bool, "unlocks": n, "epilogues": n}}
func settle(run: Dictionary, result: String) -> Dictionary:
	var members: Dictionary = run.get("members", {})
	var counts := result != "abandon" or bool(run.get("room1_cleared", false))
	var snapshot := {}
	for k in roster: snapshot[k] = unlocked(k).size()
	var out := {}
	for k in roster:
		if not members.has(k):
			roster[k]["last_run"] = {"brought": false, "battles": 0, "downs": 0, "hand_kills": 0}
	for k in members:
		if not roster.has(k): continue
		var m: Dictionary = roster[k]
		var r: Dictionary = members[k]
		var battles := int(r.get("battles", 0))
		m["last_run"] = {"brought": true, "battles": battles, "downs": int(r.get("downs", 0)), "hand_kills": int(r.get("hand_kills", 0))}
		var st: Dictionary = m["stats"]
		st["runs_brought"] = int(st["runs_brought"]) + 1
		st["battles"] = int(st["battles"]) + battles
		st["downs"] = int(st["downs"]) + int(r.get("downs", 0))
		var res := {"sortie": false, "unlocks": 0, "epilogues": 0}
		out[k] = res
		if not counts or battles < 1: continue
		res["sortie"] = true
		m["sorties"] = int(m["sorties"]) + 1
		var n := 2 if _behind(k, snapshot) else 1
		var left := remaining(k).size() - int(m["pending_unlocks"])
		var u := clampi(n, 0, maxi(left, 0))
		m["pending_unlocks"] += u
		var e := mini(n - u, epilogues_left(k))
		m["pending_epilogues"] += e
		res["unlocks"] = u; res["epilogues"] = e
	runs_done += 1
	if counts: nights += 1
	return out

# ---------------------------------------------------------------- 渐进解锁（34）
## 现在梦里开放了哪些进阶机制（按阶梯顺序）
func open_mechs() -> Array:
	return Progression.open_for(nights, kinds())

## 阶梯全开了没有（全开时出发不写 mechs，局内一切照旧）
func mechs_complete() -> bool:
	return Progression.complete(open_mechs())

## 落后追赶（D69：所有怪物都适用）：已解锁数 ≤ 其他怪物的中位数（向下取整）− 差距
func _behind(kind: String, snapshot: Dictionary) -> bool:
	var others := []
	for k in snapshot:
		if k != kind: others.append(int(snapshot[k]))
	if others.is_empty(): return false
	others.sort()
	var mid := others.size() / 2
	var med: int = others[mid] if others.size() % 2 == 1 else (others[mid - 1] + others[mid]) / 2
	return med - int(snapshot[kind]) >= int(cfg("catchup_gap", 2))

# ---------------------------------------------------------------- 长夜（32）
## 能选到第几级：从没通关过 = 0（只有普通）；通关过长夜 n = n + 1（不超过最高级）
func asc_unlocked() -> int:
	return 0 if asc_top < 0 else mini(asc_top + 1, Ascension.max_level())

## 带着这只怪物通关过的最高等级；-1 = 没有
func asc_best_of(kind: String) -> int:
	return int(asc_best.get(kind, -1))

## 用长夜 lv 通关（team = 这一局带去的怪物）：记最高等级和每只怪物的贴纸。
## 返回 {level, first: 第一次通关这一级, unlocked: 新开放的等级（没有 = -1）, rewards: [说明], best: [刷新了贴纸的怪物]}
func clear_ascension(lv: int, team: Array) -> Dictionary:
	lv = clampi(lv, 0, Ascension.max_level())
	var before := asc_unlocked()
	var first := lv > asc_top
	if first: asc_top = lv
	var out := {"level": lv, "first": first, "unlocked": asc_unlocked() if asc_unlocked() > before else -1,
		"rewards": Ascension.reward_lines(lv) if first else [], "best": []}
	for k in team:
		if asc_best_of(k) < lv:
			asc_best[k] = lv
			out["best"].append(k)
	if out["unlocked"] > 0: asc_pick = out["unlocked"]     # 下一次出征默认选刚开放的那一级
	return out

# ---------------------------------------------------------------- 气泡（第 1.6 节）
## 优先级最高的一个：unlock / new / hurt / ""
func bubble(kind: String) -> String:
	var m := member(kind)
	if m.is_empty(): return ""
	if pending(kind) > 0: return "unlock"
	if not m["lore"]["intro_read"]: return "new"     # 刚入住（初始怪物：第一次进屋），还没看过入住碎片
	if int(m["last_run"].get("downs", 0)) >= 1: return "hurt"
	return ""
