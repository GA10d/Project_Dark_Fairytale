// Surgical view transformations. Read only display code, emit files exclusively into overlay.
import fs from 'node:fs'
import path from 'node:path'
import {fileURLToPath} from 'node:url'
process.chdir(path.join(path.dirname(fileURLToPath(import.meta.url)),'..'))
const source=f=>fs.readFileSync((fs.existsSync('backup/original/'+f)?'backup/original/':'../Game/godot/')+f,'utf8').replaceAll('\r\n','\n')
import {pauseCompatible} from './pause_compat.mjs'
function compile(f,edits){
 let s=source(f)
 for(const [before,after] of edits){
  const old=s
  s=s.replace(before,after)
  if(old===s)throw Error('Unexpected upstream in '+f+' at '+before)
 }
 fs.writeFileSync('overlay/'+f,pauseCompatible(f,s))
}
const board=[
 ['var s: GState', 'var pointer := Vector2i(-99,-99)\nvar s: GState'.replace('\\\\n','\\n')],
 ['func clear_marks(layer: String) -> void:',`func clear_marks(layer: String) -> void:
	if layer=="hover":
		pointer=Vector2i(-99,-99)
		clear_marks("aim")
	if layer=="preview": clear_marks("aim")`],
 ['if not marks.has(layer): marks[layer] = []',`if layer=="hover" and cells.size()==1: pointer=cells[0]
	if layer=="preview" and s.in_bounds(pointer):
		var world:=get_parent()
		var skill:Dictionary=world.get("sel_skill")
		if skill.get("type")=="抛射" and world._target_for(pointer)!=null:
			var actor:=s.unit(world.get("sel_uid"))
			if actor and actor.pos!=pointer:
				var start:=cell_pos(actor.pos,.84)
				var end:=cell_pos(pointer,.17)
				var delta:Vector3=(end-start).normalized()
				add_label("aim",preload("res://night/aim.gd").arc(start+delta*.21,end-delta*.27))
	if not marks.has(layer): marks[layer] = []`],
 [/var n := Models.make\(model\)[\s\S]*?add_child\(n\)/,'var n := preload("res://night/props.gd").place(s.w,c,model,cell_pos(c))\n\tadd_child(n)'],
 ['"高草": return _grass(110, 0.62','"高草": return _grass(74, 0.44'],
 ['"低草": return _grass(70, 0.24','"低草": return _grass(48, 0.157'],
 [/var mm := MultiMesh.new\(\)[\s\S]*?# 漂浮灰尘/,`var stage := preload("res://night/stage.gd").new()
	add_child(stage)
	stage.build(s.w)
	# 漂浮灰尘`],
 ['灰白格子','连续地板'],
]
const cam=[
 ['## 镜头：斜 45° 俯视','## 镜头：俯视'],
 ['var off := b * Vector3(0, 0, dist)',`var off := b * Vector3(0, 0, dist)
	if not cine and not home.is_empty():
		target = Vector3(0,.15,.88).rotated(Vector3.UP,deg_to_rad(yaw))
		home["target"] = target`],
 ['var yaw := 45.0','var yaw := 23.0'],
 ['var pitch := -52.0','var pitch := -39.0'],
 ['dist = 6.5 + max(w, h) * 0.95','dist = 2.6 + max(w, h) * 1.765'],
 ['target = Vector3(0, 0, 0.4)','target = Vector3(0, 0.15, 0.88).rotated(Vector3.UP,deg_to_rad(yaw))']
]
const grade=[
 ['uniform float grain = 0.035;', 'uniform float grain = 0.009;'],
 ['uniform float vignette = 0.38;', 'uniform float vignette = 0.264;'],
 ['c *= 1.0 - vignette',`// Keep the black point cool and softly roll warm highlights.
	c += (1.0 - smoothstep(0.01,0.42,l)) * vec3(0.009, 0.013, 0.023);
	c += smoothstep(0.55,1.,l) * vec3(0.014, 0.003, -0.008);
	c *= 1.0 - vignette`]
]
import {hud,unit} from './hud.mjs'
compile('scripts/view/hud.gd',hud)
compile('scripts/view/unit_view.gd',unit)
compile('scripts/view/cam_rig.gd',cam)
import {banks,water} from './water.mjs'
import {terrain,effects} from './effects.mjs'
compile('scripts/view/board_view.gd',[...board,...terrain,...banks])
for (const [name,edits] of Object.entries({...effects,liquid:water})) compile('shaders/'+name+'.gdshader',edits)
compile('shaders/screen_fx.gdshader',grade)
compile('scripts/view/show.gd',[
 ['\tm.sfx.impact_frames(3, 0.05, m.rig.screen_uv(to + Vector3(0, 0.8, 0)))\n',''],
 ['var wt := v.create_tween()', 'preload("res://night/metamorphosis.gd").play(m.sfx,v)\n\tvar wt := v.create_tween()']
])

