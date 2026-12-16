// Install or restore only files listed in the art release manifest.
import fs from 'node:fs'
import path from 'node:path'
import crypto from 'node:crypto'
import {fileURLToPath} from 'node:url'
process.chdir(fileURLToPath(new URL('..',import.meta.url)))
const game='../Game/godot/',backup='backup/original/', manifest='preview/manifest.json'
const hash=p=>fs.existsSync(p)?crypto.createHash('sha256').update(fs.readFileSync(p)).digest('hex'):null
const copy=(a,b)=>{fs.mkdirSync(path.dirname(b),{recursive:true});fs.copyFileSync(a,b)}
const files=(dir)=>fs.readdirSync(dir,{withFileTypes:true}).flatMap(e=>e.isDirectory()?files(dir+'/'+e.name):[dir+'/'+e.name])
const mode=process.argv[2]||'--check'
if(!['--prepare','--check','--apply','--restore'].includes(mode)) throw Error('Unknown action')
if(mode==='--prepare'){
 if(fs.existsSync(manifest))throw Error('Manifest already exists')
 const records=files('overlay').sort().map(src=>{
  const file=src.slice(8)
  const before=hash(game+file)
  if(before)copy(game+file,backup+file)
  return {file,before,after:hash(src)}
 })
 fs.writeFileSync(manifest,JSON.stringify(records,null,2))
}
const records=JSON.parse(fs.readFileSync(manifest))
for(const r of records){
 if(r.file.includes('..')||path.isAbsolute(r.file)||r.file.includes('\\')) throw Error('Invalid path '+r.file)
 const actual=hash(game+r.file)
 if(actual!==r.before&&actual!==r.after) throw Error('Local modification '+r.file)
 if(hash('overlay/'+r.file)!==r.after||hash(backup+r.file)!==r.before) throw Error('Invalid package '+r.file)
}
for(const r of records){
 if(mode==='--apply' && hash(game+r.file)!==r.after)copy('overlay/'+r.file,game+r.file)
 if(mode==='--restore' && r.before && hash(game+r.file)!==r.before)copy(backup+r.file,game+r.file)
 if(mode==='--restore' && !r.before && hash(game+r.file)===r.after)fs.unlinkSync(game+r.file)
}
console.log(mode,records.length,'files;',records.filter(r=>hash(game+r.file)===r.after).length,'installed')

