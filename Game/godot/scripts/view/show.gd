class_name Show
extends Node
## 演出：把结算事件播成动作、特效、音效和镜头。普通攻击干脆利落，大招按分镜做完整演出。

const EL_COL := {"火": Color(1.0, 0.45, 0.12), "水": Color(0.35, 0.7, 1.0), "毒": Color(0.55, 0.95, 0.2), "电": Color(0.75, 0.85, 1.0), "霜": Color(0.75, 0.92, 1.0), "蜡": Color(1.0, 0.88, 0.6), "": Color(0.95, 0.9, 0.85)}

var m   # main
var speed := 1.0

func _init(main = null) -> void:
	m = main

## 只怕光的 Boss 打不动时的说法（影子"太暗了"、大雪人"冻得太硬"）
func _lit_word(uid: int) -> String:
	var u = m.s.unit(uid)
	return str(Rules.unit_rule(u).get("lit_word", "太暗了")) if u else "太暗了"

func view(uid: int) -> UnitView:
	return m.views.get(uid)

func P(c: Vector2i, y := 0.0) -> Vector3:
	return m.board.cell_pos(c, y)

func wait(t: float) -> void:
	await m.get_tree().create_timer(t / speed, false).timeout

func wait_real(t: float) -> void:
	await m.get_tree().create_timer(t, false, false, true).timeout

func screen(p: Vector3) -> Vector2:
	return m.rig.cam.unproject_position(p)

func skill_type(kind: String, nm: String) -> String:
	return Data.skill(kind, nm).get("type", "")

## 换掉一个单位的模型（被救起来、换形态）：旧的删掉，按现在的种类重新生成
func _respawn(uid: int, col: Color) -> void:
	var old := view(uid)
	if old:
		old.queue_free(); m.views.erase(uid)
	var u = m.s.unit(uid)
	if u and u.alive:
		var nv = m._spawn_view(u)
		FX.shockwave(m.board, nv.global_position, col, 1.8)
		FX.one_shot(m.board, FX.sparks(col, 26, 2.5, 0.7, -5.0), nv.global_position, 1.4)

# ---------------------------------------------------------------- 入口
func perform(events: Array) -> void:
	var i := 0
	while i < events.size():
		var e: Dictionary = events[i]
		if e["t"] == "cast":
			var j := i + 1
			while j < events.size() and events[j]["t"] != "end": j += 1
			await cast_group(events.slice(i, j + 1))
			i = j + 1
		else:
			await one(e, {})
			i += 1

func cast_group(g: Array) -> void:
	if HitchLog.on: HitchLog.tag = "cast " + str(g[0].get("skill", ""))
	var c: Dictionary = g[0]
	var v := view(c["uid"])
	if v == null: return
	if v.side == "hero":
		Audio.hero_cue(v.kind, 4.0)
	match c["skill"]:
		"吸火": await absorb(g)
		"重击": await heavy(g)
		"引雷", "雷暴": await sky_lightning(g)
		"冲浪": await surf(g)
		"拍打": await slap(g)
		"众口同声": await chorus(g)
		"恐惧": await fear(g)
		"滚撞": await roll(g)
		_: await generic(g)

func rest_events(g: Array, from := 1) -> Array:
	return g.slice(from)

## 通用：起手动作 → 弹道 → 命中 → 逐个事件
func generic(g: Array) -> void:
	var c: Dictionary = g[0]
	var v := view(c["uid"])
	var nm: String = c["skill"]
	var tp := skill_type(v.kind, nm)
	var tgt := P(c["cell"], 0.5)
	if c["cell"] != Vector2i(-1, -1): v.face_point(tgt)
	var ctx := {"skill": nm, "caster": v}
	match tp:
		"近战":
			v.lunge(tgt)
			await wait(0.17)
		"射击", "抛射":
			await v.throw_pose()
		_:
			if nm in ["毒气喷发", "低语", "众口", "爆燃", "积雨云", "泼洒", "漩涡", "放电", "趋光", "传话", "咽下", "雨幕", "啸叫", "牵云"]:
				await v.cast_pose(0.22)
				if v.kind == "poison01": _mouths(v, 1.5)
			else:
				await wait(0.05)
	for e in rest_events(g):
		await one(e, ctx)
	v.relax()

