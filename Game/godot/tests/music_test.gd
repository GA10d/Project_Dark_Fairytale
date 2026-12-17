extends Node
## 背景音乐（策划案 33）的回归测试：每首曲子的分轨都在、一样长、能循环；每个房子、Boss、终局 Boss 选对曲子；
## 换曲时旧的一组淡出后被释放；stinger 按曲子的调升降。
## 运行：Godot --headless --path Game/godot res://tests/music_test.tscn

var fails := 0
var passes := 0

func _ready() -> void:
	run.call_deferred()

func ok(cond: bool, what: String) -> bool:
	if cond: passes += 1
	else:
		fails += 1
		print("FAIL ", what)
	return cond

func run() -> void:
	test_files()
	test_choice()
	await test_switch()
	print("MUSIC_TEST pass=%d fail=%d" % [passes, fails])
	print("MUSIC_RESULT ", "FAIL" if fails > 0 else "PASS")
	get_tree().quit(1 if fails > 0 else 0)

func test_files() -> void:
	ok(Audio.themes.size() >= 16, "themes listed: %d" % Audio.themes.size())
	var battle_roles := ["lead", "pad", "pulse", "bass", "high", "drums", "h_fire", "h_poison", "h_water", "h_elec"]
	for id in Audio.themes:
		var T: Dictionary = Audio.themes[id]
		var stems: Dictionary = T["stems"]
		var want: Array = battle_roles if T["kind"] == "battle" else ["lead", "pad", "color"]
		ok(want.all(func(r): return stems.has(r)), "%s has every role" % id)
		var secs := float(T["loop_samples"]) / 44100.0
		ok(is_equal_approx(secs, 16 * 4 * 60.0 / float(T["bpm"])), "%s loop = 16 bars" % id)
		ok(absi(int(T["shift"])) <= 3, "%s within 3 semitones of D" % id)
		for r in stems:
			var st = load(str(stems[r]))
			if not ok(st != null, "%s/%s loads" % [id, r]): continue
			ok(absf(st.get_length() - secs) < 0.002, "%s/%s length %.3f vs %.3f" % [id, r, st.get_length(), secs])
	# 设置里的每个地方、每个房子都指向一首存在的曲子
	for place in Audio.cfg["places"]:
		ok(Audio.themes.has(Audio.theme_for_place(place)), "place %s -> theme" % place)
	for room in Expedition.ROOMS:
		ok(Audio.cfg["houses"].has(room) and Audio.themes.has(Audio.cfg["houses"][room]), "house %s has a theme" % room)
	for id in Audio.cfg.get("theme_levels", {}):
		ok(Audio.themes.has(id), "theme_levels %s exists" % id)

func test_choice() -> void:
	ok(Audio.theme_for_battle({"room_type": "kitchen", "goal": "sweep"}) == "kitchen", "kitchen fight")
	ok(Audio.theme_for_battle({"room_type": "kitchen", "goal": "boss"}) == "boss", "kitchen boss")
	ok(Audio.theme_for_battle({"room_type": "roof", "goal": "survive"}) == "roof", "roof fight")
	ok(Audio.theme_for_battle({"room_type": "roof", "goal": "boss"}) == "final", "roof boss = final")
	ok(Audio.theme_for_battle({"room_type": "backyard", "goal": "boss"}) == "final", "treehouse = final")
	ok(Audio.theme_for_battle({"room_type": "glitch", "goal": "boss"}) == "glitch", "glitch boss keeps glitch")
	ok(Audio.themes["glitch"]["stems"].has("glitch"), "glitch room has its glitch-noise stem")
	ok(Audio.theme_for_battle({"id": "nur_01", "goal": "sweep"}) == "nursery", "legacy level -> nursery")
	ok(Audio.theme_for_battle({"id": "boss_nursery", "goal": "boss"}) == "boss", "legacy boss map -> boss")

func test_switch() -> void:
	await get_tree().process_frame     # 前面加载分轨卡住的这一帧不算进计时器
	await get_tree().process_frame
	Audio.play_place("corridor")
	ok(Audio.theme == "corridor" and Audio.players.size() == 3, "corridor plays 3 stems")
	ok(Audio.players.values().all(func(p): return p.playing), "all stems playing")
	Audio.set_intensity(3)
	ok(Audio.intensity == 3 and Audio.target["lead"] > 0.0, "calm theme clamps intensity to its only level")
	Audio.hero_cue("fire01")
	ok(not Audio.players.has("h_fire"), "no hero layer in a calm theme")
	await get_tree().create_timer(1.0).timeout
	Audio.play_battle({"room_type": "basement", "goal": "sweep"})
	ok(Audio.theme == "basement" and Audio.players.size() == 10, "basement plays 10 stems")
	ok(Audio.fading.size() == 1, "corridor fading out")
	ok(Audio.bpm == 75.0 and Audio.shift == -1, "basement grid")
	Audio.set_intensity(4)
	ok(Audio.target["drums"] == 1.0 and Audio.target["lead"] == 0.0, "intensity 4 mix")
	Audio.play_battle({"room_type": "basement", "goal": "sweep"})
	ok(Audio.fading.size() == 1, "same theme: no restart")
	await get_tree().create_timer(float(Audio.cfg["fade_out"]) + 0.5).timeout
	Audio.play_battle({"room_type": "glitch", "goal": "sweep"})
	Audio.set_intensity(0)
	ok(Audio.players.size() == 11 and Audio.target["glitch"] > 0.0, "glitch noises play from intensity 0")
	Audio.play_battle({"room_type": "basement", "goal": "sweep"})
	Audio.set_intensity(4)
	await get_tree().create_timer(float(Audio.cfg["fade_out"]) + 0.5).timeout
	ok(Audio.fading.is_empty(), "old theme freed after the fade")
	var playing := Audio.players.values().filter(func(p): return p.playing).size()
	ok(playing == 10, "basement still playing (%d)" % playing)
	# 刚开始就被换掉的曲子直接停，不淡出（安全屋一进来就被标题盖掉）
	Audio.play_place("safehouse")
	Audio.play_place("title")
	ok(Audio.theme == "title" and Audio.fading.size() == 1, "instant replace leaves only the basement fading")
