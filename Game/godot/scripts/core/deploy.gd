class_name Deploy
extends RefCounted
## 开局站位（策划案 28，R23）：战前自由布阵、中间被包围、遭到突袭被打散、抢占先机。
##
## 站位种类写在 data/run/formations.json；地图 JSON 的 formation 选一种（不写 = line），
## 任务卡上的 formation（事件的战斗修正）优先。能自己摆的站位在开打前给一块布阵区（zone），
## 玩家摆好以后的位置 {怪物种类: 格子} 记进局内存档（battle.deploy），读档回放时先摆好再开打。
## 突袭不让摆：Levels.build_from 放完敌人以后用这一场的种子把我方打散（同一张卡每次一样）。

const PATH := "res://data/run/formations.json"
static var DB: Dictionary = _read()

static func _read() -> Dictionary:
	var f := FileAccess.open(PATH, FileAccess.READ)
	if f == null: return {}
	var v = JSON.parse_string(f.get_as_text())
	return v.get("formations", {}) if v is Dictionary else {}

## 这一场的站位：任务卡 / 关卡写的，没写就是列阵
static func formation(L: Dictionary) -> String:
	var f := str(L.get("formation", ""))
	return f if DB.has(f) else "line"

static func info(f: String) -> Dictionary:
	return DB.get(f, DB.get("line", {}))

## 卡面和布阵时的一句话
static func text(f: String) -> String:
	var d := info(f)
	return "%s：%s" % [d.get("name", f), d.get("text", "")]

## 开打前能不能自己摆（突袭不能；布阵区放不下所有怪物时也不能）
static func can_choose(s: GState, L: Dictionary) -> bool:
	if not bool(info(formation(L)).get("choose", true)): return false
	return zone(s, L).size() >= s.alive_units("hero").size()

## 这一格能不能站我方：不出界、不阻挡、不是坑、不是危险地形、不是出生点、没有别人（我方可以，摆的时候会换位）
static func cell_ok(s: GState, c: Vector2i) -> bool:
	if not s.in_bounds(c) or s.blocked(c): return false
	var g := s.g(c)
	if s.gprop(g, "fall") or s.gprop(g, "danger"): return false
	if c in s.spawn_points: return false
	var u := s.unit_at(c)
	return u == null or u.side == "hero"

## 地图上的部署格（P）
static func p_cells(L: Dictionary) -> Array:
	var out := []
	var rows: Array = L.get("map", [])
	for y in rows.size():
		var row := str(rows[y])
		for x in row.length():
			if row[x] == "P": out.append(Vector2i(x, y))
	return out

## 布阵区（按 y、x 排好）
static func zone(s: GState, L: Dictionary) -> Array:
	var f := formation(L)
	var d := info(f)
	var out := []
	if L.has("deploy_zone") and f != "scout":
		for p in L["deploy_zone"]:
			var c: Vector2i = p if p is Vector2i else Vector2i(int(p[0]), int(p[1]))
			if cell_ok(s, c): out.append(c)
	else:
		match f:
			"line":
				var ps := p_cells(L)
				if ps.is_empty(): return []
				var depth := maxi(1, int(d.get("depth", 2)))
				var ys := ps.map(func(c): return c.y)
				var lo: int = ys.min()
				var hi: int = ys.max()
				var avg := 0.0
				for y in ys: avg += y
				avg /= ys.size()
				var rows := range(lo - depth + 1, hi + 1) if avg >= s.h / 2.0 else range(lo, hi + depth)
				for y in rows:
					for x in s.w:
						var c := Vector2i(x, y)
						if cell_ok(s, c): out.append(c)
			"scout":
				var gap := int(d.get("enemy_gap", 3))
				var es := s.units.filter(func(u): return u.alive and u.side != "hero")
				for y in s.h:
					for x in s.w:
						var c := Vector2i(x, y)
						if cell_ok(s, c) and _gap(c, es) >= gap: out.append(c)
			"ambush":
				return []
			_:
				for c in p_cells(L):
					if cell_ok(s, c): out.append(c)
	out.sort_custom(func(a, b): return a.y < b.y or (a.y == b.y and a.x < b.x))
	return out

static func _gap(c: Vector2i, us: Array) -> int:
	var d := 99
	for u in us: d = mini(d, maxi(absi(u.pos.x - c.x), absi(u.pos.y - c.y)))
	return d

