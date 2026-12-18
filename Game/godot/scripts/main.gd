extends Node3D
## 主控：场景、回合流程、输入、选点预览、敌人威胁范围（右键查看 / Ctrl 总览，策划案 40）、增援、胜负、音乐强度。

var level_i := 0
var hero_kinds: Array = ["fire01", "poison01", "water01"]
var s: GState
var L: Dictionary
var flow: Flow
var board: BoardView
var rig: CamRig
var hud: HUD
var sfx: ScreenFX
var show: Show
var views := {}
var env: Environment
var phase := "idle"          # select / player / busy / over
var sel_uid := -1
var sel_skill := {}
var targets: Array = []
var pend_marks: Array = []   # 众口：已经点了、还差最后一格的标记
var pend_src = null          # 两段选点（传话、牵云）：第一段选中的格子；null = 还在选第一段
var hover := Vector2i(-99, -99)
var reach := {}
var test_mode := ""
var over := false
var pause_menu
var tips: TipLayer             # 新手引导：第一场的引导员 + 提示卡（23 §3、§4）
var onboarded := false         # 这一场的开场提示已经弹过
static var next_room := {}
var formation_override := ""   # --formation=：换开局站位试玩（28）
var house_override := ""   # --house=：用另一栋房子的布景和家具打这张图（美术自测）
## 一局（14）里的这一场：由走廊上选的任务卡生成的关卡；空 = 直接试玩（Demo 三关、--map）
var exp_L := {}
var battle_log: Array = []      # 这一场的玩家操作（局内存档，RunSave）
var battle_info := {}           # 这一场怎么开的：{heroes, loadouts, seed, seed_i}
var battle_run := {}            # 开打那一刻的局状态（存档用；安稳度在战斗里实时扣，读档时回放重新扣）
var calm_charged := 0        # 这一场已经扣过安稳度的倒地次数
var be := false              # 安稳度在这一场里归零了
signal deploy_done             # 布阵阶段点了"开战"（28）
var deploy_zone: Array = []    # 布阵阶段能摆的格子
var inspect_uid := -1          # 右键查看的敌人（40 §2）：标出它能走到的格子和能打到的格子；-1 = 没有
var tactical := false          # 按住 Ctrl（40 §2）：战术视图——模型换成棋子、家具换成白块、标出全场敌人能打到的格子
var xp_demo := false          # 测试步骤 xpfx：不在一局里也弹击杀经验（截图用）
var xp_demo_n := 0
var battle_xp := {}            # 这一场到目前为止每只拿到的经验（击杀时弹 +经验、攒够了弹"升级"用；真正加经验在战后 Bonds.award_xp）

func _ready() -> void:
	Settings.enter_battle(true)      # 战斗速度（23 §2）；测试的 fast 步骤会再改
	_build_world()
	rig = CamRig.new(); add_child(rig)
	board = BoardView.new(); add_child(board)
	sfx = ScreenFX.new(); add_child(sfx)
	hud = HUD.new(); add_child(hud)
	var timeline = Show.new(self)
	if timeline is Node: add_child(timeline)
	show = timeline
	tips = TipLayer.install(self, Vector2(24, 132))
	HitchLog.install(self)
	pause_menu = preload("res://scripts/view/pause_menu.gd").new()
	pause_menu.run_mode = Meta.in_run()
	pause_menu.room1_cleared = Meta.in_run() and Meta.run["room1_cleared"]
	add_child(pause_menu)
	pause_menu.home_requested.connect(func(): Meta.abandon_run())
	pause_menu.shade.theme = hud.root.theme
	pause_menu.restart_requested.connect(func(): _change_room(level_i, phase != "select"))
	pause_menu.level_requested.connect(func(index: int): _change_room(index, false))
	pause_menu.cancel_handler = func() -> bool:
		if phase == "player" and not sel_skill.is_empty():
			_cancel_skill(); return true
		return false
	hud.skill_pressed.connect(_on_skill)
	hud.end_turn_pressed.connect(_end_turn)
	hud.hero_pressed.connect(func(uid): _select(uid); TipLayer.note("select"))
	hud.heroes_chosen.connect(func(k): hero_kinds = k; _start_level())
	hud.result_closed.connect(_on_result)
	var xrun := RunState.current
	if Meta.in_run() and xrun != null and xrun.expedition and not xrun.card.is_empty():
		# 一局里：走廊上选好的任务卡 → 这一场（默认带上一场的三只，第一场带队伍前 3 只）
		exp_L = Expedition.level_of(xrun.card, xrun)
		if not Meta.resume_battle.is_empty():
			var b: Dictionary = Meta.resume_battle
			Meta.resume_battle = {}
			Audio.play_battle(exp_L)
			_resume_battle(b)
			return
		# 暂时不能上场的（事件）不进默认阵容；可上场的不足 3 只就全部上场（14 §1.3）
		var field := RunEvents.fieldable(xrun)
		hero_kinds = (xrun.party if xrun.party.size() else xrun.team).filter(func(k): return field.has(k)).slice(0, 3)
		for k in field:
			if hero_kinds.size() >= mini(3, field.size()): break
			if not hero_kinds.has(k): hero_kinds.append(k)
		Audio.play_battle(exp_L)
		Audio.set_intensity(0)
		_begin_select()
		return
	if Meta.in_run() and next_room.is_empty():
		# 从安全屋出发：第一个房间，默认带队伍里的前 3 只上场
		level_i = 0
		hero_kinds = Meta.run["team"].slice(0, 3)
	Audio.start_music()
	Audio.set_intensity(0)
	var args := OS.get_cmdline_user_args()
	var run_seed := -1
	var start_relics := []
	for a in args:
		if a.begins_with("--test="): test_mode = a.substr(7)
		# 一局的种子和开局遗物（试玩 / 测试用）：--seed=123 --relics=r_ember,r_wick
		if a.begins_with("--seed="): run_seed = int(a.substr(7))
		if a.begins_with("--relics="): start_relics = Array(a.substr(9).split(",", false))
		# 换一套布景看看（美术自测）：--house=kitchen
		if a.begins_with("--house="): house_override = a.substr(8)
		# 换开局站位试玩（28）：--formation=ambush / scout / center / line
		if a.begins_with("--formation="): formation_override = a.substr(12)
		if a.begins_with("--map="):
			# 直接试玩某张地图（地图编辑工具的"试玩"）：不在关卡序列里就临时加到末尾
			var id := a.substr(6)
			level_i = -1
			for i in Levels.LIST.size():
				if Levels.LIST[i].get("id", "") == id: level_i = i
			if level_i < 0:
				Levels.LIST.append(Levels.load_map(id))
				level_i = Levels.LIST.size() - 1
	if house_override != "" and level_i >= 0 and level_i < Levels.LIST.size(): Levels.LIST[level_i]["scene"] = house_override
	if formation_override != "" and level_i >= 0 and level_i < Levels.LIST.size(): Levels.LIST[level_i]["formation"] = formation_override
	if RunState.current == null or (next_room.is_empty() and (start_relics.size() or run_seed >= 0)):
		RunState.start(run_seed if run_seed >= 0 else randi(), start_relics)
	if not next_room.is_empty():
		level_i = next_room.level
		hero_kinds = next_room.party
		var enter: bool = next_room.enter
		next_room = {}
		if enter: _start_level()
		else: _begin_select()
	elif test_mode != "":
		_run_test()
	else:
		_begin_select()

func _change_room(index: int, enter: bool) -> void:
	next_room = {"level": index, "party": hero_kinds.duplicate(), "enter": enter}
	Settings.enter_battle(false)
	Audio.hero_hold.clear()
	Audio.hero_until.clear()
	var tree := get_tree()
	tree.change_scene_to_file("res://scenes/main.tscn")
	tree.paused = false

# ---------------------------------------------------------------- 世界
func _build_world() -> void:
	var we := WorldEnvironment.new()
	env = Environment.new()
	env.background_mode = Environment.BG_COLOR
	env.background_color = Color(0.015, 0.013, 0.025)
	env.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	env.ambient_light_color = Color(0.3, 0.32, 0.5)
	env.ambient_light_energy = 0.4
	env.tonemap_mode = Environment.TONE_MAPPER_ACES
	env.tonemap_exposure = 0.9
	env.glow_enabled = true
	env.glow_intensity = 0.85
	env.glow_bloom = 0.06
	env.glow_hdr_threshold = 1.0
	env.glow_blend_mode = Environment.GLOW_BLEND_MODE_SCREEN
	for i in 7: env.set_glow_level(i, i in [1, 2, 3, 4])
	env.ssao_enabled = true
	env.ssao_radius = 1.0
	env.ssao_intensity = 1.8
	env.ssr_enabled = true
	env.ssr_max_steps = 48
	env.volumetric_fog_enabled = true
	env.volumetric_fog_density = 0.008
	env.volumetric_fog_albedo = Color(0.55, 0.6, 0.85)
	env.volumetric_fog_emission = Color(0.01, 0.01, 0.025)
	env.volumetric_fog_anisotropy = 0.5
	env.volumetric_fog_length = 40.0
	env.adjustment_enabled = true
	env.adjustment_contrast = 1.08
	env.adjustment_saturation = 0.95
	we.environment = env
	add_child(we)
	# 月光从窗外斜射进来
	var moon := DirectionalLight3D.new()
	moon.light_color = Color(0.62, 0.7, 1.0)
	moon.light_energy = 0.75
	moon.shadow_enabled = true
	moon.shadow_blur = 1.5
	moon.light_volumetric_fog_energy = 0.5
	moon.rotation_degrees = Vector3(-48, -35, 0)
	add_child(moon)
	# 角落里一盏小夜灯（暖光）
	var lamp := OmniLight3D.new()
	lamp.light_color = Color(1.0, 0.62, 0.3)
	lamp.light_energy = 1.4
	lamp.omni_range = 9.0
	lamp.shadow_enabled = true
	lamp.position = Vector3(-6, 2.2, 5)
	add_child(lamp)
	# 窗户的光柱
	var beam := SpotLight3D.new()
	beam.light_color = Color(0.6, 0.7, 1.0)
	beam.light_energy = 6.0
	beam.spot_range = 22.0
	beam.spot_angle = 16.0
	beam.light_volumetric_fog_energy = 0.8
	beam.shadow_enabled = true
	beam.position = Vector3(8, 9, -8)
	add_child(beam)
	beam.look_at(Vector3(0, 0, 0))

# ---------------------------------------------------------------- 关卡
func _level() -> Dictionary:
	return exp_L if not exp_L.is_empty() else Levels.LIST[level_i]

func _begin_select() -> void:
	phase = "select"
	over = false
	var LL: Dictionary = _level()
	Audio.play_battle(LL)
	Audio.set_intensity(0)
	var gt: String = HUD.GOAL_TEXT[LL["goal"]]
	if not exp_L.is_empty(): gt = Expedition.goal_text(exp_L["card"]["goal"])
	var delta := int(Relics.preview_params(RunState.current.relics).get("goal_rounds_delta", 0))
	if "%d" in gt: gt = gt % maxi(1, int(LL["rounds"]) + delta)
	hud.set_visible_hud(false)
	var pool: Array = Meta.run["team"] if Meta.in_run() else HUD.HERO_NAME.keys()
	if not exp_L.is_empty(): pool = RunEvents.fieldable(RunState.current)
	var los := {}
	for k in pool: los[k] = Meta.battle_loadout(k)
	# 请战、羁绊、等级（21）：挑人界面上显示
	var extras := {}
	if not exp_L.is_empty():
		var xrun := RunState.current
		extras = {"volunteer": exp_L.get("volunteer", {}), "bonds": xrun.bonds, "levels": xrun.level, "hero_mods": exp_L.get("hero_mods", {})}
	hud.show_select("%s · %s" % [LL["title"], LL["sub"]], HUD.GOAL_ICON[LL["goal"]], gt, hero_kinds.filter(func(k): return pool.has(k)), pool, los, extras)
	if not exp_L.is_empty():
		TipLayer.tip("pick3")
		if not extras.get("volunteer", {}).is_empty(): TipLayer.tip("volunteer")
		if RunState.current.bonds.size(): TipLayer.tip("bond")