# ---------------------------------------------------------------- 单个事件
func one(e: Dictionary, ctx: Dictionary) -> void:
	if HitchLog.on: HitchLog.tag = "%s %s" % [e["t"], ctx.get("skill", "")]
	match e["t"]:
		"move":
			var v := view(e["uid"])
			var pts := []
			for c in e["path"]: pts.append(P(c))
			if v and v.kind == "train01": Audio.sfx("train_chug", -4.0)     # 铁皮小火车（策划案 20）
			await v.walk(pts)
			m.board.rustle(e["path"][-1])
			m.board.ripple(e["path"][-1])
		"jump":
			var v := view(e["uid"])
			Audio.sfx("whoosh")
			await v.hop(P(e["to"]), 0.45, 1.4)
		"teleport" when e.has("tv"):
			# 雪花电视（客厅）：一头扎进屏幕，雪花一闪，从另一台屏幕里钻出来
			var v := view(e["uid"])
			var tv_in := view(int(e["tv"]))
			var tv_out := view(int(e.get("out", -1)))
			var col := Color(0.78, 0.88, 1.0)
			Audio.sfx("tv_static", -4.0)
			await v.slide(P(e["from"]).lerp(tv_in.global_position if tv_in else P(e["from"]), 0.6), 0.12)
			FX.one_shot(m.board, FX.sparks(col, 40, 2.4, 0.5, 0.0, 0.04), v.chest(), 1.0)
			if tv_in: tv_in.flash(col, 0.3)
			v.visible = false
			await wait(0.12)
			v.global_position = tv_out.global_position if tv_out else P(e["to"])
			if tv_out: tv_out.flash(col, 0.3)
			v.visible = true
			await v.slide(P(e["to"]), 0.14)
			FX.one_shot(m.board, FX.sparks(col, 40, 2.4, 0.5, 0.0, 0.04), v.chest(), 1.0)
			v.flash(col, 0.25)
		"tv_jam":
			# 钻进电视、那边出不来：卡在屏幕里，屏幕一阵乱闪（死亡 / 吐回来的伤害紧跟着播）
			var v := view(e["uid"])
			var tv_in := view(int(e["tv"]))
			Audio.sfx("tv_static", 0.0)
			Audio.sfx("hit_heavy", -4.0)
			m.rig.shake(0.5, 0.25)
			if tv_in: tv_in.flash(Color(1, 1, 1), 0.5)
			if v: await v.slide(P(e["cell"]).lerp(v.global_position, 0.45), 0.12)
			FX.one_shot(m.board, FX.sparks(Color(0.9, 0.95, 1.0), 70, 3.0, 0.7, 0.0, 0.05), P(e["cell"], 0.5), 1.2)
			m.hud.float_text(screen(P(e["cell"], 1.2)), "出口被堵住了", Color(0.85, 0.92, 1.0), 26)
			await wait(0.2)
		"mains":
			# 插线板放电（客厅）：插线板上一团火花，电顺着线走的动画在后面的 zap 里
			FX.one_shot(m.board, FX.sparks(Color(1.0, 0.92, 0.5), 30, 2.6, 0.45, -3.0, 0.05), P(e["cell"], 0.3), 0.9)
			Audio.sfx("zap", -6.0)
		"turn":
			var v := view(e["uid"])
			if v: v.face(e["dir"])
		"gust" when e.has("cells"):
			# 落地扇（客厅）：一阵小风沿着吹的那几格过去，不叫横幅
			Audio.sfx("wind_gust", -8.0)
			for c in e["cells"]:
				FX.one_shot(m.board, FX.sparks(Color(0.85, 0.95, 1.0, 0.6), 8, 2.2, 0.35, 0.0, 0.03), P(c, 0.4), 0.6)
			await wait(0.15)
		"teleport":
			var v := view(e["uid"])
			FX.one_shot(m.board, FX.sparks(Color(1, 0.5, 0.15), 50, 3.0, 0.7, 1.0, 0.05), v.chest(), 1.2)
			Audio.sfx("teleport")
			v.visible = false
			await wait(0.18)
			v.global_position = P(e["to"])
			v.visible = true
			v.flash(Color(1, 0.6, 0.2), 0.3)
			FX.one_shot(m.board, FX.sparks(Color(1, 0.5, 0.15), 50, 3.0, 0.7, 1.0, 0.05), v.chest(), 1.2)
		"projectile":
			await projectile(e["from"], e["to"], ctx.get("skill", ""), view(e["uid"]))
		"lob":
			await lob(e["from"], e["to"], ctx.get("skill", ""), view(e["uid"]))
		"area":
			await area_burst(e, ctx)
		"hit":
			var v := view(e["uid"])
			if v:
				var by := view(e.get("by", -1))
				v.hurt((v.global_position - by.global_position) if by else Vector3.ZERO)
				Audio.sfx("hit_light" if e.get("el", "") != "" else "hit_heavy", -2.0)
				m.rig.shake(0.35, 0.18)
		"damage":
			var v := view(e["uid"])
			if v == null: return
			var amt: int = e["amount"] - e.get("absorbed", 0)
			var col := Color(1.0, 0.35, 0.3)
			match e["kind"]:
				"燃烧": col = Color(1.0, 0.55, 0.2)
				"中毒", "毒爆": col = Color(0.65, 1.0, 0.25)
				"电": col = Color(0.75, 0.88, 1.0)
				"爆炸": col = Color(1.0, 0.75, 0.3)
			if e.get("absorbed", 0) > 0:
				v.shield_hit()
				m.hud.float_text(screen(v.top()) + Vector2(-30, 0), "-%d" % e["absorbed"], Color(1, 0.75, 0.3), 26, "shield")
			if amt > 0:
				m.hud.float_text(screen(v.top()), "-%d" % amt, col, 40 if e["hp"] <= 0 else 34)
				v.flash(Color(1, 0.2, 0.15), 0.25, 0.6)
			v.apply(e)
			await wait(0.08)
		"immune":
			var v := view(e["uid"])
			if v:
				var why := str(e.get("why", ""))
				if why == "":
					m.hud.float_text(screen(v.top()), "0", Color(0.7, 0.7, 0.75), 26)
				else:
					# 机制 Boss 打不动（19 §1）：说清楚为什么
					m.hud.float_text(screen(v.top()), {"ward": "有护符", "dark": _lit_word(int(e["uid"])), "lit": "在灯底下", "ground": "站在草上", "fur": "打不疼", "god": "上帝模式"}.get(why, "0"), Color(1.0, 0.85, 0.5), 28)
					Audio.sfx("shield", -6.0, 0.05, 0.4)
		"summon":
			# 分裂 / 叫来小怪 / 产卵（19 §3）
			var u = m.s.unit(int(e["uid"]))
			if u and u.alive and view(u.uid) == null:
				var nv = m._spawn_view(u)
				FX.one_shot(m.board, FX.sparks(Color(0.85, 0.9, 1.0), 22, 2.2, 0.6, -5.0), nv.global_position, 1.2)
				Audio.sfx("spawn")
				await wait(0.15)
		"revive":
			# 盐罐和胡椒罐：倒下的那只被救起来（19 §2）
			_respawn(int(e["uid"]), Color(1.0, 0.95, 0.8))
			var rv := view(int(e["uid"]))
			if rv: m.hud.float_text(screen(rv.top()), "再撒一把！", Color(1.0, 0.85, 0.5), 30)
			Audio.sfx("heal")
			await wait(0.35)
		"cycle":
			# 冷热水龙头换形态（19 §2）
			_respawn(int(e["uid"]), Color(1.0, 0.55, 0.3) if str(e["to"]).ends_with("hot") else Color(0.5, 0.8, 1.0))
			var cv := view(int(e["uid"]))
			if cv: m.hud.float_text(screen(cv.top()), str(e.get("name", "")), Color(1.0, 0.85, 0.5), 30)
			Audio.sfx("whoosh")
			await wait(0.4)
		"morph":
			# 故障体变形 / 复制者换装（26 §3、§4）：洋红青的碎屑、一下震屏，按现在的样子重建模型
			var mu = m.s.unit(int(e["uid"]))
			var mc: Vector2i = e.get("cell", mu.pos if mu else Vector2i.ZERO)
			var mp := P(mc, 0.6)
			FX.one_shot(m.board, FX.sparks(Color(1.0, 0.0, 1.0), 30, 3.2, 0.45, -3.0, 0.04), mp, 1.0)
			FX.one_shot(m.board, FX.sparks(Color(0.0, 1.0, 1.0), 30, 3.2, 0.45, -3.0, 0.04), mp + Vector3(0.08, 0, 0), 1.0)
			Audio.sfx("teleport", -4.0, 0.2, 1.6)
			Audio.sfx("zap", -10.0, 0.2, 1.8)
			m.rig.shake(0.25, 0.15)
			var old := view(int(e["uid"]))
			if old: old.flash(Color(1.0, 0.0, 1.0), 0.1, 1.0)
			await wait(0.08)
			_respawn(int(e["uid"]), Color(0.0, 1.0, 1.0))
			var nv := view(int(e["uid"]))
			if nv:
				nv.flash(Color(0.0, 1.0, 1.0), 0.25, 0.9)
				var to := str(e.get("to", ""))
				var nm := HUD.unit_name(to) if to != "" else ""
				m.hud.float_text(screen(nv.top()), "▓%s▒" % nm if nm != "" and not to.begins_with("glitch") else "▓变形▒", Color(1.0, 0.3, 1.0), 28)
			await wait(0.3)
		"kindle":
			# 草身（草系敌人被点着，脚下也烧起来）：火星从身上落到地上
			var kv := view(int(e["uid"]))
			if kv: m.hud.float_text(screen(kv.top()), "草身着火！", Color(1.0, 0.6, 0.2), 24)
			FX.one_shot(m.board, FX.embers(24, Vector3(0.25, 0.4, 0.25)), P(e["cell"], 0.6), 1.4)
			await wait(0.1)
		"defuse", "cool":
			# 高压锅泄压（19 §2）
			var dv := view(int(e["uid"]))
			if dv: m.hud.float_text(screen(dv.top()), "泄压！" if e["t"] == "defuse" else "降温 +1", Color(0.5, 0.85, 1.0), 30 if e["t"] == "defuse" else 24)
			FX.one_shot(m.board, FX.smoke(14, Vector3(0.2, 0.3, 0.2), Color(0.9, 0.95, 1.0, 0.6), 1.0, 1.2), P(e["cell"], 0.8), 1.6)
			Audio.sfx("whoosh", -4.0)
			await wait(0.2)
		"self_cast":
			var sv := view(int(e["uid"]))
			if sv: m.hud.float_text(screen(sv.top()), str(e["skill"]), Color(1.0, 0.8, 0.45), 30)
			m.rig.shake(0.5, 0.3)
			await wait(0.35)
		"gust":
			m.rig.shake(0.8, 0.5)
			Audio.sfx("wind_gust", 2.0)
			m.hud.show_banner(str(e.get("name", "大风")), "sweep", Color(0.75, 0.95, 1.0), "", 0.8)
			await wait(0.3)
		"douse":
			FX.one_shot(m.board, FX.smoke(10, Vector3(0.3, 0.1, 0.3), Color(0.12, 0.1, 0.16, 0.8), 1.0, 1.0), P(e["cell"]), 1.5)
		"heal":
			var v := view(e["uid"])
			if v:
				m.hud.float_text(screen(v.top()), "+%d" % e["amount"], Color(0.4, 1.0, 0.5), 32)
				v.apply(e)
		"status":
			var v := view(e["uid"])
			if v == null: return
			var before_burn := v.burn
			v.apply(e)
			match e["what"]:
				"burn":
					if e["burn"] > before_burn:
						FX.one_shot(m.board, FX.sparks(Color(1, 0.5, 0.15), 20, 2.0, 0.5, 2.0), v.chest(), 1.0)
						Audio.sfx("fire_ignite", -8.0)
				"extinguish", "dry":
					FX.one_shot(m.board, FX.gas(Color(0.85, 0.85, 0.9, 0.5), 12, Vector3(0.2, 0.2, 0.2), 0.7, 1.2, 0.8), v.chest(), 2.0)
					Audio.sfx("poison_gas", -10.0, 0.1, 1.4)
				"poison":
					FX.one_shot(m.board, FX.sparks(Color(0.6, 1.0, 0.25), 14, 1.2, 0.6, -1.0, 0.05), v.chest(), 1.0)
				"wet":
					FX.one_shot(m.board, FX.splash(16), v.chest(), 1.0)
				"chill", "frozen":
					FX.one_shot(m.board, FX.sparks(Color(0.8, 0.95, 1.0), 18, 1.6, 0.5, -2.0, 0.05), v.chest(), 1.0)
					if e.get("bubbled", false): Audio.sfx("bubble_trap", -4.0)
					else: Audio.sfx("freeze", -4.0 if e["what"] == "frozen" else -10.0)
				"rooted":
					FX.one_shot(m.board, FX.sparks(Color(1.0, 0.9, 0.65), 14, 1.0, 0.5, -4.0, 0.06), v.chest(), 1.0)
					Audio.sfx("wax_harden", -6.0)
		"ground":
			await ground_change(e)
		"heart":
			m.hud.set_heart(e["value"])
			if e.get("gain", 0) > 0 and e.has("cell") and e["cell"] != Vector2i(-99, -99):
				m.hud.fly_heart(screen(P(e["cell"], 0.6)))
				Audio.sfx("shield", -6.0, 0.05, 1.5)
		"explode":
			var du = m.s.unit_at(e["cell"])
			if du and du.kind == "decoy": Audio.sfx("cotton_burst")     # 爆棉（策划案 20 §4.8）
			explosion(P(e["cell"]))
			await wait(0.12)
		"burst":
			var p := P(e["cell"], 0.6)
			FX.one_shot(m.board, FX.gas(Color(0.5, 0.95, 0.2, 0.75), 30, Vector3(0.3, 0.2, 0.3), 1.2, 1.2, 2.0), p, 2.0)
			FX.one_shot(m.board, FX.sparks(Color(0.6, 1.0, 0.2), 60, 4.0, 0.6, -3.0, 0.07), p, 1.2)
			FX.shockwave(m.board, P(e["cell"]), Color(0.5, 1.0, 0.2), 1.6)
			FX.flash_light(m.board, p, Color(0.5, 1.0, 0.25), 8.0, 4.0, 0.4)
			Audio.sfx("poison_burst")
			m.rig.shake(0.7, 0.3)
			await wait(0.25)
		"zap":
			await zap_chain(e["cells"], e["origin"])
		"lightning":
			sky_bolt(P(e["cell"]))
			await wait(0.2)
		"push":
			var v := view(e["uid"])
			Audio.sfx("whoosh", -6.0)
			await v.slide(P(e["to"]), 0.2)
			m.board.rustle(e["to"]); m.board.ripple(e["to"])
		"thaw":
			# 冻结挡掉这一下：冰壳碎开
			var v := view(e["uid"])
			if v: FX.one_shot(m.board, FX.sparks(Color(0.75, 0.92, 1.0), 26, 2.6, 0.5, -6.0, 0.06), v.chest(), 1.0)
			if e.get("bubbled", false) or (v and v.bubbled): Audio.sfx("bubble_pop")
			else:
				Audio.sfx("globe_shatter", -10.0)
				Audio.sfx("thaw", -6.0)
		"intent_cancel":
			pass   # 旧事件（预告时代）：现在不会出现
		"fall":
			# 坠落：往下沉进坑里（死亡事件紧跟着播；精英退回上一格时后面有 push）
			var v := view(e["uid"])
			Audio.sfx("whoosh", -3.0)
			m.rig.shake(0.4, 0.2)
			await v.slide(P(e["cell"], -1.4), 0.35)
		"slide":
			var v := view(e["uid"])
			if v: FX.one_shot(m.board, FX.sparks(Color(0.8, 0.95, 1.0), 10, 1.5, 0.3, -4.0), P(e["cell"], 0.1), 0.8)
			Audio.sfx("ice_slide", -6.0)
		"conveyor":
			pass   # 后面紧跟 push / bump，箭头动画在地形模型上
		"spike":
			FX.one_shot(m.board, FX.sparks(Color(0.8, 0.95, 1.0), 14, 2.0, 0.35, -6.0), P(e["cell"], 0.3), 0.8)
			Audio.sfx("push_collide", -8.0)
		"bump":
			var v := view(e["uid"])
			var d: Vector2i = e["dir"]
			Audio.sfx("push_collide")
			m.rig.shake(0.6, 0.25)
			FX.one_shot(m.board, FX.sparks(Color(1, 0.9, 0.7), 18, 2.5, 0.4, -6.0), v.chest() + Vector3(d.x, 0, d.y) * 0.4, 1.0)
			await v.bump(Vector3(d.x, 0, d.y))
		"death":
			var v := view(e["uid"])
			if v:
				Audio.sfx("death")
				if e["side"] == "target":
					Audio.sfx("globe_shatter")
					m.sfx.impact_frames(2)
					m.rig.shake(1.2, 0.5)
				# 击杀给经验：经验光点从它身上飞到拿经验的怪物身上（不等它飞完，战斗照常往下播）
				if (e.has("xp_by") or e.has("xp_env")) and m.has_method("kill_xp_fx"): m.kill_xp_fx(e, v.chest())
				await v.die()
		"escape":
			# 逃跑者跑出了出口：烟一散，人没了
			var v := view(e["uid"])
			if v:
				Audio.sfx("whoosh")
				FX.one_shot(m.board, FX.smoke(18, Vector3(0.3, 0.1, 0.3), Color(0.15, 0.1, 0.2, 0.8), 1.2, 1.0), v.global_position, 2.0)
				await v.die()
		"burn_tick":
			var v := view(e["uid"])
			if v:
				FX.one_shot(m.board, FX.flames(10, Vector3(0.2, 0.3, 0.2), 1.2, 0.45), v.global_position + Vector3(0, 0.3, 0), 1.0)
				Audio.sfx("burn_tick", -4.0)
				await wait(0.15)
		"poison_tick":
			var v := view(e["uid"])
			if v:
				FX.one_shot(m.board, FX.sparks(Color(0.6, 1.0, 0.2), 16, 1.0, 0.8, 1.0, 0.05), v.chest(), 1.2)
				Audio.sfx("poison_bubble", -4.0)
				await wait(0.12)
		"fear":
			# 恐惧 / 傀儡（40 §4）：头上冒一下图标——挂上的时候，和轮到它逃开 / 打自己人的时候
			var v := view(e["uid"])
			if v:
				var ic := Sprite3D.new()
				ic.texture = Icons.tex("fear", 4.0)
				ic.modulate = Color(0.85, 0.7, 1.0)
				ic.pixel_size = 0.005
				ic.billboard = BaseMaterial3D.BILLBOARD_ENABLED
				ic.no_depth_test = true
				m.board.add_child(ic)
				ic.global_position = v.top() + Vector3(0, 0.3, 0)
				ic.scale = Vector3(0.2, 0.2, 0.2)
				var tw := ic.create_tween()
				tw.tween_property(ic, "scale", Vector3.ONE, 0.2).set_trans(Tween.TRANS_BACK)
				tw.tween_interval(0.35)
				tw.tween_property(ic, "modulate:a", 0.0, 0.25)
				tw.tween_callback(ic.queue_free)
				v.flash(Color(0.5, 0.3, 0.8), 0.3)
				Audio.sfx("whisper", -6.0, 0.0, 0.5)
				await wait(0.35)
		"hazard":
			# 灾害落下（16 §3）：每格一阵火花，落地后标记留在地上
			Audio.sfx("whoosh", -6.0)
			for c in e["cells"]:
				FX.one_shot(m.board, FX.sparks(_hazard_col(e["id"]), 14, 2.0, 0.5, -6.0, 0.05), P(c, 0.3), 1.0)
			m.refresh_hazards()
			await wait(0.3)
		"car":
			# 来车（22 §4）：车灯一扫而过（一格一格结算，连起来就是车开过去）
			var cp := P(e["cell"], 0.35)
			FX.flash_light(m.board, cp, Color(1.0, 0.95, 0.75), 8.0, 2.5, 0.2)
			FX.one_shot(m.board, FX.sparks(Color(1.0, 0.9, 0.6), 10, 3.0, 0.3, -4.0, 0.05), cp, 0.8)
			await wait(0.04)
		"hazard_hit":
			m.refresh_hazards()
			var hc := _hazard_col(e["id"])
			var hp := P(e["cell"], 0.4)
			FX.one_shot(m.board, FX.sparks(hc, 40, 4.0, 0.6, -6.0, 0.06), hp, 1.2)
			FX.flash_light(m.board, hp, hc, 6.0, 3.0, 0.3)
			await wait(0.12)
		"marks":
			m.refresh_marks()
			for c in e["cells"]:
				FX.one_shot(m.board, FX.gas(Color(0.55, 0.9, 0.2, 0.6), 12, Vector3(0.3, 0.05, 0.3), 0.6, 1.5, 0.6), P(c, 0.2), 2.0)
			Audio.sfx("whisper")
			await wait(0.4)
		"flare":
			for c in e["cells"]:
				FX.one_shot(m.board, FX.flames(20, Vector3(0.3, 0.05, 0.3), 2.4, 0.7), P(c), 1.2)
			FX.flash_light(m.board, P(e["cells"][0], 1.0), Color(1, 0.5, 0.15), 10.0, 5.0, 0.6)
			Audio.sfx("fire_burst")
			m.rig.shake(0.5, 0.3)
			await wait(0.35)
		"wings":
			var v := view(e["uid"])
			if v:
				Audio.sfx("fire_burst", -4.0)
				v.set_wings_open(1.0)
				for c in e["cells"]:
					FX.one_shot(m.board, FX.flames(10, Vector3(0.3, 0.05, 0.3), 1.2, 0.5), P(c), 1.0)
				FX.shockwave(m.board, v.global_position, Color(1, 0.45, 0.1), 1.6)
				await wait(0.3)
		"rage_end":
			var v := view(e["uid"])
			if v:
				v.drop_wings()
				Audio.hero_hold_layer("fire01", false)
		"spawn", "phase_spawn":
			pass
		"phase_gate":
			# 多阶段 Boss 卡在血量关卡上（18 §6）：这次行动剩下的伤害免疫
			m.hud.float_text(screen(P(e["cell"], 1.8)), "蜕变！", Color(0.75, 1.0, 0.5), 30)
			Audio.sfx("shield", -4.0, 0.05, 0.6)
		"passive":
			# 12 第 3.7 节的被动生效：在它起作用的格子上飘出被动名
			var pv := view(e["uid"])
			var col: Color = UnitView.ELEM_COL.get(pv.kind, Color(1, 0.9, 0.7)) if pv else Color(1, 0.9, 0.7)
			m.hud.float_text(screen(P(e["cell"], 1.4)), e["name"], col.lightened(0.3), 24)
			m.hud.flash_passive(e["name"])
			if e["name"] == "鳞粉":
				var t = m.s.unit_at(e["cell"])
				if t and view(t.uid): view(t.uid).shield_hit()
			await wait(0.12)
		"relic":
			# 遗物生效：HUD 上对应的图标闪一下（"为什么这里爆炸了"能找到原因）
			m.hud.flash_relic(e["id"])
		"gold":
			m.hud.float_text(screen(P(e["cell"], 1.2)), "+%d 金" % e["value"], Color(1.0, 0.82, 0.35), 30)
			Audio.sfx("ui_confirm", -8.0)
		"lash":
			# 首领隔空出手（Flow._lash）：谁都打不到，就隔空打最近的一只
			var lu = m.s.unit(e["uid"])
			if lu != null and view(e["uid"]):
				m.hud.float_text(screen(P(lu.pos, 1.6)), "隔空出手", Color(1.0, 0.45, 0.35), 26)
				Audio.sfx("whoosh", -6.0)
				await wait(0.3)
		"fizzle":
			# 敌人的攻击打不出去：雾里看不见 / 潮湿时开大火哑火（17 §6）
			var fv := view(e["uid"])
			if fv:
				var cell: Vector2i = m.s.unit(e["uid"]).pos if m.s.unit(e["uid"]) else Vector2i.ZERO
				var why := str(e.get("why", ""))
				var ftxt: String = {"wet": "哑火（潮湿）", "lag": "卡顿", "hitbox": "打空了"}.get(why, "打不出去")
				m.hud.float_text(screen(P(cell, 1.6)), ftxt, Color(1.0, 0.4, 1.0) if why in ["lag", "hitbox"] else Color(0.8, 0.88, 1.0), 26)
				FX.one_shot(m.board, FX.smoke(14, Vector3(0.3, 0.1, 0.3), Color(0.9, 0.92, 1.0, 0.55), 0.9, 1.0), P(cell, 0.8), 2.0)
				await wait(0.4)
		"steam":
			var v := view(e["uid"])
			if v: FX.one_shot(m.board, FX.smoke(10, Vector3(0.25, 0.05, 0.25), Color(0.9, 0.92, 1.0, 0.5), 0.8, 0.9), P(e["cell"], 0.3), 2.0)
			Audio.sfx("steam_hiss", -6.0)

