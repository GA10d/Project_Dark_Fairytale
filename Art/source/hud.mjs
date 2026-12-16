export const hud=[
 ['for c in skill_bar.get_children(): c.queue_free()',`for c in skill_bar.get_children():
		c.hide()
		c.queue_free()`],
 ['skill_bar.reset_size()',`skill_bar.reset_size()
	skill_bar.size.x=skill_bar.get_combined_minimum_size().x`],
 ['root.add_child(skill_bar)',`root.add_child(skill_bar)
	skill_bar.minimum_size_changed.connect(_layout.call_deferred)`],
 ['col if on else Color(0.3, 0.3, 0.35, 0.5)','Color("d9af71") if on else Color("475367")'],
 ['26, col.lightened(0.25)','23, Color("f5e6ca")'],
 ['var col: Color = sk["col"]','var col: Color = sk["col"].lerp(Color("f1c98a"), .33)'],
 [/const HERO_NAME := .*/, 'const HERO_NAME := {"fire01":"天蛾人", "poison01":"噤声婆", "water01":"溺水童灵", "elec01":"发条兔"}'],
 ['func _icon(',`func _portrait(kind: String, width: int) -> TextureRect:
	var im := TextureRect.new()
	var atlas := AtlasTexture.new()
	atlas.atlas = preload("res://night/guardians.png")
	var size := atlas.atlas.get_size() * .5
	var idx := ["fire01","poison01","water01","elec01"].find(kind)
	atlas.region = Rect2(size * Vector2(idx % 2, floori(idx / 2.0)) + Vector2(3,3), size - Vector2(6,6))
	atlas.filter_clip = true
	im.texture = atlas
	im.custom_minimum_size = Vector2(width,width)
	im.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	im.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	im.mouse_filter = Control.MOUSE_FILTER_IGNORE
	im.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
	return im

func _icon(`],
 ['var ic := _icon(HERO_ICON[u.kind], 44, col if u.alive else Color(0.3, 0.3, 0.3))','var ic := _portrait(u.kind, 52)\n\t\tic.modulate = Color.WHITE if u.alive else Color(0.3,0.3,0.3)'],
 ['cv.add_child(_icon(HERO_ICON[k], 84, col))',`cv.add_child(_portrait(k, 252))
		var seal := HBoxContainer.new()
		seal.mouse_filter = Control.MOUSE_FILTER_IGNORE
		seal.alignment = BoxContainer.ALIGNMENT_CENTER
		seal.add_child(_icon(HERO_ICON[k], 22, col))
		cv.add_child(seal)`],
 ['cv.add_child(nl)','seal.add_child(nl)'],
 ['v.position = Vector2(-430, -220)','v.position = Vector2(-599, -301)'],
 ['Vector2(860, 440)','Vector2(1198, 602)'],
 ['Vector2(170, 210)','Vector2(272, 362)'],
 ['v.add_child(head)\n\tvar row := HBoxContainer.new()',`v.add_child(head)
	var hint := _label("选择三位守护者", 19, Color("b2becc"))
	hint.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	v.add_child(hint)
	var row := HBoxContainer.new()`],
 ['cards[k].modulate = Color.WHITE if on else Color(0.6, 0.6, 0.65)','cards[k].modulate = Color.WHITE if on else Color(0.56,0.59,0.68)\n\t\t\tcards[k].get_node("Picked").visible = on'],
 ['cards[k] = b',`var pick := PanelContainer.new()
		pick.name = "Picked"
		pick.mouse_filter = Control.MOUSE_FILTER_IGNORE
		pick.add_theme_stylebox_override("panel", panel_style(.96, 3, Color("bd985d")))
		pick.position = Vector2(210,22)
		pick.add_child(_icon("act",19,Color("ffd18a")))
		b.add_child(pick)
		cards[k] = b`],
 ['go.text = "  ▶  "', 'go.text = "进入房间    ›"'],
 ['go.add_theme_font_size_override("font_size", 34)','go.add_theme_font_size_override("font_size", 22)'],
 ['b.text = "  ▶  " if win and not last_level else "  ↻  "','b.text = ("下一夜    ›" if not last_level else "回到第一夜") if win else "再试一次"'],
 ['b.add_theme_font_size_override("font_size", 34)','b.add_theme_font_size_override("font_size", 22)'],
 ['var o := _overlay_base(0.7)','var o := _overlay_base(1.)'],
 ['(overlay as ColorRect).color = Color(0.02, 0.015, 0.03, alpha)',`(overlay as ColorRect).color = Color(1, 1, 1, alpha)
	var dusk := ShaderMaterial.new()
	dusk.shader = preload("res://night/dusk.gdshader")
	overlay.material = dusk`],
 ['var o := _overlay_base(0.0)','var o := _overlay_base(0.0)\n\t(o.material as ShaderMaterial).set_shader_parameter("dawn",1.0 if win else 0.0)'],
 ['Color(0.35, 0.1, 0.12, 0.95), Color(1, 0.5, 0.4, 0.8)','Color("643e23"), Color("efbd72")'],
 ['Color(0.5, 0.14, 0.16, 1), Color(1, 0.7, 0.6, 1)','Color("8b5325"), Color("ffdfa8")'],
 ['Color(0.05, 0.045, 0.06, alpha)','Color(0.039, 0.063, 0.096, minf(alpha+.1, .97))'],
 [/sb.set_corner_radius_all\(radius\)/g,'sb.set_corner_radius_all(mini(radius, 6))'],
 ['sb.set_border_width_all(3)','sb.set_border_width_all(2 if border.a > .8 else 1)'],
 ['sb.bg_color = bg','sb.bg_color = bg.lerp(Color(0.025,0.050,0.098,0.93),0.29)'],
 ['"outline_size", 6','"outline_size", 2'],
 ['title_label = _label("", 18, Color(0.8, 0.78, 0.9))','title_label = _label("", 18, Color("f9d8a1"))'],
 ['Color(0.75, 0.8, 1.0)','Color("ffda99")'],
 ['Vector2(300, 0)','Vector2(232, 0)'],
 ['"heart", 34','"heart", 26'],['Vector2(17, 17)','Vector2(13, 13)'],
 ['Color(1.0, 0.35, 0.45) if on else Color(0.22, 0.18, 0.26)','Color("ff9b68") if on else Color("534556")'],
 ['sz.y - 128','sz.y - 119'],['sz.y - 112','sz.y - 104'],
 ['Vector2(sz.x - 124, sz.y - 124)','Vector2(sz.x - 193, sz.y - 89)'],
 ['Vector2(96, 96)','Vector2(164, 58)\n\tend_btn.text = "结束回合"\n\tend_btn.add_theme_font_size_override("font_size",19)\n\tend_btn.add_theme_color_override("icon_normal_color", Color("ffcf87"))\n\tend_btn.add_theme_color_override("font_color",Color("ffdc9c"))'],
 ['Color(0.12, 0.12, 0.2, 0.9), Color(0.5, 0.55, 0.9, 0.5)','Color("141921"), Color("b78b4d")'],
 ['end_btn.remove_theme_color_override("icon_normal_color")','end_btn.add_theme_color_override("icon_normal_color", Color("ffcf87"))'],
 ['Vector2(92, 104)','Vector2(88, 99)'],['Vector2(78, 78)','Vector2(67, 67)'],
 ['"separation", 14','"separation", 10'],
 ['b.add_theme_color_override("icon_normal_color", col)','b.add_theme_color_override("icon_normal_color", col.lightened(.24))'],
 ['Color(1, 1, 1, 0.35))\n\t\tif sk["cost"] == 0','Color(1, .93, .8, .83))\n\t\tif sk["cost"] == 0'],
 [/Color\(0.35, 0.95, 0.5\)/g,'Color("50d8bd")'],
 ['Color(0, 0, 0, 0.55)','Color(.02, .04, .067, .79)'],
 ['Color(0.92, 0.88, 1.0)','Color("faedda")']
]
export const unit=[
 ['"Pole", "Glass"]:', '"Pole", "Glass", "Sleeper", "Leg_1","Leg_2","Leg_3","Leg_4","Leg_5","Leg_6","Leg_7","Leg_8"]:'],
 ['if sl: sl.position.y += sin(t * 1.2) * 0.0003','if sl: sl.position.y = rest["Sleeper"].origin.y + sin(t * 1.2) * .007'],
 ['p.y = sin(k * PI) * (0.08 if kind != "crawler" else 0.02)',`var step := sin(k * PI)
			var stride := step * (-1. if i%2==0 else 1.)
			p.y = step * (.023 if kind in ["crawler","spitter","poison01","water01"] else .046)
			match kind:
				"crawler","spitter":
					for leg in (6 if kind=="crawler" else 8):
						var gait := stride * (-1. if leg%2==0 else 1.)
						_sway("Leg_%d"%(leg+1),Vector3(0,gait*.21,gait*.14))
				"fire01","lamplighter","elec01":
					_sway("LegL",Vector3(stride*.41,0.,0.))
					_sway("LegR",Vector3(-stride*.41,0.,0.))
					_sway("Cloak",Vector3(step*.13,stride*.09,0.))
					_sway("Lantern",Vector3(stride*.23,0.,step*.11))
				"water01":
					_sway("Tentacles",Vector3(step*.25,0.,stride*.08))
				"poison01":
					_sway("Head",Vector3(step*.042,stride*.085,0.))`],
 ['var w := 0.11','var w := 0.093'],
 ['Color(0.35, 0.95, 0.5)','Color("24bba8")'],
 ['Color(0.95, 0.25, 0.25)','Color("d74649")'],
 ['0.0016 if i < max_hp else 0.0022','0.00081 if i < max_hp else 0.0011'],
 ['"lamplighter": 1.3','"lamplighter": 1.52'],
 ['"crawler": 0.5','"crawler": 0.56'],
 ['"elec01": 0.95','"elec01": 1.09'],
 ['var ring := MeshInstance3D.new()',`if kind in ["fire01","lamplighter","globe"]:
		var socket := part("Sleeper" if kind == "globe" else "LanternCore")
		if socket:
			var spill := OmniLight3D.new()
			spill.position.y = .09
			spill.light_color = Color("ff993f")
			spill.light_energy = .24 if kind == "globe" else .12
			spill.omni_range = .85
			socket.add_child(spill)
	var footprint := MeshInstance3D.new()
	var flat := PlaneMesh.new()
	flat.size = Vector2(1.055,1.11)
	footprint.mesh = flat
	var contact := ShaderMaterial.new()
	contact.shader = preload("res://night/contact.gdshader")
	footprint.material_override = contact
	footprint.position.y = .013
	footprint.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(footprint)
	var ring := MeshInstance3D.new()`],
 ['"mode": 1, "strength": 0.9','"mode": 1, "strength": 0.51']
]
