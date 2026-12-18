class_name GState
extends RefCounted
## 一场战斗的完整状态（纯数据，不含画面）。预览时整份克隆后在副本上结算。

class GUnit:
	extends RefCounted
	var uid := 0
	var kind := ""
	var side := "hero"        # hero / enemy / target
	var pos := Vector2i.ZERO
	var hp := 1
	var max_hp := 1
	var move := 3
	var shield := 0
	var burn := 0
	var poison := 0
	var wet := false
	var rage := 0
	var moved := false
	var acted := false
	var alive := true
	var intent := {}          # 正在放的攻击 {skill, dir:Vector2i, offset:Vector2i}：敌人轮到时选好、当场放完就清空（40，不再预告）
	var facing := Vector2i(0, 1)
	var loadout: Array = []   # 这一局带上的占槽技能 id（D67）；空 = 全部技能都能用（敌人、测试）
	var clock_used := false   # 发条：这回合已经多走过一次
	var move_cap := -1        # 发条：这次补的移动最多几格（-1 = 不限）
	var elite := false        # 精英（14 §2.5；词缀等敌人文档，现在只加血）
	var boss := false         # 首领（Boss 战的目标）
	var flee := false         # 逃跑者（主目标"击杀逃跑者"，14 §3.2.2）：不攻击，往出口跑
	var chill := 0            # 冰冷（霜，R5 §3.1）：剩余轮数。被推时滑行
	var frozen := 0           # 冻结：剩余轮数。不能动、不能行动（轮到也跳过）；下一次受伤被冰挡掉；绝缘；中毒不结算
	var rooted := 0           # 定身（蜡）：剩余轮数。不能移动，可以攻击；被推、被火攻打中解除
	var affix := ""           # 精英词缀（15 §6，units.json 的 affixes）："" = 没有
	var clock := 0            # Boss 时钟（15 §7）：还剩几轮放大招；0 = 没有时钟
	var phase := 0            # 多阶段 Boss（18 §6）：已经过了几个血量关卡
	var gates: Array = []     # 每个关卡的血量（开场时按 enemy_ai.json 的 phase 链算好）
	var shifting := false     # 刚卡在关卡上、还没换阶段：免疫伤害
	var cyc := 0              # 换形态（19 §3，enemy_ai.json 的 cycle）：还剩几轮换下一个形态；0 = 不换
	var dmg_up := 0           # 攻击直接打中敌人时多打的伤害（恋人、请战"憋着一口气"，21）
	var extra_acts := 0       # 还能多出手几次（请战"抢着上"）：出手以后不算行动过，不能再走
	var boost := 0            # 这回合额外的移动（新鞋子：每场第 1 回合），回合开始时重算
	var tin := 0              # 铁皮（20 §4.5）：这一轮已经挡过几次伤害，我方回合开始时清零
	var bubbled := false      # 困泡（20 §4.6）：身上的冻结其实是泡泡（画面画泡泡；破掉时触发浮起、连泡）
	var link := -1            # 客厅的电器：雪花电视配对的另一台的 uid；-1 = 没有
	var drift := Vector2i.ZERO  # 电器每个场景回合怎么动：电视往这个方向挪 1 格（挡住就掉头）；落地扇和这个方向轮流吹
	var glitch := ""          # 故障房（26）：故障单位的原种类（变形以后 kind 会变，这个不变）；"" = 不是故障单位
	var mask := ""            # 复制者（26 §4）：画面上扮成哪只我方怪物；"" = 原形
	var order := 0            # 敌人行动顺序（38 §3 → 40 §3）：敌方回合里第几个行动；0 = 还没排
	var grudge := -1          # 记仇（38 §4）：上一次打中它的我方单位的 uid；-1 = 没有
	var scared := 0           # 恐惧（40 §4）：下一次轮到它时只逃离我方、不攻击；用掉一次 −1
	var charmed := 0          # 傀儡（40 §4）：下一次轮到它时不走，攻击离它最近的另一个敌人；用掉一次 −1

	## 下一个血量关卡（没有 = 0）
	func next_gate() -> int:
		return int(gates[phase]) if phase < gates.size() else 0

	func clone() -> GUnit:
		# 逐个赋值（比按名字 set/get 快好几倍：敌人 AI 每个候选都要克隆一次棋盘，25 §3）。加新字段记得加在这里
		var u := GUnit.new()
		u.uid = uid; u.kind = kind; u.side = side; u.pos = pos; u.hp = hp; u.max_hp = max_hp; u.move = move
		u.shield = shield; u.burn = burn; u.poison = poison; u.wet = wet; u.rage = rage; u.moved = moved; u.acted = acted
		u.alive = alive; u.facing = facing; u.clock_used = clock_used; u.move_cap = move_cap; u.elite = elite; u.boss = boss
		u.flee = flee; u.chill = chill; u.frozen = frozen; u.rooted = rooted; u.affix = affix; u.clock = clock; u.phase = phase
		u.shifting = shifting; u.cyc = cyc; u.boost = boost; u.dmg_up = dmg_up; u.extra_acts = extra_acts; u.tin = tin; u.bubbled = bubbled
		u.link = link; u.drift = drift
		u.glitch = glitch; u.mask = mask; u.order = order; u.grudge = grudge; u.scared = scared; u.charmed = charmed
		u.gates = gates.duplicate()
		u.intent = intent.duplicate(true)
		u.loadout = loadout   # 一局里不变，共享即可
		return u

	func move_range() -> int:
		var r := move + boost
		if Rules.unit_has_passive(self, "silence"):
			r = move + boost + poison         # 噤声：每层中毒 +1 移动
		elif rage > 0:
			r = move + boost + 1              # 狂怒形态：移动 3 → 4
		if move_cap >= 0: r = mini(r, move_cap)
		return r