## resumed：读档回到布阵阶段（这一场已经记过出场了）
func _start_level(resumed := false) -> void:
	L = _level()
	var run := RunState.current
	if exp_L.is_empty():
		s = Levels.build(level_i, hero_kinds, run.relics, run.battle_seed(level_i))
	else:
		run.party = hero_kinds.duplicate()
		var bseed := run.battle_seed(run.room_index * 16 + run.node_index)
		s = Levels.build_from(L, hero_kinds, run.room_index, run.relics, bseed)
		var los := {}
		for k in hero_kinds: los[k] = Meta.battle_loadout(k)
		battle_info = {"heroes": hero_kinds.duplicate(), "loadouts": los, "seed": bseed, "seed_i": run.room_index}
	calm_charged = 0
	be = false
	battle_xp = {}
	for u in s.alive_units("hero"): u.loadout = Meta.battle_loadout(u.kind)
	if not resumed: Meta.note_battle(hero_kinds)
	if not exp_L.is_empty():
		battle_log = []
		battle_run = run.to_dict()
		_save_battle()
	flow = Flow.new(s, L)
	# 开打前能布阵（28）：遗物的开战触发器（有的看我方站在哪）等摆好以后再结算
	var deploy_on := _deploy_wanted()
	# 遗物的开战触发器：在搭棋盘之前结算，地形和状态直接画出来；遗物图标等开场以后再闪
	var open_ev: Array = [] if deploy_on else flow.battle_start()
	over = false
	hud.set_visible_hud(false)
	hud.title_card(L.get("motto", ""), L.get("motto_sub", ""))
	board.setup(s)
	_mark_zones()
	refresh_hazards()
	for v in views.values(): v.queue_free()
	views.clear()
	for u in s.units: _spawn_view(u)
	_warm_fx()
	rig.frame_board(s.w, s.h)
	hud.set_level("%s" % L["title"], L["goal"], flow.rounds())
	_hud_relics()
	_update_goal()
	_hud_heart(s.heart)
	phase = "busy"
	Audio.play_battle(L)
	Audio.set_intensity(L["music_base"])
	# 开场镜头：低角度扫过棋盘再升起（先摆好机位，藏在黑幕后面）
	sfx.letterbox(true, 0.01)
	rig.yaw = rig.home["yaw"] - 50.0; rig.pitch = -14.0; rig.dist = rig.home["dist"] * 0.6
	rig.cine = true
	await hud.card_revealing
	hud.set_visible_hud(true)
	Audio.stinger("st_level_start", 1.0)
	hud.show_banner(L["title"], HUD.GOAL_ICON[L["goal"]], Color(0.92, 0.85, 1.0), L["sub"], 1.6)
	await rig.restore(2.2)
	sfx.letterbox(false, 0.6)
	if Deploy.formation(L) == "ambush":
		hud.show_banner("遭到突袭", "fear", Color(1.0, 0.5, 0.42), "怪物们被打散在房间各处", 1.8)
		TipLayer.tip("ambush")
		await get_tree().create_timer(1.2, false).timeout
	if deploy_on:
		await _deploy_phase()
		open_ev = _open_after_deploy()
	for e in open_ev:
		if e["t"] == "relic": hud.flash_relic(e["id"])
	_schedule_spawns()
	await _player_turn()

## 击杀经验（14 §5.5、D89）：death 事件带着 xp_by（亲手击杀的怪物）或 xp_env（环境击杀），
## 按 Bonds.kill_xp 算这一下谁拿多少，经验光点从倒下的敌人身上飞过去，落到身上弹 "+N 经验"
func kill_xp_fx(e: Dictionary, from: Vector3) -> void:
	var run := RunState.current
	if (exp_L.is_empty() and not xp_demo) or s == null or run == null: return
	var gains := Bonds.kill_xp(hero_kinds, run.bonds, e)
	if xp_demo and gains.size():
		# 截图：击杀后几个时刻各截一张（光点升起、飞行、落到身上弹字）
		xp_demo_n += 1
		var dir := ProjectSettings.globalize_path("res://").path_join("../_shots")
		for t in [0.25, 0.4, 0.55, 0.7, 0.85, 1.0, 1.4]:
			var nm := "xp_k%d_%.2f" % [xp_demo_n, t]
			get_tree().create_timer(t, false).timeout.connect(func(): _shot(dir, nm))
	var i := 0
	for k in gains:
		if not xp_demo and not run.team.has(k): continue
		var base := int(run.xp.get(k, 0))
		var lv0 := Bonds.level_for(base + int(battle_xp.get(k, 0)))
		battle_xp[k] = int(battle_xp.get(k, 0)) + int(gains[k])
		var lv1 := Bonds.level_for(base + int(battle_xp[k]))
		var h = _hero(k)
		if h == null or not views.has(h.uid): continue
		show.xp_orb(from, views[h.uid], int(gains[k]), lv1 if lv1 > lv0 else 0, i * 0.12)
		i += 1

## 读档回来：按这一场已有的击杀把 battle_xp 补上
func _recount_battle_xp() -> void:
	battle_xp = {}
	var run := RunState.current
	if exp_L.is_empty() or s == null or run == null: return
	var deaths := []
	for k in s.kills_by:
		for n in int(s.kills_by[k]): deaths.append({"xp_by": k})
	for n in int(s.stats.get("env_kills", 0)): deaths.append({"xp_env": true})
	for d in deaths:
		var g := Bonds.kill_xp(hero_kinds, run.bonds, d)
		for k in g: battle_xp[k] = int(battle_xp.get(k, 0)) + int(g[k])

## 特效着色器预热（修出招 / 击杀偶尔卡一下）：开场黑幕后面把常用特效、状态外壳、死亡溶解各放一次，
## 第一次编译放在黑幕后面；FX.keep_alive 让编过的着色器整局都留着，之后再放同一种特效不再现编
func _warm_fx() -> void:
	FX.keep_alive(get_tree())
	if s == null: return
	# 放在棋盘中间的地板下面：在镜头视野里（会真的画、真的编译），但被地板挡住看不见（读档没有黑幕也不露馅）
	var at := board.cell_pos(Vector2i(s.w / 2, s.h / 2), -3.0)
	await FX.warm(board, at)
	if not is_inside_tree(): return
	await board.warm_grounds(at)
	if not is_inside_tree() or s == null: return
	var foes := s.units.filter(func(o): return o.side == "enemy")
	if foes.is_empty(): return
	for k in 2:
		var u = foes[0].clone()
		u.uid = -100 - k
		u.burn = 1; u.poison = 1; u.wet = true; u.shield = 1; u.frozen = 1; u.bubbled = k == 1; u.rooted = 1
		var v := UnitView.new()
		board.add_child(v)
		v.position = at
		v.setup(u, rig.cam)
		v.status_root.visible = false
		v.refresh_fx()
		get_tree().create_timer(0.25, false).timeout.connect(v.die)
		get_tree().create_timer(1.6, false).timeout.connect(v.queue_free)

func _hud_relics() -> void:
	var run := RunState.current
	if exp_L.is_empty(): hud.set_relics(run.relics, run.gold)
	else: hud.set_relics(run.relics, run.gold, run.calm, run.calm_max())

func _spawn_view(u) -> UnitView:
	var v := UnitView.new()
	board.add_child(v)
	v.position = board.cell_pos(u.pos)
	v.setup(u, rig.cam)
	views[u.uid] = v
	if tactical: v.set_token(true)
	return v

func _update_goal() -> void:
	match L["goal"]:
		"sweep":
			var left := s.alive_units("enemy").size() + s.pending_spawns.size()
			for r in L["waves"]:
				if r > s.turn_no or (r == s.turn_no and s.pending_spawns.is_empty() and phase != "player"): pass
			var future := 0
			for r in L["waves"]:
				if r > s.turn_no: future += L["waves"][r].size()
			hud.set_goal("×%d" % (left + future), Color(1, 0.6, 0.5))
			hud.set_round(maxi(1, s.turn_no))
		"survive":
			hud.set_goal("%d/%d" % [maxi(1, s.turn_no), flow.rounds()], Color(0.9, 0.85, 1.0))
			hud.set_round(maxi(1, s.turn_no), flow.rounds())
		"guard":
			var g := s.alive_units("target").filter(func(o): return Rules.obj_role(o) == "guard")
			hud.set_goal("%d" % (g[0].hp if g.size() else 0), Color(0.7, 0.9, 1.0))
			hud.set_round(maxi(1, s.turn_no), flow.rounds())
		"terraform":
			hud.set_goal("×%d" % flow.terraform_count(), Color(0.6, 1.0, 0.6))
			hud.set_round(maxi(1, s.turn_no), flow.rounds())
		"boss":
			var bs := s.units.filter(func(u): return u.boss and u.alive)
			hud.set_goal("%d" % (bs[0].hp if bs.size() else 0), Color(1.0, 0.7, 0.45))
			hud.set_round(maxi(1, s.turn_no))
		"destroy":
			hud.set_goal("%d/%d" % [flow.destroyed(), int(L.get("need", 1))], Color(0.95, 0.9, 0.8))
			hud.set_round(maxi(1, s.turn_no), flow.rounds())
		"assassinate":
			var left := flow.flee_left()
			hud.set_goal("离出口 %d" % left if left >= 0 else "✓", Color(1.0, 0.75, 0.35))
			hud.set_round(maxi(1, s.turn_no), flow.rounds())

# ---------------------------------------------------------------- 我方回合
func _player_turn() -> void:
	var r := Rules.new(s)
	var ev := r.start_player_turn()
	_update_goal()
	_music()
	Audio.stinger("st_player_turn", 1.0, -4.0)
	hud.show_banner("我方回合", "moon", Color(0.75, 0.85, 1.0), "", 0.9)
	await show.perform(ev)
	_sync_all()
	if await _check_end(): return
	phase = "player"
	var first := s.alive_units("hero")
	sel_uid = -1
	if first.size(): _select(first[0].uid)
	refresh_intents()
	_refresh_hud()
	_onboard_turn()
	if test_mode != "": return

## 新手引导（23 §3、§4）：第一场的引导员；第一次见到敌人意图、附加目标、精英、Boss 的提示卡
func _onboard_turn() -> void:
	if not TipLayer.enabled() or s == null: return
	if not onboarded:
		onboarded = true
		var run := RunState.current
		var first_battle: bool = run != null and run.expedition and run.first_run and run.room_index == 0 and run.node_index == 0
		if (first_battle or "coach" in test_mode.split(",")) and not Meta.profile.coach_done:
			tips.start_coach()
		if not exp_L.is_empty():
			var card: Dictionary = exp_L.get("card", {})
			if card.get("boss", false): TipLayer.tip("boss")
			if s.units.any(func(u): return u.alive and u.side == "enemy" and u.elite and not u.boss): TipLayer.tip("elite")
			if card.get("bonus", []).size(): TipLayer.tip("bonus")
	if s.alive_units("enemy").size(): TipLayer.tip("intent")     # 「敌人不预告：右键看它能走到哪、打到哪」
	_onboard_state()

