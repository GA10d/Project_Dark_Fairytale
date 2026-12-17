class_name RunSeed
extends RefCounted
## 一局的随机数派生（14 §6.3）：sub = fnv1a64(str(seed) + "|" + key)。
## 无状态：结果只取决于种子和键，不取决于别的系统先抽了几次（刷新商店不会改变下一个房间的任务卡，
## 读档也不会改变任何结果，R6 §2）。用自己实现的 FNV-1a，不用引擎的 hash()，避免引擎升级改变结果。

const OFFSET := -3750763034362895579     # 14695981039346656037 按 64 位有符号整数写
const PRIME := 1099511628211

static func fnv1a64(text: String) -> int:
	var h := OFFSET
	for b in text.to_utf8_buffer():
		h = h ^ b
		h = h * PRIME      # 64 位整数乘法按补码回绕
	return h

static func derive(run_seed: int, key: String) -> int:
	return fnv1a64("%d|%s" % [run_seed, key])

static func rng(run_seed: int, key: String) -> RandomNumberGenerator:
	var r := RandomNumberGenerator.new()
	r.seed = derive(run_seed, key)
	return r

## 按权重抽一个下标；权重全为 0 时返回 -1
static func pick_weighted(r: RandomNumberGenerator, weights: Array) -> int:
	var total := 0.0
	for w in weights: total += float(w)
	if total <= 0.0: return -1
	var x := r.randf() * total
	for i in weights.size():
		x -= float(weights[i])
		if x < 0.0: return i
	return weights.size() - 1

static func shuffle(r: RandomNumberGenerator, a: Array) -> void:
	for i in range(a.size() - 1, 0, -1):
		var j := r.randi_range(0, i)
		var t = a[i]; a[i] = a[j]; a[j] = t
