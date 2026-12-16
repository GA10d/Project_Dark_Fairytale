// Build an isolated Godot project with engine assets, no links or writes to Game.
import fs from 'node:fs'
import path from 'node:path'
import {fileURLToPath} from 'node:url'
process.chdir(path.join(path.dirname(fileURLToPath(import.meta.url)),'..'))
const game='../Game/godot'
if(fs.existsSync('lab') && fs.realpathSync('lab')!==path.resolve('lab')) throw Error('lab cannot be a junction')
const put=(f,root)=>fs.cpSync(root+'/'+f,'lab/'+f,{recursive:true,filter:p=>!p.endsWith('.import')&&!p.includes('_preview')})
if (!fs.existsSync('lab/project.godot')||process.argv.includes('--refresh')){
 for(const dir of ['assets','scenes','scripts','shaders','data','project.godot']) put(dir,game)
}
for(const dir of fs.readdirSync('overlay')) put(dir,'overlay')
for(const f of ['probe.gd','probe.tscn','gallery.gd','gallery.tscn']) if(fs.existsSync('source/'+f))fs.copyFileSync('source/'+f,'lab/'+f)
console.log('Staged',path.resolve('lab'))