## 场面上第一次出现潮湿、火
func _onboard_state() -> void:
	if not TipLayer.enabled() or s == null: return
	if s.units.any(func(u): return u.alive and u.wet): TipLayer.tip("wet_shock")
	if s.ground.values().any(func(g): return str(g) == "火焰"): TipLayer.tip("fire")

func _select(uid: int) -> void:
	if phase == "deploy":
		_deploy_pick(uid); return
	if phase != "player": return
	var u := s.unit(uid)
	if u == null or not u.alive or u.side != "hero": return
	if sel_uid != uid: Audio.sfx("ui_click", -6.0)
	sel_uid = uid
	sel_skill = {}
	pend_marks = []
	pend_src = null
	_show_move()
	_refresh_hud()

func _show_move() -> void:
	board.clear_marks("move"); board.clear_marks("target"); board.clear_marks("preview"); board.clear_marks("sel")
	reach = {}
	var u := s.unit(sel_uid)
	if u == null: return
	board.mark("sel", [u.pos], UnitView.ELEM_COL[u.kind], 1, 1.6, 1.0, 0.03)
	if not u.moved:
		reach = Rules.new(s).reachable(u)
		board.mark("move", reach.keys(), Color(0.35, 0.6, 1.0), 0, 0.7)

## 战斗里显示和使用的技能：带上遗物、强化和升级改过的数值（Rules.mod_skill）
func _skills_of(u) -> Array:
	var r := Rules.new(s)
	return Bot.skills_of(u).map(func(x): return r.mod_skill(x))

## 技能栏右边的被动小格（只看不点，悬停看说明）：配装里带的被动；没配装时按默认生效的被动
func _passive_chips(u) -> Array:
	var out := []
	var rule: Dictionary = Rules.UDB.get(u.kind, {}).get("skills", {})
	var col: Color = UnitView.ELEM_COL[u.kind]
	for sk in Data.skills_of(u.kind):
		if sk.get("kind") != "被动": continue
		var sid: String = sk["id"]
		if u.loadout.is_empty():
			if rule.get(sid, {}).get("opt_in", false): continue
		elif not u.loadout.has(sid): continue
		var on := true
		var badge := ""
		if str(sk["name"]).contains("仅狂怒"): on = u.rage > 0
		if "silence" in rule.get(sid, {}).get("passives", []) and u.poison > 0:
			badge = "移动+%d" % u.poison
		var tipt := "[b]%s[/b]   [color=#c9b8ff]被动 · 常驻[/color]\n[color=#aaaab8]%s[/color]" % [sk["name"], sk.get("effect", "")]
		if not on: tipt += "\n[color=#8c94a5]现在没生效[/color]"
		elif badge != "": tipt += "\n[color=#ffd27a]现在：%s[/color]" % badge
		var ic := UIKit.skill_icon(sk)
		out.append({"name": sk["name"], "icon": ic if ic != "self" else "area", "col": col, "on": on, "badge": badge, "tip": tipt})
	return out

func _refresh_hud() -> void:
	if s == null: return
	hud.set_roster(s.units.filter(func(x): return x.side == "hero"), sel_uid)
	_hud_heart(s.heart, int(sel_skill.get("costAmount", 0)) if sel_skill.get("cost") == "心力" else 0)
	var u := s.unit(sel_uid)
	var list := []
	if u and u.alive:
		var r := Rules.new(s)
		var col: Color = UnitView.ELEM_COL[u.kind]
		for sk in _skills_of(u):
			var cost := int(sk.get("costAmount", 0)) if sk.get("cost") == "心力" else 0
			var dmg := "+".join(Data.hits_of(sk).map(func(x): return str(x)))
			var badge := SkillUps.badge(sk)
			var tipt := "[b]%s%s[/b]   [color=#ff8899]%s[/color]\n[color=#aaaab8]%s[/color]" % [sk["name"], badge, "◆".repeat(cost), sk.get("effect", "")]
			var lvt := SkillUps.describe(u.kind, sk)
			if lvt != "": tipt += "\n[color=#ffd27a]%s[/color]" % lvt
			list.append({"name": sk["name"] + badge, "icon": UIKit.skill_icon(sk) if UIKit.skill_icon(sk) != "self" else "area", "col": col, "cost": cost,
				"usable": phase == "player" and not u.acted and r.skill_usable(u, sk), "active": sel_skill.get("id") == sk.get("id"),
				"basic": sk.get("kind") == "普攻", "tip": tipt})
	hud.set_skills(list, _passive_chips(u) if u and u.alive else [])
	var all_done := s.alive_units("hero").all(func(h): return h.acted)
	hud.end_ready(all_done)
	_update_goal()

func _on_skill(i: int) -> void:
	if phase != "player": return
	var u := s.unit(sel_uid)
	if u == null or u.acted: return
	var list := _skills_of(u)
	if i >= list.size(): return
	var sk: Dictionary = list[i]
	if not Rules.new(s).skill_usable(u, sk):
		Audio.sfx("ui_deny"); return
	if sel_skill.get("id") == sk.get("id"):
		_cancel_skill(); return
	Audio.sfx("ui_click")
	sel_skill = sk
	pend_marks = []
	pend_src = null
	targets = Rules.new(s).targets(u, sk)
	board.clear_marks("move"); board.clear_marks("preview")
	_mark_targets()
	# 自身 / 全场技能：直接预览
	var mode: String = sk.get("target", {}).get("mode", "格子")
	if targets.size() == 1 and (mode in ["自身", "全场"]) and not Rules.fx_of(sk).get("confirm", false):
		_preview(targets[0])
	_refresh_hud()

## 可点的格子：两段选点的技能先只标第一段（来源），选好来源后再标第二段
func _two_stage() -> bool:
	return targets.size() > 0 and targets[0].has("src")

func _mark_targets() -> void:
	board.clear_marks("target")
	var cells := {}
	if _two_stage() and pend_src == null:
		for t in targets: cells[t["src"]] = true
		board.mark("target", cells.keys(), Color(0.6, 1.0, 0.3), 1, 1.0, 0.5)
		return
	for t in targets:
		if pend_src == null or t.get("src") == pend_src: cells[t["cell"]] = true
	board.mark("target", cells.keys(), Color(1.0, 0.65, 0.25), 1, 1.0, 0.5)
	if pend_src != null: board.mark("target", [pend_src], Color(0.6, 1.0, 0.3), 0, 1.5, 1.0)

## 技能额外参数：目标条目里除了 cell / dir 的字段都带上（吸火 victim；传话、牵云 src / dist）
func _extra_of(t: Dictionary) -> Dictionary:
	var extra := {}
	if Rules.fx_of(sel_skill).has("multi"): extra["cells"] = pend_marks + [t["cell"]]
	for k in t:
		if k != "cell" and k != "dir": extra[k] = t[k]
	return extra

func _cancel_skill() -> void:
	sel_skill = {}
	pend_marks = []
	pend_src = null
	board.clear_marks("target"); board.clear_marks("preview")
	_show_move()
	_refresh_hud()

func _target_for(c: Vector2i):
	if _two_stage() and pend_src == null: return null
	for t in targets:
		if t["cell"] == c and (pend_src == null or t.get("src") == pend_src): return t
	return null

# ---------------------------------------------------------------- 预览（不能撤销，所以结果要完整）
func _preview(t) -> void:
	board.clear_marks("preview")
	if t == null: return
	var u := s.unit(sel_uid)
	var sim := s.clone()
	var su := sim.unit(u.uid)
	var r := Rules.new(sim)
	var ev := r.cast(su, sel_skill, t["cell"], t["dir"], _extra_of(t))
	var cells := {}
	var el := ""
	for e in ev:
		match e["t"]:
			"area":
				for c in e["cells"]: cells[c] = true
				el = e["el"]
			"zap":
				for c in e["cells"]: cells[c] = true
				el = "电"
			"explode": cells[e["cell"]] = true
	var col: Color = Show.EL_COL.get(el, Color(1, 0.9, 0.8))
	board.mark("preview", cells.keys(), col, 0, 1.3, 1.0, 0.035)
	# 每个单位的最终结果
	for orig in s.units:
		if not orig.alive: continue
		var after := sim.unit(orig.uid)
		var lost: int = (orig.hp - after.hp)
		var p := board.cell_pos(orig.pos, UnitView.HEIGHT.get(orig.kind, 1.0) + 0.75)
		var items := []
		if not after.alive: items.append(["skull", Color(1, 0.3, 0.3), ""])
		elif lost > 0: items.append(["hp", Color(1, 0.3, 0.3), "-%d" % lost])
		elif lost < 0: items.append(["hp", Color(0.4, 1, 0.5), "+%d" % -lost])
		if after.shield != orig.shield: items.append(["shield", Color(1, 0.7, 0.25), "%+d" % (after.shield - orig.shield)])
		if after.burn != orig.burn: items.append(["burn", Color(1, 0.5, 0.15), "%+d" % (after.burn - orig.burn)])
		if after.poison != orig.poison: items.append(["poison", Color(0.6, 1, 0.2), "→%d" % after.poison])
		if after.wet != orig.wet: items.append(["wet", Color(0.4, 0.75, 1) if after.wet else Color(0.5, 0.5, 0.5), ""])
		if after.rage > orig.rage: items.append(["rage", Color(1, 0.4, 0.1), ""])
		if after.frozen > 0 and orig.frozen == 0: items.append(["bubble" if after.bubbled else "ice", Color(0.6, 0.85, 1.0), ""])
		elif after.chill > 0 and orig.chill == 0: items.append(["slide", Color(0.7, 0.9, 1.0), ""])
		if after.rooted > 0 and orig.rooted == 0: items.append(["wax", Color(1.0, 0.88, 0.62), ""])
		if items.size() > 0: _float_icons("preview", p, items)
		if after.alive and after.pos != orig.pos:
			_arrow("preview", orig.pos, after.pos, Color(1, 1, 1))
			if orig.uid != u.uid: TipLayer.tip("push")
	for e in ev:
		if e["t"] == "ground" and str(e.get("to", "")) != "": TipLayer.tip("reaction")
		if e["t"] == "ground":
			var gi := {"低草": "grass", "高草": "grass", "火焰": "fire", "水洼": "puddle", "毒池": "pool", "雾": "fog", "毒雾": "fog", "乌云": "cloud", "荆棘": "thorns", "": "self"}
			var gc := {"火焰": Color(1, 0.5, 0.15), "水洼": Color(0.4, 0.7, 1), "毒池": Color(0.6, 0.9, 0.2), "雾": Color(0.85, 0.85, 0.9), "毒雾": Color(0.6, 0.9, 0.3), "乌云": Color(0.6, 0.65, 0.85), "荆棘": Color(0.8, 0.3, 0.4), "高草": Color(0.4, 0.7, 0.2), "": Color(0.6, 0.6, 0.6)}
			var tui: Dictionary = Rules.terrain(e["to"]).get("ui", {})
			var tc = tui.get("col", [1, 1, 1])
			_float_icons("preview", board.cell_pos(e["cell"], 0.35), [[gi.get(e["to"], tui.get("icon", "self")), gc.get(e["to"], Color(tc[0], tc[1], tc[2])), ""]], 0.0032)
		if e["t"] == "fall":
			_float_icons("preview", board.cell_pos(e["cell"], 0.6), [["pit", Color(1, 0.4, 0.4), ""]], 0.0035)
		if e["t"] == "bump":
			var c: Vector2i = sim.unit(e["uid"]).pos if sim.unit(e["uid"]) else e["cell"]
			_float_icons("preview", board.cell_pos(e["cell"], 0.5) + Vector3(e["dir"].x, 0, e["dir"].y) * 0.4, [["area", Color(1, 0.9, 0.6), ""]], 0.0025)
	var gain := sim.heart - s.heart + (int(sel_skill.get("costAmount", 0)) if sel_skill.get("cost") == "心力" else 0)
	_hud_heart(s.heart, int(sel_skill.get("costAmount", 0)) if sel_skill.get("cost") == "心力" else 0)
	if gain > 0:
		_float_icons("preview", board.cell_pos(t["cell"], 1.6), [["heart", Color(1, 0.45, 0.55), "+%d" % gain]])

