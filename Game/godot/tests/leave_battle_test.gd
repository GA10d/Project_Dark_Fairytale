extends Node
## 离开战斗场景的回归测试（2026-12-18 卡死）：天蛾人放完吸火以后，火球环绕的协程一直不停；
## 打完点"回到走廊"换场景时，它在场景树外面拿到空的 get_tree()，导出版（release）里 await 空值不让出，整个游戏死循环。
## 这里在真的战斗场景里放演出最长的几个技能，等演出放完，再像"回到走廊"一样换走场景，看换场景后还有没有协程在报错。
## 调试版里那种循环会报 "data.tree is null" / 对空值取 paused，用 Logger 截下来就算失败。
## 运行：Godot --headless --path Game/godot res://tests/leave_battle_test.tscn -- --profile=/tmp/leave_test.json

const IGNORE := ["ObjectDB instances were leaked", "resources still in use at exit"]
## 每条：[英雄, 技能, 放之前要做的事]
const CASTS := [
	["fire01", "吸火", "burnfoe:3"],
	["fire01", "重击", ""],
	["fire01", "恐惧", ""],
]

var errors: Array = []
var fails := 0

class ErrLog extends Logger:
	var owner_test
	var mutex := Mutex.new()
	func _log_error(function: String, file: String, line: int, code: String, rationale: String, _editor_notify: bool, error_type: int, _bt: Array) -> void:
		if error_type == 1: return     # 警告不算
		mutex.lock()
		owner_test.errors.append("%s:%d %s %s %s" % [file, line, function, code, rationale])
		mutex.unlock()
	func _log_message(_message: String, _error: bool) -> void:
		pass

func _ready() -> void:
	process_mode = PROCESS_MODE_ALWAYS
	var lg := ErrLog.new()
	lg.owner_test = self
	OS.add_logger(lg)
	go.call_deferred()

func check(cond: bool, msg: String) -> bool:
	print("  ", "ok   " if cond else "FAIL ", msg)
	if not cond: fails += 1
	return cond

func wait_until(cond: Callable, secs: float) -> bool:
	var t0 := Time.get_ticks_msec()
	while not cond.call():
		if Time.get_ticks_msec() - t0 > secs * 1000.0: return false
		await get_tree().process_frame
	return true

func buttons(root: Node, pat: String) -> Array:
	var out := []
	var stack := [root]
	while stack.size():
		var n: Node = stack.pop_back()
		if n is Button and (n as Button).is_visible_in_tree() and not (n as Button).disabled and (n as Button).text.contains(pat):
			out.append(n)
		for c in n.get_children(): stack.append(c)
	return out

func go() -> void:
	var tree := get_tree()
	for cast in CASTS:
		await one_battle(tree, cast)
	var errs := errors.filter(func(e): return not IGNORE.any(func(x): return str(e).contains(x)))
	print("LEAVE_BATTLE_RESULT ", "FAIL %d" % fails if fails or errs.size() else "PASS")
	tree.quit(1 if fails or errs.size() else 0)

## 进一场战斗，放一个技能，等演出放完，换走场景，看之后有没有报错
func one_battle(tree: SceneTree, cast: Array) -> void:
	var tag := "%s %s" % [cast[0], cast[1]]
	errors.clear()
	RunState.current = null
	if tree.current_scene == self: tree.current_scene = null     # 测试节点自己留在根下，不让换场景把它删了
	tree.change_scene_to_file(Meta.BATTLE)
	await tree.scene_changed
	var game = tree.current_scene
	if not check(await wait_until(func(): return game.phase == "select", 20.0), "%s：进了选人" % tag): return
	await tree.process_frame
	var go_b := buttons(game.hud, "进入房间")
	if not check(go_b.size() == 1, "%s：选人界面有进入房间" % tag): return
	go_b[0].pressed.emit()
	var t0 := Time.get_ticks_msec()
	while game.phase != "player" and Time.get_ticks_msec() - t0 < 30000:
		if game.phase == "deploy": game.deploy_done.emit()
		await tree.process_frame
	var ok: bool = game.phase == "player"
	if not check(ok, "%s：进到我方回合（phase=%s）" % [tag, game.phase]): return
	game.s.heart = 9
	if cast[2] != "": await game._test_step(cast[2], "")
	await game._test_step("skill:%s:%s:best" % [cast[0], cast[1]], "")
	var hero = game._hero(cast[0])
	check(hero != null and hero.acted, "%s：放出来了" % tag)
	# 演出放完（吸火整段约 8 秒），再多等一会儿：以前环绕协程这时还在转
	await wait_until(func(): return game.phase == "player", 30.0)
	await tree.create_timer(1.0).timeout
	errors.clear()
	# 像"回到走廊"一样换场景（main._on_result 的 corridor 分支）
	tree.change_scene_to_node(Node.new())
	for i in 30: await tree.process_frame
	var errs := errors.filter(func(e): return not IGNORE.any(func(x): return str(e).contains(x)))
	for e in errs.slice(0, 5): print("    报错：", e)
	check(errs.is_empty(), "%s：离开战斗场景后没有协程还在跑（%d 条报错）" % [tag, errs.size()])
