# 生成游戏图标（64x64，白色，游戏里按元素着色）
import os, math
OUT = os.path.join(os.path.dirname(__file__), "..", "..", "assets", "icons")
W = 'fill="#fff"'
S = 'fill="none" stroke="#fff" stroke-linecap="round" stroke-linejoin="round"'
def star(cx, cy, r1, r2, n, rot=-90):
    pts = []
    for i in range(n * 2):
        r = r1 if i % 2 == 0 else r2
        a = math.radians(rot + i * 180 / n)
        pts.append(f"{cx + r*math.cos(a):.1f},{cy + r*math.sin(a):.1f}")
    return f'<polygon points="{" ".join(pts)}" {W}/>'
FLAME = 'M32 4C36 16 50 22 50 38a18 18 0 0 1-36 0c0-8 4-13 8-17c0 6 3 9 6 10C26 20 28 12 32 4z'
DROP = 'M32 6C38 18 50 28 50 40a18 18 0 0 1-36 0C14 28 26 18 32 6z'
BOLT = 'M36 4L14 36h15l-5 24l26-34H35z'
CLOUD = 'M18 44a10 10 0 0 1 0-20a14 14 0 0 1 27-4a11 11 0 0 1 3 24z'
I = {
 # 资源 / 状态
 "heart": f'<path d="M32 4L54 26L32 60L10 26z" {W}/><path d="M10 26h44M32 4l-9 22l9 34l9-34z" {S} stroke-width="3" opacity=".45"/>',
 "shield": f'<path d="M32 4L54 12v18c0 15-10 25-22 30C20 55 10 45 10 30V12z" {W}/>',
 "burn": f'<path d="{FLAME}" {W}/>',
 "poison": f'<path d="{DROP}" {W}/><circle cx="26" cy="40" r="5" fill="#000" opacity=".55"/><circle cx="38" cy="36" r="3" fill="#000" opacity=".55"/><circle cx="34" cy="48" r="3.5" fill="#000" opacity=".55"/>',
 "wet": f'<path d="{DROP}" {W}/><path d="M24 40a8 8 0 0 0 8 8" {S} stroke-width="4" stroke="#000" opacity=".4"/>',
 "rage": f'<path d="M32 50C26 36 14 30 4 30c6-4 12-6 18-4C14 18 14 10 16 4c8 6 12 16 16 26c4-10 8-20 16-26c2 6 2 14-6 22c6-2 12 0 18 4c-10 0-22 6-28 20z" {W}/>',
 "move": f'<path d="M20 6c6 0 8 8 7 16s-4 12-8 12s-7-6-6-14s2-14 7-14z M18 38c5 0 7 3 7 7s-2 7-6 7s-6-3-6-7s1-7 5-7z" {W}/><path d="M44 12c6 0 8 8 7 16s-4 12-8 12s-7-6-6-14s2-14 7-14z M42 44c5 0 7 3 7 7s-2 7-6 7s-6-3-6-7s1-7 5-7z" {W} opacity=".6"/>',
 "act": star(32, 32, 28, 11, 4, -90),
 "skull": f'<path d="M32 4C18 4 8 14 8 28c0 8 4 13 9 16v12h30V44c5-3 9-8 9-16C56 14 46 4 32 4z" {W}/><circle cx="22" cy="30" r="7" fill="#000"/><circle cx="42" cy="30" r="7" fill="#000"/><path d="M32 38l-4 7h8z" fill="#000"/><path d="M26 50v6M32 50v6M38 50v6" stroke="#000" stroke-width="3"/>',
 "hourglass": f'<path d="M14 4h36v4c0 10-10 18-14 24c4 6 14 14 14 24v4H14v-4c0-10 10-18 14-24C24 26 14 18 14 8z" {W}/><path d="M22 52c4-6 16-6 20 0z M24 14h16c-2 6-6 9-8 12c-2-3-6-6-8-12z" fill="#000" opacity=".45"/>',
 "globe": f'<circle cx="32" cy="27" r="22" {W} opacity=".9"/><path d="M14 52h36l4 8H10z" {W}/><path d="M26 30c2-3 10-3 12 0v4H26z" fill="#000" opacity=".5"/><path d="M20 18c4-5 10-6 14-5" {S} stroke="#000" stroke-width="3" opacity=".35"/>',
 "moon": f'<path d="M40 6a26 26 0 1 0 18 40A22 22 0 0 1 40 6z" {W}/>' + star(18, 16, 6, 2.5, 4),
 "hp": f'<rect x="8" y="16" width="48" height="32" rx="6" {W}/>',
 # 技能类型
 "melee": f'<path d="M14 8l14 48M28 6l12 50M42 8l8 44" {S} stroke-width="7"/>',
 "shot": f'<path d="M6 32h40" {S} stroke-width="7"/><path d="M58 32L40 18v28z" {W}/>',
 "lob": f'<path d="M8 52C14 14 44 8 54 40" {S} stroke-width="6" stroke-dasharray="2 9"/><circle cx="54" cy="46" r="8" {W}/>',
 "area": star(32, 32, 28, 12, 8),
 "dir": f'<path d="M10 46c8-8 14-8 22 0s14 8 22 0M10 30c8-8 14-8 22 0s14 8 22 0M10 14c8-8 14-8 22 0s14 8 22 0" {S} stroke-width="6"/>',
 "self": f'<circle cx="32" cy="32" r="22" {S} stroke-width="6"/><circle cx="32" cy="32" r="8" {W}/>',
 "eye": f'<path d="M4 32C14 14 50 14 60 32C50 50 14 50 4 32z" {W}/><circle cx="32" cy="32" r="10" fill="#000"/><circle cx="32" cy="32" r="4" {W}/>',
 # 专属技能
 "moth": f'<path d="M32 18c-4-10-22-14-26-6c-4 8 6 18 18 20c-10 4-14 14-8 18c6 4 14-6 16-14c2 8 10 18 16 14c6-4 2-14-8-18c12-2 22-12 18-20c-4-8-22-4-26 6z" {W}/><path d="M32 16v34" stroke="#000" stroke-width="4"/>',
 "chrysalis": f'<path d="M32 4c12 6 18 18 18 30S42 56 32 60C22 56 14 46 14 34S20 10 32 4z" {W}/><path d="M22 22c6 4 14 4 20 0M20 34c8 4 16 4 24 0M24 46c5 3 11 3 16 0" {S} stroke="#000" stroke-width="3" opacity=".5"/>',
 "sweep": f'<path d="M8 46A30 30 0 0 1 56 22" {S} stroke-width="9"/><path d="M8 54A38 38 0 0 1 60 34" {S} stroke-width="4" opacity=".6"/>',
 "flare": f'<path d="M24 10c3 9 13 14 13 26a13 13 0 0 1-26 0c0-6 3-10 6-13c0 5 2 7 4 8c0-7 1-14 3-21z" {W}/><path d="M42 18c3 9 13 14 13 26a13 13 0 0 1-26 0" {W} opacity=".7"/>',
 "fist": f'<path d="M12 26c0-6 4-8 8-8h28c4 0 8 3 8 8v14c0 10-8 18-18 18H26c-8 0-14-6-14-14z" {W}/><path d="M22 18v14M32 18v14M42 18v14" stroke="#000" stroke-width="3" opacity=".5"/><path d="M4 8l8 6M60 6l-8 8M32 2v8" {S} stroke-width="4"/>',
 "fear": f'<path d="M4 32C14 16 50 16 60 32C50 48 14 48 4 32z" {W}/><circle cx="32" cy="32" r="9" fill="#000"/><path d="M8 10l10 8M56 10l-10 8M8 54l10-8M56 54l-10-8" {S} stroke-width="4"/>',
 "whisper": f'<path d="M10 22c10-10 34-10 44 0c-4 8-12 12-22 12S14 30 10 22z" {W}/><path d="M14 42c6 4 10 4 16 0M24 52c6 4 10 4 16 0M34 42c6 4 10 4 16 0" {S} stroke-width="4" opacity=".75"/>',
 "mouth": f'<path d="M6 32c10-14 42-14 52 0c-10 14-42 14-52 0z" {W}/><path d="M14 32c10-5 26-5 36 0c-10 6-26 6-36 0z" fill="#000" opacity=".7"/>',
 "scream": f'<ellipse cx="32" cy="34" rx="16" ry="20" {W}/><ellipse cx="32" cy="36" rx="9" ry="13" fill="#000" opacity=".7"/><path d="M6 20c-4 8-4 20 0 28M58 20c4 8 4 20 0 28" {S} stroke-width="4"/>',
 "gas": f'<path d="{CLOUD}" {W}/><circle cx="16" cy="54" r="4" {W} opacity=".6"/><circle cx="30" cy="56" r="3" {W} opacity=".6"/><circle cx="46" cy="54" r="5" {W} opacity=".6"/>',
 "bullet": f'<path d="M10 32c0-8 12-14 22-14h8l18 14l-18 14h-8c-10 0-22-6-22-14z" {W}/><path d="M2 24h8M2 40h8" {S} stroke-width="4" opacity=".6"/>',
 "wave": f'<path d="M4 44c6-14 16-22 26-22c-4 4-4 10 2 12c6 2 10-2 10-8c8 4 14 12 18 18c-6 4-12 6-20 6H4z" {W}/>',
 "vortex": f'<path d="M32 32m-4 0a4 4 0 1 1 8 0a10 10 0 0 1-18 2a14 14 0 0 1 26-10a20 20 0 0 1-6 28a26 26 0 0 1-34-12" {S} stroke-width="6"/>',
 "surf": f'<path d="M4 50c10-24 30-40 48-38c-10 4-14 12-12 18c2 8 12 8 16 2c2 8-2 18-12 22H4z" {W}/><path d="M4 58h56" {S} stroke-width="4"/>',
 "slap": f'<path d="M20 58V28l-8-10c-2-3 2-7 5-4l9 9V8c0-4 6-4 6 0v16V6c0-4 6-4 6 0v18V10c0-4 6-4 6 0v20c2-4 8-4 8 0l-4 14c-2 8-8 14-16 14z" {W}/>',
 "zap": f'<path d="{BOLT}" {W}/>',
 "cloud": f'<path d="{CLOUD}" {W}/><path d="M20 52l-3 8M32 52l-3 8M44 52l-3 8" {S} stroke-width="4" opacity=".7"/>',
 "storm": f'<path d="M14 36a9 9 0 0 1 0-18a12 12 0 0 1 24-3a10 10 0 0 1 3 21z" {W}/><path d="M34 34L22 50h9l-4 12l14-18h-9z" {W}/>',
 "discharge": f'<path d="M6 58L24 40l-6-2L40 18l-4-2L58 4" {S} stroke-width="6"/>',
 "thunder": f'<path d="M12 22a8 8 0 0 1 0-16a10 10 0 0 1 20-2a9 9 0 0 1 4 18z" {W} opacity=".75"/><path d="M30 20L18 42h10l-4 20l18-28h-10l6-14z" {W}/>',
 # 敌人意图
 "claw": f'<path d="M10 10c10 10 14 24 12 42M24 6c8 12 10 28 6 50M40 8c6 12 6 28 0 46" {S} stroke-width="6"/>',
 "web": f'<path d="M32 4v56M4 32h56M12 12l40 40M52 12L12 52" {S} stroke-width="3"/><path d="M32 14L45 19L50 32L45 45L32 50L19 45L14 32L19 19z M32 24L38 26L40 32L38 38L32 40L26 38L24 32L26 26z" {S} stroke-width="3"/>',
 "roll": f'<circle cx="38" cy="32" r="20" {W}/><path d="M38 12v40M24 18c8 8 8 20 0 28M52 18c-8 8-8 20 0 28" stroke="#000" stroke-width="3" opacity=".4"/><path d="M4 22h10M2 32h10M4 42h10" {S} stroke-width="4"/>',
 "lantern": f'<path d="M32 4v6M24 10h16l4 8v24l-4 8H24l-4-8V18z" {W}/><path d="M32 24c3 4 5 7 5 10a5 5 0 0 1-10 0c0-3 2-6 5-10z" fill="#000" opacity=".6"/><path d="M26 56h12" {S} stroke-width="4"/>',
 # 地形
 "grass": f'<path d="M14 58C14 40 10 28 4 20c8 4 14 16 16 30C20 30 22 16 30 6c-2 14-2 30 2 44C34 34 40 22 50 16c-6 10-8 26-8 42z" {W}/>',
 "fire": f'<path d="{FLAME}" {W}/>',
 "puddle": f'<ellipse cx="32" cy="44" rx="26" ry="12" {W}/><path d="{DROP}" {W} transform="translate(18 -2) scale(.45)"/>',
 "fog": f'<path d="M6 20h40M14 32h44M6 44h36M18 56h30" {S} stroke-width="6"/>',
 "pool": f'<ellipse cx="32" cy="46" rx="26" ry="12" {W}/><circle cx="24" cy="30" r="6" {W}/><circle cx="38" cy="22" r="4" {W}/><circle cx="42" cy="34" r="3" {W}/>',
 "thorns": f'<path d="M4 50c14-12 28-12 40-2c6 4 10 4 16 0M10 44l-4-10M24 38l2-12M38 40l6-10M50 50l8-6" {S} stroke-width="5"/>',
 "spawn": f'<path d="M32 60c-8-8-12-20-8-30c2-6 0-12-4-16c8 2 12 8 12 14c4-6 10-8 14-6c-6 4-6 10-4 16c4 10 0 18-10 22z" {W}/>',
 "arrow": f'<path d="M32 4L56 30H42v30H22V30H8z" {W}/>',
}
os.makedirs(OUT, exist_ok=True)
for k, body in I.items():
    with open(os.path.join(OUT, k + ".svg"), "w", encoding="utf-8") as f:
        f.write(f'<svg xmlns="http://www.w3.org/2000/svg" width="64" height="64" viewBox="0 0 64 64">{body}</svg>')
print(len(I), "icons")
