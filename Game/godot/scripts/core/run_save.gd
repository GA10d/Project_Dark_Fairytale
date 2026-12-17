class_name RunSave
extends RefCounted
## 局内存档（14 §6.1、S8）：单槽 user://run_save.json。先写 .tmp，成功后把旧的改名成 .bak，再把 .tmp 改名过来；
## 主文件读不了时读 .bak。
##
## 存什么：
## - run：RunState 的全部字段（走廊上每次刷新、战斗开始、战斗结束时写）
## - meta：Meta.run（这一局的队伍、配装、出场记录）
## - battle：正在打的这一场 {heroes, loadouts, seed, seed_i, log}。log 是这一场从开局起的玩家操作，
##   读档时用 BattleSim 从开局按顺序回放（规则是确定性的），回到"最后一次操作之后"，所以退出重进不能当撤销用（D30）。
##   和 14 §6.2 的差别：不存回合开始的整份快照，而是从开局回放整场；一场最多几十个操作，回放很快，
##   也不用为 GState 的每个字段写读写代码。

const SCHEMA := 1
static var path := "user://run_save.json"

static func exists() -> bool:
	return FileAccess.file_exists(path) or FileAccess.file_exists(path + ".bak")

## run：RunState.to_dict()。战斗中存的是开打那一刻的局状态（安稳度这类在战斗里实时变的，读档回放时重新扣）
static func save(run: Dictionary, meta_run: Dictionary, battle := {}) -> bool:
	var data := {"schema": SCHEMA, "run": encode(run), "meta": encode(meta_run), "battle": encode(battle)}
	var tmp := path + ".tmp"
	var f := FileAccess.open(tmp, FileAccess.WRITE)
	if f == null:
		push_error("写不了局内存档：" + tmp)
		return false
	f.store_string(JSON.stringify(data))
	f.close()
	var dir := DirAccess.open(path.get_base_dir())
	if dir == null: return false
	if FileAccess.file_exists(path):
		if FileAccess.file_exists(path + ".bak"): dir.remove(path.get_file() + ".bak")
		dir.rename(path.get_file(), path.get_file() + ".bak")
	return dir.rename(tmp.get_file(), path.get_file()) == OK

## 读：{run: RunState, meta, battle}；都读不了返回 {}
static func load_save() -> Dictionary:
	for p in [path, path + ".bak"]:
		if not FileAccess.file_exists(p): continue
		var f := FileAccess.open(p, FileAccess.READ)
		if f == null: continue
		var v = JSON.parse_string(f.get_as_text())
		if not v is Dictionary or int(v.get("schema", 0)) != SCHEMA or not v.has("run"):
			push_warning("局内存档读不了：" + p)
			continue
		var d: Dictionary = decode(Rules._ints(v))
		return {"run": RunState.from_dict(d["run"]), "meta": d.get("meta", {}), "battle": d.get("battle", {})}
	return {}

static func clear() -> void:
	for p in [path, path + ".bak", path + ".tmp"]:
		if FileAccess.file_exists(p): DirAccess.remove_absolute(ProjectSettings.globalize_path(p) if p.begins_with("user://") else p)

## JSON 只认数组、字典、数字、字符串：Vector2i 写成 {"v2": [x, y]}
static func encode(v):
	match typeof(v):
		TYPE_VECTOR2I: return {"v2": [v.x, v.y]}
		TYPE_ARRAY:
			var a := []
			for x in v: a.append(encode(x))
			return a
		TYPE_DICTIONARY:
			var d := {}
			for k in v: d[str(k) if not k is Vector2i else "%d,%d" % [k.x, k.y]] = encode(v[k])
			return d
	return v

static func decode(v):
	match typeof(v):
		TYPE_ARRAY:
			var a := []
			for x in v: a.append(decode(x))
			return a
		TYPE_DICTIONARY:
			if v.size() == 1 and v.has("v2"): return Vector2i(int(v["v2"][0]), int(v["v2"][1]))
			var d := {}
			for k in v: d[k] = decode(v[k])
			return d
	return v