## 任务卡缩略图上画的布阵区（不带我方、不带遗物）；不能布阵的站位返回 []
static func preview_zone(L: Dictionary) -> Array:
	if not bool(info(formation(L)).get("choose", true)): return []
	var s := Levels.build_from(L, [], 0, [], 0)
	return zone(s, L)

## 现在的站位 {种类: 格子}
static func placement_of(s: GState) -> Dictionary:
	var out := {}
	for h in s.alive_units("hero"): out[h.kind] = h.pos
	return out

## 按 {种类: 格子} 摆好（存档回放、自动玩家、布阵界面确认时都走这里）。
## 每一格都要在布阵区里、互不重叠；有一格不合法就整组不摆，返回 false
static func apply(s: GState, L: Dictionary, placement: Dictionary) -> bool:
	if placement.is_empty(): return true
	if not can_choose(s, L): return false
	var z := zone(s, L)
	var want := {}
	for h in s.alive_units("hero"):
		var c = placement.get(h.kind, h.pos)
		if c is Array: c = Vector2i(int(c[0]), int(c[1]))
		if not c is Vector2i: return false
		if c != h.pos and not z.has(c): return false
		want[h.uid] = c
	var used := {}
	for uid in want:
		if used.has(want[uid]): return false
		used[want[uid]] = true
	for uid in want: s.unit(uid).pos = want[uid]
	return true

## 遭到突袭：用这一场的种子把我方打散。先求彼此隔 hero_gap、离敌人 enemy_gap，放不下就一步步放宽
static func scatter(s: GState, L: Dictionary) -> void:
	var d := info("ambush")
	var heroes := s.alive_units("hero")
	heroes.sort_custom(func(a, b): return a.uid < b.uid)
	if heroes.is_empty(): return
	var others := s.units.filter(func(u): return u.alive and u.side != "hero")
	var exits: Array = L.get("exit_cells", [])
	var cand := []
	for y in s.h:
		for x in s.w:
			var c := Vector2i(x, y)
			if cell_ok(s, c) and not exits.has(c): cand.append(c)
	var r := RunSeed.rng(s.battle_seed, "ambush")
	RunSeed.shuffle(r, cand)
	var hg := int(d.get("hero_gap", 3))
	var eg := int(d.get("enemy_gap", 2))
	for tries in [[hg, eg], [hg - 1, eg], [2, 1], [1, 1], [1, 0]]:
		var picked := []
		for c in cand:
			if picked.size() >= heroes.size(): break
			if _gap(c, others) < int(tries[1]): continue
			var ok := true
			for p in picked:
				if maxi(absi(p.x - c.x), absi(p.y - c.y)) < int(tries[0]): ok = false
			if ok: picked.append(c)
		if picked.size() >= heroes.size():
			for i in heroes.size(): heroes[i].pos = picked[i]
			return

## 自动玩家（平衡报告、整局模拟）怎么摆：离最近的敌人 3 步左右（下回合够得着、又不贴脸），
## 守护关靠着玻璃球，我方之间不挤在一起（怕范围攻击）。纯规则、不带随机，同一场每次一样
static func bot_plan(s: GState, L: Dictionary) -> Dictionary:
	if not can_choose(s, L): return {}
	var z := zone(s, L)
	var heroes := s.alive_units("hero")
	heroes.sort_custom(func(a, b): return a.uid < b.uid)
	var es := s.alive_units("enemy")
	var guard := s.alive_units("target").filter(func(u): return not Rules.obj_role(u) in ["destroy", "device"])
	var taken := []
	var out := {}
	for h in heroes:
		var best = null
		var best_sc := -INF
		for c in z:
			if taken.has(c): continue
			var de := 99
			for e in es: de = mini(de, absi(e.pos.x - c.x) + absi(e.pos.y - c.y))
			var sc := 0.0
			if de < 99: sc -= absf(de - 3.0) * 2.0
			if de <= 1: sc -= 6.0
			for g in guard: sc -= maxf(0.0, absi(g.pos.x - c.x) + absi(g.pos.y - c.y) - 2.0) * 1.5
			for t in taken:
				if maxi(absi(t.x - c.x), absi(t.y - c.y)) <= 1: sc -= 1.5
			if s.g(c) != "": sc -= 0.5
			sc -= absf(c.x - (s.w - 1) / 2.0) * 0.05
			if sc > best_sc:
				best_sc = sc; best = c
		if best == null: return {}
		out[h.kind] = best
		taken.append(best)
	return out