# ---------------------------------------------------------------- 弹道与范围
func projectile(a: Vector2i, b: Vector2i, nm: String, caster: UnitView) -> void:
	var col: Color = EL_COL["水"] if nm == "水弹" else Color(0.9, 0.95, 0.9)
	var orb := Node3D.new()
	m.board.add_child(orb)
	if nm == "吐丝":
		var strand := FX.particles({"amount": 40, "life": 0.35, "dir": Vector3.ZERO, "spread": 0.0, "v0": 0.0, "v1": 0.0,
			"s0": 0.03, "s1": 0.05, "colors": [Color(1, 1, 1, 0.9), Color(1, 1, 1, 0)], "mat": FX.glow_mat(Color(0.9, 1.0, 0.85), 2.0)})
		orb.add_child(strand)
		Audio.sfx("spit")
	else:
		var core := FX.particles({"amount": 50, "life": 0.3, "sphere": 0.08, "dir": Vector3.UP, "spread": 180.0, "v0": 0.1, "v1": 0.4,
			"s0": 0.06, "s1": 0.14, "colors": [Color(1, 1, 1, 1), Color(1, 1, 1, 0)], "mat": FX.glow_mat(col, 3.0)})
		orb.add_child(core)
		Audio.sfx("water_bubble" if nm == "水弹" else "whoosh")
	var h := caster.chest() if caster else P(a, 0.6)
	await FX.fly(orb, h, P(b, 0.55), 0.2 + 0.04 * Rules.manhattan(a, b), 0.0).finished
	for p in orb.find_children("*", "GPUParticles3D", true, false): p.emitting = false
	m.get_tree().create_timer(0.5, false).timeout.connect(orb.queue_free)
	if nm == "水弹":
		FX.one_shot(m.board, FX.splash(60), P(b, 0.4), 1.2)
		Audio.sfx("water_splash")

