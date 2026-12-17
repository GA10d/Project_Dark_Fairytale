extends Control
## 界面弹窗截图（自查用，策划案 37）：单场结算、通关 / 梦碎、回合横幅、暂停菜单、设置、帮助、提示卡。
## 运行：xvfb-run -a -s "-screen 0 1600x900x24" godot --path Game/godot --rendering-driver opengl3 res://tests/ui_shots.tscn
## 输出到 Game/_shots/ui_*.png

var dir := ""

func shot(nm: String, wait := 0.9) -> void:
	await get_tree().create_timer(wait).timeout
	await RenderingServer.frame_post_draw
	get_viewport().get_texture().get_image().save_png(dir.path_join("ui_%s.png" % nm))
	print("SHOT ", nm)

func _ready() -> void:
	go.call_deferred()

func go() -> void:
	dir = ProjectSettings.globalize_path("res://").path_join("../_shots")
	DirAccess.make_dir_recursive_absolute(dir)
	Meta.profile = Profile.create("user://ui_shots_profile.json")
	set_anchors_preset(Control.PRESET_FULL_RECT)
	theme = UIKit.theme()
	var bg := ColorRect.new()
	bg.set_anchors_preset(Control.PRESET_FULL_RECT)
	var mat := ShaderMaterial.new()
	mat.shader = preload("res://night/dusk.gdshader")
	bg.material = mat
	add_child(bg)
	var hud := HUD.new()
	add_child(hud)
	await get_tree().process_frame
	hud.set_level("衣帽架 · 主卧", "boss", 0)
	hud.set_goal("20", Color("ffd18a"))
	hud.set_relics(["r_ember", "r_tooth_coin"], 90, 4, 7)
	hud.show_banner("敌人回合", "claw", Color(1.0, 0.45, 0.4), "它们动了", 30.0)
	await shot("banner_enemy", 0.6)
	hud.show_banner("你的回合", "moon", Color(1.0, 0.85, 0.55), "", 30.0)
	await shot("banner_you", 0.6)
	hud.banner.queue_free()
	hud.show_run_result(true, "衣帽架 · 主卧", [["calm", "倒地 1 次：安稳度 −1", "bad"], ["star", "经验：天蛾人 +1，噤声婆 +1", "good"], ["coin", "首领 +45 金", "gold"], ["calm", "以后每次出发，开局安稳度 +1", "good"]])
	await shot("run_result_win", 1.4)
	hud.show_run_result(false, "第二夜 · 浴室", [["calm", "主目标失败：安稳度 −1", "bad"]], false, true)
	await shot("run_result_retry", 1.4)
	hud.show_result(true, true, true)
	await shot("result_dawn", 1.4)
	hud.clear_overlay()
	var pm = preload("res://scripts/view/pause_menu.gd").new()
	pm.run_mode = true
	add_child(pm)
	pm.shade.theme = UIKit.theme()
	await get_tree().process_frame
	pm.shade.show()
	pm._display("pause")
	await shot("pause", 0.5)
	pm._display("settings")
	await shot("settings", 0.5)
	pm._display("help")
	await shot("help", 0.5)
	pm.shade.hide()
	var tl := TipLayer.install(self, Vector2(36, 150))
	await get_tree().process_frame
	tl._show_card("relic")
	await shot("tip_card", 0.6)
	get_tree().quit()
