"""手绘风头像（新怪物，策划案 20）：把 shot.gd 拍的透明底模型画成和 night/guardians.png 四张老头像一个路子的厚涂插画。
  模型 → 油画笔触（xphoto.oilPainting + 保边平滑）→ 墨线（轮廓 + 内部转折）→ 元素色轮廓光、受光面暖、背光面冷
  背景：虚化的哥特彩窗（窗花、铅条、四叶饰）+ 光斑 + 飘浮的光点，全部再过一遍笔触纹理和画布颗粒
运行：
  xvfb-run -a godot --path Game/godot --rendering-driver opengl3 -s Art/source/portraits/shot.gd -- frost01 wax01 ...
  python3 Art/source/portraits/paint.py [kinds]        # 需要 pip install opencv-contrib-python-headless numpy pillow
输出 Game/godot/assets/portraits/<kind>.png（627×627，和 guardians.png 的一格一样大）。--sheet <path> 另存一张对照图。
同样的输入出同样的图（随机数按 kind 固定种子）。
注意（2026-12-17）：这 8 只现在用的是店主给的新头像（原图在 Art/concept/guardians2/，游戏里是 640×640 缩小版），
再跑这个脚本会覆盖它们；新怪物要用这个脚本时只跑它自己的 kind。
"""
import sys, os, math, random
import numpy as np
import cv2
from PIL import Image

HERE = os.path.dirname(os.path.abspath(__file__))
OUT = os.environ.get("PORTRAIT_OUT", os.path.join(HERE, "../../../Game/godot/assets/portraits"))
RAW = "/tmp/work/portrait"
S = 627          # 成品边长
W = 1254         # 在两倍大小上画，最后缩小（笔触更细）

# 每只怪物：元素色（窗光、轮廓光）、取景（身高的几倍做边长）、头顶留白、往左右挪
LOOK = {
    "frost01":  {"col": (120, 195, 255), "crop": 0.80, "top": 0.05},
    "wax01":    {"col": (255, 170, 80),  "crop": 0.80, "top": 0.05},
    "grass01":  {"col": (130, 225, 105), "crop": 0.80, "top": 0.05},
    "wind01":   {"col": (205, 225, 255), "crop": 0.80, "top": 0.05},
    "train01":  {"col": (245, 115, 90),  "crop": 0.80, "top": 0.05},
    "bubble01": {"col": (205, 165, 255), "crop": 1.10, "top": 0.06},
    "tooth01":  {"col": (250, 228, 160), "crop": 1.08, "top": 0.06},
    "doll01":   {"col": (235, 95, 120),  "crop": 0.80, "top": 0.05},
}


def f32(a):
    return a.astype(np.float32) / 255.0


def u8(a):
    return np.clip(a * 255.0 + 0.5, 0, 255).astype(np.uint8)


