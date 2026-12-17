"""剪纸风界面贴图（策划案 36）：纸片、卡、小标签、缎带、胶带、价签、圆章。

运行：python3 Game/godot/tools/ui/paper_ui.py  → Game/godot/assets/ui/*.png
全部是九宫格贴图，边距写在 UIKit.PAPER_MARGIN 里（改这里的尺寸要一起改那边）。
同一个种子每次出一样的图。
"""
import math
import os
import random

import numpy as np
from PIL import Image, ImageDraw, ImageFilter

OUT = os.path.join(os.path.dirname(__file__), "..", "..", "assets", "ui")
INK = (13, 19, 31)          # 正面纸：墨蓝
TONES = {                   # 名字: (背后那层纸, 缝线 / 角星)
    "brass": ((112, 84, 50), (217, 175, 113)),
    "plum": ((88, 52, 120), (190, 140, 255)),
    "ember": ((120, 50, 36), (255, 150, 105)),
    "moon": ((48, 72, 118), (150, 190, 255)),
    "jade": ((36, 92, 78), (120, 230, 180)),
    "ash": ((52, 56, 66), (140, 148, 165)),
    "glitch": ((110, 0, 110), (0, 255, 255)),
}


def rng(seed):
    return random.Random(seed)


def cut_mask(w, h, inset, jag, seed, radius=10):
    """手剪的纸边：圆角矩形的边缘随机抖一点"""
    r = rng(seed)
    pts = []
    x0, y0, x1, y1 = inset, inset, w - inset, h - inset

    def edge(ax, ay, bx, by, n):
        for i in range(n):
            t = i / n
            x = ax + (bx - ax) * t
            y = ay + (by - ay) * t
            # 法线方向抖动
            nx, ny = (by - ay), -(bx - ax)
            ln = math.hypot(nx, ny) or 1
            d = r.uniform(-jag, jag * 0.4)
            pts.append((x + nx / ln * d, y + ny / ln * d))

    step = 6
    c = radius
    edge(x0 + c, y0, x1 - c, y0, max(2, int((x1 - x0) / step)))
    edge(x1, y0 + c, x1, y1 - c, max(2, int((y1 - y0) / step)))
    edge(x1 - c, y1, x0 + c, y1, max(2, int((x1 - x0) / step)))
    edge(x0, y1 - c, x0, y0 + c, max(2, int((y1 - y0) / step)))
    m = Image.new("L", (w * 4, h * 4), 0)
    d = ImageDraw.Draw(m)
    d.polygon([(x * 4, y * 4) for x, y in pts], fill=255)
    return m.resize((w, h), Image.LANCZOS)