func lob(a: Vector2i, b: Vector2i, nm: String, caster: UnitView) -> void:
	var orb := Node3D.new()
	m.board.add_child(orb)
	var col := Color(1, 0.5, 0.15)
	match nm:
		"低语":
			col = EL_COL["毒"]
			orb.add_child(FX.gas(Color(0.5, 0.95, 0.25, 0.7), 30, Vector3(0.05, 0.05, 0.05), 0.35, 0.6, 0.1))
			Audio.sfx("whisper")
		"引雷", "积雨云":
			col = EL_COL["电"]
			orb.add_child(FX.gas(Color(0.2, 0.22, 0.3, 0.8), 20, Vector3(0.1, 0.05, 0.1), 0.5, 0.8, 0.05))
		_:
			# 火蛾 / 抛灯：一团火
			orb.add_child(FX.flames(18, Vector3(0.05, 0.05, 0.05), 0.4, 0.4))
			orb.add_child(FX.embers(20, Vector3(0.05, 0.05, 0.05)))
			var l := OmniLight3D.new(); l.light_color = col; l.light_energy = 2.5; l.omni_range = 2.5
			orb.add_child(l)
			if nm == "火蛾": _moth_wings(orb)
			Audio.sfx("lamp_throw" if nm == "抛灯" else "whoosh")
	var start := caster.chest() + Vector3(0, 0.3, 0) if caster else P(a, 1.0)
	var dist: float = Rules.manhattan(a, b)
	await FX.fly(orb, start, P(b, 0.3), 0.32 + dist * 0.06, 1.0 + dist * 0.25).finished
	for p in orb.find_children("*", "GPUParticles3D", true, false): p.emitting = false
	for l in orb.find_children("*", "OmniLight3D", true, false): l.visible = false
	m.get_tree().create_timer(0.8, false).timeout.connect(orb.queue_free)

func _moth_wings(orb: Node3D) -> void:
	for sg in [-1.0, 1.0]:
		var w := MeshInstance3D.new()
		var q := QuadMesh.new(); q.size = Vector2(0.35, 0.25)
		w.mesh = q
		w.material_override = FX.fire_mat(3.0)
		(w.material_override as ShaderMaterial).set_shader_parameter("billboard", 0.0)
		w.position = Vector3(0.18 * sg, 0.05, 0)
		orb.add_child(w)
		var tw := w.create_tween().set_loops()
		tw.tween_property(w, "rotation:z", 0.9 * sg, 0.08)
		tw.tween_property(w, "rotation:z", -0.4 * sg, 0.08)

func area_burst(e: Dictionary, ctx: Dictionary) -> void:
	var el: String = e.get("el", "")
	var cells: Array = e["cells"]
	var nm: String = e.get("skill", "")
	var center := P(e["center"], 0.3)
	match el:
		"火":
			Audio.sfx("fire_burst", -2.0)
			FX.flash_light(m.board, center + Vector3(0, 0.6, 0), Color(1, 0.5, 0.15), 8.0, 4.0, 0.5)
			for c in cells:
				FX.one_shot(m.board, FX.flames(16, Vector3(0.28, 0.05, 0.28), 1.8, 0.6), P(c), 1.2)
				FX.one_shot(m.board, FX.sparks(Color(1, 0.6, 0.2), 25, 3.0, 0.6, -4.0), P(c, 0.3), 1.0)
			if nm == "扑火":
				FX.shockwave(m.board, center, Color(1, 0.4, 0.1), 1.4, 0.3)
				m.sfx.punch(0.01, 0.25, m.rig.screen_uv(center))
		"水":
			Audio.sfx("water_wave" if cells.size() > 2 else "water_splash")
			var ordered := cells.duplicate()
			for c in ordered:
				FX.one_shot(m.board, FX.splash(45), P(c, 0.1), 1.2)
				m.board.ripple(c)
				if nm == "泼洒": await wait(0.07)
			if nm == "漩涡":
				var vort := FX.particles({"amount": 120, "life": 1.2, "ring": 1.3, "ring_in": 0.4, "dir": Vector3.UP, "spread": 10.0,
					"v0": 0.2, "v1": 0.8, "tangent": 6.0, "radial": -2.5, "s0": 0.04, "s1": 0.1, "one_shot": true, "explode": 0.5,
					"colors": [Color(1, 1, 1, 0.9), Color(1, 1, 1, 0)], "mat": FX.glow_mat(EL_COL["水"], 2.0)})
				FX.one_shot(m.board, vort, center, 2.0)
				FX.shockwave(m.board, center, EL_COL["水"], 2.2, 0.6)
				Audio.sfx("water_wave", 0.0, 0.0, 0.8)
		"毒":
			Audio.sfx("poison_gas" if cells.size() > 1 else "poison_bubble")
			for c in cells:
				FX.one_shot(m.board, FX.gas(Color(0.5, 0.9, 0.2, 0.6), 14, Vector3(0.3, 0.1, 0.3), 0.9, 1.4, 0.4), P(c, 0.3), 2.0)
			if cells.size() > 3:
				FX.shockwave(m.board, center, EL_COL["毒"], 1.8, 0.5)
		"电":
			Audio.sfx("zap")
			if nm == "放电":
				var caster: UnitView = ctx.get("caster")
				var prev := caster.chest() if caster else center
				for c in cells:
					var p := P(c, 0.5)
					FX.bolt(m.board, prev, p, EL_COL["电"], 0.3, 0.15, 0.04)
					prev = p
				FX.flash_light(m.board, center, EL_COL["电"], 6.0, 6.0, 0.3)
				m.sfx.flash(Color(0.8, 0.9, 1.0), 0.15)
		"霜":
			Audio.sfx("frost_hit", -2.0)
			for c in cells:
				FX.one_shot(m.board, FX.sparks(EL_COL["霜"], 18, 2.2, 0.5, -5.0, 0.05), P(c, 0.3), 1.0)
		"蜡":
			Audio.sfx("wax_splat")
		"草":
			Audio.sfx("vine_whip" if cells.size() == 1 else "grass_rustle", -2.0)
		"风":
			var cv: UnitView = ctx.get("caster")
			Audio.sfx("pinwheel" if cv and cv.kind == "wind01" else "wind_gust", -2.0)
		_:
			if nm in ["撕咬", "重击"]:
				for c in cells:
					_claw(P(c, 0.5))
			# 牙仙和缝线布偶（策划案 20 第 4 批）
			if nm in ["敲牙", "枕头下", "撬地板"]: Audio.sfx("tooth_tink", -4.0)
			elif nm == "踩塌": Audio.sfx("floor_crack")
			elif nm in ["拉线头", "缝补", "线连", "傀儡", "替身"]: Audio.sfx("needle_stitch", -3.0)
			else: Audio.sfx("hit_light", -6.0)
	if el == "" and e.has("skill") and nm == "积雨云": pass
	await wait(0.12)