def frame(kind, look):
    raw = Image.open(f"{RAW}/{kind}_raw.png").convert("RGBA")
    l, t, r, b = raw.getbbox()
    h = b - t
    side = int(h * look["crop"])
    cx = (l + r) // 2 + int(look.get("dx", 0) * h)
    top = t - int(h * look["top"])
    fig = raw.crop((cx - side // 2, top, cx - side // 2 + side, top + side)).resize((W, W), Image.LANCZOS)
    return np.array(fig)


# ---------------------------------------------------------------- 背景：虚化的彩窗
def window_mask(rnd, wx=0.7):
    """哥特尖拱窗 + 铅条 + 四叶饰：返回 (玻璃, 石框) 两张 0~1 图"""
    glass = np.zeros((W, W), np.uint8)
    cx, top, w, h = W * wx, W * 0.04, W * 0.44, W * 0.8
    # 尖拱：两段圆弧相交
    pts = []
    for i in range(41):
        a = math.pi * i / 40
        x = cx - w / 2 + w * (1 - math.cos(a)) / 2
        y = top + w * 0.62 - math.sin(a) * w * 0.62
        pts.append((x, y))
    poly = [(cx - w / 2, top + h)] + pts + [(cx + w / 2, top + h)]
    cv2.fillPoly(glass, [np.array(poly, np.int32)], 255)
    frame_ = cv2.dilate(glass, np.ones((31, 31), np.uint8)) - glass
    lead = np.zeros_like(glass)
    # 竖棂、横档
    for fx in (-1 / 6, 1 / 6):
        x = int(cx + w * fx)
        cv2.line(lead, (x, int(top + w * 0.55)), (x, int(top + h)), 255, 14)
    cv2.line(lead, (int(cx - w / 2), int(top + h * 0.62)), (int(cx + w / 2), int(top + h * 0.62)), 255, 12)
    # 四叶饰
    qc, qr = (int(cx), int(top + w * 0.36)), int(w * 0.1)
    for dx, dy in ((0, -1), (1, 0), (0, 1), (-1, 0)):
        cv2.circle(lead, (qc[0] + dx * qr, qc[1] + dy * qr), qr, 255, 9)
    # 菱形铅条（只画在尖拱下面的直段里）
    lattice = np.zeros_like(lead)
    step = w / 5
    for i in range(-12, 13):
        x0 = cx + i * step
        cv2.line(lattice, (int(x0), int(top + w * 0.55)), (int(x0 + h), int(top + w * 0.55 + h * 1.6)), 255, 4)
        cv2.line(lattice, (int(x0), int(top + w * 0.55)), (int(x0 - h), int(top + w * 0.55 + h * 1.6)), 255, 4)
    lead = np.maximum(lead, lattice)
    glass = np.where(lead > 0, 0, glass)
    return f32(glass), f32(frame_), f32(lead)


def backdrop(col, rnd, wx):
    c = np.array(col, np.float32) / 255.0
    y = np.linspace(0, 1, W, dtype=np.float32)[:, None, None]
    deep = np.array([0.035, 0.03, 0.06], np.float32)
    bg = deep * (1.25 - 0.5 * y) + c * 0.05 * (1 - y)
    bg = np.broadcast_to(bg, (W, W, 3)).copy()
    glass, stone, lead = window_mask(rnd, wx)
    # 每块玻璃一点色差：元素色上下浮动
    tint = np.zeros((W // 16, W // 16, 3), np.float32)
    for i in range(tint.shape[0]):
        for j in range(tint.shape[1]):
            k = rnd.uniform(0.55, 1.15)
            tint[i, j] = np.clip(c * k + rnd.uniform(-0.08, 0.08), 0, 1)
    tint = cv2.resize(tint, (W, W), interpolation=cv2.INTER_NEAREST)
    win = glass[..., None] * tint * 0.95
    win += stone[..., None] * np.array([0.09, 0.085, 0.11], np.float32)
    bg = bg * (1 - glass[..., None]) + win
    # 景深：窗整片虚掉（小图上模糊再放大，省时间）
    small = cv2.resize(bg, (W // 4, W // 4), interpolation=cv2.INTER_AREA)
    small = cv2.GaussianBlur(small, (0, 0), 1.3)
    bg = cv2.resize(small, (W, W), interpolation=cv2.INTER_CUBIC)
    # 窗光往外晕
    halo = cv2.GaussianBlur(cv2.resize(glass, (W // 8, W // 8)), (0, 0), 10)
    halo = cv2.resize(halo, (W, W))[..., None]
    bg += halo * c * 0.45
    # 光斑（散景）
    bok = np.zeros((W, W), np.float32)
    for _ in range(18):
        x, yy, r = rnd.uniform(0, W), rnd.uniform(0, W * 0.8), rnd.uniform(14, 46)
        cv2.circle(bok, (int(x), int(yy)), int(r), rnd.uniform(0.08, 0.22), -1, cv2.LINE_AA)
    bok = cv2.GaussianBlur(bok, (0, 0), 3)
    bg += bok[..., None] * (c * 0.7 + 0.3)
    return bg


def motes(col, rnd, n=60):
    c = np.array(col, np.float32) / 255.0
    m = np.zeros((W, W), np.float32)
    for _ in range(n):
        x, y, r = rnd.uniform(0, W), rnd.uniform(0, W), rnd.uniform(2, 6)
        cv2.circle(m, (int(x), int(y)), int(r), rnd.uniform(0.4, 1.0), -1, cv2.LINE_AA)
    glow = cv2.GaussianBlur(m, (0, 0), 6) * 1.6 + cv2.GaussianBlur(m, (0, 0), 1.2)
    return glow[..., None] * np.minimum(c * 1.2 + 0.25, 1.0)


# ---------------------------------------------------------------- 笔触纹理
def strokes(rnd, n=5200, length=(14, 46), width=(5, 13)):
    """很多短笔触叠成的明暗起伏（-1~1），方向大致跟着一个慢慢变的流场，像厚涂的刷痕"""
    t = np.zeros((W, W), np.float32)
    for _ in range(n):
        x, y = rnd.uniform(0, W), rnd.uniform(0, W)
        a = 0.9 * math.sin(x / 260.0) + 0.7 * math.cos(y / 210.0) + rnd.uniform(-0.35, 0.35)
        L = rnd.uniform(*length)
        dx, dy = math.cos(a) * L / 2, math.sin(a) * L / 2
        cv2.line(t, (int(x - dx), int(y - dy)), (int(x + dx), int(y + dy)), rnd.uniform(-1, 1), int(rnd.uniform(*width)), cv2.LINE_AA)
    return cv2.GaussianBlur(t, (0, 0), 1.4)


def grain(rnd):
    g = np.random.default_rng(rnd.randrange(1 << 30)).normal(0, 1, (W // 2, W // 2)).astype(np.float32)
    g = cv2.GaussianBlur(g, (0, 0), 0.7)
    return cv2.resize(g, (W, W))


# ---------------------------------------------------------------- 人物
def paint_figure(fig, col, rnd, wx):
    rgb = fig[..., :3].copy()
    a = f32(fig[..., 3])
    # 透明边上的颜色先往外推，免得笔触把黑边拖进来
    solid = (a > 0.5).astype(np.uint8)
    filled = cv2.inpaint(rgb, (1 - solid) * 255, 3, cv2.INPAINT_TELEA) if solid.mean() < 0.999 else rgb
    oil = cv2.xphoto.oilPainting(filled, 9, 1)
    smooth = cv2.edgePreservingFilter(oil, flags=cv2.RECURS_FILTER, sigma_s=22, sigma_r=0.25)
    base = f32(smooth) * 0.6 + f32(oil) * 0.4
    # 受光面暖、背光面冷（按亮度分）
    lum = base.mean(axis=2, keepdims=True)
    warm = np.array([1.06, 1.0, 0.9], np.float32)
    cool = np.array([0.82, 0.86, 1.05], np.float32)
    k = np.clip((lum - 0.25) / 0.5, 0, 1)
    base = base * (cool * (1 - k) + warm * k)
    base = np.clip((base - 0.5) * 1.12 + 0.5, 0, 1)      # 对比
    # 打光：窗在哪边哪边亮，越往下越沉进暗处（老头像的下半身都隐在黑里）
    xx = np.linspace(0, 1, W, dtype=np.float32)[None, :]
    yy = np.linspace(0, 1, W, dtype=np.float32)[:, None]
    lit = 0.72 + 0.4 * (xx if wx > 0.5 else 1 - xx)
    fall = np.clip(1.15 - yy * 0.75, 0.35, 1.0)
    base = base * (lit * fall)[..., None]
    # 墨线：轮廓 + 内部明暗转折
    gray = cv2.cvtColor(smooth, cv2.COLOR_RGB2GRAY)
    edges = cv2.Canny(cv2.GaussianBlur(gray, (0, 0), 1.6), 28, 70)
    edges = cv2.dilate(edges, np.ones((2, 2), np.uint8))
    sil = cv2.morphologyEx((a > 0.5).astype(np.uint8) * 255, cv2.MORPH_GRADIENT, np.ones((5, 5), np.uint8))
    ink = f32(cv2.GaussianBlur(np.maximum(edges // 2, sil), (0, 0), 1.1))
    # 墨线粗细有起伏：乘一张低频噪声
    wob = cv2.resize(np.array([[rnd.uniform(0.45, 1.0) for _ in range(12)] for _ in range(12)], np.float32), (W, W), interpolation=cv2.INTER_CUBIC)
    ink = np.clip(ink * wob, 0, 1)[..., None]
    ink_col = np.array([0.08, 0.05, 0.1], np.float32)
    base = base * (1 - ink * 0.85) + ink_col * ink * 0.85
    # 元素色轮廓光：剪影往里收一点的边
    c = np.array(col, np.float32) / 255.0
    inner = cv2.erode((a > 0.5).astype(np.uint8), np.ones((9, 9), np.uint8))
    rim = f32(((a > 0.5).astype(np.uint8) - inner) * 255)
    rim = cv2.GaussianBlur(rim, (0, 0), 4)
    # 只在背光一侧（右、上）亮
    side = np.clip(0.35 + (xx if wx > 0.5 else 1 - xx) * 0.9 - yy * 0.35, 0, 1)
    base += (rim * side)[..., None] * c * 0.55
    return np.clip(base, 0, 1), a


def make(kind, look):
    rnd = random.Random(kind)
    col = look["col"]
    fig = frame(kind, look)
    wx = look.get("window", 0.72)
    bg = backdrop(col, rnd, wx)
    # 人物后面的元素色光晕
    a0 = f32(fig[..., 3])
    aura = cv2.GaussianBlur(cv2.resize(a0, (W // 4, W // 4)), (0, 0), 9)
    bg += cv2.resize(aura, (W, W))[..., None] * np.array(col, np.float32) / 255.0 * 0.45
    paint, a = paint_figure(fig, col, rnd, wx)
    a = cv2.GaussianBlur(a, (0, 0), 0.8)[..., None]
    img = bg * (1 - a) + paint * a
    img += motes(col, rnd) * 0.55
    # 笔触 + 画布颗粒：人物上细、背景上粗
    st_fine = strokes(rnd, 6000, (10, 28), (3, 7))
    st_wide = strokes(rnd, 2600, (30, 80), (10, 22))
    st = st_fine * a[..., 0] + st_wide * (1 - a[..., 0])
    img *= (1 + st[..., None] * 0.1)
    img += grain(rnd)[..., None] * 0.012
    # 暗角
    yy, xx = np.mgrid[0:W, 0:W].astype(np.float32) / W - 0.5
    v = np.clip(1.15 - (xx * xx + yy * yy) * 2.1, 0, 1) ** 1.3
    img = img * v[..., None] + np.array([0.02, 0.015, 0.03], np.float32) * (1 - v[..., None])
    out = cv2.resize(u8(np.clip(img, 0, 1)), (S, S), interpolation=cv2.INTER_AREA)
    Image.fromarray(out).save(f"{OUT}/{kind}.png")
    return out


def sheet(path, kinds):
    ims = [Image.open(f"{OUT}/{k}.png") for k in kinds]
    cols = 4
    rows = (len(ims) + cols - 1) // cols
    sh = Image.new("RGB", (S * cols, S * rows), (10, 9, 14))
    for i, im in enumerate(ims):
        sh.paste(im, ((i % cols) * S, (i // cols) * S))
    sh.save(path)


if __name__ == "__main__":
    args = sys.argv[1:]
    sheet_path = None
    if "--sheet" in args:
        i = args.index("--sheet")
        sheet_path = args[i + 1]
        del args[i:i + 2]
    kinds = args or list(LOOK)
    for k in kinds:
        make(k, LOOK[k])
        print("painted", k)
    if sheet_path: sheet(sheet_path, kinds)
