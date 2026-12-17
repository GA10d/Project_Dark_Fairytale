class_name RunState
extends RefCounted
## 一局（从第一个房间走到最后）的状态：种子、拿到的遗物、金钱、抽取记录。
## 换房间会重新加载场景，所以当前这一局放在静态变量 current 里。

static var current: RunState = null

var seed_value := 0
var relics: Array = []         # 按获得顺序
var gold := 0
var seen := {}                 # 展示过但没拿的遗物（抽取权重减半）
var no_legend := 0             # 连续几次提供没出现传说（保底）
var draws := {}                # 每种抽取用过几次种子（派生出互不相关、可重现的随机数）
var run_params := {"calm_cap": 0, "offer_slots": 0, "bonus_goal_gold": 0}

static func start(sd: int, start_relics := []) -> RunState:
	var r := RunState.new()
	r.seed_value = sd
	for id in start_relics: r.add(id)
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
func battle_seed(room_index: int) -> int:
	return hash([seed_value, "battle", room_index])

func add(id: String) -> void:
	if Relics.def(id).is_empty() or relics.has(id): return
	relics.append(id)
	seen.erase(id)
	for op in Relics.def(id).get("ops", []):
		if op["op"] == "run_param":
			run_params[op["key"]] = int(run_params.get(op["key"], 0)) + int(op["value"])

## 战后遗物奖励的选项数（契约"空口袋"减 1）
func offer_slot_count() -> int:
	return maxi(1, 3 + int(run_params["offer_slots"]))

func reward_slots() -> Array:
	match offer_slot_count():
		1: return ["general"]
		2: return ["general", "special"]
	return ["general", "general", "special"]