func _float_icons(layer: String, p: Vector3, items: Array, px := 0.0042) -> void:
	var root := Node3D.new()
	board.add_label(layer, root)
	root.position = p
	var w := 0.0
	for it in items:
		w += 0.28 + (0.12 * str(it[2]).length())
	var x := -w * 0.5
	for it in items:
		var sp := Sprite3D.new()
		sp.texture = Icons.tex(it[0])
		sp.modulate = it[1]
		sp.pixel_size = px
		sp.billboard = BaseMaterial3D.BILLBOARD_ENABLED
		sp.no_depth_test = true
		sp.render_priority = 30
		sp.position = Vector3(x + 0.12, 0, 0)
		root.add_child(sp)
		x += 0.28
		if str(it[2]) != "":
			var l := Label3D.new()
			l.text = it[2]
			l.font_size = 52; l.outline_size = 16
			l.modulate = it[1]; l.outline_modulate = Color(0, 0, 0, 0.95)
			l.pixel_size = 0.0042
			l.billboard = BaseMaterial3D.BILLBOARD_ENABLED
			l.no_depth_test = true
			l.render_priority = 31; l.outline_render_priority = 30
			l.position = Vector3(x + 0.06 * str(it[2]).length(), 0, 0)
			root.add_child(l)
			x += 0.12 * str(it[2]).length()
	# 让一组图标跟着镜头旋转排成一行
	var follow := func():
		pass
	root.set_meta("billboard_row", true)

func _arrow(layer: String, a: Vector2i, b: Vector2i, col: Color) -> void:
	var pa := board.cell_pos(a, 0.08)
	var pb := board.cell_pos(b, 0.08)
	var n := maxi(3, int(pa.distance_to(pb) / 0.18))
	var root := Node3D.new()
	board.add_label(layer, root)
	for i in n + 1:
		var k := float(i) / n
		var mi := MeshInstance3D.new()
		var sm := SphereMesh.new(); sm.radius = 0.035 + 0.03 * k; sm.height = sm.radius * 2
		mi.mesh = sm
		mi.material_override = FX.glow_mat(col, 2.0)
		(mi.material_override as StandardMaterial3D).billboard_mode = BaseMaterial3D.BILLBOARD_DISABLED
		mi.position = pa.lerp(pb, k) + Vector3(0, sin(k * PI) * 0.25, 0)
		root.add_child(mi)
	var tip := Sprite3D.new()
	tip.texture = Icons.tex("arrow")
	tip.modulate = col
	tip.pixel_size = 0.004
	tip.axis = Vector3.AXIS_Y
	tip.no_depth_test = true
	tip.position = pb + Vector3(0, 0.02, 0)
	var d := Vector2(b - a)
	tip.rotation.y = atan2(-d.x, -d.y)
	root.add_child(tip)

# ---------------------------------------------------------------- 输入
func _unhandled_input(e: InputEvent) -> void:
	if s != null and e is InputEventKey and e.keycode == KEY_CTRL and not e.echo:
		_set_tactical(e.pressed)      # 按住 Ctrl：战术视图（布阵、敌方回合里也能看）
	if s != null and phase in ["player", "deploy", "busy"] and e is InputEventMouseButton and e.pressed and e.button_index == MOUSE_BUTTON_RIGHT and sel_skill.is_empty():
		var c := _mouse_cell(e.position)
		var o = s.unit_at(c) if s.in_bounds(c) else null
		if o != null and o.side == "enemy" or inspect_uid != -1:
			_inspect(o.uid if o != null and o.side == "enemy" and o.uid != inspect_uid else -1)
			get_viewport().set_input_as_handled()
			return
	if phase == "deploy":
		_deploy_input(e); return
	if phase != "player": return
	if e is InputEventMouseMotion:
		var c := _mouse_cell(e.position)
		if c != hover:
			hover = c
			_on_hover(c)
	elif e is InputEventMouseButton and e.pressed:
		if e.button_index == MOUSE_BUTTON_LEFT: _click(_mouse_cell(e.position))
		elif e.button_index == MOUSE_BUTTON_RIGHT:
			if not sel_skill.is_empty(): _cancel_skill()
	elif e is InputEventKey and e.pressed and not e.echo:
		match e.keycode:
			KEY_SPACE, KEY_ENTER: _end_turn()
			KEY_TAB: _cycle_hero(); TipLayer.note("select")
			_:
				if e.keycode >= KEY_1 and e.keycode <= KEY_9: _on_skill(e.keycode - KEY_1)

func _mouse_cell(sp: Vector2) -> Vector2i:
	var o := rig.cam.project_ray_origin(sp)
	var d := rig.cam.project_ray_normal(sp)
	if abs(d.y) < 0.0001: return Vector2i(-99, -99)
	var t := -o.y / d.y
	var p := o + d * t
	var c := board.world_cell(p)
	return c if s and s.in_bounds(c) else Vector2i(-99, -99)

func _cycle_hero() -> void:
	var hs := s.alive_units("hero")
	if hs.is_empty(): return
	var i := 0
	for k in hs.size():
		if hs[k].uid == sel_uid: i = (k + 1) % hs.size()
	_select(hs[i].uid)

func _on_hover(c: Vector2i) -> void:
	board.clear_marks("hover")
	if not s.in_bounds(c):
		hud.show_info(null, "")
		return
	board.mark("hover", [c], Color(1, 1, 1), 1, 0.6, 0.0, 0.04)
	var u := s.unit_at(c)
	hud.show_info(u, s.g(c), "", int(s.gtime.get(c, 0)) if s.ground.has(c) else 0, _unit_extra(u))
	board.clear_marks("terrain")
	if not sel_skill.is_empty():
		_preview(_target_for(c))
	else:
		board.clear_marks("preview")
		_terrain_reach(c)
		if u and u.side == "hero": _highlight_attackers(u)
		elif sel_uid != -1 and reach.has(c) and s.unit(sel_uid) and not s.unit(sel_uid).moved:
			_path_preview(reach[c])

func _path_preview(path: Array) -> void:
	var u := s.unit(sel_uid)
	var prev: Vector2i = u.pos
	for c in path:
		_arrow("preview", prev, c, Color(0.5, 0.75, 1.0))
		prev = c

func _click(c: Vector2i) -> void:
	if not s.in_bounds(c): return
	if not sel_skill.is_empty():
		if _two_stage() and (pend_src == null or (pend_src != c and _target_for(c) == null)) and targets.any(func(x): return x["src"] == c):
			# 两段选点：先选来源（再点别的来源可以换）
			pend_src = c
			board.clear_marks("preview")
			_mark_targets()
			Audio.sfx("ui_click")
			return
		var t = _target_for(c)
		if t == null:
			var u0 := s.unit_at(c)
			if u0 and u0.side == "hero": _select(u0.uid)
			else: Audio.sfx("ui_deny", -6.0)
			return
		var multi: String = str(Rules.fx_of(sel_skill).get("multi", ""))
		if multi != "" and pend_marks.size() < int(s.params[multi]) - 1 and not pend_marks.has(c):
			pend_marks.append(c)
			board.mark("target", [c], Color(0.6, 1.0, 0.3), 0, 1.5, 1.0)
			Audio.sfx("ui_click")
			return
		await _do_skill(t)
		return
	var u := s.unit_at(c)
	if u and u.side == "hero":
		if u.uid != sel_uid: TipLayer.note("select")
		_select(u.uid); return
	var me := s.unit(sel_uid)
	if me and not me.moved and reach.has(c) and c != me.pos:
		await _do_move(me, reach[c])

func _do_move(u, path: Array) -> void:
	phase = "busy"
	board.clear_marks("move"); board.clear_marks("preview"); board.clear_marks("hover"); board.clear_marks("terrain")
	var r := Rules.new(s)
	r.actor = u
	r.walk(u, path)
	u.moved = true
	_log({"t": "move", "u": u.uid, "path": path})
	TipLayer.note("move")
	await show.perform(r.ev)
	_after_action()

func _do_skill(t: Dictionary) -> void:
	phase = "busy"
	var u := s.unit(sel_uid)
	var sk := sel_skill
	if sk.is_empty() or u == null or u.acted:
		phase = "player"; return
	var extra := _extra_of(t)
	board.clear_marks("target"); board.clear_marks("preview"); board.clear_marks("move"); board.clear_marks("hover"); board.clear_marks("sel")
	sel_skill = {}
	pend_marks = []
	pend_src = null
	hud.set_skills([])
	var ev := Rules.new(s).cast(u, sk, t["cell"], t["dir"], extra)
	_log({"t": "cast", "u": u.uid, "skill": sk["id"], "cell": t["cell"], "dir": t["dir"], "extra": extra})
	TipLayer.note("skill")
	await show.perform(ev)
	_after_action()

func _after_action() -> void:
	_sync_all()
	refresh_intents()     # 走位、出手以后敌人能打到的格子会变
	refresh_marks()
	_onboard_state()
	if await _check_end(): return
	phase = "player"
	var u := s.unit(sel_uid)
	if u == null or not u.alive or (u.acted and u.moved):
		for h in s.alive_units("hero"):
			if not h.acted:
				_select(h.uid); break
	if s.unit(sel_uid): _select(sel_uid)
	_music()
	_refresh_hud()

func _sync_all() -> void:
	for u in s.units:
		var v: UnitView = views.get(u.uid)
		if v == null: continue
		if u.alive:
			v.position = board.cell_pos(u.pos)
			v.sync(u)
		elif not v.dead:
			v.die()
	_update_goal()

# ---------------------------------------------------------------- 敌人威胁范围（40：不预告，右键查看 / Ctrl 总览）
## 青色 = 能走到的格子，红色 = 走过去以后能打到的格子（喵喵的结合的右键查看）
const C_ZONE_MOVE := Color(0.3, 0.85, 0.8)
const C_ZONE_HIT := Color(1.0, 0.3, 0.25)

## 右键一只敌人：标出它能走到哪、能打到哪；再点一次（或点空地）收起。uid = -1 收起
func _inspect(uid: int) -> void:
	inspect_uid = uid
	if uid != -1:
		Audio.sfx("ui_click", -6.0)
		TipLayer.note("inspect")
	refresh_intents()

## 按住 / 松开 Ctrl
func _set_tactical(on: bool) -> void:
	if on == tactical: return
	tactical = on
	board.set_tactical(on)
	for v in views.values():
		if is_instance_valid(v): v.set_token(on)
	if on: TipLayer.note("inspect")
	refresh_intents()

