class_name RunState
extends RefCounted
## 一局（从安全屋出发到结算）的状态：种子、遗物、金钱、安稳度、走到了哪个房间的哪个节点。
## 换场景（走廊 ↔ 战斗）会重新加载场景，所以当前这一局放在静态变量 current 里。
## 局的流程规则在 Expedition（14 一局结构与经济）；这里只放数据，全部能写成 JSON（局内存档 S8）。

static var current: RunState = null

var seed_value := 0
var relics: Array = []         # 按获得顺序
var gold := 0
var seen := {}                 # 展示过但没拿的遗物（抽取权重减半）
var no_legend := 0             # 连续几次提供没出现传说（保底）
var draws := {}                # 每种抽取用过几次种子（遗物抽取用；新代码用 RunSeed.derive 的无状态派生）
var run_params := {"calm_cap": 0, "offer_slots": 0, "bonus_goal_gold": 0}

# ---- 一局的结构（14 §7.2）。expedition = false 时是直接试玩（Demo 三关、--map），下面这些都不用
var expedition := false
var layout := "A0"
var team: Array = []           # 这一局带来的怪物（出发顺序）
var first_run := false         # 账号第一局（教学例外，14 §1.3）
var ascension := 0             # 长夜等级（通关后的进阶难度，32）；0 = 普通
var calm := 5
var calm_base_max := 7
var phase := "doors"           # doors / cards / node / event / shop / end
var room_index := -1           # 第几个房间（0 起）；-1 = 还没选第一扇门
var node_index := 0            # 房间里的第几个节点
var rooms: Array = []          # 走过的房间：{type, mod, bias, boss, downs, icon_plan, result}
var door_offer: Array = []
var card_offer: Array = []
var card: Dictionary = {}      # 选中的任务卡（正在打 / 马上要打）
var party: Array = []          # 上一场上场的三只（下一场默认还选它们）
var pending: Array = []        # 战后还没处理的奖励：[{kind: relic / contract, ids, title, sub, skip_gold}]
var last_report: Dictionary = {}   # 上一场的结算（走廊上显示）
var used_maps: Array = []
var flags := {}
var result := ""               # clear / be / abandon
# ---- 事件和商店（14 §4、§5.2、§5.4）
var event := ""                # 当前事件节点抽到的事件 id
var events_seen: Array = []
var scars := {}                # 怪物 -> 伤痕道数（每道本局最大血量 −1，最多 2 道）
var bench := {}                # 暂时不能上场的怪物 -> 到什么时候（next_battle / before_boss / room_end）
var mods_next: Array = []      # 下一场常规战（含噩梦战，不含首领）的修正
var mods_boss: Array = []      # 本房间首领战的修正
var chains: Array = []         # 延后的修正：[{at: next_room_boss, room, mods}]
var shop_mods := {"run": {}, "room": {}}   # 事件改商店：room 按房间序号
var shop := {}                 # 当前这家店：{room, slots, refreshes, calm_bought, bandaged}
var calm_buys := 0             # 本局买过几次安稳度（价格递增）
var story: Array = []          # 拿到的剧情碎片
var beaten: Array = []         # 这一局打败的 Boss：[{house, boss, noted}]（新怪物入住，策划案 20 §2）
# ---- 请战、羁绊、经验（21，Bonds）
var bonds: Array = []          # 羁绊 [{a, b, type: lovers / rivals / mentor}]，一只最多一个
var xp := {}                   # 怪物 -> 本局累计经验
var level := {}                # 怪物 -> 本局等级（没有 = 1）
var lv_stats := {}             # 怪物 -> 升级选的属性 {hp, move, shield}
var last_downed: Array = []    # 上一场倒下的怪物（请战"憋着一口气"）
# ---- 技能强化和升级（24，SkillUps）
var loadouts := {}             # 怪物 -> 这一局的占槽技能 id（出发时的配装；空 = 起始 4 个）
var skill_up := {}             # 怪物 -> {技能名: {boost: 次数, up: true}}
var lv_hist: Array = []        # 升级选过什么（商店"重修"撤销最近一次）：[{unit, level, ids, pick}]
var meta_info := {}            # 出发时的局外信息：{spare: 名册里没带来的怪物, last_run: win / lose}
var stats := {"battles": 0, "wins": 0, "downs": 0, "hand_kills": 0, "env_kills": 0, "gold_earned": 0, "calm_lost": 0, "calm_gained": 0}

