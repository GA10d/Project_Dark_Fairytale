"""（旧版，已被 paint.py 取代：paint.py 出手绘厚涂风，和 guardians.png 一个路子）头像：shot.gd 拍透明底模型 → 这里加哥特窗底光、轮廓光、暗角，存 Game/godot/assets/portraits/<kind>.png。
运行：xvfb-run -a godot --path Game/godot --rendering-driver opengl3 -s Art/source/portraits/shot.gd -- frost01 wax01
      python3 Art/source/portraits/compose.py
"""
import sys, random, math, os
OUT = os.path.join(os.path.dirname(__file__), "../../../Game/godot/assets/portraits")
from PIL import Image, ImageDraw, ImageFilter, ImageEnhance
S = 627
def backdrop(col, seed):
    rnd = random.Random(seed)
    W = S
    bg = Image.new("RGB", (W, W), (14, 12, 20))
    d = ImageDraw.Draw(bg)
    for y in range(W):  # vertical gradient
        t = y / W
        d.line([(0, y), (W, y)], fill=(int(10 + 14 * (1 - t)), int(9 + 10 * (1 - t)), int(16 + 18 * (1 - t))))
    # gothic window glow
    win = Image.new("L", (W, W), 0)
    wd = ImageDraw.Draw(win)
    cx, top, w, h = W * 0.5, W * 0.06, W * 0.46, W * 0.7
    wd.rectangle([cx - w / 2, top + w / 2, cx + w / 2, top + h], fill=255)
    wd.pieslice([cx - w / 2, top, cx + w / 2, top + w], 180, 360, fill=255)
    # mullions
    for fx in (-0.18, 0.18):
        wd.rectangle([cx + w * fx - 4, top + w * 0.3, cx + w * fx + 4, top + h], fill=0)
    wd.rectangle([cx - w / 2, top + h * 0.55, cx + w / 2, top + h * 0.55 + 7], fill=0)
    wd.ellipse([cx - w * 0.16, top + w * 0.12, cx + w * 0.16, top + w * 0.44], outline=0, width=7)
    glow = Image.new("RGB", (W, W), tuple(int(c * 0.55) for c in col))
    bg.paste(glow, (0, 0), win.point(lambda v: int(v * 0.55)))
    halo = win.resize((W // 4, W // 4)).filter(ImageFilter.GaussianBlur(14)).resize((W, W))
    bg.paste(Image.new("RGB", (W, W), col), (0, 0), halo.point(lambda v: int(v * 0.35)))
    # motes
    dots = Image.new("L", (W, W), 0)
    dd = ImageDraw.Draw(dots)
    for _ in range(70):
        x, y, r = rnd.uniform(0, W), rnd.uniform(0, W), rnd.uniform(1, 3.2)
        dd.ellipse([x - r, y - r, x + r, y + r], fill=int(rnd.uniform(90, 230)))
    bg.paste(Image.new("RGB", (W, W), tuple(min(255, c + 60) for c in col)), (0, 0), dots.filter(ImageFilter.GaussianBlur(0.8)))
    return bg
def vignette(im):
    W = im.size[0]
    m = Image.new("L", (W // 4, W // 4), 0)
    ImageDraw.Draw(m).ellipse([-W * 0.05, -W * 0.05, W * 0.3, W * 0.3], fill=255)
    m = m.filter(ImageFilter.GaussianBlur(18)).resize((W, W))
    dark = Image.new("RGB", (W, W), (5, 4, 8))
    return Image.composite(im, dark, m)
CROP = {"bubble01": 1.12, "tooth01": 1.1}
def make(kind, col, seed):
    raw = Image.open(f"/tmp/work/portrait/{kind}_raw.png").convert("RGBA")
    l, t, r, b = raw.getbbox()
    h = b - t
    side = int(h * CROP.get(kind, 0.78))     # 圆滚滚、脸在中间的（泡泡）取景放宽
    cx = (l + r) // 2
    top = t - int(h * 0.06)
    fig = raw.crop((cx - side // 2, top, cx - side // 2 + side, top + side)).resize((S, S), Image.LANCZOS)
    bg = backdrop(col, seed).convert("RGBA")
    # rim light: colored, blurred silhouette behind the figure
    a = fig.split()[3]
    rim = Image.new("RGBA", (S, S), col + (0,))
    rim.putalpha(a.filter(ImageFilter.GaussianBlur(9)).point(lambda v: int(v * 0.8)))
    bg.alpha_composite(rim)
    fig = ImageEnhance.Contrast(fig).enhance(1.08)
    bg.alpha_composite(fig)
    out = vignette(bg.convert("RGB"))
    out.save(f"{OUT}/{kind}.png")
COLORS = {"frost01": ((110, 190, 255), 3), "wax01": ((255, 170, 80), 5), "grass01": ((120, 220, 100), 7),
          "wind01": ((200, 225, 255), 9), "train01": ((240, 110, 90), 11), "bubble01": ((210, 170, 255), 13),
          "tooth01": ((250, 230, 160), 17), "doll01": ((230, 90, 110), 19)}
for k in (sys.argv[1:] or COLORS):
    make(k, *COLORS[k])