var w := 8
var h := 8
var ground := {}      # Vector2i -> 地面名
var gtime := {}       # Vector2i -> 剩余轮数
var props := {}       # Vector2i -> 障碍模型名
var room_type := ""   # 房子种类（nursery、bathroom……）：只决定场景和家具长什么样
var units: Array = [] # GUnit
var heart := 2
var heart_gain := 0
var turn_no := 0
var marks: Array = []          # 众口标记
var spawn_points: Array = []
var pending_spawns: Array = [] # [{cell, kind}]
var next_uid := 1
var params: Dictionary = Rules.new_params()   # 这一局的规则参数（data/rules.json 的副本；遗物可以在一局里改）
## 这一场的规则表（地形、反应、阵营过滤、技能修改、触发器）。默认直接引用 Rules.BASE_RS；
## 带遗物时由 Relics.apply 换成改过的副本。开战后只读，所以 clone() 共用同一份。
var rs: Dictionary = Rules.BASE_RS
var relics: Array = []         # 这一场生效的遗物 id（按获得顺序）
var battle_seed := 0                # 这一场的种子（遗物触发器选格子、选敌人用）
var bounty_uid := -1           # 碎镜子：被标记的敌人
var bounty_gold := 0
var gold := 0                  # 这一场里遗物带来的金钱（战后并入一局的金钱）
## 现在是谁的回合：player / enemy / scene（"" = 开战前）。区分亲手击杀和环境击杀（D18）
var phase := ""
## 附加目标和结算用的计数（14 §6.2 counters）：hand_kills、env_kills、burning_kills、hero_downs、
## hero_dmg（扣掉护盾以后的掉血）、explosions、blocks（堵住出生的次数）。只计数，不影响结算。
var stats := {}
## 灾害（16 §3，data/battle_mods.json 的 hazards）：这一场生效的灾害规则 [{id, n, from, every}]（开战后只读，克隆时共用），
## 和已经落下、等下一轮场景回合结算的格子 [{cell, id}]（提前一轮显示，陷阵之志的环境效果）
var hazard_rules: Array = []
var hazards: Array = []
## 刚卡在血量关卡上、等着换阶段的 Boss（uid，18 §6）。每次行动结算完由 Flow.resolve_phases 处理
var phase_queue: Array = []
## 羁绊（21）：同时上场的仇人 [[kindA, kindB]]；这个我方回合里谁打过哪个敌人 {敌人 uid: [我方 kind]}（只在有仇人时记）
var rivals: Array = []
var hit_turn := {}
## 这一场每只我方怪物的亲手击杀数 {kind: n}（经验，14 §5.5）
var kills_by := {}
var thread := {}          # 线连（20 §4.8）：队友 uid -> 缝线布偶 uid，这个队友受伤的一半转给布偶
var mends := {}           # 缝补（20 §4.8）：队友 uid -> 这一场被缝过几次