static func start(sd: int, start_relics := []) -> RunState:
	var r := RunState.new()
	r.seed_value = sd
	for id in start_relics: r.add(id)
	current = r
	return r

## 存档（RunSave）：全部字段写成 JSON 能存的字典。种子写成字符串（JSON 数字只有 53 位）
func to_dict() -> Dictionary:
	var d := {}
	for p in get_property_list():
		if not p["usage"] & PROPERTY_USAGE_SCRIPT_VARIABLE: continue
		var v = get(p["name"])
		d[p["name"]] = v.duplicate(true) if (v is Array or v is Dictionary) else v
	d["seed_value"] = str(seed_value)
	return d

static func from_dict(d: Dictionary) -> RunState:
	var r := RunState.new()
	for p in r.get_property_list():
		if not p["usage"] & PROPERTY_USAGE_SCRIPT_VARIABLE or not d.has(p["name"]): continue
		var cur = r.get(p["name"])
		var v = d[p["name"]]
		if cur is Dictionary and v is Dictionary:
			if p["name"] == "stats" or p["name"] == "run_params":
				for k in v: cur[k] = v[k]       # 新版本加的计数保留默认值
				continue
			r.set(p["name"], v)
		elif cur is Array and v is Array: r.set(p["name"], v)
		elif cur is bool: r.set(p["name"], bool(v))
		elif cur is int: r.set(p["name"], int(v))
		elif cur is String: r.set(p["name"], str(v))
		elif cur is float: r.set(p["name"], float(v))
	r.seed_value = int(str(d.get("seed_value", "0")))
	current = r
	return r

## 从本局种子派生一个随机数发生器：同样的种子、同样的抽取次序，结果一样
func next_rng(stream: String) -> RandomNumberGenerator:
	var n := int(draws.get(stream, 0))
	draws[stream] = n + 1
	var rng := RandomNumberGenerator.new()
	rng.seed = hash([seed_value, stream, n])
	return rng

## 这一场战斗的种子
func battle_seed(room_i: int) -> int:
	return hash([seed_value, "battle", room_i])

## 失去一件遗物（事件"交换"、商店卖掉）：一局层面的参数退回去
func remove(id: String) -> void:
	if not relics.has(id): return
	relics.erase(id)
	for op in Relics.def(id).get("ops", []):
		if op["op"] == "run_param":
			run_params[op["key"]] = int(run_params.get(op["key"], 0)) - int(op["value"])

func add(id: String) -> void:
	if Relics.def(id).is_empty() or relics.has(id): return
	relics.append(id)
	seen.erase(id)
	for op in Relics.def(id).get("ops", []):
		if op["op"] == "run_param":
			run_params[op["key"]] = int(run_params.get(op["key"], 0)) + int(op["value"])
	calm = mini(calm, calm_max())

## 战后遗物奖励的选项数（契约"空口袋"减 1）
func offer_slot_count() -> int:
	return maxi(1, 3 + int(run_params["offer_slots"]))

func reward_slots() -> Array:
	var n := offer_slot_count()
	match n:
		1: return ["general"]
		2: return ["general", "special"]
	var out := ["general", "general", "special"]
	for i in n - 3: out.insert(0, "general")      # 多出来的存档槽（26 §6）：多 1 个选项
	return out

## 安稳度上限（契约"失眠" −1）
func calm_max() -> int:
	return maxi(1, calm_base_max + int(run_params.get("calm_cap", 0)))

func room() -> Dictionary:
	return rooms[room_index] if room_index >= 0 and room_index < rooms.size() else {}