## 夜惊（遗物代价）：每场第 1 回合看不到敌人能打到哪
func _zone_hidden() -> bool:
	return EnemyAI.zone_hidden(s)

## 敌人头上的时钟、行动顺序（只在 Ctrl 总览 / 右键查看时显示），右键查看的那只的范围，Ctrl 时全场的攻击范围；
## 还有碎镜子的眼睛、增援出生点。名字沿用旧的 refresh_intents（演出、测试都在调）
func refresh_intents() -> void:
	board.clear_marks("intent")
	board.clear_marks("intent_path")
	if s == null: return
	var ranks := EnemyAI.ranks(s)
	var iu := s.unit(inspect_uid)
	if iu == null or not iu.alive: inspect_uid = -1; iu = null
	for e in s.alive_units("enemy"):
		if views.has(e.uid):
			views[e.uid].set_clock(e.clock)
			views[e.uid].set_order(int(ranks.get(e.uid, 0)) if tactical or e == iu else 0)
	var hidden := _zone_hidden()
	if tactical:
		# 全场：每格被几只敌人够得到，越多越红
		var count := {}
		for e in s.alive_units("enemy"):
			for c in EnemyAI.zone(s, e)["attack"]: count[c] = int(count.get(c, 0)) + 1
		if not hidden:
			var one := []
			var many := []
			for c in count:
				if int(count[c]) >= 2: many.append(c)
				else: one.append(c)
			board.mark("intent", one, C_ZONE_HIT, 0, 0.75, 0.0, 0.024)
			board.mark("intent", many, C_ZONE_HIT, 2, 1.35, 0.0, 0.025)
	if iu != null:
		var z := EnemyAI.zone(s, iu)
		board.mark("intent_path", z["move"].keys(), C_ZONE_MOVE, 0, 1.1, 0.0, 0.026)
		if not hidden:
			var hit := []
			for c in z["attack"]:
				if not z["move"].has(c) and c != iu.pos: hit.append(c)
			board.mark("intent", hit, C_ZONE_HIT, 0, 1.25, 0.6, 0.027)
			# 打得到的我方头上挂这一下的伤害
			var icon: String = str(Rules.FX.get(z["skill"], {}).get("icon", "claw"))
			for h in s.units:
				if not h.alive or h.side == "enemy" or not z["attack"].has(h.pos): continue
				if h.side == "target" and not Rules.obj_role(h) in ["guard", "decoy"]: continue
				var d := EnemyAI.dmg_on(h, z["skill"], s)
				_float_icons("intent", board.cell_pos(h.pos, UnitView.HEIGHT.get(h.kind, 1.0) + 0.75), [[icon, C_ZONE_HIT, str(d)]], 0.0034)
		board.mark("intent_path", [iu.pos], C_ZONE_HIT, 1, 1.6, 1.0, 0.03)
	# 碎镜子：被标记的敌人头上挂一只眼睛
	var b := s.unit(s.bounty_uid)
	if b and b.alive:
		_float_icons("intent", board.cell_pos(b.pos, 1.55), [["eye", Color(1.0, 0.82, 0.35), "+%d" % s.bounty_gold]], 0.0034)
	# 增援：出生点显示裂缝和将要钻出的敌人
	board.clear_marks("spawn")
	for sp in s.pending_spawns:
		board.mark("spawn", [sp["cell"]], Color(0.8, 0.2, 0.9), 2, 1.0, 1.0, 0.026)
		var icon: String = str(Rules.FX.get(EnemyAI.skill_of(str(sp["kind"])), {}).get("icon", "claw"))   # 普攻的图标（厨房、后院的新敌人也有）
		_float_icons("spawn", board.cell_pos(sp["cell"], 0.4), [["spawn", Color(0.85, 0.35, 1.0), ""], [icon, Color(0.85, 0.35, 1.0), ""]], 0.0034)

## 灾害（16 §3）：落着的格子一直标在地上，头上挂灾害图标；炸弹另外摆一颗点着引线的炸弹
func refresh_hazards() -> void:
	board.clear_marks("hazards")
	if s == null: return
	# 车道（22 §4）：一直淡淡地标着，车灯亮了再整条变亮
	var rr := Rules.new(s)
	for rule in s.hazard_rules:
		if Rules.hazard_def(str(rule["id"])).get("on", "") != "lane": continue
		for ln in rule.get("lanes", []):
			board.mark("hazards", rr.lane_cells(ln).filter(func(c): return not s.blocked(c)), Color(0.95, 0.85, 0.35), 1, 0.35, 0.0, 0.022)
	_device_marks(rr)
	for hz in s.hazards:
		var d := Rules.hazard_def(str(hz["id"]))
		var col := Color(1, 0.5, 0.2)
		var cl: Array = d.get("col", [])
		if cl.size() >= 3: col = Color(float(cl[0]), float(cl[1]), float(cl[2]))
		board.mark("hazards", [hz["cell"]], col, 2, 1.1, 1.0, 0.028)
		_float_icons("hazards", board.cell_pos(hz["cell"], 1.15), [[str(d.get("icon", "act")), col, ""]], 0.0036)
		if hz["id"] == "bombs": board.add_label("hazards", _bomb_model(board.cell_pos(hz["cell"], 0.0)))

## 客厅的电器：一直标在地上 —— 电视屏幕前那一格（进去 / 出来的地方，淡蓝）、电视下一轮挪去的格子（箭头），
## 落地扇吹得到的格子（淡白），插线板通着电的格子（淡黄）
func _device_marks(rr: Rules) -> void:
	for o in s.units:
		if not o.alive or Rules.obj_role(o) != "device": continue
		if o.kind == "tv" and rr.tv_mate(o) != null:
			var f: Vector2i = o.pos + o.facing
			if s.in_bounds(f) and not s.blocked(f): board.mark("hazards", [f], Color(0.55, 0.8, 1.0), 1, 0.55, 0.6, 0.023)
			if o.drift != Vector2i.ZERO:
				var nx: Vector2i = o.pos + o.drift
				if not rr._device_can(nx): nx = o.pos - o.drift
				if rr._device_can(nx): board.mark("hazards", [nx], Color(0.55, 0.8, 1.0), 3, 0.7, 0.0, 0.021)
		elif o.kind == "floorfan":
			board.mark("hazards", rr._fan_cells(o), Color(0.9, 0.95, 1.0), 1, 0.35, 0.0, 0.021)
	var live := rr.mains_cells()
	if live.size(): board.mark("hazards", live, Color(1.0, 0.9, 0.35), 1, 0.45, 0.8, 0.022)

func _bomb_model(p: Vector3) -> Node3D:
	var root := Node3D.new()
	root.position = p
	var body := MeshInstance3D.new()
	var sm := SphereMesh.new(); sm.radius = 0.2; sm.height = 0.4
	body.mesh = sm
	var mt := StandardMaterial3D.new()
	mt.albedo_color = Color(0.09, 0.08, 0.1); mt.metallic = 0.6; mt.roughness = 0.35
	body.material_override = mt
	body.position = Vector3(0, 0.2, 0)
	root.add_child(body)
	var cap := MeshInstance3D.new()
	var cm := CylinderMesh.new(); cm.top_radius = 0.06; cm.bottom_radius = 0.07; cm.height = 0.08
	cap.mesh = cm; cap.material_override = mt
	cap.position = Vector3(0, 0.42, 0)
	root.add_child(cap)
	var fuse := MeshInstance3D.new()
	var fm := CylinderMesh.new(); fm.top_radius = 0.012; fm.bottom_radius = 0.012; fm.height = 0.14
	fuse.mesh = fm
	var ft := StandardMaterial3D.new(); ft.albedo_color = Color(0.75, 0.62, 0.4)
	fuse.material_override = ft
	fuse.position = Vector3(0.03, 0.52, 0); fuse.rotation_degrees = Vector3(0, 0, -25)
	root.add_child(fuse)
	var spark := FX.embers(10, Vector3(0.02, 0.02, 0.02), Color(1, 0.6, 0.2))
	spark.position = Vector3(0.06, 0.6, 0)
	root.add_child(spark)
	var lt := OmniLight3D.new()
	lt.light_color = Color(1, 0.55, 0.2); lt.light_energy = 1.2; lt.omni_range = 1.2
	lt.position = Vector3(0.06, 0.62, 0)
	root.add_child(lt)
	return root

func refresh_marks() -> void:
	refresh_hazards()
	board.clear_marks("marks")
	if s and s.marks.size():
		board.mark("marks", s.marks, Color(0.55, 1.0, 0.25), 3, 1.2, 1.0, 0.03)
		for c in s.marks:
			_float_icons("marks", board.cell_pos(c, 0.25), [["mouth", Color(0.6, 1.0, 0.3), ""]], 0.003)

## 敌方回合（40）：按行动顺序，每只敌人轮到时走过去当场打。返回 true = 打完了（胜负已定）
func _enemy_turn() -> bool:
	flow.begin_plan()
	if flow.no_attack_now() and s.alive_units("enemy").size(): hud.flash_relic("r_broken_puppet")
	for e in flow.plan_queue():
		if not e.alive: continue
		var ev := flow.act_one(e)
		if ev.is_empty(): continue
		await show.perform(ev)
		_sync_all()
		refresh_intents()
		if await _check_end(): return true
		await get_tree().create_timer(0.1, false).timeout
	return false

# ---------------------------------------------------------------- 增援
func _schedule_spawns() -> void:
	flow.schedule_spawns()

func _emerge() -> void:
	for sp in s.pending_spawns:
		var c: Vector2i = sp["cell"]
		var p := board.cell_pos(c)
		var res := flow.emerge_one(sp)
		if res.get("cancel", false): continue      # 孵化的茧已经被打掉了
		if res["unit"] == null:
			# 堵门：出生取消，站着的单位受 1 点伤害
			FX.one_shot(board, FX.smoke(14, Vector3(0.3, 0.05, 0.3), Color(0.2, 0.1, 0.25, 0.7), 1.0, 1.0), p, 2.5)
			Audio.sfx("push_collide")
			await show.perform(res["ev"])
			continue
		var v := _spawn_view(res["unit"])
		v.position.y = -1.2
		Audio.sfx("spawn")
		FX.one_shot(board, FX.smoke(16, Vector3(0.35, 0.05, 0.35), Color(0.12, 0.06, 0.15, 0.75), 1.2, 1.0), p, 3.0)
		FX.one_shot(board, FX.sparks(Color(0.8, 0.3, 1.0), 30, 2.5, 0.7, -5.0), p, 1.5)
		rig.shake(0.4, 0.3)
		var tw := v.create_tween()
		tw.tween_property(v, "position:y", 0.0, 0.5).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
		await tw.finished
		await show.perform(res["ev"])
	s.pending_spawns = []
	_sync_all()