func clone() -> GState:
	var s := GState.new()
	s.w = w; s.h = h
	s.ground = ground.duplicate(); s.gtime = gtime.duplicate(); s.props = props.duplicate(); s.room_type = room_type
	for u in units:
		s.units.append(u.clone())
	s.heart = heart; s.heart_gain = heart_gain; s.turn_no = turn_no
	s.marks = marks.duplicate(); s.spawn_points = spawn_points.duplicate()
	s.pending_spawns = pending_spawns.duplicate(true); s.next_uid = next_uid
	s.params = params.duplicate(true)
	s.rs = rs; s.relics = relics; s.battle_seed = battle_seed
	s.bounty_uid = bounty_uid; s.bounty_gold = bounty_gold; s.gold = gold
	s.phase = phase; s.stats = stats.duplicate()
	s.hazard_rules = hazard_rules; s.hazards = hazards.duplicate(true)
	s.phase_queue = phase_queue.duplicate()
	s.rivals = rivals; s.hit_turn = hit_turn.duplicate(true); s.kills_by = kills_by.duplicate(); s.thread = thread.duplicate(); s.mends = mends.duplicate()
	return s

## 这一格上落下的灾害（没有返回 {}）
func hazard_at(c: Vector2i) -> Dictionary:
	for hz in hazards:
		if hz["cell"] == c: return hz
	return {}

func bump(key: String, n := 1) -> void:
	stats[key] = int(stats.get(key, 0)) + n

## 地形定义（这一场的规则表）
func tdef(gname: String) -> Dictionary:
	return rs["terrain"].get(gname, {})

func gprop(gname: String, prop: String) -> bool:
	var tp: Dictionary = rs["tprops"]
	return tp.has(gname) and tp[gname].has(prop)

func has_dur(gname: String) -> bool:
	return tdef(gname).has("duration")

func dur(gname: String) -> int:
	return int(tdef(gname).get("duration", 0))

## 阵营过滤：某条规则对这些阵营不生效（遗物：橡胶鞋、防火睡衣、避雷针）
func filtered(rule: String, side: String) -> bool:
	var f: Dictionary = rs["filters"]
	return f.has(rule) and side in f[rule]

func in_bounds(c: Vector2i) -> bool:
	return c.x >= 0 and c.y >= 0 and c.x < w and c.y < h

func unit_at(c: Vector2i) -> GUnit:
	for u in units:
		if u.alive and u.pos == c:
			return u
	return null

## 同一格的所有活单位（冲浪途中冲浪者会和被穿过的单位暂时同格）
func units_at(c: Vector2i) -> Array:
	var out := []
	for u in units:
		if u.alive and u.pos == c: out.append(u)
	return out

func unit(uid: int) -> GUnit:
	for u in units:
		if u.uid == uid:
			return u
	return null

func g(c: Vector2i) -> String:
	return ground.get(c, "")

## 走不进、推不进、挡射击：出界、家具，或者带 block 属性的地形（蜡块）
func blocked(c: Vector2i) -> bool:
	return not in_bounds(c) or props.has(c) or gprop(g(c), "block")

## 地面本身不能改的格子（出界、家具）。蜡块这类阻挡地形仍然可以被元素改掉
func solid(c: Vector2i) -> bool:
	return not in_bounds(c) or props.has(c)

## 能落脚：不阻挡、没有单位、不是会掉下去的坑（跳跃、瞬移、出生用）
func is_free(c: Vector2i) -> bool:
	return not blocked(c) and unit_at(c) == null and not gprop(g(c), "fall")

func alive_units(side: String) -> Array:
	return units.filter(func(u): return u.alive and u.side == side)

func add_unit(kind: String, side: String, pos: Vector2i) -> GUnit:
	var d: Dictionary = Data.unit_def(kind)
	var u := GUnit.new()
	u.uid = next_uid; next_uid += 1
	u.kind = kind; u.side = side; u.pos = pos
	u.hp = int(d.get("hp", 3)); u.max_hp = u.hp
	if side == "enemy" and int(params.get("enemy_hp_bonus", 0)) > 0:
		u.hp += int(params["enemy_hp_bonus"]); u.max_hp = u.hp      # 契约"长大了"
	u.move = int(d.get("move", 3))
	if side == "hero":
		# 通用属性遗物（13 §6.9）：牛奶瓶 / 生日蛋糕 血量上限、旱冰鞋 移动、创可贴 开场护盾
		u.max_hp += int(params.get("hero_hp_bonus", 0)); u.hp = u.max_hp
		u.move += int(params.get("hero_move_bonus", 0))
		u.shield += int(params.get("hero_shield_start", 0))
	u.facing = Vector2i(0, -1) if side == "hero" else Vector2i(0, 1)
	units.append(u)
	return u
