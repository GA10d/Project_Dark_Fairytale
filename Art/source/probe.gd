extends "res://scripts/main.gd"
# Isolated visual regression harness. Never copied to overlay.
func _test_step(step: String, dir: String) -> void:
	var a := step.split(":")
	match a[0]:
		"impact":
			var seen:Dictionary={}
			var capture:=func():
				var plate:=sfx.rect.get_node_or_null("MetamorphosisImpact") as ColorRect
				if not plate or plate.self_modulate.a<.5 or plate.is_queued_for_deletion():return
				var inverse:bool=plate.material.get_shader_parameter("afterimage")==true
				var key:="impact-echo" if inverse else "impact-cut"
				if seen.has(key):return
				seen[key]=true
				get_viewport().get_texture().get_image().save_png(dir.path_join(key+".png"))
				print("SHOT ",key)
			RenderingServer.frame_post_draw.connect(capture)
		"rotate":
			rig._rot(90.)
			await get_tree().create_timer(.7).timeout
		"frame":
			await rig.focus(Vector3(float(a[1]),float(a[2]),float(a[3])),float(a[4]),.3,float(a[5]),float(a[6]))
		"home":
			await rig.restore(.4)
		"result":
			hud.show_result(a[1]=="win",level_i==2)
			await get_tree().create_timer(1.3).timeout
		"retry":
			for b in hud.find_children("*","Button",true,false):
				if b.text=="再试一次":
					b.pressed.emit()
					break
			await get_tree().create_timer(.6).timeout
		"close":
			hud.clear_overlay()
		"aim":
			var u=_hero(a[1])
			_select(u.uid)
			var list:=_skills_of(u)
			for i in list.size():
				if list[i]["name"]==a[2]: _on_skill(i)
			hover=Vector2i(int(a[3]),int(a[4]))
			_on_hover(hover)
			if _target_for(hover)==null: push_error("Invalid aim ",step)
		"enter":
			for b in hud.find_children("*","Button",true,false):
				if b.text.begins_with("进入"):
					if b.disabled: push_error("enter disabled")
					else: b.pressed.emit()
					break
			await get_tree().create_timer(4.7).timeout
			print("PHASE ",phase," ",hero_kinds)
		"pick":
			var cards=hud.find_children("Picked","PanelContainer",true,false)
			var b:=cards[int(a[1])].get_parent() as Button
			b.pressed.emit()
			await get_tree().process_frame
		"water":
			var count:=0
			for c in board.terrain:
				var item:Node3D=board.terrain[c]
				if not item.has_meta("pool"):continue
				var mat:=item.get_node("Surface").material_override as ShaderMaterial
				var i:=0
				for d in Rules.D4+Rules.DG:
					var e:=1 if s.g(c+d)=="水洼" else (2 if s.g(c+d)=="毒池" else 0)
					var mask:Vector4=mat.get_shader_parameter("sides" if i<4 else "corners")
					if mask[i%4]!=e:push_error("stale neighbour ",c,d)
					i+=1
					count+=1
			print("PASS shore neighbours ",count)
		"stage":
			# Art-direction frame on a test layout. Same shaders, UI, characters, lights and tile units.
			for unit in s.alive_units("enemy"):
				views[unit.uid].queue_free()
				views.erase(unit.uid)
				unit.alive=false
			for c in board.terrain.keys():
				s.ground.erase(c)
				board.set_ground(c,"",false)
			for c in board.props:
				board.props[c].visible=c in [Vector2i(0,0),Vector2i(7,0),Vector2i(6,0),Vector2i(7,6),Vector2i(0,6),Vector2i(1,0)]
				if not board.props[c].visible: s.props.erase(c)
			for c in [Vector2i(5,5),Vector2i(5,1)]:
				var foe:=s.add_unit("lamplighter","enemy",c)
				foe.facing=Vector2i(-1,1)
				_spawn_view(foe)
			for d in [["fire01",2,5,1,-2],["water01",4,6,0,-1],["poison01",0,3,1,0]]:
				var u=_hero(d[0])
				u.pos=Vector2i(d[1],d[2])
				views[u.uid].position=board.cell_pos(u.pos)
				views[u.uid].face(Vector2i(d[3],d[4]),true)
			for k in ["intent","spawn","hover","terrain","target","move","preview"]:board.clear_marks(k)
			_update_goal()
		"clean":
			for k in ["target","move","spawn","intent"]:board.clear_marks(k)
			hud.show_info(null,"")
		_:
			await super._test_step(step,dir)