# ---------------------------------------------------------------- 敌方回合 + 场景回合
func _end_turn() -> void:
	if phase == "deploy":
		deploy_done.emit(); return
	if phase != "player": return
	phase = "busy"
	_log({"t": "end"})
	TipLayer.note("end_turn")
	Audio.sfx("ui_confirm")
	sel_skill = {}
	for l in ["move", "target", "preview", "hover", "sel", "terrain"]: board.clear_marks(l)
	hud.set_skills([])
	hud.show_info(null, "")
	Audio.set_intensity(mini(4, _base_intensity() + 1))
	Audio.stinger("st_enemy_turn", 1.0)
	sfx.tint(Color(0.25, 0.0, 0.05, 0.1), 0.6)
	hud.show_banner("敌方回合", "skull", Color(1, 0.45, 0.4), "", 0.9)
	await get_tree().create_timer(0.9, false).timeout
	var r := Rules.new(s)
	# 1 DoT
	await show.perform(r.dot_phase())
	_sync_all()
	if await _check_end(): return
	# 2 敌人一只一只走过去当场打（40：不预告）
	inspect_uid = -1
	if await _enemy_turn(): return
	# 3 增援
	await _emerge()
	# 场景回合
	sfx.tint(Color(0.25, 0.0, 0.05, 0.0), 0.5)
	await show.perform(flow.scene_round())
	_sync_all()
	refresh_intents()
	if await _check_end(): return
	var re := flow.round_end()
	if re != "":
		await _finish(re == "win"); return
	_schedule_spawns()
	refresh_intents()
	await _player_turn()

# ---------------------------------------------------------------- 开打前布阵（28）
## 这一场开打前要不要让玩家摆（测试里只有写了 deploy 才摆）
func _deploy_wanted() -> bool:
	if test_mode != "" and not ("deploy" in test_mode.split(",")): return false
	return Deploy.can_choose(s, L)

## 布阵阶段：亮出布阵区和出生点，点怪物再点格子（点另一只就换位），点"开战"结束
func _deploy_phase() -> void:
	phase = "deploy"
	deploy_zone = Deploy.zone(s, L)
	var d := Deploy.info(Deploy.formation(L))
	reach = {}
	sel_uid = -1
	hud.set_deploy(true)
	hud.set_skills([])
	hud.show_banner("布阵", str(d.get("icon", "soldier")), Color(0.62, 0.95, 0.75), str(d.get("text", "")), 1.6)
	_deploy_marks()
	var hs := s.alive_units("hero")
	if hs.size(): _deploy_pick(hs[0].uid)
	TipLayer.tip("deploy")
	await deploy_done
	phase = "busy"
	hud.set_deploy(false)
	for l in ["deploy", "deploy_sp", "sel", "hover", "preview", "terrain"]: board.clear_marks(l)
	hud.show_info(null, "")
	Audio.sfx("ui_confirm")
	if not exp_L.is_empty():
		battle_info["deploy"] = Deploy.placement_of(s)
		_save_battle()

func _deploy_marks() -> void:
	board.clear_marks("deploy"); board.clear_marks("deploy_sp")
	board.mark("deploy", deploy_zone, Color(0.35, 0.95, 0.6), 0, 0.75, 0.6)
	board.mark("deploy_sp", s.spawn_points, Color(0.85, 0.35, 1.0), 1, 1.2, 0.0, 0.03)

func _deploy_pick(uid: int) -> void:
	var u := s.unit(uid)
	sel_uid = uid if (u and u.alive and u.side == "hero") else -1
	board.clear_marks("sel")
	if sel_uid >= 0:
		board.mark("sel", [u.pos], UnitView.ELEM_COL[u.kind], 1, 1.6, 1.0, 0.03)
		Audio.sfx("ui_click", -6.0)
	hud.set_roster(s.units.filter(func(x): return x.side == "hero"), sel_uid)

func _deploy_input(e: InputEvent) -> void:
	if e is InputEventMouseMotion:
		var c := _mouse_cell(e.position)
		if c != hover:
			hover = c
			_on_hover(c)
	elif e is InputEventMouseButton and e.pressed:
		if e.button_index == MOUSE_BUTTON_LEFT: _deploy_click(_mouse_cell(e.position))
		elif e.button_index == MOUSE_BUTTON_RIGHT: _deploy_pick(-1)
	elif e is InputEventKey and e.pressed and not e.echo:
		match e.keycode:
			KEY_SPACE, KEY_ENTER: deploy_done.emit()
			KEY_TAB:
				var hs := s.alive_units("hero")
				if hs.size():
					var i := 0
					for k in hs.size():
						if hs[k].uid == sel_uid: i = (k + 1) % hs.size()
					_deploy_pick(hs[i].uid)

## 点一格：没选中时点怪物 = 拿起；选中后点布阵区的空格 = 放过去，点另一只怪物 = 换位
func _deploy_click(c: Vector2i) -> void:
	if not s.in_bounds(c): return
	var u := s.unit_at(c)
	var me := s.unit(sel_uid) if sel_uid >= 0 else null
	if me == null or u == me:
		_deploy_pick(u.uid if (u and u.side == "hero" and u != me) else -1)
		return
	var other: bool = u != null and u.side == "hero"
	if not deploy_zone.has(c) or (other and not deploy_zone.has(me.pos)):
		if other: _deploy_pick(u.uid)
		else: Audio.sfx("ui_deny", -6.0)
		return
	_deploy_move(me, c, u if other else null)

## 把 me 放到 c（other 换到 me 原来的格子）；走 Deploy.apply 的同一套检查
func _deploy_move(me, c: Vector2i, other = null) -> bool:
	var want := Deploy.placement_of(s)
	if other: want[other.kind] = me.pos
	want[me.kind] = c
	if not Deploy.apply(s, L, want):
		Audio.sfx("ui_deny", -6.0)
		return false
	for u in [me, other]:
		if u == null: continue
		var v: UnitView = views.get(u.uid)
		if v == null: continue
		var tw := v.create_tween()
		tw.tween_property(v, "position", board.cell_pos(u.pos), 0.18).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
	Audio.sfx("ui_click")
	_deploy_pick(-1)
	return true

## 摆好以后再结算开战触发器：遗物改的地面、落物这时候才画出来
func _open_after_deploy() -> Array:
	var before := s.ground.duplicate()
	var ev := flow.battle_start()
	for c in s.ground:
		if str(before.get(c, "")) != str(s.ground[c]): board.set_ground(c, s.ground[c])
	for c in before:
		if not s.ground.has(c): board.set_ground(c, "")
	refresh_hazards()
	_sync_all()
	return ev

# ---------------------------------------------------------------- 局内存档（14 §6.1）
func _save_battle() -> void:
	var b := battle_info.duplicate(true)
	b["log"] = battle_log
	RunSave.save(battle_run, Meta.run, b)

## 记一条玩家操作并存档（读档时 BattleSim.apply 按顺序回放）
func _log(a: Dictionary) -> void:
	if exp_L.is_empty() or over: return
	battle_log.append(a)
	_save_battle()

## 读档：从开局回放这一场的操作，回到最后一次操作之后的我方回合
func _resume_battle(b: Dictionary) -> void:
	var run := RunState.current
	L = _level()
	hero_kinds = Array(b["heroes"])
	battle_info = {"heroes": hero_kinds.duplicate(), "loadouts": b.get("loadouts", {}), "seed": int(b["seed"]), "seed_i": int(b.get("seed_i", 0))}
	battle_run = run.to_dict()
	var bs := BattleSim.new(L, hero_kinds, run.relics, int(b["seed"]), b.get("loadouts", {}), int(b.get("seed_i", 0)))
	if b.get("log", []).is_empty() and not b.has("deploy") and Deploy.can_choose(bs.s, L):
		# 布阵摆到一半退出的：回到布阵（28）
		_start_level(true)
		return
	if b.has("deploy"):
		battle_info["deploy"] = b["deploy"]
		if not bs.deploy(b["deploy"]): push_warning("读档：布阵站位不合法，用地图默认站位")
	bs.open()
	battle_log = []
	for a in b.get("log", []):
		if not bs.apply(a):
			push_warning("读档回放停在第 %d 条操作" % battle_log.size())
			break
		battle_log.append(a)
	s = bs.s
	flow = bs.flow
	_recount_battle_xp()
	calm_charged = 0
	be = false
	over = false
	board.setup(s)
	_mark_zones()
	refresh_hazards()
	for v in views.values(): v.queue_free()
	views.clear()
	for u in s.units:
		if u.alive: _spawn_view(u)
	_warm_fx()
	rig.frame_board(s.w, s.h)
	hud.set_level("%s" % L["title"], L["goal"], flow.rounds())
	hud.set_visible_hud(true)
	_charge_downs()
	_hud_relics()
	_update_goal()
	_hud_heart(s.heart)
	Audio.set_intensity(L["music_base"])
	if be or bs.result != "":
		await _finish(bs.result == "win" and not be)
		return
	phase = "player"
	sel_uid = -1
	for h in s.alive_units("hero"):
		if not (h.acted and h.moved):
			_select(h.uid); break
	refresh_intents()
	refresh_marks()
	_refresh_hud()
	hud.show_banner("接着打", "moon", Color(0.75, 0.85, 1.0), "回到了上次离开的地方", 1.2)

## 出口（击杀逃跑者）一直标在地上
func _mark_zones() -> void:
	board.clear_marks("zone")
	var ex: Array = L.get("exit_cells", [])
	if ex.size(): board.mark("zone", ex, Color(1.0, 0.72, 0.3), 0, 0.9, 1.0, 0.02)

# ---------------------------------------------------------------- 胜负
func _check_end() -> bool:
	if over: return true
	if s.phase_queue.size(): await _phase_shift()
	_charge_downs()
	if be:
		await _finish(false)
		return true
	var res := flow.result()
	if res == "": return false
	await _finish(res == "win")
	return true

## 多阶段 Boss 换阶段（18 §6）：演出 + 换模型 + 新来的敌人
func _phase_shift() -> void:
	var ev := flow.resolve_phases()
	for e in ev:
		if e["t"] != "phase": continue
		var u := s.unit(int(e["uid"]))
		Audio.stinger("st_heavy_hit", 0.0)
		rig.shake(0.9, 0.9)
		sfx.tint(Color(0.3, 0.55, 0.15, 0.16), 0.8)
		hud.show_banner(str(e["name"]), "leaf", Color(0.75, 1.0, 0.5), str(e["text"]), 2.2)
		var old: UnitView = views.get(int(e["uid"]))
		if old: FX.shockwave(board, old.global_position, Color(0.6, 1.0, 0.35), 2.4)
		await get_tree().create_timer(0.7, false).timeout
		if old:
			old.queue_free(); views.erase(int(e["uid"]))
		if u and u.alive: _spawn_view(u)
	await show.perform(ev.filter(func(e): return e["t"] != "phase"))
	for u in s.units:
		if u.alive and not views.has(u.uid):
			var v := _spawn_view(u)
			FX.one_shot(board, FX.sparks(Color(0.5, 1.0, 0.3), 30, 2.5, 0.7, -5.0), v.global_position, 1.5)
			Audio.sfx("spawn")
	_sync_all()
	refresh_intents()
	refresh_marks()
	_refresh_hud()
	if hover != Vector2i(-99, -99): _on_hover(hover)   # 信息卡跟着换成新阶段
	await get_tree().create_timer(0.4, false).timeout

## 一局里：怪物倒地一次扣 1 点安稳度，实时扣（D11）；归零立即 BE（D70）
func _charge_downs() -> void:
	if exp_L.is_empty() or s == null: return
	var d := int(s.stats.get("hero_downs", 0)) - calm_charged
	if d <= 0: return
	calm_charged += d
	var run := RunState.current
	if Expedition.lose_calm(run, d): be = true
	TipLayer.tip("calm")
	_hud_relics()
	hud.pulse_calm(run.calm)
	Audio.sfx("ui_deny")