func _claw(p: Vector3) -> void:
	for i in 3:
		var a := p + Vector3(-0.25 + i * 0.2, 0.35, 0.0)
		FX.bolt(m.board, a, a + Vector3(0.25, -0.6, 0.05), Color(1, 0.3, 0.25), 0.18, 0.02, 0.025)

func ground_change(e: Dictionary) -> void:
	var c: Vector2i = e["cell"]
	var p := P(c, 0.3)
	match e.get("why", ""):
		"点燃", "蔓延":
			m.board.burn_grass(c)
			Audio.sfx("fire_ignite", -4.0)
			FX.one_shot(m.board, FX.sparks(Color(1, 0.55, 0.15), 30, 2.5, 0.6, 1.0), p, 1.0)
			await wait(0.18)
		"浇灭", "蒸汽":
			FX.one_shot(m.board, FX.gas(Color(0.9, 0.9, 0.95, 0.6), 20, Vector3(0.3, 0.1, 0.3), 1.0, 1.6, 1.0), p, 2.5)
			Audio.sfx("poison_gas", -6.0, 0.1, 1.5)
		"污染":
			FX.one_shot(m.board, FX.gas(Color(0.5, 0.9, 0.2, 0.6), 16, Vector3(0.3, 0.05, 0.3), 0.8, 1.4, 0.4), p, 2.0)
			Audio.sfx("poison_bubble", -6.0)
		"电离":
			FX.bolt(m.board, p + Vector3(0, 1.2, 0), p, EL_COL["电"], 0.2, 0.1, 0.03)
			Audio.sfx("thunder", -8.0)
		"生成", "冲浪":
			if Rules.has_prop(e["to"], "cloud"):
				Audio.sfx("thunder", -10.0, 0.1, 0.8)
			else:
				FX.one_shot(m.board, FX.splash(20), p, 1.0)
		"生长":
			Audio.sfx("grow", -6.0)
		"塌陷":
			Audio.sfx("floor_crack", -4.0)
		_:
			# 新地形落地（23 §8 D）：油、蜡、冰面
			match str(e.get("to", "")):
				"油渍": Audio.sfx("oil_splat", -4.0)
				"熔蜡", "蜡块": Audio.sfx("wax_splat", -6.0)
				"冰面": Audio.sfx("freeze", -8.0)
				"裂地板": Audio.sfx("floor_crack", -12.0, 0.05, 1.3)
	m.board.set_ground(c, e["to"], true)

func _hazard_col(id: String) -> Color:
	var cl: Array = Rules.hazard_def(id).get("col", [1, 0.5, 0.2])
	return Color(float(cl[0]), float(cl[1]), float(cl[2]))

func explosion(p: Vector3) -> void:
	FX.one_shot(m.board, FX.flames(40, Vector3(0.35, 0.2, 0.35), 3.0, 1.1), p, 1.4)
	FX.one_shot(m.board, FX.sparks(Color(1, 0.6, 0.2), 90, 7.0, 0.9, -8.0, 0.07), p + Vector3(0, 0.4, 0), 1.4)
	FX.one_shot(m.board, FX.smoke(20, Vector3(0.4, 0.2, 0.4), Color(0.08, 0.06, 0.06, 0.7), 1.5, 1.4), p + Vector3(0, 0.5, 0), 3.5)
	FX.shockwave(m.board, p, Color(1, 0.55, 0.2), 2.4, 0.4, 0.2)
	FX.flash_light(m.board, p + Vector3(0, 1, 0), Color(1, 0.6, 0.25), 16.0, 7.0, 0.6)
	Audio.sfx("explosion")
	m.rig.shake(1.3, 0.45)
	m.sfx.punch(0.015, 0.35, m.rig.screen_uv(p))
	m.sfx.flash(Color(1, 0.8, 0.5), 0.18)

## 导电：闪电沿导体网一格一格传过去（沿着真正相连的两格画，不是按列表顺序乱连），
## 每格都通电：水面爬满电弧，乌云和导体单位身上跳电。
func zap_chain(cells: Array, origin: Vector2i) -> void:
	Audio.sfx("zap_chain" if cells.size() > 1 else "zap")
	FX.one_shot(m.board, FX.sparks(EL_COL["电"], 30, 3.0, 0.4, -4.0, 0.04), P(origin, _zap_y(origin)), 1.0)
	m.board.electrify(cells[0] if cells.size() > 0 else origin)
	for i in range(1, cells.size()):
		var c: Vector2i = cells[i]
		var from: Vector2i = origin
		for j in i:
			var d: Vector2i = cells[j] - c
			if absi(d.x) + absi(d.y) == 1:
				from = cells[j]; break
		var a := P(from, _zap_y(from))
		var p := P(c, _zap_y(c))
		FX.bolt(m.board, a, p, EL_COL["电"], 0.35, 0.12 if _zap_y(c) < 0.2 and _zap_y(from) < 0.2 else 0.18, 0.04)
		FX.one_shot(m.board, FX.sparks(EL_COL["电"], 10, 2.5, 0.35, -4.0, 0.035), p, 1.0)
		# 水面高光很亮，灯打在水上会整格泛白、盖住电弧：贴着水走的那几格只给一点点光
		FX.flash_light(m.board, P(c, 0.5), Color(0.6, 0.8, 1.0), 2.5 if _zap_y(c) > 0.2 else 0.8, 3.0 if _zap_y(c) > 0.2 else 1.5, 0.25)
		m.board.electrify(c)
		await wait(0.05)
	if cells.size() > 1:
		m.sfx.flash(Color(0.75, 0.85, 1.0), 0.12)
		m.rig.shake(0.4, 0.2)

## 电在这一格从多高经过：有单位在身上，乌云在云里，否则贴着水面
func _zap_y(c: Vector2i) -> float:
	var u = m.s.unit_at(c)
	if u and u.alive: return 0.5
	if Rules.has_prop(m.s.g(c), "cloud"): return 1.4
	return 0.06

func sky_bolt(p: Vector3, big := false) -> void:
	var top := p + Vector3(randf_range(-0.6, 0.6), 7.0, randf_range(-0.6, 0.6))
	FX.bolt(m.board, top, p, Color(0.75, 0.85, 1.0), 0.32, 0.45 if big else 0.3, 0.09 if big else 0.06)
	if big:
		FX.bolt(m.board, top + Vector3(0.3, -1, 0), p + Vector3(randf_range(-0.6, 0.6), 0.2, randf_range(-0.6, 0.6)), Color(0.7, 0.8, 1.0), 0.25, 0.3, 0.03)
	FX.flash_light(m.board, p + Vector3(0, 1.5, 0), Color(0.7, 0.8, 1.0), 18.0 if big else 9.0, 9.0, 0.45)
	FX.one_shot(m.board, FX.sparks(Color(0.75, 0.85, 1.0), 60, 5.0, 0.5, -6.0, 0.05), p + Vector3(0, 0.2, 0), 1.0)
	FX.shockwave(m.board, p, Color(0.7, 0.8, 1.0), 1.6, 0.35)
	Audio.sfx("thunder", 0.0 if big else -4.0)
	m.sfx.flash(Color(0.85, 0.9, 1.0), 0.2)
	m.rig.shake(1.0 if big else 0.6, 0.35)

func _mouths(v: UnitView, amt: float) -> void:
	for i in 5:
		var mo := v.part("Mouth_%d" % (i + 1))
		if mo:
			var tw := mo.create_tween()
			tw.tween_property(mo, "scale", Vector3.ONE * amt, 0.12).set_delay(i * 0.04)
			tw.tween_property(mo, "scale", Vector3.ONE, 0.5)

