class_name Ascension
extends RefCounted
## 长夜：通关后的进阶难度（策划案 32）。数据在 res://data/run/ascension.json。
## 等级累计生效：长夜 N = 第 1~N 级的 mods 全部加起来。一局的等级存在 RunState.ascension（出发时定，局内存档跟着走）。
## 局外进度（解锁到哪一级、每只怪物的最高通关）在 Profile；这里只放数据和换算，不碰存档和画面。

const PATH := "res://data/run/ascension.json"

static var DB: Dictionary = Expedition._read(PATH)

static func max_level() -> int:
	return int(DB.get("max", DB.get("levels", []).size()))

## 第 n 级的定义 {level, name, text, mods}；n 越界返回 {}
static func level_def(n: int) -> Dictionary:
	for d in DB.get("levels", []):
		if int(d.get("level", 0)) == n: return d
	return {}

static func level_name(n: int) -> String:
	return "普通" if n <= 0 else "长夜 %d · %s" % [n, str(level_def(n).get("name", ""))]

## 长夜 lv 下某个 mods 键的累计值（没写 = 0）
static func sum(lv: int, key: String) -> int:
	var t := 0
	for d in DB.get("levels", []):
		if int(d.get("level", 0)) <= lv: t += int(d.get("mods", {}).get(key, 0))
	return t

## 长夜 lv 下某个战斗规则参数的累计加成（mods.params）
static func param(lv: int, key: String) -> int:
	var t := 0
	for d in DB.get("levels", []):
		if int(d.get("level", 0)) <= lv: t += int(d.get("mods", {}).get("params", {}).get(key, 0))
	return t

## 长夜 lv 下所有加成的战斗规则参数名（排好序，生成卡上的 set_param 用）
static func param_keys(lv: int) -> Array:
	var out := []
	for d in DB.get("levels", []):
		if int(d.get("level", 0)) > lv: continue
		for k in d.get("mods", {}).get("params", {}):
			if not out.has(str(k)): out.append(str(k))
	out.sort()
	return out

## 一局的累计值（run 为空或不在一局结构里 = 0）
static func of(run: RunState, key: String) -> int:
	if run == null or run.ascension <= 0: return 0
	return sum(run.ascension, key)

## 长夜 lv 生效的全部条目（出征界面、走廊悬停说明用）：["长夜 1 夜里多梦：……", ...]
static func lines(lv: int) -> Array:
	var out := []
	for d in DB.get("levels", []):
		var n := int(d.get("level", 0))
		if n >= 1 and n <= lv: out.append("%d　%s：%s" % [n, d.get("name", ""), d.get("text", "")])
	return out

# ---------------------------------------------------------------- 奖励（32 §4）
## 第一次用长夜 n 通关会解锁的遗物（relics.json 的 unlock.ascension == n）
static func relics_at(n: int) -> Array:
	return Relics.all_ids().filter(func(id): return int(Relics.def(id).get("unlock", {}).get("ascension", -1)) == n)

## 遗物要求的通关等级；-1 = 不需要
static func relic_need(id: String) -> int:
	return int(Relics.def(id).get("unlock", {}).get("ascension", -1))

## 这一局里这件遗物进不进池子：出发时的最高通关等级（meta_info.asc_top，-1 = 从没通关）够不够
static func relic_open(id: String, run: RunState) -> bool:
	var need := relic_need(id)
	if need < 0: return true
	var top := int(run.meta_info.get("asc_top", -1)) if run != null else -1
	return top >= need

## 第一次用长夜 n 通关的奖励说明（结算页）：额外的文字 + 解锁的遗物名
static func reward_lines(n: int) -> Array:
	var out := []
	var t := str(DB.get("rewards", {}).get(str(n), ""))
	if t != "": out.append(t)
	var rs := relics_at(n).map(func(id): return str(Relics.def(id).get("name", id)))
	if rs.size(): out.append("新遗物进池：" + "、".join(rs))
	return out