func _finish(win: bool) -> void:
	print("FINISH win=", win, " turn=", s.turn_no, " heroes=", s.alive_units("hero").size(), " enemies=", s.alive_units("enemy").size())
	over = true
	phase = "over"
	for l in ["move", "target", "preview", "hover", "sel", "terrain", "intent", "intent_path", "spawn"]: board.clear_marks(l)
	hud.set_skills([])
	Audio.set_intensity(0 if win else 0)
	Audio.stinger("st_victory" if win else "st_defeat", 0.0, 0.0)
	if win:
		sfx.tint(Color(1, 0.9, 0.7, 0.12), 1.5)
	else:
		sfx.desat(0.9, 1.5)
	var downed := []
	for u in s.units:
		if u.side == "hero" and not u.alive: downed.append(u.kind)
	Meta.note_battle_end(level_i if exp_L.is_empty() else -1, win, downed)
	if not exp_L.is_empty():
		var run := RunState.current
		run.gold += s.gold        # 碎镜子这类遗物在战斗里给的钱
		var rep := Expedition.battle_done(run, {"win": win and not be, "all_down": s.alive_units("hero").is_empty(), "stats": s.stats,
			"turn_no": s.turn_no, "party": hero_kinds, "kills_by": s.kills_by, "downed": downed})
		var calm0 := Expedition.calm_start({"houses_beaten": Meta.profile.houses_beaten()})
		for k in Meta.note_bosses():      # 打败 Boss：新怪物入住安全屋（策划案 20 §2）
			rep["lines"].append(["star", "新伙伴：%s 会在安全屋等你" % Profile.display_name(k), "good"])
		var calm1 := Expedition.calm_start({"houses_beaten": Meta.profile.houses_beaten()})
		if calm1 > calm0:      # 第一次打败这个房子的 Boss：之后每局开局安稳度 +per_house（局外成长，40 §8 改成 2）
			rep["lines"].append(["calm", "以后每次出发，开局安稳度 +%d（现在 %d）" % [calm1 - calm0, calm1], "good"])
		if run.rooms.size() and run.rooms[0].get("result", "") == "clear": Meta.run["room1_cleared"] = true
		battle_log = []
		if run.phase != "end": RunSave.save(run.to_dict(), Meta.run)      # 这一场结束：存结算后的局状态，不再带战斗
		pause_menu.room1_cleared = Meta.run["room1_cleared"]
		_hud_relics()
		await get_tree().create_timer(1.2, false).timeout
		hud.show_run_result(win and not be, str(rep.get("title", "")), rep["lines"], rep["be"], rep["retry"])
		return
	if Meta.in_run(): pause_menu.room1_cleared = Meta.run["room1_cleared"]
	await get_tree().create_timer(1.2, false).timeout
	hud.show_result(win, level_i >= Levels.LIST.size() - 1, Meta.in_run())
	if test_mode != "": return

## action：next（下一夜）/ retry（再试一次）/ clear（通关回家）/ be（失败回家）
func _on_result(action: String) -> void:
	sfx.tint(Color(1, 1, 1, 0), 0.3)
	sfx.desat(0.0, 0.3)
	if action == "corridor":
		Settings.enter_battle(false)
		get_tree().paused = false
		get_tree().change_scene_to_file(Meta.RUN)
		return
	if action in ["clear", "be"]:
		Meta.end_run(action)
		return
	if action == "next":
		var run := RunState.current
		run.gold += s.gold
		if level_i >= Levels.LIST.size() - 1:
			RunState.start(randi())        # 不在一局里（直接试玩）走完最后一个房间：遗物清空重来
		else:
			await _rewards(run)
		level_i = (level_i + 1) % Levels.LIST.size()
	_begin_select()

## 打赢一个房间后的奖励（13 §3.1；商店上线前先用战后三选一）
func _rewards(run: RunState) -> void:
	for kind in Levels.rewards_of(L):
		var ids := []
		var title := ""
		var sub := ""
		match kind:
			"relic":
				ids = Relics.offer(run, level_i + 1, hero_kinds, run.reward_slots())
				title = "战利品"; sub = "选一件遗物带走，也可以跳过"
			"contract":
				ids = Relics.offer_contracts(run)
				title = "契约"; sub = "每回合心力 +1，各带一个代价；跳过得 30 金"
		if ids.is_empty(): continue
		hud.show_relic_reward(title, sub, ids, run.relics, hero_kinds)
		var id: String = await hud.relic_chosen
		if id != "":
			run.add(id)
		elif kind == "contract":
			run.gold += 30
		hud.set_relics(run.relics, run.gold)

# ---------------------------------------------------------------- 音乐强度
func _base_intensity() -> int:
	return L.get("music_base", 1) if L else 1

func _music() -> void:
	if s == null: return
	var lvl := _base_intensity()
	var enemies := s.alive_units("enemy").size()
	if enemies >= 4: lvl += 1
	# 有我方站在敌人一下就能打倒的地方（40：按威胁范围算）
	var lethal := 0
	for e in s.alive_units("enemy"):
		var z := EnemyAI.zone(s, e)
		var dv := EnemyAI.dmg(z["skill"], s) if z["skill"] != "" else 0
		for h in s.alive_units("hero"):
			if z["attack"].has(h.pos) and h.hp + h.shield <= dv: lethal += 1
	if lethal > 0: lvl += 1
	if L["goal"] in ["survive", "guard"] and s.turn_no >= flow.rounds(): lvl = 4
	if s.alive_units("hero").any(func(h): return h.rage > 0): lvl = maxi(lvl, 3)
	Audio.set_intensity(mini(lvl, 4))

# ---------------------------------------------------------------- 自测（命令行 -- --test=xxx）
func _run_test() -> void:
	await get_tree().process_frame
	var dir := ProjectSettings.globalize_path("res://").path_join("../_shots")
	DirAccess.make_dir_recursive_absolute(dir)
	var parts := test_mode.split(",")
	if parts[0] == "sel":
		_begin_select()
		await get_tree().create_timer(1.5).timeout
		await _shot(dir, "select")
		get_tree().quit(); return
	var head := parts[0].split("@")
	var lv := int(head[0]) if head[0].is_valid_int() else level_i     # --map= 配 --test=map,... 截那张图
	level_i = lv
	hero_kinds = ["fire01", "poison01", "water01"] if lv != 1 else ["fire01", "water01", "elec01"]
	if head.size() > 1: hero_kinds = Array(head[1].split("+"))
	_start_level()
	if "cardshot" in parts:
		# 开场标题卡：大字完全出来以后截一张
		await get_tree().create_timer(1.9).timeout
		await _shot(dir, "L%d_card" % lv)
		await get_tree().create_timer(2.6).timeout
	else:
		await get_tree().create_timer(4.5).timeout
	await _shot(dir, "L%d_start" % lv)
	for step in parts.slice(1):
		if step == "cardshot": continue
		await _test_step(step, dir)
		if not is_inside_tree(): return       # leave 换走了场景
	await get_tree().create_timer(0.5).timeout
	get_tree().quit()

func _shot(dir: String, nm: String) -> void:
	await RenderingServer.frame_post_draw
	var img := get_viewport().get_texture().get_image()
	img.save_png(dir.path_join(nm + ".png"))
	print("SHOT ", nm)