# ---------------------------------------------------------------- 大招与专属演出
## 吸火：砸灯 → 传送 → 燃烧化作火球环绕 → 收紧成蛹 → 薄膜包裹 → 震动 → 破蛹，火焰巨翼
func absorb(g: Array) -> void:
	var c: Dictionary = g[0]
	var v := view(c["uid"])
	var st: Dictionary = {}
	for e in g:
		if e["t"] == "absorb_start": st = e
	if st.is_empty():
		await generic(g); return
	var victim := view(st["victim"])
	var stacks: int = st["stacks"]
	var to := P(st["to"])
	m.hud.set_visible_hud(false)
	m.sfx.letterbox(true, 0.5)
	m.sfx.vignette(0.65, 0.6)
	Audio.duck = 1.0
	v.busy = true
	await m.rig.focus(v.global_position + Vector3(0, 0.8, 0), 5.0, 0.6, -24.0, 0.0, 34.0)
	# 1 高举灯笼，砸向地面
	v.pose("ArmR", Vector3(-2.6, 0, 0.3), 0.35, Tween.TRANS_BACK)
	v.pose("Body", Vector3(-0.2, 0, 0), 0.35)
	await wait(0.45)
	v.pose("ArmR", Vector3(0.6, 0, 0.1), 0.09, Tween.TRANS_EXPO)
	v.pose("Body", Vector3(0.35, 0, 0), 0.09, Tween.TRANS_EXPO)
	await wait(0.09)
	var smash := v.global_position + (to - v.global_position).normalized() * 0.35
	Audio.sfx("lantern_smash")
	FX.one_shot(m.board, FX.sparks(Color(1, 0.6, 0.2), 80, 4.5, 0.8, -7.0, 0.05), smash + Vector3(0, 0.1, 0), 1.5)
	FX.one_shot(m.board, FX.flames(30, Vector3(0.3, 0.05, 0.3), 2.0, 0.7), smash, 1.2)
	FX.shockwave(m.board, smash, Color(1, 0.5, 0.15), 2.0, 0.4)
	FX.flash_light(m.board, smash + Vector3(0, 0.5, 0), Color(1, 0.5, 0.2), 14.0, 6.0, 0.5)
	var lan := v.part("Lantern")
	if lan: lan.visible = false
	m.rig.shake(0.8, 0.3)
	await wait(0.4)
	# 2 化作火星，出现在燃烧的敌人身旁
	for e in g:
		if e["t"] in ["teleport", "heart"]: await one(e, {})
	await m.rig.focus((to + victim.global_position) * 0.5 + Vector3(0, 0.7, 0), 5.2, 0.5, -22.0, 20.0, 34.0)
	v.face_point(victim.global_position)
	# 3 燃烧化作红色小火球，环绕火01
	var orbit := Node3D.new()
	m.board.add_child(orbit)
	orbit.global_position = to + Vector3(0, 0.8, 0)
	var balls := []
	var nb := clampi(stacks * 2, 4, 12)
	for i in nb:
		var b := Node3D.new()
		b.add_child(FX.flames(8, Vector3(0.02, 0.02, 0.02), 0.25, 0.22))
		var core := MeshInstance3D.new()
		var sm := SphereMesh.new(); sm.radius = 0.05; sm.height = 0.1
		core.mesh = sm; core.material_override = FX.glow_mat(Color(1, 0.25, 0.08), 5.0)
		core.material_override = _solid_glow(Color(1, 0.3, 0.1), 6.0)
		b.add_child(core)
		m.board.add_child(b)
		b.global_position = victim.chest() + Vector3(randf_range(-0.2, 0.2), randf_range(-0.2, 0.3), randf_range(-0.2, 0.2))
		balls.append(b)
	victim.flash(Color(1, 0.3, 0.1), 0.6, 0.9)
	victim.hurt(victim.global_position - to)
	Audio.sfx("fire_burst", -4.0)
	for e in g:
		if e["t"] in ["status", "damage"] and e.get("uid") == victim.uid: await one(e, {})
	# 火球飞向火01 并开始环绕
	var orbit_r := 0.75
	var ang := 0.0
	var spin := {"a": 0.0, "r": orbit_r, "h": 0.0, "speed": 3.0}
	var place := func():
		for i in balls.size():
			var b = balls[i]
			if not is_instance_valid(b): continue
			var a: float = spin["a"] + TAU * i / balls.size()
			var y: float = sin(a * 2.0 + i) * 0.35 + spin["h"]
			b.global_position = orbit.global_position + Vector3(cos(a) * spin["r"], y, sin(a) * spin["r"])
	# 停转的开关放在 spin 字典里：lambda 按值抓局部变量，外面改一个 bool 它看不见（以前转圈一直不停，
	# 离开战斗场景后 get_tree() 变成空，导出版里 await 空值不让出，整个游戏卡死在这个循环里）
	spin["on"] = true
	var spin_loop := func():
		while spin["on"] and is_instance_valid(orbit) and orbit.is_inside_tree():
			var tree := orbit.get_tree()
			if not tree.paused:
				spin["a"] += m.get_process_delta_time() * spin["speed"]
				place.call()
			await tree.process_frame
	for i in balls.size():
		var b: Node3D = balls[i]
		var a: float = TAU * i / balls.size()
		var dest := orbit.global_position + Vector3(cos(a) * orbit_r, sin(a * 2.0 + i) * 0.35, sin(a) * orbit_r)
		FX.fly(b, b.global_position, dest, 0.45 + i * 0.03, 0.6)
	Audio.sfx("whoosh")
	await wait(0.6)
	spin_loop.call()
	# 4 收紧身体：抱紧、低头、披风收拢
	Audio.sfx("chrysalis_form")
	m.sfx.desat(0.55, 0.8)
	m.sfx.tint(Color(0.35, 0.0, 0.0, 0.18), 0.8)
	v.pose("ArmL", Vector3(-1.2, 0.0, 1.4), 0.6)
	v.pose("ArmR", Vector3(-1.2, 0.0, -1.4), 0.6)
	v.pose("Head", Vector3(0.6, 0, 0), 0.6)
	v.pose("Body", Vector3(0.25, 0, 0), 0.6)
	var cloak := v.part("Cloak")
	if cloak:
		var ct := cloak.create_tween()
		ct.tween_property(cloak, "scale", Vector3(0.55, 0.9, 1.0), 0.6)
	var mtw := v.model.create_tween()
	mtw.tween_property(v.model, "scale", Vector3(0.9, 0.82, 0.9), 0.6).set_trans(Tween.TRANS_SINE)
	await m.rig.focus(to + Vector3(0, 0.8, 0), 3.8, 1.2, -14.0, 35.0, 30.0)
	# 5 火球化作红色椭圆薄膜（蛹）
	var cocoon := MeshInstance3D.new()
	var cm := SphereMesh.new(); cm.radius = 0.5; cm.height = 1.6; cm.radial_segments = 32; cm.rings = 16
	cocoon.mesh = cm
	var mm := FX.smat("membrane", {"grow": 0.0, "crack": 0.0, "pulse": 0.0})
	cocoon.material_override = mm
	cocoon.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	m.board.add_child(cocoon)
	cocoon.global_position = to + Vector3(0, 0.8, 0)
	var cl := OmniLight3D.new(); cl.light_color = Color(1, 0.2, 0.08); cl.light_energy = 0.0; cl.omni_range = 4.0
	cocoon.add_child(cl)
	var grow := cocoon.create_tween().set_parallel(true)
	grow.tween_method(func(x): mm.set_shader_parameter("grow", x), 0.0, 1.05, 1.6).set_trans(Tween.TRANS_SINE)
	grow.tween_property(cl, "light_energy", 3.0, 1.6)
	var tw2: Tween = m.board.create_tween().set_parallel(true)
	tw2.tween_method(func(x): spin["r"] = x, orbit_r, 0.2, 1.5).set_trans(Tween.TRANS_SINE)
	tw2.tween_method(func(x): spin["speed"] = x, 3.0, 9.0, 1.5)
	for b in balls:
		var bt: Tween = b.create_tween()
		bt.tween_property(b, "scale", Vector3(0.2, 0.2, 0.2), 1.5)
	await wait(1.6)
	spin["on"] = false
	for b in balls: b.queue_free()
	orbit.queue_free()
	# 心跳：薄膜搏动
	for k in 2:
		Audio.sfx("heartbeat", 2.0)
		var pt := cocoon.create_tween()
		pt.tween_method(func(x): mm.set_shader_parameter("pulse", x), 1.0, 0.0, 0.45)
		cocoon.scale = Vector3(1.06, 1.03, 1.06)
		cocoon.create_tween().tween_property(cocoon, "scale", Vector3.ONE, 0.4)
		m.rig.shake(0.25, 0.2)
		await wait(0.55)
	# 6 画面震动，裂纹
	Audio.sfx("chrysalis_crack")
	var ck := cocoon.create_tween()
	ck.tween_method(func(x): mm.set_shader_parameter("crack", x), 0.0, 1.0, 0.7).set_trans(Tween.TRANS_EXPO).set_ease(Tween.EASE_IN)
	for k in 7:
		m.rig.shake(0.3 + k * 0.12, 0.12)
		await wait(0.1)
	# 卡点：屏息到下一拍再破蛹，画面、变奏乐句、唢呐层同时落在拍上
	var hold := Audio.time_to_beat()
	if hold < 0.2: hold += Audio.beat_len
	m.rig.shake(0.25, hold)
	await wait_real(hold)
	# 7 破蛹：黑白闪 + 慢动作 + 巨翼展开
	Audio.stinger("st_fire_transform", 0.0, 2.0)
	Audio.sfx("chrysalis_burst")
	Audio.sfx("wings_unfurl")
	Audio.sfx("flash_impact")
	Audio.hero_hold_layer("fire01", true)
	Audio.set_intensity(maxi(Audio.intensity, 3))
	var shards := FX.sparks(Color(1, 0.25, 0.1), 140, 6.5, 1.1, -5.0, 0.07)
	FX.one_shot(m.board, shards, cocoon.global_position, 2.0)
	FX.one_shot(m.board, FX.flames(30, Vector3(0.35, 0.4, 0.35), 2.0, 0.5), to, 1.0)
	FX.shockwave(m.board, to, Color(1, 0.4, 0.1), 3.5, 0.6, 0.2)
	FX.flash_light(m.board, to + Vector3(0, 1.2, 0), Color(1, 0.55, 0.2), 22.0, 8.0, 0.35)
	cocoon.queue_free()
	m.sfx.desat(0.0, 0.1)
	m.sfx.tint(Color(1, 1, 1, 0), 0.1)
	m.rig.shake(2.0, 0.7)
	Engine.time_scale = 0.3 * Settings.battle_scale()
	v.reset_pose()
	v.model.scale = Vector3(1.15, 1.2, 1.15)
	if cloak: cloak.scale = Vector3(1.3, 1.1, 1.0)
	v.pose("ArmL", Vector3(-0.3, 0, -1.3), 0.12, Tween.TRANS_EXPO)
	v.pose("ArmR", Vector3(-0.3, 0, 1.3), 0.12, Tween.TRANS_EXPO)
	v.pose("Head", Vector3(-0.45, 0, 0), 0.12, Tween.TRANS_EXPO)
	v.pose("Body", Vector3(-0.2, 0, 0), 0.12, Tween.TRANS_EXPO)
	if v.wings == null:
		v.wings = v.make_wings()
		v.model.add_child(v.wings)
		v.wings.position = Vector3(0, UnitView.HEIGHT["fire01"] * 0.62, -0.15)
	preload("res://night/metamorphosis.gd").play(m.sfx,v)
	var wt := v.create_tween()
	wt.tween_method(func(x): v.set_wings_open(x), 0.0, 1.0, 0.7).set_trans(Tween.TRANS_EXPO).set_ease(Tween.EASE_OUT)
	m.rig.focus(to + Vector3(0, 1.1, 0), 6.6, 0.8, -14.0, 35.0, 38.0)
	# 翅膀展开这一段，火01始终正对镜头，两翼横向铺满画面
	var turn := v.create_tween()
	turn.tween_method(func(_x):
		var cp: Vector3 = m.rig.cam.global_position - v.global_position
		v.model.rotation.y = atan2(cp.x, cp.z), 0.0, 1.0, 1.6)
	await wait_real(0.5)
	Engine.time_scale = 1.0 * Settings.battle_scale()
	# 火翼立刻扫过周围 8 格：草被点燃，敌人着火（D57）
	var wi := -1
	for i in g.size():
		if g[i]["t"] == "wings": wi = i; break
	if wi >= 0:
		for e in g.slice(wi): await one(e, {})
	var back := v.model.create_tween().set_parallel(true)
	back.tween_property(v.model, "scale", Vector3.ONE, 0.5).set_trans(Tween.TRANS_ELASTIC)
	if cloak: back.tween_property(cloak, "scale", Vector3.ONE, 0.5)
	# 8 护盾、狂怒
	for e in (g.slice(0, wi) if wi >= 0 else g):
		if e["t"] in ["status", "transform", "heart"] and e.get("uid", -1) != victim.uid: await one(e, {})
	var sh := 0
	for e in g:
		if e["t"] == "status" and e.get("uid") == v.uid: sh = e["shield"]
	m.hud.float_text(screen(v.top()), "+%d" % stacks, Color(1, 0.75, 0.3), 40, "shield")
	Audio.sfx("shield")
	await wait(1.2)
	v.relax(0.4)
	if lan: lan.visible = true
	m.sfx.letterbox(false, 0.5)
	m.sfx.vignette(0.38, 0.6)
	await m.rig.restore(0.8)
	m.hud.set_visible_hud(true)

