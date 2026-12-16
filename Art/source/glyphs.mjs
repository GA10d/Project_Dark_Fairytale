// 64 unit silhouette masters. SVGs are tinted at draw time by Icons.tex.
import fs from 'node:fs'
import {fileURLToPath} from 'node:url'
process.chdir(fileURLToPath(new URL('..',import.meta.url)))
const outline=(d,w=3.6)=>'<path stroke="#fff" stroke-width="'+w+'" stroke-linecap="round" stroke-linejoin="round" fill="none" d="'+d+'"/>'
const flat=(d,c='#fff')=>'<path fill="'+c+'" fill-rule="evenodd" d="'+d+'"/>'
const diamond=(x,y,r)=>flat('M'+x+' '+(y-r)+'l'+r*.62+' '+r+' -'+r*.62+' '+r+' -'+r*.62+' -'+r+'Z')
const ring=(x,y,r,w=3)=>'<circle cx="'+x+'" cy="'+y+'" r="'+r+'" fill="none" stroke-width="'+w+'" stroke="#fff"/>'
const dot=(x,y,r)=>'<circle cx="'+x+'" cy="'+y+'" r="'+r+'" fill="#fff"/>'
const repeat=(n,o)=>Array.from({length:n},(_,i)=>'<g transform="rotate('+360*i/n+' 32 32)">'+o+'</g>').join('')
const mirror=o=>o+'<g transform="translate(64 0) scale(-1 1)">'+o+'</g>'
const flame=flat('M32 60C12 58 4 42 17 23L20 35Q38 16 27 3Q46 10 42 33L51 21Q66 51 32 60ZM31 54Q43 53 40 38L34 44L31 33Q18 49 31 54Z')
const drop=flat('M32 3C29 16 12 29 12 40A20 20 0 1 0 52 40Q52 30 32 3ZM25 31C15 42 23 54 33 51Q24 45 25 31Z')
const cloud=outline('M15 44C1 42 3 24 16 24C17 3 46 5 45 23C60 20 64 40 50 44H15Z',5)
const moon=flat('M45 5A27 27 0 1 0 58 43C28 53 17 18 45 5Z')+diamond(46,25,9)+diamond(55,16,4)
const skull=flat('M20 58L18 48L9 43L7 25L14 13L26 6L40 6L54 15L58 28L54 44L45 48L42 58H38V50H34V58H30V50H26V58ZM16 24L17 35L25 39L29 31ZM48 24L47 35L39 39L35 31ZM32 37L28 45H36Z')
const lip=outline('M4 32L22 18L32 20L42 18L60 32L40 46L24 46Z M6 32H58')
const g={
 hp:flat('M2 11H62V53H2Z','#080c13')+flat('M8 17H56V47H8Z'),
 act:diamond(32,32,27)+diamond(13,34,9)+diamond(51,34,9),
 moon, skull,
 hourglass:outline('M12 6H52M12 58H52M16 10Q17 27 31 32Q16 41 16 54M48 10Q47 27 33 32Q48 41 48 54',4)+flat('M22 16H42L32 27ZM21 52L32 43L43 52Z'),
 heart:flat('M32 2L55 25L32 62L9 25ZM32 11L20 24L32 48L44 24Z')+diamond(32,27,11),
 shield:flat('M32 3L56 13L53 39L32 61L11 39L8 13ZM32 10V53L47 36L50 17Z'),
 globe:ring(32,28,22,4)+diamond(31,27,14)+diamond(42,20,5)+outline('M16 48L11 58H53L48 48'),
 move:flat('M5 11L25 32L5 53L17 53L38 32L17 11ZM28 11L47 32L28 53L39 53L60 32L39 11Z'),
 arrow:flat('M32 2L58 34L37 25L35 61H29L27 25L6 34Z'),
 dir:flat('M9 25H36L28 9L61 32L28 55L36 39H9Z'),
 self:ring(32,32,23)+diamond(32,32,17),
 area:repeat(4,outline('M8 22V8H22 M32 14V24'))+diamond(32,32,6),
 fire:flame,burn:flame+diamond(14,14,7)+diamond(50,8,5),wet:drop,
 moth:mirror(flat('M30 25Q16 10 2 9L6 29L17 35L9 40L14 55L24 50L30 35ZM19 20L25 27L19 32L12 25Z')+outline('M30 25Q32 16 24 9',2.8))+diamond(32,35,17),
 flare:flat('M32 2L37 22L51 13L44 27L63 32L42 38L52 53L36 43L32 62L27 43L12 54L19 37L2 32L21 27L10 12L26 22ZM32 21L23 32L32 43L41 32Z'),
 chrysalis:outline('M32 4C5 20 17 52 32 60C48 50 59 20 32 4ZM19 21L44 39M17 31L39 49M22 15L45 29M32 22L42 15M30 31L44 22M24 37L45 29'),
 fist:flat('M10 32V16L18 13L20 29H23L22 9L30 8L32 27H35L34 9L42 11L44 29H47L46 14L54 18L55 37L46 48V57H20L18 47L6 35L7 28L20 35L35 32L36 38L22 42Z'),
 fear:flat('M10 6L32 15L54 6L55 29L47 49L32 61L17 49L9 29ZM16 22L18 31L29 33ZM48 22L46 31L35 33ZM32 37Q22 40 25 47L32 44L39 47Q40 39 32 37Z'),
 rage:mirror(flat('M31 52L19 43L8 21L3 5L26 26L21 9L31 21V35L15 28L31 42Z'))+diamond(32,53,8),
 sweep:flat('M3 47Q27 33 32 5L35 22L44 11Q42 36 3 47ZM13 54Q44 42 47 22L58 16Q51 49 13 54Z'),
 whisper:lip+outline('M12 51Q34 59 53 51M22 10Q33 6 43 10',2.6),
 mouth:flat('M2 32Q28 2 62 32Q30 64 2 32ZM12 32L22 38L24 32L30 41L39 32L41 38L52 32L42 26L40 32L33 22L26 32L23 25Z'),
 scream:ring(32,32,11,6)+mirror(outline('M17 17Q2 32 17 47M12 8Q-7 32 12 56',3.5)),
 gas:outline('M9 43Q-1 34 14 26Q9 11 28 12C47 9 51 35 34 35Q22 34 29 25M48 24C64 27 62 45 49 46H26',4)+dot(15,53,4)+dot(44,54,3),
 poison:flat('M29 3L17 24Q-2 58 31 59Q67 57 48 26L42 18L38 27ZM19 37A6 6 0 1 0 31 37A6 6 0 1 0 19 37ZM35 43A5 5 0 1 0 45 43A5 5 0 1 0 35 43Z')+dot(48,9,5),
 pool:outline('M18 29C-7 35 4 52 30 52S72 38 46 29M21 39Q31 45 43 39')+ring(24,22,6)+dot(40,12,5)+dot(37,29,3),
 puddle:outline('M23 28C-8 34 0 54 32 54S72 34 41 28M19 36Q13 43 32 43T44 36')+diamond(32,24,12),
 wave:flat('M3 48C20 48 23 14 42 14Q57 13 60 32C48 18 33 40 56 48Q38 56 30 41Q21 56 3 48Z')+dot(17,20,4)+dot(26,10,3),
 surf:outline('M4 46Q15 45 24 29Q40 0 56 20Q62 29 52 32Q41 32 47 24M10 53Q25 55 32 44L53 48')+flat('M30 32L42 40L59 38L37 29Z'),
 vortex:repeat(3,flat('M30 28Q40 8 60 21Q38-4 22 22L23 36Z'))+dot(32,32,5),
 bullet:flat('M5 57Q17 39 18 24Q23 4 43 7Q61 11 56 29Q51 44 30 46ZM42 13Q27 12 26 28Q32 19 42 13Z')+outline('M8 35L4 43M25 54L17 60'),
 slap:flat('M21 58L18 45L6 31L11 26L21 35L15 13L22 10L28 30L26 5L34 5L36 28L40 8L47 10L44 31L51 17L57 20L49 45L42 58Z'),
 zap:flat('M34 4H54L36 26H53L15 62L27 36H10Z'),
 cloud:cloud+outline('M20 55H44'),
 storm:outline('M19 39C2 39 3 20 18 20Q29-2 45 18Q62 18 57 36L46 38')+flat('M30 24H44L34 37H44L21 61L27 43H18Z'),
 discharge:repeat(4,flat('M30 25L20 13L29 14L25 2L41 18L32 17L35 25Z'))+diamond(32,32,6),
 thunder:flat('M38 3H52L35 21H48L24 48L29 29H17Z')+outline('M5 42L14 47M50 47L59 42M10 56Q31 49 54 56'),
 fog:outline('M5 25H29C42 25 39 8 27 13M14 35H52Q65 34 54 23M5 45H38Q52 44 46 54M53 45H60',4.4),
 grass:flat('M29 57Q20 29 3 16Q21 18 30 36Q27 18 39 5Q35 22 38 34Q45 19 61 19Q44 30 38 57Z'),
 thorns:flat('M9 60L21 36L4 33L23 29L18 11L29 23L45 3L40 22L58 16L36 31L33 47L29 38ZM40 58L49 44L44 39L55 34L61 24L57 48L52 47Z'),
 web:repeat(6,outline('M32 32V4M32 10Q38 20 51 21M32 20Q36 25 42 26',3)),
 claw:flat('M6 46L12 18L24 9ZM17 56L29 17L41 7ZM34 53L47 18L58 14Z'),
 lantern:outline('M14 20H50L44 50H20ZM12 56H52M13 20L32 8L51 20M32 4V8')+diamond(32,35,12),
 roll:ring(34,32,21,4)+outline('M8 16H17M3 30H12M8 46H19M33 19Q51 26 42 39Q35 48 27 37Q22 27 34 27L36 33'),
 spawn:flat('M7 8L34 23L22 4L47 22L39 28L58 56L29 40L34 59L15 35L24 31Z')+diamond(52,14,9),
 eye:outline('M3 32Q32-3 61 32Q32 67 3 32Z')+ring(32,32,11)+diamond(32,32,8),
 shot:flat('M4 21H38L29 10L61 27L29 45L38 33H4Z')+outline('M6 42H24M11 51H19'),
 lob:outline('M5 46Q21-14 51 35M40 32L53 41L57 25M32 53H60'),
 melee:flat('M55 5L53 20L22 48L16 42L44 10Z')+outline('M8 32L31 55M6 58L17 46',5)
}
const files=fs.readdirSync('../Game/godot/assets/icons').filter(n=>n.endsWith('.svg'))
for (const f of files){
 const k=f.slice(0,-4)
 if(!g[k])throw Error('Missing '+f)
 fs.writeFileSync('overlay/assets/icons/'+f,'<svg xmlns="http://www.w3.org/2000/svg" width="64" height="64" viewBox="0 0 64 64">'+g[k]+'</svg>\n')
}
console.log(files.length+' original 64-unit SVGs')