func _test_step(step: String, dir: String) -> void:
	# 形如 skill:火01:吸火:x:y  /  wait:秒  /  shot:名字  /  end  /  burn:x:y:层数
	var a := step.split(":")
	match a[0]:
		"wait": await get_tree().create_timer(float(a[1])).timeout
		"place":
			# 布阵阶段（--test=...,deploy,...）：place:种类:x:y 把这只摆过去（别的怪物在那就换位）
			var h = _hero(a[1])
			var c := Vector2i(int(a[2]), int(a[3]))
			if h and phase == "deploy":
				var o := s.unit_at(c)
				_deploy_move(h, c, o if (o and o.side == "hero" and o != h) else null)
			await get_tree().create_timer(0.3).timeout
		"pickup":
			var h = _hero(a[1])
			if h and phase == "deploy": _deploy_pick(h.uid)
			await get_tree().process_frame
		"fight":
			# 布阵完开打，等到我方回合
			if phase == "deploy": deploy_done.emit()
			while phase != "player" and not over:
				await get_tree().create_timer(0.2).timeout
		"later":
			var nm := a[2]
			get_tree().create_timer(float(a[1]), true, false, true).timeout.connect(func(): _shot(dir, nm))
		"shot": await _shot(dir, a[1])
		"xpfx": xp_demo = true
		"weak":
			# 所有敌人剩 1 血（截击杀演出用）
			for x in s.alive_units("enemy"):
				x.hp = 1
				if views.has(x.uid): views[x.uid].sync(x)
		"esc":
			for pressed in [true, false]:
				var k := InputEventKey.new()
				k.keycode = KEY_ESCAPE; k.pressed = pressed
				get_viewport().push_input(k)
			await get_tree().process_frame
		"end":
			_end_turn()
			while phase != "player" and not over:
				await get_tree().create_timer(0.2).timeout
		"burn":
			var u := s.unit_at(Vector2i(int(a[1]), int(a[2])))
			if u: u.burn = int(a[3]); views[u.uid].sync(u)
		"burnfoe":
			# burnfoe:层数 —— 第一个活着的敌人着火（吸火要先有着火的敌人）
			for x in s.alive_units("enemy"):
				x.burn = int(a[1]); views[x.uid].sync(x)
				break
		"leave":
			# 像"回到走廊"一样换走战斗场景，1.5 秒后退出：换场景时还在跑的演出协程不许空转（导出版里会卡死）
			var tree := get_tree()
			tree.create_timer(1.5, true, false, true).timeout.connect(func():
				print("LEAVE OK")
				tree.quit())
			tree.change_scene_to_node(Node.new())
		"heart": s.heart = int(a[1]); _hud_heart(s.heart)
		"win":
			# 直接判赢，弹出战后奖励（截遗物三选一界面用）
			await _finish(true)
			hud.clear_overlay()
			_on_result("next")
			await get_tree().create_timer(0.6).timeout
		"pick":
			# pick:序号 选第几件奖励；pick:skip 跳过
			var id: String = "" if a[1] == "skip" else hud.last_offer[int(a[1])]
			hud.clear_overlay()
			hud.relic_chosen.emit(id)
			await get_tree().create_timer(0.3).timeout
		"rec":
			Audio.log_cues = true
			Audio.rec_start()
		"recstop":
			Audio.rec_stop(dir.path_join(a[1] + ".wav"))
			print("REC saved ", a[1])
		"stat":
			# stat:kind:字段:值  —— 给第一个该种类的单位设状态
			for x in s.units:
				if x.alive and x.kind == a[1]:
					if a[2] == "wet": x.wet = a[3] == "1"
					else: x.set(a[2], int(a[3]))
					views[x.uid].sync(x)
					break
		"inspect":
			# inspect:种类 —— 右键查看第一只该种类的敌人（截威胁范围用，40 §2）；inspect:off 收起
			var found := -1
			for x in s.units:
				if x.alive and x.side == "enemy" and x.kind == a[1]: found = x.uid; break
			_inspect(found)
			await get_tree().process_frame
		"ctrl":
			# ctrl:1 / ctrl:0 —— 按住 / 松开 Ctrl（战术视图，40 §2）
			_set_tactical(a[1] == "1")
			await get_tree().process_frame
		"hoverunit":
			for x in s.units:
				if x.alive and x.kind == a[1]:
					hover = x.pos
					_on_hover(x.pos)
					break
		"clear":
			var last := 0
			for r in L["waves"]: last = maxi(last, r)
			s.turn_no = last
			s.pending_spawns = []
			var rr := Rules.new(s)
			for e in s.alive_units("enemy"): rr.damage(e, 99, "物理")
			await show.perform(rr.ev)
			_after_action()
			await get_tree().create_timer(2.0).timeout
		"ground":
			var c := Vector2i(int(a[1]), int(a[2]))
			s.ground[c] = a[3]
			if Rules.has_duration(a[3]): s.gtime[c] = Rules.duration_of(a[3])
			board.set_ground(c, a[3])
		"foe":
			# foe:种类:x:y[:elite|boss|词缀]—— 放一只敌人并让它原地宣告（截新敌人用）
			var c := Vector2i(int(a[2]), int(a[3]))
			var old := s.unit_at(c)
			if old and old.side == "enemy":
				old.alive = false
				if views.has(old.uid): views[old.uid].queue_free(); views.erase(old.uid)
			var extra := {}
			if a.size() > 4:
				if a[4] in ["elite", "boss"]: extra[a[4]] = true
				else: extra = {"elite": true, "affix": a[4]}     # foe:种类:x:y:词缀 = 带词缀的精英
			var u := Flow.place_enemy(s, a[1], c, extra)
			_spawn_view(u)
			refresh_intents()
		"hazard":
			# hazard:种类:数量 —— 现在就按规则落一批（截落物标记用）；hazard:go 立刻结算场上的落物
			var rr := Rules.new(s)
			if a[1] == "go":
				rr.hazard_phase()
			else:
				s.hazard_rules = [{"id": a[1], "n": int(a[2]) if a.size() > 2 else 6, "from": 1, "every": 1}]
				rr.drop_hazards(maxi(1, s.turn_no))
			await show.perform(rr.ev)
			refresh_marks()
		"hit":
			# hit:x:y:伤害 —— 直接打这一格的单位一下，然后照常结算（截多阶段 Boss 换阶段用）
			var u := s.unit_at(Vector2i(int(a[1]), int(a[2])))
			if u:
				var rr := Rules.new(s)
				rr.damage(u, int(a[3]) if a.size() > 3 else 1, "物理")
				await show.perform(rr.ev)
				_after_action()
				await get_tree().create_timer(3.0).timeout
		"zap":
			# zap:x:y:伤害  —— 直接在这一格放电（截导电演出用）
			var rr := Rules.new(s)
			rr.elec_at(Vector2i(int(a[1]), int(a[2])), int(a[3]) if a.size() > 3 else 1)
			await show.perform(rr.ev)
		"fire":
			# fire:x:y —— 在这一格放一次 0 伤害的火攻（单位叠燃烧、地形点燃；截草身着火用）
			var rr := Rules.new(s)
			var fc := Vector2i(int(a[1]), int(a[2]))
			var ft := s.unit_at(fc)
			if ft: rr.element_unit(ft, "火")
			rr.element_ground(fc, "火")
			await show.perform(rr.ev)
		"tp":
			var u = _hero(a[1])
			if u: u.pos = Vector2i(int(a[2]), int(a[3])); views[u.uid].position = board.cell_pos(u.pos)
		"skill":
			var u = _hero(a[1])
			if u == null: return
			_select(u.uid)
			var list := _skills_of(u)
			for i in list.size():
				if list[i]["name"] == a[2]:
					_on_skill(i)
			var c := Vector2i(-1, -1)
			if a[3] == "best":
				var bt = _best_target(u, _skills_of(u).filter(func(x): return x["name"] == a[2])[0])
				if bt: c = bt["cell"]
			else: c = Vector2i(int(a[3]), int(a[4]))
			_on_hover(c)
			hover = c
			if a.size() > 5: await _shot(dir, a[5])
			var t = _target_for(c)
			if t: await _do_skill(t)
			else: print("TEST: 目标无效 ", step, "（phase=", phase, "）")
		"hover":
			_on_hover(Vector2i(int(a[1]), int(a[2])))
		"pickhero":
			# pickhero:种类 —— 选中这只（截技能栏 / 被动小格用）
			var u = _hero(a[1])
			if u: _select(u.uid)
			await get_tree().create_timer(0.3).timeout
		"tippassive":
			# tippassive:序号 —— 当前选中怪物的第几个被动小格弹出说明
			var ps: Array = hud.passive_chips.values()
			if int(a[1]) < ps.size(): ps[int(a[1])].mouse_entered.emit()
			await get_tree().create_timer(0.3).timeout
		"fast":
			show.speed = float(a[1])
			Engine.time_scale = float(a[1])
		"auto":
			# 自动打 N 轮：每个英雄挑一个能打中敌人的技能（轮流尝试不同技能），然后结束回合
			var rounds := int(a[1])
			var k := 0
			for rr in rounds:
				if over: break
				while phase != "player" and not over:
					await get_tree().create_timer(0.2).timeout
				if over: break
				for h in s.alive_units("hero"):
					if over or not h.alive or h.acted: continue
					var plan := _best_plan(h)
					if plan.is_empty(): continue
					print("AUTO ", h.kind, " move ", plan["path"].size(), " ", plan["sk"].get("name", "（只走位）"), " -> ", plan["t"].get("cell", h.pos), " score ", plan["score"])
					if plan["path"].size() > 0:
						_select(h.uid)
						await _do_move(h, plan["path"])
						if over or not h.alive: continue
					if plan["sk"].is_empty(): continue
					_select(h.uid)
					var list := _skills_of(h)
					var idx := -1
					for i in list.size():
						if list[i]["name"] == plan["sk"]["name"]: idx = i
					if idx < 0: continue
					_on_skill(idx)
					if plan["t"].has("src"): pend_src = plan["t"]["src"]
					var t: Variant = _target_for(plan["t"]["cell"])
					if t == null: continue
					if Rules.fx_of(plan["sk"]).has("multi"):
						pend_marks = [t["cell"]]
						var c2: Vector2i = t["cell"] + Vector2i(1, 0)
						if _target_for(c2) != null: t = _target_for(c2)
					await _do_skill(t)
					if over: break
				if dir != "": await _shot(dir, "auto_L%d_r%d" % [level_i, rr])
				if over: break
				_end_turn()
				await get_tree().create_timer(0.3).timeout
				while phase != "player" and not over:
					await get_tree().create_timer(0.2).timeout
			print("AUTO DONE over=", over, " turn=", s.turn_no)

func _hero(kind: String):
	for u in s.alive_units("hero"):
		if u.kind == kind: return u
	return null

## 自动玩家在 scripts/core/bot.gd；这里只是包一层
func _threats(st: GState) -> int:
	return Bot.threats(st)

func _best_plan(h) -> Dictionary:
	return Bot.best_plan(s, h)

func _best_target(h, sk):
	return Bot.best_target(s, h, sk)

## 悬停地形时，在棋盘上画出它会影响到哪里
func _terrain_reach(c: Vector2i) -> void:
	var g := s.g(c)
	var r := Rules.new(s)
	if Rules.has_scene(g, "spread_fire"):
		var spread := []
		var boom := []
		for d in Rules.D4:
			var n: Vector2i = c + d
			if Rules.has_prop(s.g(n), "flammable"): spread.append(n)
			elif Rules.has_prop(s.g(n), "explosive"): boom.append(n)
		board.mark("terrain", spread, Color(1, 0.5, 0.15), 3, 1.4, 1.0, 0.045)
		board.mark("terrain", boom, Color(1, 0.25, 0.2), 2, 1.6, 1.0, 0.045)
	elif Rules.has_prop(g, "explosive"):
		# 爆炸会连锁到相连的易爆地形（毒池/毒雾）；导电的（毒池）同时画导电网
		var chain := [c]
		var seen := {c: true}
		var i := 0
		while i < chain.size():
			for d in Rules.D4:
				var n: Vector2i = chain[i] + d
				if not seen.has(n) and Rules.has_prop(s.g(n), "explosive"):
					seen[n] = true; chain.append(n)
			i += 1
		board.mark("terrain", chain, Color(1, 0.35, 0.15), 2, 1.3, 1.0, 0.045)
		if Rules.has_prop(g, "conductor"):
			board.mark("terrain", r.conductor_net(c), Color(1, 0.9, 0.35), 3, 0.8, 1.0, 0.05)
	elif Rules.has_prop(g, "conductor"):
		board.mark("terrain", r.conductor_net(c), Color(1, 0.9, 0.35), 0, 0.9, 1.0, 0.045)


## 悬停单位时要给面板的额外信息（规则相关的都在这里算）
func _unit_extra(u) -> Dictionary:
	if u == null: return {}
	var r := Rules.new(s)
	var ex := {"hidden": r.hidden(u), "blind": r.blind(u)}
	if u.side == "enemy" and not Rules.unit_rule(u).get("trait", {}).is_empty():
		# 机制 Boss 现在打不打得动（19 §1）
		match r.guard_why(u):
			"ward": ex["guard_now"] = "现在打不动：还有 %d 个护符" % r.wards_of(u).size()
			"dark": ex["guard_now"] = "现在打不动：%s" % str(Rules.unit_rule(u).get("lit_word", "太暗了"))
			"lit": ex["guard_now"] = "现在打不动：站在灯底下"
			"ground": ex["guard_now"] = "现在打不动：站在草上"
			_:
				if Rules.unit_rule(u).has("warded_by") or Rules.unit_rule(u).has("lit_only") or Rules.unit_rule(u).has("immune_on"):
					ex["guard_now"] = "现在打得动！"
	if u.side == "enemy" and u.alive:
		# 轮到它时会做什么（40：不预告，只说它这一轮用哪一招、第几个行动；右键看范围）
		var sk := EnemyAI.skill_now(u)
		if sk != "" and not u.flee:
			ex["act"] = {"icon": str(Rules.FX.get(sk, {}).get("icon", "claw")), "dmg": EnemyAI.dmg(sk, s), "name": sk,
				"effect": str(Data.skill(u.kind, sk).get("effect", "")), "order": int(EnemyAI.ranks(s).get(u.uid, 0)),
				"big": not EnemyAI.clock_of(u.kind).is_empty() and u.clock == 1, "scared": u.scared > 0, "charmed": u.charmed > 0,
				"lash": EnemyAI.lash_dmg(u, s)}
	elif u.side != "enemy":
		var at := _attackers(u)
		if at.size():
			var most := 0
			for e in at: most += EnemyAI.dmg_on(u, EnemyAI.skill_now(e), s)
			ex["threat"] = {"n": at.size(), "dmg": most, "lethal": most >= u.hp + u.shield}
	return ex

## 敌方回合里够得到 u 的敌人（按现在的棋盘算每只的威胁范围）
func _attackers(u) -> Array:
	var out := []
	if _zone_hidden(): return out
	for e in s.alive_units("enemy"):
		if EnemyAI.zone(s, e)["attack"].has(u.pos): out.append(e)
	return out

func _highlight_attackers(u) -> void:
	var cells := []
	for e in _attackers(u): cells.append(e.pos)
	if cells.size(): board.mark("preview", cells, Color(1, 0.2, 0.15), 1, 1.8, 1.0, 0.05)

## 心力 HUD：先按这一局的参数对齐格子数（遗物可能改了上限，B2），再刷新数值
func _hud_heart(v: int, preview_cost := 0) -> void:
	hud.set_heart_rules(s.params)
	hud.set_heart(v, preview_cost)