func _solid_glow(c: Color, e: float) -> StandardMaterial3D:
	var mt := StandardMaterial3D.new()
	mt.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	mt.albedo_color = Color(c.r * e, c.g * e, c.b * e)
	return mt

## 重击：蓄力慢动作 → 命中瞬间卡点进鼓和唢呐 + 黑白打击帧
func heavy(g: Array) -> void:
	var c: Dictionary = g[0]
	var v := view(c["uid"])
	var tgt := P(c["cell"], 0.6)
	var mid := (v.global_position + tgt) * 0.5 + Vector3(0, 0.6, 0)
	m.sfx.letterbox(true, 0.25)
	await m.rig.focus(mid, 6.0, 0.35, -26.0, -20.0, 32.0)
	v.face_point(tgt)
	v.busy = true
	v.pose("ArmR", Vector3(-2.8, 0, 0.5), 0.35, Tween.TRANS_BACK)
	v.pose("Body", Vector3(-0.35, 0, 0), 0.35)
	Engine.time_scale = 0.45 * Settings.battle_scale()
	Audio.sfx("whoosh", 0.0, 0.0, 0.6)
	# 蓄力长度对齐节拍：落锤（再过 0.08 秒命中）正好在下一拍
	var hold := Audio.time_to_beat() - 0.08
	if hold < 0.3: hold += Audio.beat_len
	await wait_real(hold)
	Engine.time_scale = 1.0 * Settings.battle_scale()
	v.pose("ArmR", Vector3(0.9, 0, 0.2), 0.07, Tween.TRANS_EXPO)
	v.pose("Body", Vector3(0.45, 0, 0), 0.07, Tween.TRANS_EXPO)
	v.lunge(tgt, 0.55)
	await wait_real(0.08)
	# 命中
	Audio.stinger("st_heavy_hit", 0.0, 3.0)
	Audio.sfx("hit_heavy", 2.0)
	Audio.sfx("flash_impact")
	FX.one_shot(m.board, FX.sparks(Color(1, 0.95, 0.85), 80, 7.0, 0.5, -8.0, 0.06), tgt, 1.0)
	FX.shockwave(m.board, P(c["cell"]), Color(1, 0.9, 0.8), 2.2, 0.35, 0.25)
	FX.flash_light(m.board, tgt, Color(1, 0.9, 0.8), 14.0, 5.0, 0.3)
	m.rig.shake(1.8, 0.5)
	Engine.time_scale = 0.05 * Settings.battle_scale()
	await m.sfx.impact_frames(3, 0.04, m.rig.screen_uv(tgt))
	Engine.time_scale = 1.0 * Settings.battle_scale()
	for e in rest_events(g):
		await one(e, {"skill": "重击", "caster": v})
	await wait(0.35)
	v.relax()
	m.sfx.letterbox(false, 0.3)
	await m.rig.restore(0.45)

## 引雷 / 雷暴：天色压暗，闪电从天而降
func sky_lightning(g: Array) -> void:
	var c: Dictionary = g[0]
	var v := view(c["uid"])
	var ctx := {"skill": c["skill"], "caster": v}
	m.sfx.tint(Color(0.05, 0.08, 0.2, 0.35), 0.4)
	Audio.sfx("storm_loop", -6.0)
	await v.cast_pose(0.3)
	FX.one_shot(m.board, FX.sparks(Color(0.8, 0.9, 1.0), 40, 2.0, 0.6, 2.0, 0.04), v.top(), 1.0)
	var area_cells := []
	for e in g:
		if e["t"] == "area": area_cells = e["cells"]
	await wait(0.25)
	if c["skill"] == "引雷":
		sky_bolt(P(c["cell"]), true)
		m.sfx.impact_frames(1, 0.04, m.rig.screen_uv(P(c["cell"])))
	else:
		for cell in area_cells:
			sky_bolt(P(cell), cell == c["cell"])
			await wait(0.09)
	for e in rest_events(g):
		if e["t"] == "area": continue
		await one(e, ctx)
	m.sfx.tint(Color(0.05, 0.08, 0.2, 0.0), 0.6)
	v.relax()

## 冲浪：踏浪冲出，身后留下水洼
func surf(g: Array) -> void:
	var c: Dictionary = g[0]
	var v := view(c["uid"])
	var sv: Dictionary = {}
	var land: Dictionary = {}
	for e in g:
		if e["t"] == "surf": sv = e
		if e["t"] == "surf_land": land = e
	await v.cast_pose(0.15)
	Audio.sfx("water_wave", 2.0)
	var wave := FX.particles({"amount": 160, "life": 0.7, "box": Vector3(0.45, 0.1, 0.15), "dir": Vector3.UP, "spread": 30.0,
		"v0": 1.5, "v1": 3.0, "gravity": Vector3(0, -7, 0), "s0": 0.05, "s1": 0.12,
		"colors": [Color(1, 1, 1, 0.9), Color(1, 1, 1, 0)], "mat": FX.glow_mat(EL_COL["水"], 1.6)})
	v.add_child(wave)
	var pts := [v.global_position]
	for cell in sv.get("cells", []): pts.append(P(cell))
	if not land.is_empty(): pts.append(P(land["to"]))
	var handled := {}
	var others := rest_events(g).filter(func(e): return e["t"] not in ["surf", "surf_land"])
	for i in range(1, pts.size()):
		var tw := v.create_tween()
		tw.tween_property(v, "global_position", pts[i], 0.11)
		await tw.finished
		FX.one_shot(m.board, FX.splash(35), pts[i], 1.0)
		# 这一格的事件（伤害、水洼）
		var cell: Vector2i = m.board.world_cell(pts[i])
		for e in others:
			if handled.has(e): continue
			if e.get("cell", Vector2i(-9, -9)) == cell or (e["t"] in ["hit", "damage", "status"] and view(e.get("uid", -1)) and m.board.world_cell(view(e["uid"]).global_position) == cell):
				handled[e] = true
				await one(e, {"skill": "冲浪", "caster": v})
	wave.emitting = false
	m.get_tree().create_timer(1.0, false).timeout.connect(wave.queue_free)
	for e in others:
		if not handled.has(e): await one(e, {"skill": "冲浪", "caster": v})
	v.relax()