def grain(w, h, seed, amp=7):
    g = np.random.default_rng(seed).normal(0, 1, (h // 2 + 1, w // 2 + 1))
    g = Image.fromarray(((g * 40) + 128).clip(0, 255).astype(np.uint8)).resize((w, h), Image.BILINEAR)
    fib = np.random.default_rng(seed + 1).normal(0, 1, (h, w))
    out = (np.array(g).astype(np.float32) - 128) / 40 * amp * 0.6 + fib * amp * 0.25
    return out


def sheet(w, h, color, mask, seed, amp=6, light=0.0):
    a = np.zeros((h, w, 4), np.uint8)
    g = grain(w, h, seed, amp)
    yy = np.linspace(0, 1, h)[:, None]
    shade = (1.0 + light * (0.5 - yy)) if light else 1.0
    for i in range(3):
        a[..., i] = np.clip(color[i] * shade + g, 0, 255)
    a[..., 3] = np.array(mask)
    return Image.fromarray(a, "RGBA")


def dashed_rect(img, inset, col, alpha, dash=7, gap=5, radius=8, width=1):
    w, h = img.size
    d = ImageDraw.Draw(img)
    x0, y0, x1, y1 = inset, inset, w - 1 - inset, h - 1 - inset
    c = (*col, int(alpha * 255))

    def dline(ax, ay, bx, by):
        L = math.hypot(bx - ax, by - ay)
        t = 0.0
        while t < L:
            e = min(L, t + dash)
            d.line([(ax + (bx - ax) * t / L, ay + (by - ay) * t / L), (ax + (bx - ax) * e / L, ay + (by - ay) * e / L)], fill=c, width=width)
            t += dash + gap

    dline(x0 + radius, y0, x1 - radius, y0)
    dline(x1, y0 + radius, x1, y1 - radius)
    dline(x1 - radius, y1, x0 + radius, y1)
    dline(x0, y1 - radius, x0, y0 + radius)
    for (cx, cy, a0) in [(x0 + radius, y0 + radius, 180), (x1 - radius, y0 + radius, 270), (x1 - radius, y1 - radius, 0), (x0 + radius, y1 - radius, 90)]:
        d.arc([cx - radius, cy - radius, cx + radius, cy + radius], a0, a0 + 90, fill=c, width=width)


def star(d, cx, cy, r, col, points=4, inner=0.32):
    pts = []
    for i in range(points * 2):
        a = math.pi / points * i - math.pi / 2
        rr = r if i % 2 == 0 else r * inner
        pts.append((cx + math.cos(a) * rr, cy + math.sin(a) * rr))
    d.polygon(pts, fill=col)


def shadow(mask, off, blur, alpha):
    w, h = mask.size
    s = Image.new("L", (w, h), 0)
    s.paste(mask, off)
    s = s.filter(ImageFilter.GaussianBlur(blur))
    a = (np.array(s).astype(np.float32) * alpha).astype(np.uint8)
    out = np.zeros((h, w, 4), np.uint8)
    out[..., 3] = a
    return Image.fromarray(out, "RGBA")


def paper(name, size, inset, back_off, tone, seed, stitch_inset, corners=False, jag=1.6, radius=10, front=INK):
    back, line = TONES[tone]
    W = H = size
    m_front = cut_mask(W, H, inset, jag, seed, radius)
    m_back = cut_mask(W, H, inset, jag * 1.3, seed + 7, radius + 2)
    img = Image.new("RGBA", (W, H), (0, 0, 0, 0))
    img = Image.alpha_composite(img, shadow(m_front, (2, 6), 7, 0.6))
    bk = Image.new("L", (W, H), 0)
    bk.paste(m_back, back_off)
    img = Image.alpha_composite(img, sheet(W, H, back, bk, seed + 3, 5, 0.25))
    img = Image.alpha_composite(img, sheet(W, H, front, m_front, seed + 5, 4, 0.12))
    # 顶边一道很淡的高光（纸的厚度）
    hl = Image.new("RGBA", (W, H), (0, 0, 0, 0))
    ImageDraw.Draw(hl).line([(inset + radius, inset + 1), (W - inset - radius, inset + 1)], fill=(255, 255, 255, 26), width=1)
    img = Image.alpha_composite(img, hl)
    st = Image.new("RGBA", (W, H), (0, 0, 0, 0))
    dashed_rect(st, inset + stitch_inset, line, 0.55, radius=max(3, radius - stitch_inset + 4))
    if corners:
        d = ImageDraw.Draw(st)
        k = inset + stitch_inset + 9
        for cx, cy in [(k, k), (W - k - 1, k), (k, H - k - 1), (W - k - 1, H - k - 1)]:
            star(d, cx, cy, 6, (*line, 230))
    img = Image.alpha_composite(img, st)
    img.save(os.path.join(OUT, name + ".png"))


def ribbon(name, body, edge, seed):
    """标题缎带：两头燕尾、中间平；九宫格左右各 64"""
    W, H = 384, 84
    img = Image.new("RGBA", (W, H), (0, 0, 0, 0))
    m = Image.new("L", (W * 4, H * 4), 0)
    d = ImageDraw.Draw(m)
    t, b = 14 * 4, (H - 14) * 4
    notch = 26 * 4
    d.polygon([(0, t), (W * 4, t), (W * 4 - notch, (t + b) // 2), (W * 4, b), (0, b), (notch, (t + b) // 2)], fill=255)
    m = m.resize((W, H), Image.LANCZOS)
    img = Image.alpha_composite(img, shadow(m, (0, 5), 6, 0.55))
    img = Image.alpha_composite(img, sheet(W, H, body, m, seed, 5, 0.5))
    # 折痕：两头各一段暗一点（缎带背面）
    fold = np.array(img).astype(np.int32)
    for x0, x1 in [(0, 56), (W - 56, W)]:
        fold[:, x0:x1, :3] = (fold[:, x0:x1, :3] * 0.72).astype(np.int32)
    img = Image.fromarray(fold.clip(0, 255).astype(np.uint8), "RGBA")
    st = Image.new("RGBA", (W, H), (0, 0, 0, 0))
    d2 = ImageDraw.Draw(st)
    for y in (t // 4 + 5, b // 4 - 6):
        x = 60
        while x < W - 60:
            d2.line([(x, y), (x + 7, y)], fill=(*edge, 170), width=1)
            x += 12
    for x in (56, W - 57):
        d2.line([(x, t // 4 + 1), (x, b // 4 - 1)], fill=(0, 0, 0, 90), width=2)
    img = Image.alpha_composite(img, st)
    img.save(os.path.join(OUT, name + ".png"))


def tape(seed):
    W, H = 96, 30
    r = rng(seed)
    m = Image.new("L", (W, H), 0)
    d = ImageDraw.Draw(m)
    pts = [(4 + r.uniform(-2, 2), 0)]
    pts += [(W - 4 + r.uniform(-3, 3), y) for y in range(0, H + 1, 3)]
    pts += [(4 + r.uniform(-3, 3), y) for y in range(H, -1, -3)]
    d.polygon(pts, fill=200)
    a = np.zeros((H, W, 4), np.uint8)
    g = grain(W, H, seed, 6)
    base = np.array([226, 212, 178])
    for i in range(3): a[..., i] = np.clip(base[i] + g, 0, 255)
    stripes = ((np.arange(W)[None, :] + np.arange(H)[:, None]) // 6) % 2
    a[..., :3] = (a[..., :3] * (1 - 0.06 * stripes[..., None])).astype(np.uint8)
    a[..., 3] = (np.array(m) * 0.78).astype(np.uint8)
    Image.fromarray(a, "RGBA").save(os.path.join(OUT, "tape.png"))


def tag(seed):
    """价签：左边尖、打一个孔；九宫格左 34 右 14"""
    W, H = 120, 52
    m = Image.new("L", (W * 4, H * 4), 0)
    d = ImageDraw.Draw(m)
    d.polygon([(0, H * 2), (26 * 4, 4 * 4), (W * 4 - 8, 4 * 4), (W * 4 - 8, (H - 4) * 4), (26 * 4, (H - 4) * 4)], fill=255)
    d.ellipse([16 * 4, H * 2 - 18, 16 * 4 + 36, H * 2 + 18], fill=0)
    m = m.resize((W, H), Image.LANCZOS)
    img = Image.alpha_composite(Image.new("RGBA", (W, H)), shadow(m, (1, 3), 3, 0.6))
    img = Image.alpha_composite(img, sheet(W, H, (236, 222, 190), m, seed, 6, 0.3))
    st = Image.new("RGBA", (W, H), (0, 0, 0, 0))
    ImageDraw.Draw(st).ellipse([16 - 6, H // 2 - 6, 16 + 6, H // 2 + 6], outline=(150, 120, 80, 200), width=1)
    img = Image.alpha_composite(img, st)
    img.save(os.path.join(OUT, "tag.png"))


def medal():
    """圆章：白色（用 modulate 上色），一圈齿边 + 内圈；放图标的底"""
    S = 128
    big = S * 4
    m = Image.new("L", (big, big), 0)
    d = ImageDraw.Draw(m)
    pts = []
    for i in range(64):
        a = math.tau * i / 64
        rr = big * (0.48 if i % 2 == 0 else 0.455)
        pts.append((big / 2 + math.cos(a) * rr, big / 2 + math.sin(a) * rr))
    d.polygon(pts, fill=150)
    d.ellipse([big * 0.09, big * 0.09, big * 0.91, big * 0.91], fill=235)
    d.ellipse([big * 0.13, big * 0.13, big * 0.87, big * 0.87], fill=120)
    d.ellipse([big * 0.16, big * 0.16, big * 0.84, big * 0.84], fill=70)
    m = m.resize((S, S), Image.LANCZOS)
    a = np.array(m).astype(np.float32)
    yy, xx = np.mgrid[0:S, 0:S]
    light = 1.0 - ((yy / S) * 0.35)
    out = np.zeros((S, S, 4), np.uint8)
    v = np.clip(a * 1.05 * light + 40, 0, 255) * (a > 0)
    for i in range(3): out[..., i] = v.astype(np.uint8)
    out[..., 3] = np.where(a > 0, 255, 0).astype(np.uint8)
    alpha = Image.fromarray(out[..., 3]).filter(ImageFilter.GaussianBlur(0.6))
    out[..., 3] = np.array(alpha)
    Image.fromarray(out, "RGBA").save(os.path.join(OUT, "medal.png"))


def glow():
    """柔光圆：白色，用 modulate 上色；放在图标后面"""
    S = 128
    yy, xx = np.mgrid[0:S, 0:S]
    r = np.hypot(xx - S / 2 + 0.5, yy - S / 2 + 0.5) / (S / 2)
    a = np.clip(1 - r, 0, 1) ** 2.2
    out = np.zeros((S, S, 4), np.uint8)
    out[..., :3] = 255
    out[..., 3] = (a * 255).astype(np.uint8)
    Image.fromarray(out, "RGBA").save(os.path.join(OUT, "glow.png"))


def main():
    os.makedirs(OUT, exist_ok=True)
    for i, tone in enumerate(TONES):
        front = (18, 6, 22) if tone == "glitch" else INK
        paper("paper_" + tone, 160, 14, (5, 6), tone, 100 + i, 9, False, front=front)
        paper("card_" + tone, 160, 14, (5, 6), tone, 200 + i, 9, True, front=front)
        paper("tab_" + tone, 72, 8, (3, 3), tone, 300 + i, 5, False, jag=1.0, radius=7, front=front)
    ribbon("ribbon_night", (44, 34, 70), (217, 175, 113), 11)
    ribbon("ribbon_ember", (110, 36, 30), (255, 190, 140), 12)
    ribbon("ribbon_dawn", (128, 92, 40), (255, 236, 190), 13)
    ribbon("ribbon_moon", (36, 56, 100), (190, 215, 255), 14)
    tape(21)
    tag(22)
    medal()
    glow()


if __name__ == "__main__":
    main()