## 拍打：高高跃起，落地拍出一圈水浪
func slap(g: Array) -> void:
	var c: Dictionary = g[0]
	var v := view(c["uid"])
	v.busy = true
	v.pose("ArmL", Vector3(-2.7, 0, -0.3), 0.2)
	v.pose("ArmR", Vector3(-2.7, 0, 0.3), 0.2)
	for e in g:
		if e["t"] == "jump":
			Audio.sfx("whoosh")
			await v.hop(P(e["to"]), 0.5, 1.6)
	v.pose("ArmL", Vector3(0.4, 0, -0.6), 0.06, Tween.TRANS_EXPO)
	v.pose("ArmR", Vector3(0.4, 0, 0.6), 0.06, Tween.TRANS_EXPO)
	Audio.sfx("water_slap", 2.0)
	FX.shockwave(m.board, v.global_position, EL_COL["水"], 2.2, 0.4, 0.25)
	FX.one_shot(m.board, FX.splash(120), v.global_position + Vector3(0, 0.1, 0), 1.4)
	m.rig.shake(0.9, 0.3)
	for e in rest_events(g):
		if e["t"] == "jump": continue
		if e["t"] == "area": continue
		await one(e, {"skill": "拍打", "caster": v})
	v.relax()

## 众口同声：所有的嘴一起尖叫
func chorus(g: Array) -> void:
	var c: Dictionary = g[0]
	var v := view(c["uid"])
	m.sfx.letterbox(true, 0.3)
	await m.rig.focus(v.global_position + Vector3(0, 0.8, 0), 5.5, 0.4, -24.0, 0.0, 32.0)
	v.busy = true
	v.pose("Head", Vector3(-0.5, 0, 0), 0.3)
	_mouths(v, 2.2)
	Audio.stinger("st_poison", 0.0, 0.0)
	Audio.sfx("whisper", 3.0)
	Audio.sfx("poison_burst", -2.0, 0.0, 0.6)
	m.sfx.tint(Color(0.2, 0.5, 0.0, 0.2), 0.3)
	m.sfx.punch(0.02, 0.8, m.rig.screen_uv(v.chest()))
	for k in 3:
		FX.shockwave(m.board, v.global_position, EL_COL["毒"], 4.0 + k * 1.5, 0.7, 0.1)
		await wait(0.15)
	m.rig.shake(0.8, 0.5)
	await m.rig.restore(0.4)
	for e in rest_events(g):
		await one(e, {"skill": "众口同声", "caster": v})
	m.sfx.tint(Color(0.2, 0.5, 0.0, 0.0), 0.5)
	m.sfx.letterbox(false, 0.3)
	v.relax()

## 恐惧：敌人一震（40 §4：下一次轮到它时只逃不打）
func fear(g: Array) -> void:
	var c: Dictionary = g[0]
	var v := view(c["uid"])
	var target_v: UnitView = null
	for e in g:
		if e["t"] == "fear": target_v = view(e["uid"])
	await v.cast_pose(0.2)
	Audio.sfx("whisper", 0.0, 0.0, 0.7)
	m.sfx.desat(0.8, 0.15)
	if target_v:
		var eye := Sprite3D.new()
		eye.texture = Icons.tex("fear", 4.0)
		eye.modulate = Color(1, 0.3, 0.2)
		eye.pixel_size = 0.006
		eye.billboard = BaseMaterial3D.BILLBOARD_ENABLED
		eye.no_depth_test = true
		m.board.add_child(eye)
		eye.global_position = target_v.top() + Vector3(0, 0.3, 0)
		eye.scale = Vector3(0.2, 0.2, 0.2)
		var tw := eye.create_tween()
		tw.tween_property(eye, "scale", Vector3.ONE, 0.25).set_trans(Tween.TRANS_BACK)
		tw.tween_interval(0.5)
		tw.tween_property(eye, "modulate:a", 0.0, 0.3)
		tw.tween_callback(eye.queue_free)
		target_v.flash(Color(0.6, 0.0, 0.0), 0.5)
		await target_v.bump(-(v.global_position - target_v.global_position).normalized())
		target_v.face(Vector2i(int(round(-target_v.model.basis.z.x)), int(round(-target_v.model.basis.z.z))))
	m.sfx.desat(0.0, 0.4)
	m.refresh_intents()
	v.relax()

## 滚动者：蜷成球滚过去
func roll(g: Array) -> void:
	var c: Dictionary = g[0]
	var v := view(c["uid"])
	var rv: Dictionary = {}
	for e in g:
		if e["t"] == "roll": rv = e
	if rv.is_empty():
		await generic(g); return
	v.busy = true
	Audio.sfx("roll")
	var d: Vector2i = rv["dir"]
	v.face(d)
	var path: Array = rv["path"]
	for i in range(1, path.size()):
		var tw := v.create_tween().set_parallel(true)
		tw.tween_property(v, "global_position", P(path[i]), 0.09)
		tw.tween_property(v.model, "rotation:x", v.model.rotation.x + PI * 0.5, 0.09)
		await tw.finished
		FX.one_shot(m.board, FX.smoke(4, Vector3(0.2, 0.02, 0.2), Color(0.3, 0.28, 0.25, 0.5), 0.3, 0.5), P(path[i]), 2.0)
		m.board.rustle(path[i]); m.board.ripple(path[i])
	v.model.rotation.x = 0.0
	for e in rest_events(g):
		if e["t"] == "roll": continue
		await one(e, {"skill": "滚撞", "caster": v})
	v.busy = false

# ---------------------------------------------------------------- 击杀经验
const XP_COL := Color(1.0, 0.82, 0.32)
static var _xp_mat: StandardMaterial3D

## 击杀经验：一颗金色光点从倒下的敌人身上升起，拖着金粉划一道弧飞进拿经验的怪物，
## 落到身上一闪、溅一圈金粉，头顶弹出 "+2 经验"；这一场攒够了升级再弹一行 "升到 N 级！"
func xp_orb(from: Vector3, to: UnitView, amount: int, new_level := 0, delay := 0.0) -> void:
	if delay > 0.0: await wait(delay)
	if not is_instance_valid(to): return
	if _xp_mat == null:
		_xp_mat = StandardMaterial3D.new()
		_xp_mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		_xp_mat.albedo_color = Color(XP_COL.r * 1.7, XP_COL.g * 1.5, XP_COL.b * 1.1)
		_xp_mat.disable_receive_shadows = true
	var orb := Node3D.new()
	m.board.add_child(orb)
	var core := MeshInstance3D.new()
	var sm := SphereMesh.new(); sm.radius = 0.1; sm.height = 0.2; sm.radial_segments = 12; sm.rings = 6
	core.mesh = sm
	core.material_override = _xp_mat
	core.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	orb.add_child(core)
	var halo := FX.particles({"amount": 4, "life": 0.3, "sphere": 0.08, "colors": [Color(1, 1, 1, 1), Color(1, 1, 1, 0)],
		"s0": 0.4, "s1": 0.5, "local": true, "mat": FX.glow_mat(XP_COL, 1.3)})
	orb.add_child(halo)
	var trail := FX.particles({"amount": 60, "life": 0.5, "dir": Vector3.UP, "spread": 180.0, "v0": 0.05, "v1": 0.25,
		"s0": 0.04, "s1": 0.08, "colors": [Color(1, 1, 1, 1), Color(1, 1, 1, 0)], "mat": FX.glow_mat(XP_COL, 1.8)})
	orb.add_child(trail)
	Audio.sfx("coin", -10.0, 0.0, 1.5)
	var up := from + Vector3(randf_range(-0.15, 0.15), 0.7, randf_range(-0.15, 0.15))
	await FX.fly(orb, from, up, 0.32, 0.0).finished
	if not is_instance_valid(to) or not to.visible:
		orb.queue_free(); return
	var tgt := to.chest()
	await FX.fly(orb, up, tgt, 0.4 + 0.04 * up.distance_to(tgt), 0.6).finished
	# 落到身上：光球散掉，金粉留一会儿再删
	core.visible = false; halo.emitting = false; trail.emitting = false
	m.get_tree().create_timer(0.6, false).timeout.connect(orb.queue_free)
	if not is_instance_valid(to): return
	FX.one_shot(m.board, FX.sparks(XP_COL, 30, 2.0, 0.5, -2.5, 0.06), tgt, 1.0)
	to.flash(XP_COL, 0.3, 0.6)
	Audio.sfx("coin", -4.0, 0.0, 1.25)
	m.hud.float_text(screen(to.top()), "+%d 经验" % amount, XP_COL, 30, "star")
	if new_level > 0:
		await wait(0.4)
		if not is_instance_valid(to): return
		Audio.sfx("tip_chime", -2.0)
		FX.shockwave(m.board, to.global_position, XP_COL, 1.2, 0.4)
		m.hud.float_text(screen(to.top()) + Vector2(-10, -40), "升到 %d 级！" % new_level, Color(1.0, 0.92, 0.55), 34, "star")
