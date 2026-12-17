"""事件插画的绘制工具（16 §4）：剪纸剪影 + 一盏暖光 + 房间主色。

一张图 = 背景（墙、墙纸、地板）→ 光（径向光晕）→ 远景剪影（房间色、带一点模糊）→ 近景剪影（接近纯黑，边缘一圈光）
→ 点睛的亮色（引线、烛火、眼睛）→ 灰尘、纸纹、暗角。全部是 SVG，用 rsvg-convert 出图。

道具函数都返回一段 SVG 字符串，原点在道具的底部中心（站在地板上的那一点），s 是缩放，flip 左右翻转。
"""
import math
import random

W, H = 960, 720
FLOOR = 540            # 地平线（墙和地板的交界）

PAL = {
	"nursery":  {"top": "#1b2638", "bot": "#40576a", "floor": "#1a2129", "glow": "#ffd88a", "sil": "#0b0e15", "mid": "#2a3b52", "accent": "#a8e27c", "paper": "star"},
	"bathroom": {"top": "#0d1f2b", "bot": "#2c5c69", "floor": "#122630", "glow": "#c4ecff", "sil": "#061017", "mid": "#1c3c4a", "accent": "#6cc8ff", "paper": "tile"},
	"kitchen":  {"top": "#24130e", "bot": "#6e3b20", "floor": "#25150e", "glow": "#ffb65e", "sil": "#110906", "mid": "#43261a", "accent": "#ff7a3c", "paper": "check"},
	"garden":   {"top": "#0e1a14", "bot": "#3b5a35", "floor": "#121a0d", "glow": "#eaf6a0", "sil": "#080d06", "mid": "#20361d", "accent": "#b6ea5a", "paper": "none"},
	"attic":    {"top": "#191324", "bot": "#4b3d5c", "floor": "#1d1622", "glow": "#ffe17a", "sil": "#0d0a13", "mid": "#2e2540", "accent": "#ffe066", "paper": "plank"},
	"basement": {"top": "#0b1118", "bot": "#2c3f4d", "floor": "#0f151b", "glow": "#bfe2ff", "sil": "#05080c", "mid": "#1a2733", "accent": "#8fd0ff", "paper": "brick"},
	"any":      {"top": "#171126", "bot": "#47375f", "floor": "#19121f", "glow": "#f6d5a6", "sil": "#0c0912", "mid": "#2b2142", "accent": "#c9a8ff", "paper": "damask"},
}


def mix(a, b, t):
	"""两个 #rrggbb 颜色按 t 混合"""
	ca = [int(a[i:i + 2], 16) for i in (1, 3, 5)]
	cb = [int(b[i:i + 2], 16) for i in (1, 3, 5)]
	return "#%02x%02x%02x" % tuple(round(x + (y - x) * t) for x, y in zip(ca, cb))


def _f(v):
	return ("%.1f" % v).rstrip("0").rstrip(".")


def tr(x, y, s=1.0, flip=False, rot=0.0):
	sx = -s if flip else s
	r = " rotate(%s)" % _f(rot) if rot else ""
	return 'transform="translate(%s %s)%s scale(%s %s)"' % (_f(x), _f(y), r, _f(sx), _f(s))


class Scene:
	def __init__(self, room="any", seed=1, light=(480, 300), light_r=420, light_col=None, horizon=FLOOR, floor=True):
		self.p = dict(PAL[room])
		if light_col:
			self.p["glow"] = light_col
		self.room = room
		self.rng = random.Random(seed)
		self.light = light
		self.light_r = light_r
		self.horizon = horizon
		self.defs = []
		self.back = []      # 墙上的东西（窗、画框），在光的后面
		self.far = []       # 远景剪影
		self.near = []      # 近景剪影
		self.glows = []     # 加亮的点（叠加模式）
		self.top = []       # 最上层（雨、灰尘以外的前景遮挡）
		self.shadows = []   # 地上的影子（在剪影下面）
		self.beams = []     # 光柱（窗、门缝漏进来的光，叠加）
		self.floor = floor

	# ------------------------------------------------------------ 图层
	def wall(self, svg):
		self.back.append(svg)

	def add_far(self, svg):
		self.far.append(svg)

	def add(self, svg):
		self.near.append(svg)

	def glow(self, x, y, r, col=None, op=0.9):
		col = col or self.p["glow"]
		gid = "g%d" % len(self.defs)
		self.defs.append('<radialGradient id="%s"><stop offset="0" stop-color="%s" stop-opacity="%s"/><stop offset="0.35" stop-color="%s" stop-opacity="%s"/><stop offset="1" stop-color="%s" stop-opacity="0"/></radialGradient>' % (gid, col, _f(op), col, _f(op * 0.35), col))
		self.glows.append('<circle cx="%s" cy="%s" r="%s" fill="url(#%s)"/>' % (_f(x), _f(y), _f(r), gid))

	def fore(self, svg):
		self.top.append(svg)

	def shadow(self, x, y, rx, ry=None, op=0.55):
		ry = ry or rx * 0.16
		self.shadows.append('<ellipse cx="%s" cy="%s" rx="%s" ry="%s" fill="#000" opacity="%s"/>' % (_f(x), _f(y), _f(rx), _f(ry), _f(op)))

	def beam(self, pts, op=0.22, col=None):
		"""一束光：pts = 多边形顶点（从光源到地上），越远越淡"""
		col = col or self.p["glow"]
		bid = "b%d" % len(self.defs)
		x0, y0 = pts[0]
		x1, y1 = pts[len(pts) // 2]
		self.defs.append('<linearGradient id="%s" gradientUnits="userSpaceOnUse" x1="%s" y1="%s" x2="%s" y2="%s"><stop offset="0" stop-color="%s" stop-opacity="%s"/><stop offset="1" stop-color="%s" stop-opacity="0"/></linearGradient>' % (bid, _f(x0), _f(y0), _f(x1), _f(y1), col, _f(op), col))
		self.beams.append('<polygon points="%s" fill="url(#%s)"/>' % (" ".join("%s,%s" % (_f(a), _f(b)) for a, b in pts), bid))

	# ------------------------------------------------------------ 出图
	def svg(self):
		p = self.p
		lx, ly = self.light
		out = ['<svg xmlns="http://www.w3.org/2000/svg" width="%d" height="%d" viewBox="0 0 %d %d">' % (W, H, W, H)]
		out.append("<defs>")
		out.append('<linearGradient id="wallg" x1="0" y1="0" x2="0" y2="1"><stop offset="0" stop-color="%s"/><stop offset="1" stop-color="%s"/></linearGradient>' % (p["top"], p["bot"]))
		out.append('<linearGradient id="floorg" x1="0" y1="0" x2="0" y2="1"><stop offset="0" stop-color="%s"/><stop offset="1" stop-color="%s"/></linearGradient>' % (p["mid"], p["floor"]))
		out.append('<radialGradient id="lightg" cx="%s" cy="%s" r="%s" gradientUnits="userSpaceOnUse"><stop offset="0" stop-color="%s" stop-opacity="0.85"/><stop offset="0.25" stop-color="%s" stop-opacity="0.38"/><stop offset="0.6" stop-color="%s" stop-opacity="0.1"/><stop offset="1" stop-color="%s" stop-opacity="0"/></radialGradient>' % (_f(lx), _f(ly), _f(self.light_r), p["glow"], p["glow"], p["glow"], p["glow"]))
		out.append('<radialGradient id="vig" cx="480" cy="340" r="640" gradientUnits="userSpaceOnUse"><stop offset="0.45" stop-color="#000" stop-opacity="0"/><stop offset="0.85" stop-color="#000" stop-opacity="0.55"/><stop offset="1" stop-color="#000" stop-opacity="0.85"/></radialGradient>')
		out.append('<filter id="soft" x="-20%" y="-20%" width="140%" height="140%"><feGaussianBlur stdDeviation="2.2"/></filter>')
		out.append('<filter id="blur6" x="-50%" y="-50%" width="200%" height="200%"><feGaussianBlur stdDeviation="6"/></filter>')
		out.append('<filter id="rim" x="-10%%" y="-10%%" width="120%%" height="120%%"><feMorphology operator="dilate" radius="2.2" in="SourceAlpha" result="d"/><feGaussianBlur in="d" stdDeviation="2.6" result="b"/><feFlood flood-color="%s" flood-opacity="0.75"/><feComposite in2="b" operator="in" result="g"/><feMerge><feMergeNode in="g"/><feMergeNode in="SourceGraphic"/></feMerge></filter>' % p["glow"])
		out.append('<filter id="grain" x="0" y="0" width="100%" height="100%"><feTurbulence type="fractalNoise" baseFrequency="0.85" numOctaves="2" seed="7" result="n"/><feColorMatrix type="matrix" values="1 0 0 0 0  1 0 0 0 0  1 0 0 0 0  0 0 0 0 0.22"/></filter>')
		out.append('<filter id="mottle" x="0" y="0" width="100%" height="100%"><feTurbulence type="fractalNoise" baseFrequency="0.012" numOctaves="3" seed="3"/><feColorMatrix type="matrix" values="0 0 0 0 0  0 0 0 0 0  0 0 0 0 0  0 0 0 0.7 -0.25"/></filter>')
		out.extend(self.defs)
		out.append(self._paper_pattern())
		out.append("</defs>")
		# 墙
		out.append('<rect width="%d" height="%d" fill="url(#wallg)"/>' % (W, H))
		if self.p["paper"] != "none":
			out.append('<rect width="%d" height="%d" fill="url(#paper)" opacity="0.5"/>' % (W, self.horizon))
		out.append('<rect width="%d" height="%d" filter="url(#mottle)" opacity="0.8"/>' % (W, H))
		out.extend(self.back)
		# 地板
		if self.floor:
			hz = self.horizon
			out.append('<rect y="%d" width="%d" height="%d" fill="url(#floorg)"/>' % (hz, W, H - hz))
			vx = lx
			lines = []
			for i in range(-14, 15):
				x2 = vx + i * 120
				lines.append('<line x1="%s" y1="%d" x2="%s" y2="%d"/>' % (_f(vx + i * 22), hz, _f(x2), H))
			out.append('<g stroke="#000" stroke-opacity="0.25" stroke-width="1.5">%s</g>' % "".join(lines))
			out.append('<rect y="%d" width="%d" height="6" fill="#000" opacity="0.35"/>' % (hz - 3, W))
		# 光
		out.append('<rect width="%d" height="%d" fill="url(#lightg)" style="mix-blend-mode:screen"/>' % (W, H))
		out.append('<g filter="url(#blur6)">%s</g>' % "".join(self.shadows))
		out.append('<g style="mix-blend-mode:screen" filter="url(#soft)">%s</g>' % "".join(self.beams))
		out.append('<g filter="url(#soft)" fill="%s">%s</g>' % (mix(self.p["mid"], self.p["sil"], 0.55), "".join(self.far)))
		out.append('<g filter="url(#rim)" fill="%s">%s</g>' % (self.p["sil"], "".join(self.near)))
		out.append('<g style="mix-blend-mode:screen">%s</g>' % "".join(self.glows))
		out.extend(self.top)
		# 灰尘
		dust = []
		for i in range(70):
			a = self.rng.random() * math.tau
			d = self.rng.random() ** 0.6 * self.light_r * 0.9
			x = lx + math.cos(a) * d
			y = ly + math.sin(a) * d * 0.8
			r = 0.6 + self.rng.random() * 1.8
			dust.append('<circle cx="%s" cy="%s" r="%s" opacity="%s"/>' % (_f(x), _f(y), _f(r), _f(0.15 + self.rng.random() * 0.5)))
		out.append('<g fill="%s">%s</g>' % (self.p["glow"], "".join(dust)))
		out.append('<rect width="%d" height="%d" filter="url(#grain)" style="mix-blend-mode:overlay"/>' % (W, H))
		out.append('<rect width="%d" height="%d" fill="url(#vig)"/>' % (W, H))
		out.append("</svg>")
		return "\n".join(out)

	def _paper_pattern(self):
		kind = self.p["paper"]
		c = "#ffffff"
		if kind == "star":
			body = '<path d="M30 18l2.4 5 5.4.6-4 3.7 1.1 5.3-4.9-2.7-4.9 2.7 1.1-5.3-4-3.7 5.4-.6z" fill="%s" opacity="0.07"/><circle cx="8" cy="50" r="2" fill="%s" opacity="0.07"/>' % (c, c)
			return '<pattern id="paper" width="64" height="64" patternUnits="userSpaceOnUse">%s</pattern>' % body
		if kind == "tile":
			return '<pattern id="paper" width="48" height="48" patternUnits="userSpaceOnUse"><rect width="48" height="48" fill="none" stroke="%s" stroke-opacity="0.08" stroke-width="2"/></pattern>' % c
		if kind == "check":
			return '<pattern id="paper" width="56" height="56" patternUnits="userSpaceOnUse"><rect width="28" height="28" fill="%s" opacity="0.05"/><rect x="28" y="28" width="28" height="28" fill="%s" opacity="0.05"/></pattern>' % (c, c)
		if kind == "plank":
			return '<pattern id="paper" width="160" height="40" patternUnits="userSpaceOnUse"><path d="M0 39.5H160M110 0V40" stroke="%s" stroke-opacity="0.07" stroke-width="2"/></pattern>' % c
		if kind == "stripe":
			return '<pattern id="paper" width="40" height="40" patternUnits="userSpaceOnUse"><rect width="9" height="40" fill="%s" opacity="0.06"/><rect x="18" width="3" height="40" fill="%s" opacity="0.05"/></pattern>' % (c, c)
		if kind == "brick":
			return '<pattern id="paper" width="80" height="40" patternUnits="userSpaceOnUse"><path d="M0 19.5H80M0 39.5H80M40 0V20M0 20V40M80 20V40" stroke="%s" stroke-opacity="0.08" stroke-width="2"/></pattern>' % c
		if kind == "damask":
			return '<pattern id="paper" width="70" height="90" patternUnits="userSpaceOnUse"><path d="M35 10c10 12 10 24 0 34c-10-10-10-22 0-34zM35 50c6 8 6 16 0 22c-6-6-6-14 0-22z" fill="%s" opacity="0.06"/></pattern>' % c
		return '<pattern id="paper" width="10" height="10" patternUnits="userSpaceOnUse"></pattern>'

	def save(self, path_svg):
		with open(path_svg, "w", encoding="utf-8") as f:
			f.write(self.svg())


# ================================================================ 小工具
def rr(x, y, w, h, r):
	return '<rect x="%s" y="%s" width="%s" height="%s" rx="%s"/>' % (_f(x), _f(y), _f(w), _f(h), _f(r))


def circ(x, y, r):
	return '<circle cx="%s" cy="%s" r="%s"/>' % (_f(x), _f(y), _f(r))


def ell(x, y, rx, ry):
	return '<ellipse cx="%s" cy="%s" rx="%s" ry="%s"/>' % (_f(x), _f(y), _f(rx), _f(ry))


def path(d, extra=""):
	return '<path d="%s" %s/>' % (d, extra)


def g(body, x=0, y=0, s=1.0, flip=False, rot=0.0, extra=""):
	return "<g %s %s>%s</g>" % (tr(x, y, s, flip, rot), extra, body)


def col(fill, body, op=1.0):
	return '<g fill="%s" opacity="%s">%s</g>' % (fill, _f(op), body)


def eyes(x, y, gap=14, r=4.5, c="#ff4030", slant=0):
	"""一对发光的眼睛（放进 glows 层用 Scene.glow 叠光，这里画实心的瞳孔）"""
	return '<g fill="%s">%s%s</g>' % (c, ell(x - gap / 2, y + slant, r, r * 0.7), ell(x + gap / 2, y - slant, r, r * 0.7))


# ================================================================ 墙上的东西
def window(x, y, w=200, h=260, moon=True, rain=False, curtains=True, sky="#2a3d63", glow="#d9e7ff", night_rng=None):
	"""窗：窗框、十字窗棂、窗外夜空（月亮、雨），两边窗帘。x, y = 左上角"""
	out = ['<g>']
	out.append('<rect x="%s" y="%s" width="%s" height="%s" fill="%s"/>' % (_f(x), _f(y), _f(w), _f(h), sky))
	if moon:
		out.append('<circle cx="%s" cy="%s" r="%s" fill="%s" opacity="0.95"/>' % (_f(x + w * 0.68), _f(y + h * 0.3), _f(w * 0.15), glow))
		out.append('<circle cx="%s" cy="%s" r="%s" fill="%s"/>' % (_f(x + w * 0.62), _f(y + h * 0.27), _f(w * 0.13), sky))
	if rain:
		rng = night_rng or random.Random(5)
		lines = []
		for i in range(40):
			rx = x + rng.random() * w
			ry = y + rng.random() * h
			lines.append('<line x1="%s" y1="%s" x2="%s" y2="%s"/>' % (_f(rx), _f(ry), _f(rx - 6), _f(ry + 22)))
		out.append('<g stroke="%s" stroke-opacity="0.45" stroke-width="1.5">%s</g>' % (glow, "".join(lines)))
	fr = "#0a0c12"
	out.append('<g fill="none" stroke="%s" stroke-width="10"><rect x="%s" y="%s" width="%s" height="%s"/></g>' % (fr, _f(x), _f(y), _f(w), _f(h)))
	out.append('<g stroke="%s" stroke-width="7"><line x1="%s" y1="%s" x2="%s" y2="%s"/><line x1="%s" y1="%s" x2="%s" y2="%s"/></g>' % (fr, _f(x + w / 2), _f(y), _f(x + w / 2), _f(y + h), _f(x), _f(y + h / 2), _f(x + w), _f(y + h / 2)))
	out.append('<rect x="%s" y="%s" width="%s" height="14" fill="%s"/>' % (_f(x - 16), _f(y + h), _f(w + 32), fr))
	if curtains:
		out.append(curtain(x, y, w, h, False) + curtain(x, y, w, h, True))
	out.append("</g>")
	return "".join(out)


def curtain(x, y, w, h, right=False):
	"""一边窗帘：从横杆上垂下来，在 60% 高处被绑带收住，下摆散开"""
	cw = w * 0.42
	d = "M-40 -24 H%s C%s %s %s %s %s %s C%s %s %s %s %s %s H-52 C-48 %s -44 %s -40 -24z" % (
		_f(cw), _f(cw - 10), _f(h * 0.25), _f(cw * 0.35), _f(h * 0.5), _f(cw * 0.25), _f(h * 0.62),
		_f(cw * 0.45), _f(h * 0.75), _f(cw * 0.6), _f(h * 0.95), _f(cw * 0.55), _f(h + 40), _f(h * 0.7), _f(h * 0.3))
	folds = ""
	for i, fx in enumerate((-20, 8, cw * 0.45)):
		folds += '<path d="M%s -20 C%s %s %s %s %s %s" stroke="#000" stroke-opacity="0.45" stroke-width="3" fill="none"/>' % (_f(fx), _f(fx + 4), _f(h * 0.3), _f(fx * 0.6 + 6), _f(h * 0.5), _f(fx * 0.5 + cw * 0.12), _f(h * 0.6))
	tie = '<ellipse cx="%s" cy="%s" rx="16" ry="7" fill="#1a1622"/>' % (_f(cw * 0.25), _f(h * 0.62))
	rod = '<rect x="-56" y="-34" width="%s" height="10" rx="5" fill="#09080d"/>' % _f(w / 2 + 70)
	body = '<g fill="#0c0b12">' + path(d) + '</g>' + folds + tie + rod
	if right:
		return '<g transform="translate(%s %s) scale(-1 1)">%s</g>' % (_f(x + w), _f(y), body)
	return '<g transform="translate(%s %s)">%s</g>' % (_f(x), _f(y), body)


def frame(x, y, w, h, inner="#3a2e44", kind="photo"):
	"""墙上的画框（剪影里留一块颜色）"""
	out = '<rect x="%s" y="%s" width="%s" height="%s" fill="#0b0910"/>' % (_f(x - 8), _f(y - 8), _f(w + 16), _f(h + 16))
	out += '<rect x="%s" y="%s" width="%s" height="%s" fill="%s"/>' % (_f(x), _f(y), _f(w), _f(h), inner)
	return out


# ================================================================ 家具（原点 = 底部中心）
def bed(x, y=FLOOR + 40, s=1.0, flip=False):
	b = path("M-210 0v-120h18v40h380v-60h18v140h-18v-30h-380v30z")
	b += rr(-190, -118, 120, 36, 16)
	b += path("M-190 -82c60 -18 160 -30 380 -10v42h-380z")
	b += path("M-200 0c20 -30 60 -26 80 -10 c20 -20 60 -22 80 -4 c20 -18 60 -18 80 0 c20 -16 60 -16 80 0 c20 -14 50 -12 70 6z", 'opacity="0.0"')
	return g(b, x, y, s, flip)


def crib(x, y=FLOOR + 30, s=1.0, flip=False):
	b = rr(-150, -200, 14, 200, 4) + rr(136, -200, 14, 200, 4) + rr(-150, -90, 300, 16, 3) + rr(-150, -200, 300, 12, 3)
	for i in range(11):
		b += rr(-130 + i * 26, -194, 6, 110, 3)
	b += rr(-140, -76, 280, 20, 6)
	return g(b, x, y, s, flip)


def wardrobe(x, y=FLOOR + 10, s=1.0, flip=False, ajar=False):
	b = path("M-110 0v-330q0 -20 20 -24h180q20 4 20 24v330h-12v12h-20v-12h-156v12h-20v-12z")
	b += path("M-120 -350q120 -40 240 0v-12h-240z")
	if ajar:
		b += '<path d="M2 -320v300l70 18v-336z" fill="#000" opacity="0.6"/>'
	return g(b, x, y, s, flip)


def door(x, y=FLOOR + 6, s=1.0, open_=0.0, light="#ffd88a"):
	"""门：open_ 0~1 开着的缝漏光"""
	b = '<rect x="-80" y="-300" width="160" height="300" fill="#08070b"/>'
	if open_ > 0:
		w = 150 * open_
		b += '<path d="M-74 -294h%s v294h-%s z" fill="%s" opacity="0.9"/>' % (_f(w), _f(w), light)
	b += '<path d="M-74 -294h148v294h-148z" fill="none" stroke="#08070b" stroke-width="10"/>'
	if open_ > 0:
		w = 150 * open_
		b += '<path d="M%s -294l40 -10v320l-40 -16z" fill="#0a0910"/>' % _f(-74 + w)
	b += '<circle cx="52" cy="-150" r="7" fill="#0a0910"/>' if open_ == 0 else ""
	return g(b, x, y, s)


def bathtub(x, y=FLOOR + 40, s=1.0, flip=False):
	b = path("M-230 -150h460v14c0 70 -50 106 -110 112h-240c-60 -6 -110 -42 -110 -112z")
	b += path("M-170 -30l-20 30h18l22 -26zM170 -30l20 30h-18l-22 -26z")
	b += path("M180 -150v-110q0 -30 -30 -30h-20v12h20q14 0 14 18v110z")
	b += rr(118, -292, 34, 12, 4)
	return g(b, x, y, s, flip)


def sink_mirror(x, y=FLOOR + 10, s=1.0, mirror_col="#3a6680"):
	b = path("M-20 0v-170h40v170z")
	b += path("M-90 -170h180q-10 50 -90 56q-80 -6 -90 -56z")
	b += rr(-8, -196, 16, 26, 4)
	m = '<ellipse cx="0" cy="-330" rx="86" ry="110" fill="#0b0910"/><ellipse cx="0" cy="-330" rx="72" ry="96" fill="%s"/>' % mirror_col
	return g(m + b, x, y, s)


def toilet(x, y=FLOOR + 30, s=1.0, flip=False):
	b = path("M-60 0l10 -70h-30q-10 -40 20 -50h140q30 10 20 50h-30l10 70z")
	b += rr(30, -250, 70, 130, 10)
	return g(b, x, y, s, flip)


def stove(x, y=FLOOR + 20, s=1.0, fire="#ff8a3c", flames=True):
	b = rr(-140, -240, 280, 240, 10) + rr(-150, -260, 300, 26, 6)
	b += rr(-110, -200, 220, 140, 14)
	b += path("M-120 -300h240v40h-240z")
	inner = '<rect x="-96" y="-186" width="192" height="112" rx="10" fill="%s" opacity="0.85"/>' % fire if flames else ""
	return g(b, x, y, s) + (g(inner, x, y, s) if inner else "")


def fridge(x, y=FLOOR + 10, s=1.0, open_=False, light="#e8f6ff"):
	b = rr(-100, -380, 200, 380, 18)
	if open_:
		b += '<rect x="-86" y="-366" width="172" height="350" rx="8" fill="%s" opacity="0.92"/>' % light
		b += '<g fill="#0b0d12">%s%s%s</g>' % (rr(-86, -270, 172, 6, 2), rr(-86, -170, 172, 6, 2), rr(-86, -80, 172, 6, 2))
		b += path("M100 -380l70 30v330l-70 20z")
	else:
		b += '<path d="M-100 -250h200" stroke="#000" stroke-width="5" opacity="0.6"/>' + rr(70, -340, 10, 70, 4)
	return g(b, x, y, s)


def table(x, y=FLOOR + 40, s=1.0, cloth=True):
	b = rr(-200, -170, 400, 16, 4) + rr(-180, -160, 14, 160, 4) + rr(166, -160, 14, 160, 4)
	if cloth:
		b += path("M-215 -172h430v20c-20 40 -40 30 -60 50c-20 -20 -40 -10 -60 10c-20 -20 -40 -16 -60 0c-20 -16 -40 -16 -60 0c-20 -16 -40 -18 -60 0c-20 -20 -40 -26 -60 -10c-20 -20 -40 -30 -70 -50z")
	return g(b, x, y, s)


def chair(x, y=FLOOR + 40, s=1.0, flip=False):
	b = rr(-50, -110, 100, 12, 3) + rr(-46, -100, 10, 100, 3) + rr(36, -100, 10, 100, 3) + rr(36, -250, 10, 150, 3)
	b += rr(-40, -250, 86, 12, 4) + rr(-40, -210, 86, 8, 4)
	return g(b, x, y, s, flip)


def shelf(x, y, w=260, s=1.0, items=("book", "jar", "book")):
	b = rr(-w / 2, -8, w, 12, 2) + path("M%s 4l20 30h8l-8 -30zM%s 4l-20 30h-8l8 -30z" % (_f(-w / 2 + 20), _f(w / 2 - 20)))
	xx = -w / 2 + 20
	for it in items:
		if it == "book":
			for k in range(3):
				h = 50 + (k * 17) % 22
				b += rr(xx, -8 - h, 14, h, 2)
				xx += 16
			xx += 10
		elif it == "jar":
			b += path("M%s -8v-50q0 -8 8 -10v-8h28v8q8 2 8 10v50z" % _f(xx))
			xx += 56
		elif it == "clock":
			b += circ(xx + 26, -36, 28)
			xx += 60
	return g(b, x, y, s)


def lamp(x, y, s=1.0, lit=True):
	b = path("M-40 0l20 -60h40l20 60z") + rr(-4, 0, 8, 120, 3) + ell(0, 124, 40, 10)
	return g(b, x, y, s)


def rafters(seed=1, col="#0b0912"):
	"""阁楼的斜屋顶和房梁（直接画在近景）"""
	b = path("M0 0h960v60l-480 -40l-480 40z") + path("M0 0l260 0l-260 300z") + path("M960 0l-260 0l260 300z")
	for i in range(5):
		x = 140 + i * 170
		b += rr(x, 0, 22, 120 + (i % 2) * 20, 2)
	return b


def stairs(x, y=FLOOR + 40, s=1.0, n=7, flip=False):
	d = "M0 0"
	for i in range(n):
		d += "h-40v-36"
	d += "h-30v%sh%sz" % (_f(36 * n), _f(40 * n + 30))
	b = path(d) + rr(-40 * n - 30, -36 * n - 140, 10, 140, 3)
	for i in range(n):
		b += rr(-40 * i - 50, -36 * (i + 1) - 90, 6, 90, 2)
	b += path("M-10 -110 L%s %s" % (_f(-40 * n - 30), _f(-36 * n - 130)), 'stroke="#0b0a10" stroke-width="10" fill="none"')
	return g(b, x, y, s, flip)


def fence(x0, x1, y=FLOOR + 10, h=150):
	b = ""
	xx = x0
	while xx < x1:
		b += path("M%s %s v-%s l13 -18 l13 18 v%s z" % (_f(xx), _f(y), _f(h), _f(h)))
		xx += 38
	b += rr(x0 - 10, y - h * 0.75, x1 - x0 + 20, 12, 3) + rr(x0 - 10, y - h * 0.3, x1 - x0 + 20, 12, 3)
	return b


def tree(x, y=FLOOR + 20, s=1.0, flip=False, bare=True):
	b = path("M-30 0c10 -80 0 -160 -10 -240c-40 -40 -90 -50 -140 -40c50 -20 100 -10 130 10c-10 -50 -50 -90 -90 -110c50 10 90 50 110 100c10 -50 0 -110 -30 -150c40 30 60 90 50 160c30 -40 80 -60 130 -60c-50 20 -90 50 -110 100c40 -20 100 -10 140 20c-50 -10 -100 -10 -130 20c-10 70 -10 140 0 190z")
	if not bare:
		b += ell(-20, -290, 150, 110) + ell(-110, -230, 80, 60) + ell(90, -240, 90, 60)
	return g(b, x, y, s, flip)


def grass(x0, x1, y=FLOOR + 60, h=40, rng=None, density=6):
	rng = rng or random.Random(3)
	d = "M%s %s" % (_f(x0), _f(y))
	xx = x0
	while xx < x1:
		hh = h * (0.4 + rng.random())
		d += "L%s %s L%s %s" % (_f(xx + 2), _f(y - hh), _f(xx + 4), _f(y))
		xx += density * (0.5 + rng.random())
	d += "L%s %s L%s %s z" % (_f(x1), _f(y + 40), _f(x0), _f(y + 40))
	return path(d)


def moon(x, y, r=60, col="#f4ecd0", sky="#1b2638"):
	return '<circle cx="%s" cy="%s" r="%s" fill="%s"/><circle cx="%s" cy="%s" r="%s" fill="%s" opacity="0.0"/>' % (_f(x), _f(y), _f(r), col, _f(x - r * 0.3), _f(y - r * 0.2), _f(r * 0.9), sky)


# ================================================================ 小物件
def music_box(x, y=FLOOR + 40, s=1.0, dancer=True):
	"""八音盒：开着盖子，上面一个少了一条腿的芭蕾舞女"""
	b = rr(-70, -70, 140, 70, 6) + rr(-76, -78, 152, 10, 3) + rr(-60, -40, 120, 4, 2)
	b += path("M68 -76 L118 -186 L128 -180 L80 -74z")
	b += rr(-8, -90, 16, 14, 3)
	if dancer:
		b += path("M-2 -90 L-4 -128 C-24 -128 -34 -124 -40 -118 C-30 -132 -16 -136 -2 -138 L-2 -150 C-18 -160 -26 -176 -30 -186 C-16 -172 -6 -164 0 -160 C-6 -164 -8 -170 -6 -176 C-4 -186 8 -186 10 -176 C12 -170 10 -164 4 -160 C12 -166 22 -176 30 -190 C26 -174 18 -160 6 -150 L6 -138 C22 -134 36 -126 42 -118 C30 -126 16 -128 4 -128 L4 -90z")
	return g(b, x, y, s)


def candle(x, y, s=1.0, lit=True):
	b = rr(-10, -60, 20, 60, 3) + path("M-10 -60q-4 10 2 14q2 -6 4 -14z") + rr(-1.5, -70, 3, 10, 1)
	return g(b, x, y, s)


def flame(x, y, s=1.0, c="#ffcf6a"):
	return '<path d="M0 0c-8 -8 -8 -20 0 -34c8 14 8 26 0 34z" fill="%s" %s/>' % (c, tr(x, y, s))


def jar(x, y, s=1.0, lid=True):
	b = path("M-36 0q-10 0 -10 -12v-80q0 -16 14 -20v-14h64v14q14 4 14 20v80q0 12 -10 12z")
	if lid:
		b += rr(-38, -140, 76, 18, 4)
	return g(b, x, y, s)


def teddy(x, y=FLOOR + 40, s=1.0, flip=False, button_eye=True, missing_arm=False):
	b = ell(0, -50, 46, 52) + circ(0, -128, 38) + circ(-30, -160, 15) + circ(30, -160, 15)
	b += ell(-26, -6, 22, 14) + ell(26, -6, 22, 14)
	b += ell(-46, -66, 14, 30) if not missing_arm else path("M-40 -84l-10 6 4 6 -8 4 6 6z")
	b += ell(46, -66, 14, 30)
	b += ell(0, -118, 16, 12)
	return g(b, x, y, s, flip)


def rabbit(x, y=FLOOR + 40, s=1.0, flip=False, key=True):
	"""发条兔：长耳朵、背上一把发条钥匙"""
	b = ell(0, -60, 40, 56) + circ(4, -134, 30) + path("M-10 -158c-10 -50 -6 -90 6 -100c10 10 10 50 2 100z") + path("M14 -156c6 -48 22 -84 36 -90c6 14 -6 54 -24 92z")
	b += ell(-20, -6, 24, 10) + ell(22, -6, 24, 10) + ell(34, -80, 10, 22)
	if key:
		b += rr(-56, -78, 20, 8, 3) + path("M-56 -74c-14 -20 -30 -20 -30 -6c0 12 16 10 30 6zM-56 -74c-14 20 -30 22 -30 8c0 -12 16 -12 30 -8z")
	return g(b, x, y, s, flip)


def moth_man(x, y=FLOOR + 40, s=1.0, flip=False):
	"""天蛾人：瘦高的身子，毛领，一对带齿边的大翅膀（眼斑用 moth_eyespots 另外画亮色）"""
	fw = "M-6 -236 C-60 -300 -160 -350 -236 -338 C-226 -318 -228 -300 -214 -290 C-224 -276 -216 -262 -200 -256 C-206 -242 -194 -228 -176 -228 C-140 -214 -80 -212 -14 -206z"
	hw = "M-10 -210 C-70 -214 -150 -196 -170 -160 C-176 -130 -150 -106 -122 -110 C-112 -96 -92 -94 -84 -106 C-60 -110 -30 -140 -8 -176z"
	wings = path(fw) + path(hw) + g(path(fw) + path(hw), 0, 0, 1, True)
	body = path("M-14 0 L-8 -120 C-18 -150 -16 -200 -10 -226 L10 -226 C16 -200 18 -150 8 -120 L14 0 L6 0 L0 -100 L-6 0z")
	mane = path("M-22 -236 l6 -12 4 8 6 -12 6 10 6 -12 6 10 6 -12 4 8 6 12 -6 16 h-38z")
	head = ell(0, -262, 15, 18)
	ant = '<path d="M-6 -278 C-20 -320 -48 -336 -70 -332 M6 -278 C20 -320 48 -336 70 -332" stroke="#0b0a10" stroke-width="4" fill="none"/>'
	for k in range(6):
		t = k / 6
		ant += '<path d="M%s %s l-6 -10 M%s %s l6 -10" stroke="#0b0a10" stroke-width="2.4"/>' % (_f(-10 - 56 * t), _f(-290 - 40 * t + 10 * t * t), _f(10 + 56 * t), _f(-290 - 40 * t + 10 * t * t))
	return g(wings + body + mane + head + ant, x, y, s, flip)


def moth_eyespots(x, y=FLOOR + 40, s=1.0, c="#ffb05a", flip=False):
	b = '<g fill="%s">%s%s</g>' % (c, ell(-150, -278, 22, 15), ell(150, -278, 22, 15))
	b += '<g fill="#000" opacity="0.75">%s%s</g>' % (ell(-150, -278, 9, 7), ell(150, -278, 9, 7))
	b += '<g fill="%s" opacity="0.8">%s%s</g>' % (c, ell(-118, -150, 10, 8), ell(118, -150, 10, 8))
	return g(b, x, y, s, flip)


def hag(x, y=FLOOR + 40, s=1.0, flip=False):
	"""噤声婆：驼背、披肩、手杖"""
	b = path("M-60 0c-10 -60 0 -130 30 -170c-10 -30 0 -60 30 -66c34 -4 50 24 44 50c30 20 40 60 30 100l10 86z")
	b += path("M-40 -150c-30 30 -50 60 -56 90l10 4c10 -30 30 -60 56 -80z")
	b += rr(-104, -70, 7, 70, 3)
	return g(b, x, y, s, flip)


def hag_mouths(x, y=FLOOR + 40, s=1.0, c="#9cff6a", flip=False):
	b = ""
	for (mx, my) in ((-10, -140), (16, -110), (-26, -90), (10, -60), (30, -150)):
		b += '<path d="M%s %s q8 6 16 0 q-8 3 -16 0z" fill="none" stroke="%s" stroke-width="2.5"/>' % (_f(mx), _f(my), c)
	return g(b, x, y, s, flip)


def ghost_child(x, y=FLOOR + 40, s=1.0, flip=False):
	"""溺水童灵：小孩的轮廓，头发往下滴水，下摆散开"""
	b = path("M-36 0c-6 -40 -10 -90 -4 -120c-20 -10 -22 -60 4 -76c20 -14 50 -6 58 16c10 24 0 50 -12 60c8 30 6 80 -2 120c-8 -10 -12 -14 -16 0c-6 -12 -12 -12 -16 0c-4 -10 -10 -10 -12 0z")
	b += path("M-40 -190c-6 30 -6 60 -2 90l6 -2c-2 -30 0 -60 4 -86z") + path("M28 -184c8 30 8 60 2 90l-6 -2c4 -30 4 -60 -2 -86z")
	return g(b, x, y, s, flip)


def snowman(x, y=FLOOR + 40, s=1.0, flip=False):
	"""冰柜雪人（策划案 20）：两个雪球、歪桶帽、树枝手、围巾尾巴"""
	b = ell(0, -62, 58, 60) + circ(0, -150, 40)
	b += path("M-26 -186l4 -34h46l6 34z")                      # 桶帽
	b += path("M44 -96l60 -44l4 6l-40 32l30 -6l2 6l-44 10z")   # 树枝手（右）
	b += path("M-44 -96l-56 -30l-2 6l40 26l-24 4l2 6l40 -8z")  # 树枝手（左）
	b += path("M-34 -118h68v14h-20l6 52h-16l-4 -52h-34z")       # 围巾
	b += ell(-22, -4, 18, 8) + ell(22, -4, 18, 8)
	return g(b, x, y, s, flip)


def candle_girl(x, y=FLOOR + 40, s=1.0, flip=False):
	"""烛泪（策划案 20）：蜡烛身子往下淌成裙摆，蜡发，头顶一根没点过的烛芯"""
	b = path("M-60 0c10 -10 20 -14 26 -30l8 -110h52l8 110c6 16 16 20 26 30z")
	b += path("M-40 0c4 -14 10 -10 12 -26M30 0c-2 -14 -8 -12 -10 -24", 'stroke="#0b0a10" stroke-width="4"')
	b += path("M-22 -140l-14 -10 4 -8 14 6zM22 -140l16 -8 -2 -8 -16 4z")
	b += ell(0, -170, 26, 30) + path("M-28 -170c-4 24 -2 40 4 52h8c-4 -14 -4 -30 -2 -46zM28 -170c4 24 2 40 -4 52h-8c4 -14 4 -30 2 -46z")
	b += path("M-1 -198c-2 -10 4 -16 0 -24l4 0c4 8 -2 14 0 24z")
	return g(b, x, y, s, flip)


def seed_doll(x, y=FLOOR + 40, s=1.0, flip=False):
	"""种子娃娃（策划案 20）：一颗胖豆子，裂缝，根须脚，头顶两片嫩叶"""
	b = ell(0, -70, 50, 66)
	b += path("M-30 -14l-26 14h10l20 -8zM30 -14l26 14h-10l-20 -8z")             # 根须脚
	b += path("M-46 -84l-34 26l4 4l34 -22zM46 -84l34 26l-4 4l-34 -22z")          # 根须手
	b += path("M-2 -134c-2 -16 2 -28 0 -40h4c2 12 -2 24 0 40z")                   # 茎
	b += path("M0 -172c-20 -20 -44 -20 -58 -8c20 6 40 10 58 8zM2 -172c18 -22 42 -24 56 -14c-18 8 -38 14 -56 14z")
	return g(b, x, y, s, flip)


def pinwheel_doll(x, y=FLOOR + 40, s=1.0, flip=False):
	"""纸风车（策划案 20）：筷子、折纸裙、圆纸脸、背后四片叶轮"""
	b = rr(-3, -150, 6, 150, 2)
	b += path("M-10 -150l-44 80h108l-44 -80z")                                  # 折纸裙
	b += circ(0, -178, 22)
	for k in range(4):
		a = math.pi / 4 + k * math.pi / 2
		ca, sa = math.cos(a), math.sin(a)
		x1, y1 = ca * 70, -178 + sa * 70
		x2, y2 = x1 - sa * 40, y1 + ca * 40
		b += path("M0 -178L%s %sL%s %sz" % (_f(x1), _f(y1), _f(x2), _f(y2)))
	b += path("M-10 -120l-40 20l2 6l40 -18zM10 -120l40 20l-2 6l-40 -18z")       # 纸带手
	return g(b, x, y, s, flip)


def tin_train(x, y=FLOOR + 40, s=1.0, flip=False):
	"""铁皮小火车（策划案 20）：圆锅炉、烟囱、驾驶室、四个轮子、驾驶室上探出一个小锡兵"""
	b = rr(-90, -36, 180, 16, 3)                                                 # 底盘
	b += rr(-86, -100, 110, 64, 30)                                              # 锅炉
	b += rr(20, -130, 70, 94, 4) + rr(14, -138, 82, 10, 3)                      # 驾驶室 + 顶
	b += path("M-62 -100l-6 -44h26l-6 44z") + rr(-74, -152, 38, 10, 3)         # 烟囱
	b += path("M-90 -36l-22 30h22z")                                             # 排障器
	for k in (-60, -24, 30, 66):
		b += circ(k, -16, 18)
	b += rr(46, -168, 14, 30, 4) + rr(44, -182, 18, 16, 3) + circ(53, -146, 7)  # 小锡兵
	b += rr(92, -96, 8, 6, 2) + path("M100 -108l14 8l-14 8z")                   # 发条钥匙
	return g(b, x, y, s, flip)


def ring(x, y, r, w):
	"""圆环（剪影层里画空心的泡泡）"""
	d = "M%s %sa%s %s 0 1 0 %s 0a%s %s 0 1 0 %s 0z" % (_f(x - r), _f(y), _f(r), _f(r), _f(2 * r), _f(r), _f(r), _f(-2 * r))
	r2 = r - w
	d += "M%s %sa%s %s 0 1 1 %s 0a%s %s 0 1 1 %s 0z" % (_f(x - r2), _f(y), _f(r2), _f(r2), _f(2 * r2), _f(r2), _f(r2), _f(-2 * r2))
	return path(d, 'fill-rule="evenodd"')


def bubble_doll(x, y=FLOOR + 40, s=1.0, flip=False):
	"""泡泡（策划案 20）：一个大泡泡（空心圈 + 半透明肚子），戴着瓶盖，举着泡泡棒，旁边两个小泡泡"""
	b = ring(0, -110, 70, 7)
	b += '<circle cx="0" cy="-110" r="64" opacity="0.22"/>'
	b += rr(-18, -192, 36, 14, 4)                                                # 瓶盖
	b += path("M-66 -96l-40 -60l6 -4l40 60z")                                   # 泡泡棒
	b += ring(-112, -176, 20, 5) + ring(62, -196, 10, 3) + ring(82, -150, 6, 2.5)
	return g(b, x, y, s, flip)


def tooth_fairy(x, y=FLOOR + 40, s=1.0, flip=False):
	"""牙仙（策划案 20）：一颗长翅膀的乳牙（方圆的牙冠 + 两条牙根），举着星星棒"""
	b = path("M-44 -160q0 -26 22 -26q12 0 22 8q10 -8 22 -8q22 0 22 26q0 30 -10 50q-6 14 -8 34q-2 16 -12 16q-10 0 -10 -24q0 -10 -4 -10q-4 0 -4 10q0 24 -10 24q-10 0 -12 -16q-2 -20 -8 -34q-10 -20 -10 -50z")
	b += path("M-40 -150q-60 -50 -76 -14q-6 24 46 34z") + path("M40 -150q60 -50 76 -14q6 24 -46 34z")
	b += rr(50, -232, 5, 70, 2) + path("M52 -248l6 12l13 2l-10 9l3 13l-12 -6l-12 6l3 -13l-10 -9l13 -2z")
	return g(b, x, y, s, flip)


def rag_doll(x, y=FLOOR + 40, s=1.0, flip=False):
	"""缝线布偶（策划案 20）：大头、两束毛线辫、裙子、手里一根长针拖着线"""
	b = circ(0, -150, 40) + ell(-40, -150, 12, 28) + ell(40, -150, 12, 28)
	b += path("M-34 -110h68l20 100h-108z") + rr(-26, -12, 16, 14, 4) + rr(10, -12, 16, 14, 4)
	b += path("M-34 -100l-26 50l8 4l26 -46z") + path("M34 -100l26 50l-8 4l-26 -46z")
	b += path("M58 -46l44 -110l4 2l-40 110z")
	b += path("M66 -60q30 30 10 60q-10 16 20 30", 'fill="none" stroke="#0b0a10" stroke-width="3"')
	return g(b, x, y, s, flip)


def crawler(x, y=FLOOR + 40, s=1.0, flip=False):
	"""爬行者：一团身子很多条腿"""
	b = ell(0, -40, 60, 34) + circ(46, -54, 22)
	for i, k in enumerate((-50, -26, -2, 22)):
		b += path("M%s -30l-20 30h6l22 -26z" % _f(k)) + path("M%s -30l18 30h6l-16 -30z" % _f(k + 10))
	return g(b, x, y, s, flip)


def toy_soldier(x, y=FLOOR + 40, s=1.0, flip=False):
	"""玩具兵：高帽子、圆脸、上衣、两条腿、扛着枪"""
	b = rr(-16, -262, 32, 50, 6) + rr(-20, -214, 40, 6, 2) + circ(0, -190, 18)
	b += rr(-24, -170, 48, 78, 8) + rr(-30, -168, 10, 60, 4) + rr(-18, -94, 14, 94, 3) + rr(4, -94, 14, 94, 3)
	b += rr(26, -250, 6, 150, 2) + path("M29 -258l-5 -16h10z") + rr(20, -150, 16, 10, 3)
	return g(b, x, y, s, flip)


def rocking_horse(x, y=FLOOR + 40, s=1.0, flip=False):
	b = path("M-150 -10q150 40 300 0l6 10q-156 44 -312 0z")
	b += path("M-100 -14l20 -70h10l-14 70zM100 -14l-20 -70h-10l14 70z")
	b += path("M-110 -90q0 -40 40 -50h120l30 -70q10 -20 40 -10l30 20l-6 14l-26 -6l-24 60q-10 40 -50 46h-110q-40 -6 -44 -4z")
	b += path("M60 -210l-30 30l-6 -4l24 -34z")
	return g(b, x, y, s, flip)


def blocks(x, y=FLOOR + 40, s=1.0, n=6, rng=None):
	rng = rng or random.Random(2)
	b = ""
	for i in range(n):
		bx = (i % 3) * 50 - 75 + rng.uniform(-6, 6)
		by = -(i // 3 + 1) * 48
		b += '<rect x="%s" y="%s" width="46" height="46" rx="3" transform="rotate(%s %s %s)"/>' % (_f(bx), _f(by), _f(rng.uniform(-8, 8)), _f(bx + 23), _f(by + 23))
	return g(b, x, y, s)


def ball(x, y, r=30):
	return circ(x, y - r, r)


def bomb(x, y, s=1.0, rot=0.0):
	"""卡通炸弹（引线的火花另外用 spark 画）"""
	b = circ(0, -40, 40) + rr(-12, -88, 24, 14, 3) + path("M2 -86q4 -26 24 -30", 'fill="none" stroke="#0b0a10" stroke-width="5"')
	return g(b, x, y, s, rot=rot)


def spark(x, y, s=1.0, c="#ffd36a"):
	b = '<path d="M0 -16l4 10 12 -4 -8 10 10 8 -13 0 -3 12 -4 -12 -12 2 9 -9 -8 -9 12 3z" fill="%s"/>' % c
	return g(b, x, y, s)


def firework(x, y, r=60, c="#ff9ad5", n=14, rng=None):
	rng = rng or random.Random(4)
	ls = []
	for i in range(n):
		a = i / n * math.tau + rng.uniform(-0.1, 0.1)
		rr_ = r * rng.uniform(0.6, 1.0)
		ls.append('<line x1="%s" y1="%s" x2="%s" y2="%s"/>' % (_f(x + math.cos(a) * rr_ * 0.25), _f(y + math.sin(a) * rr_ * 0.25), _f(x + math.cos(a) * rr_), _f(y + math.sin(a) * rr_)))
		ls.append('<circle cx="%s" cy="%s" r="2.5" fill="%s" stroke="none"/>' % (_f(x + math.cos(a) * rr_ * 1.1), _f(y + math.sin(a) * rr_ * 1.1), c))
	return '<g stroke="%s" stroke-width="2.5" stroke-linecap="round">%s</g>' % (c, "".join(ls))


def cake(x, y, s=1.0, candles=3):
	b = rr(-80, -60, 160, 60, 8) + path("M-80 -60q20 16 40 0q20 16 40 0q20 16 40 0q20 16 40 0v-10h-160z") + rr(-60, -100, 120, 40, 6)
	for i in range(candles):
		cx = -40 + i * (80 / max(1, candles - 1)) if candles > 1 else 0
		b += rr(cx - 3, -130, 6, 30, 2)
	b += rr(-100, 0, 200, 8, 3)
	return g(b, x, y, s)


def gift(x, y, s=1.0):
	b = rr(-50, -80, 100, 80, 4) + rr(-56, -96, 112, 20, 4) + path("M0 -96c-20 -30 -50 -30 -40 -10c6 10 30 10 40 10zM0 -96c20 -30 50 -30 40 -10c-6 10 -30 10 -40 10z")
	return g(b, x, y, s)


def balloon(x, y, s=1.0, c=None):
	b = ell(0, -170, 36, 44) + path("M-4 -126l4 8 4 -8z") + path("M0 -118q-14 40 6 70q-16 30 -6 48", 'fill="none" stroke="#0b0a10" stroke-width="2"')
	return g(b, x, y, s)


def umbrella(x, y, s=1.0, rot=0.0):
	b = path("M-110 -150q110 -100 220 0q-18 -14 -36 0q-18 -14 -37 0q-18 -14 -37 0q-18 -14 -37 0q-18 -14 -37 0q-18 -14 -36 0z") + rr(-3, -170, 6, 170, 2) + path("M3 -4q0 20 -18 20q-14 0 -14 -14h6q0 8 8 8q12 0 12 -14z")
	return g(b, x, y, s, rot=rot)


def duck(x, y, s=1.0, flip=False):
	b = path("M-60 -10q-10 -40 30 -50q0 -40 30 -44q34 0 34 30q0 10 -6 18l26 4q-8 14 -26 12q30 20 10 40q-20 20 -80 16q-30 -2 -18 -26z")
	return g(b, x, y, s, flip)


def toothbrush_cup(x, y, s=1.0, n=4):
	b = path("M-40 0l-8 -90h96l-8 90z")
	for i in range(n):
		a = -18 + i * 12
		b += '<g transform="rotate(%s)">%s%s</g>' % (_f(a), rr(-3, -190, 6, 110, 3), rr(-6, -200, 12, 26, 3))
	return g(b, x, y, s)


def bottle(x, y, s=1.0, cross=False):
	b = path("M-30 0v-90q0 -14 14 -18v-16h32v16q14 4 14 18v90z") + rr(-20, -138, 40, 14, 3)
	return g(b, x, y, s)


def kettle(x, y, s=1.0):
	b = path("M-80 0q-14 -70 30 -100h100q44 30 30 100z") + path("M-60 -96q60 -60 120 0z") + rr(-10, -132, 20, 12, 4)
	b += path("M70 -60l70 -40l6 10l-60 46z") + path("M-70 -90q-40 0 -40 40q0 20 20 30", 'fill="none" stroke="#0b0a10" stroke-width="12"')
	return g(b, x, y, s)


def pot(x, y, s=1.0):
	b = path("M-110 0q-10 -60 -6 -110h232q4 50 -6 110z") + rr(-126, -122, 252, 16, 6) + rr(-150, -110, 30, 12, 4) + rr(120, -110, 30, 12, 4)
	return g(b, x, y, s)


def popcorn_machine(x, y=FLOOR + 40, s=1.0):
	b = rr(-90, -120, 180, 120, 6) + path("M-110 -320h220l-30 -40h-160z") + rr(-96, -320, 192, 200, 4)
	b += rr(-70, 0, 14, 20, 3) + rr(56, 0, 14, 20, 3)
	inner = '<rect x="-84" y="-306" width="168" height="176" rx="4" fill="#fff2c0" opacity="0.18"/>'
	return g(b, x, y, s) + g(inner, x, y, s)


def popcorn(x, y, r=7):
	return '<path d="M%s %s m-%s 0a%s %s 0 1 1 %s 0a%s %s 0 1 1 -%s 0" />' % (_f(x), _f(y), _f(r), _f(r), _f(r), _f(r * 2), _f(r), _f(r), _f(r * 2)) + circ(x + r * 0.6, y - r * 0.6, r * 0.8)


def gingerbread(x, y, s=1.0, flip=False):
	b = circ(0, -110, 26) + path("M-30 -86h60l40 20l-6 14l-34 -10v20l24 42l-14 6l-30 -40l-30 40l-14 -6l24 -42v-20l-34 10l-6 -14z")
	return g(b, x, y, s, flip)


def knife_fork(x, y, s=1.0, rot=0.0):
	b = path("M-30 0v-120q0 -30 10 -50v170zM10 0v-100h-10v-60h4v40h4v-40h4v40h4v-40h4v60h-10v100z")
	return g(b, x, y, s, rot=rot)


def mushroom(x, y, s=1.0, flip=False):
	b = path("M-14 0q-6 -40 2 -70h24q8 30 2 70z") + path("M-60 -60q0 -60 60 -64q60 4 60 64q-60 -14 -120 0z")
	return g(b, x, y, s, flip)


def scarecrow(x, y=FLOOR + 30, s=1.0):
	b = rr(-6, -320, 12, 320, 3) + rr(-140, -250, 280, 12, 3) + path("M-120 -248h240l-20 30l-40 4l-20 120h-80l-20 -120l-40 -4z")
	b += circ(0, -280, 34) + path("M-50 -300h100l-14 -10q-36 -40 -72 0z")
	return g(b, x, y, s)


def gnome(x, y, s=1.0, flip=False):
	b = path("M-36 0q-10 -60 6 -80q-8 -40 30 -120q38 80 30 120q16 20 6 80z") + path("M-30 -80q30 60 60 0q-10 40 -30 50q-20 -10 -30 -50z", 'opacity="0"')
	b += path("M-20 -84q20 70 40 0z", 'opacity="0"')
	return g(b, x, y, s, flip)


def nest(x, y, s=1.0):
	b = path("M-50 0q-30 -60 0 -110q50 -40 100 0q30 50 0 110q-50 20 -100 0z") + rr(-4, -140, 8, 34, 3)
	return g(b, x, y, s)


def watering_can(x, y, s=1.0, flip=False):
	b = path("M-60 0v-90h100v90z") + path("M40 -70l70 -50l6 8l-64 60z") + path("M-60 -80q-50 0 -50 30q0 30 50 30", 'fill="none" stroke="#0b0a10" stroke-width="12"') + rr(-44, -110, 70, 14, 6)
	return g(b, x, y, s, flip)


def gravestone(x, y, s=1.0, cross=False):
	if cross:
		b = rr(-8, -120, 16, 120, 3) + rr(-36, -96, 72, 14, 3)
	else:
		b = path("M-40 0v-80q0 -40 40 -40q40 0 40 40v80z")
	return g(b, x, y, s)


def trunk(x, y, s=1.0, open_=False):
	b = rr(-110, -100, 220, 100, 8) + rr(-110, -60, 220, 8, 2)
	if open_:
		b += path("M-110 -100l20 -110h220l-20 110z")
	else:
		b += path("M-110 -100q110 -60 220 0z")
	return g(b, x, y, s)


def dress_form(x, y=FLOOR + 30, s=1.0):
	b = rr(-6, -120, 12, 120, 3) + path("M-60 0l50 -16h20l50 16z") + path("M-50 -330q-14 30 6 70q-30 40 -26 140h140q4 -100 -26 -140q20 -40 6 -70q-50 -20 -100 0z") + circ(0, -350, 14)
	return g(b, x, y, s)


def bat(x, y, s=1.0, flip=False):
	b = path("M0 0q-10 -12 -30 -10q-20 -14 -40 -6q6 -16 0 -26q20 6 30 0q16 -4 22 10q6 -8 18 -8q12 0 18 8q6 -14 22 -10q10 6 30 0q-6 10 0 26q-20 -8 -40 6q-20 -2 -30 10z")
	return g(b, x, y, s, flip)


def radio(x, y, s=1.0):
	b = path("M-110 0v-120q0 -60 110 -70q110 10 110 70v120z") + rr(-20, -210, 6, 30, 2)
	inner = '<g fill="#000" opacity="0.5">' + "".join(rr(-80 + i * 14, -150, 6, 70, 3) for i in range(7)) + "</g>" + circ(60, -100, 16)
	return g(b + inner, x, y, s)


def telephone(x, y, s=1.0):
	b = path("M-70 0q-10 -60 20 -80h100q30 20 20 80z") + path("M-90 -90q-10 -30 20 -36h140q30 6 20 36l-30 6q-6 -16 -20 -16h-80q-14 0 -20 16z") + circ(0, -40, 26)
	return g(b, x, y, s)


def clock_tall(x, y=FLOOR + 20, s=1.0, face="#e8dfc8"):
	b = path("M-60 0v-300q0 -50 60 -60q60 10 60 60v300z") + rr(-70, -10, 140, 10, 3)
	f = '<circle cx="0" cy="-290" r="44" fill="%s"/><path d="M0 -290v-30M0 -290l20 10" stroke="#0b0a10" stroke-width="5"/>' % face
	pend = '<path d="M0 -240v120" stroke="#000" stroke-width="3" opacity="0.6"/><circle cx="0" cy="-116" r="12" fill="#000" opacity="0.6"/>'
	return g(b + f + pend, x, y, s)


def tv(x, y, s=1.0, screen="#9fb7d6"):
	b = rr(-120, -180, 240, 180, 14) + path("M-60 0l-20 30h10l20 -30zM60 0l20 30h-10l-20 -30z") + path("M-20 -180l-40 -60M20 -180l40 -60", 'stroke="#0b0a10" stroke-width="4" fill="none"')
	sc = '<rect x="-100" y="-164" width="170" height="148" rx="18" fill="%s"/>' % screen
	return g(b + sc, x, y, s)


def chandelier(x, y, s=1.0):
	b = rr(-2, -200, 4, 200, 1) + path("M-120 0q120 60 240 0l-8 -10q-112 50 -224 0z") + circ(0, 10, 20)
	for k in (-110, -55, 0, 55, 110):
		b += rr(k - 6, -26 + abs(k) * 0.05, 12, 30, 3)
	return g(b, x, y, s)


def hand(x, y, s=1.0, rot=0.0, flip=False):
	"""从暗处伸出的瘦长的手"""
	b = path("M0 0l-10 -150q-20 -10 -30 -40l-30 -50l8 -4l30 40l-10 -70l8 -2l14 64l4 -76h8l2 76l14 -66l8 2l-8 70l24 -50l8 4l-26 62q-10 30 -20 40l4 150z")
	return g(b, x, y, s, flip, rot)


def eyes_glow(scene, x, y, gap=16, r=4, c="#ff3b2a"):
	scene.glow(x - gap / 2, y, r * 6, c, 0.7)
	scene.glow(x + gap / 2, y, r * 6, c, 0.7)
	scene.fore(eyes(x, y, gap, r, c))


def rain(scene, x0, x1, y0, y1, n=120, col="#cfe4ff", op=0.35, slant=-8):
	lines = []
	for i in range(n):
		x = scene.rng.uniform(x0, x1)
		y = scene.rng.uniform(y0, y1)
		lines.append('<line x1="%s" y1="%s" x2="%s" y2="%s"/>' % (_f(x), _f(y), _f(x + slant), _f(y + 26)))
	scene.fore('<g stroke="%s" stroke-opacity="%s" stroke-width="1.6">%s</g>' % (col, _f(op), "".join(lines)))


def drops(scene, x, y0, y1, n=6, col="#9fd8ff"):
	out = []
	for i in range(n):
		yy = y0 + (y1 - y0) * i / max(1, n - 1)
		out.append('<path d="M%s %s q-5 8 0 12 q5 -4 0 -12z"/>' % (_f(x + scene.rng.uniform(-3, 3)), _f(yy)))
	scene.fore('<g fill="%s" opacity="0.8">%s</g>' % (col, "".join(out)))


def caption_marks(scene, cells, col="#ff6a3a"):
	"""地上的警告圈（炸弹将落下的格子）"""
	out = []
	for (x, y, r) in cells:
		out.append('<ellipse cx="%s" cy="%s" rx="%s" ry="%s" fill="none" stroke="%s" stroke-width="3" stroke-dasharray="10 7" opacity="0.85"/>' % (_f(x), _f(y), _f(r), _f(r * 0.35), col))
		out.append('<ellipse cx="%s" cy="%s" rx="%s" ry="%s" fill="%s" opacity="0.12"/>' % (_f(x), _f(y), _f(r), _f(r * 0.35), col))
	scene.wall_floor = True
	scene.top.insert(0, "".join(out))


# ================================================================ 第二批道具
def sheep(x, y=FLOOR + 40, s=1.0, flip=False):
	b = ""
	for (cx, cy, r) in ((-40, -70, 30), (-10, -86, 34), (24, -80, 32), (44, -62, 26), (-30, -46, 28), (10, -48, 30), (36, -44, 24)):
		b += circ(cx, cy, r)
	b += ell(-74, -84, 20, 16) + ell(-84, -92, 8, 5) + rr(-40, -30, 9, 30, 3) + rr(-14, -30, 9, 30, 3) + rr(16, -30, 9, 30, 3) + rr(36, -30, 9, 30, 3)
	return g(b, x, y, s, flip)


def nightlight(x, y, s=1.0):
	"""插在墙上的蘑菇夜灯（灯罩另外用亮色画）"""
	b = rr(-14, 0, 28, 30, 6) + rr(-6, -20, 12, 22, 3)
	return g(b, x, y, s)


def nightlight_cap(x, y, s=1.0, c="#ffd88a", lit=True):
	return '<path d="M-40 -18q0 -42 40 -46q40 4 40 46z" fill="%s" opacity="%s" %s/>' % (c, "0.95" if lit else "0.25", tr(x, y, s))


def scale(x, y=FLOOR + 40, s=1.0, tilt=10):
	b = path("M-60 0l20 -26h80l20 26z") + rr(-6, -300, 12, 280, 3) + circ(0, -306, 12)
	beam = rr(-170, -6, 340, 10, 4)
	beam += path("M-160 0l-50 110h100zM160 0l-50 110h100z", 'opacity="0"')
	beam += '<path d="M-160 0l-46 100M-160 0l46 100M160 0l-46 100M160 0l46 100" stroke="#0b0a10" stroke-width="3" fill="none"/>'
	beam += path("M-216 100h112q-10 30 -56 30q-46 0 -56 -30z") + path("M104 100h112q-10 30 -56 30q-46 0 -56 -30z")
	return g(b, x, y, s) + g(beam, x, y - 300 * s, s, rot=tilt)


def shower_curtain(x0, x1, y0, y1, figure=True):
	"""浴帘（半透明，后面有个影子）：直接画在 back 层"""
	d = "M%s %s" % (_f(x0), _f(y0))
	n = int((x1 - x0) / 40)
	for i in range(n + 1):
		d += " Q%s %s %s %s" % (_f(x0 + i * 40 + 20), _f(y0 + (14 if i % 2 else -6)), _f(x0 + i * 40 + 40), _f(y0))
	d += " L%s %s" % (_f(x1), _f(y1))
	for i in range(n, -1, -1):
		d += " Q%s %s %s %s" % (_f(x0 + i * 40 + 20), _f(y1 + (18 if i % 2 else 0)), _f(x0 + i * 40), _f(y1))
	d += "z"
	out = '<path d="%s" fill="#cfe6ee" opacity="0.28"/>' % d
	for i in range(n):
		out += '<line x1="%s" y1="%s" x2="%s" y2="%s" stroke="#000" stroke-opacity="0.18" stroke-width="5"/>' % (_f(x0 + i * 40 + 30), _f(y0 + 10), _f(x0 + i * 40 + 26), _f(y1))
	out += '<rect x="%s" y="%s" width="%s" height="10" rx="5" fill="#0a0d12"/>' % (_f(x0 - 20), _f(y0 - 14), _f(x1 - x0 + 40))
	for i in range(n + 1):
		out += '<circle cx="%s" cy="%s" r="7" fill="none" stroke="#0a0d12" stroke-width="3"/>' % (_f(x0 + i * 40), _f(y0 - 6))
	if figure:
		cx = (x0 + x1) / 2
		out += '<g fill="#04070a" opacity="0.55" filter="url(#blur6)"><ellipse cx="%s" cy="%s" rx="34" ry="40"/><path d="M%s %s q60 20 70 160 l-140 0 q10 -140 70 -160z"/></g>' % (_f(cx), _f(y0 + 120), _f(cx), _f(y0 + 150))
	return out


def pillow(x, y, s=1.0, rot=0.0):
	b = path("M-90 -10q-10 -30 0 -60q90 -16 180 0q10 30 0 60q-90 16 -180 0z")
	return g(b, x, y, s, rot=rot)


def book(x, y, s=1.0, open_=True, rot=0.0):
	if open_:
		b = path("M0 -6q-50 -20 -100 -10v-60q50 -10 100 10q50 -20 100 -10v60q-50 -10 -100 10z")
	else:
		b = rr(-60, -20, 120, 20, 3)
	return g(b, x, y, s, rot=rot)


def doll(x, y=FLOOR + 40, s=1.0, flip=False):
	"""布娃娃（坐着，纽扣眼睛另外画）"""
	b = circ(0, -110, 30) + path("M-30 -120q-16 20 -12 50l8 -2q0 -26 10 -40zM30 -120q16 20 12 50l-8 -2q0 -26 -10 -40z")
	b += path("M-26 -80q-14 40 -30 76h112q-16 -36 -30 -76z") + ell(-40, -2, 22, 10) + ell(40, -2, 22, 10)
	b += path("M-26 -74l-30 40l8 6l30 -36zM26 -74l30 40l-8 6l-30 -36z")
	return g(b, x, y, s, flip)


def girl(x, y=FLOOR + 40, s=1.0, flip=False):
	"""小女孩：裙子、两根辫子"""
	b = circ(0, -164, 24) + path("M-22 -170q-30 6 -34 34l10 2q6 -20 24 -24zM22 -170q30 6 34 34l-10 2q-6 -20 -24 -24z")
	b += path("M-16 -142h32l34 100h-100z") + rr(-16, -44, 10, 44, 3) + rr(6, -44, 10, 44, 3)
	b += path("M-14 -130l-26 50l8 4l24 -44zM14 -130l26 50l-8 4l-24 -44z")
	return g(b, x, y, s, flip)


def adult(x, y=FLOOR + 40, s=1.0, flip=False):
	"""大人的影子：很高，只看得见腿和外套下摆"""
	b = path("M-60 -520q-30 120 -40 300h70l10 220h18l8 -220h20l8 220h18l10 -220h70q-10 -180 -40 -300z") + circ(0, -560, 44)
	return g(b, x, y, s, flip)


def scribble(scene, pts, col=None, w=5, op=0.9, jitter=2.5):
	"""蜡笔画：一笔歪歪扭扭的线（亮色，画在最上层）"""
	col = col or scene.p["accent"]
	d = "M%s %s" % (_f(pts[0][0]), _f(pts[0][1]))
	for (px, py) in pts[1:]:
		d += " L%s %s" % (_f(px + scene.rng.uniform(-jitter, jitter)), _f(py + scene.rng.uniform(-jitter, jitter)))
	scene.fore('<path d="%s" fill="none" stroke="%s" stroke-width="%s" stroke-linecap="round" stroke-linejoin="round" opacity="%s"/>' % (d, col, _f(w), _f(op)))


def fireflies(scene, cx, cy, rx, ry, n=14, col="#e6ff8a"):
	for i in range(n):
		x = cx + scene.rng.uniform(-rx, rx)
		y = cy + scene.rng.uniform(-ry, ry)
		scene.glow(x, y, 16 + scene.rng.random() * 14, col, 0.8)
		scene.fore('<circle cx="%s" cy="%s" r="2.6" fill="%s"/>' % (_f(x), _f(y), col))


def photo(x, y, w, h, rot=0.0, cut=True, inner="#6b5a4a"):
	"""一张照片（右上角被剪掉一角）"""
	d = "M0 0h%s%s v%s h-%s z" % (_f(w - (w * 0.3 if cut else 0)), (" l%s %s" % (_f(w * 0.3), _f(h * 0.3))) if cut else "", _f(h - (h * 0.3 if cut else 0)), _f(w))
	b = '<path d="%s" fill="#e8dcc4"/>' % d
	b += '<rect x="10" y="10" width="%s" height="%s" fill="%s"/>' % (_f(w - 20), _f(h - 40), inner)
	b += '<g fill="#1a1410">%s%s%s</g>' % (circ(w * 0.25, h * 0.38, 12) + rr(w * 0.25 - 14, h * 0.45, 28, 36, 8), circ(w * 0.5, h * 0.34, 13) + rr(w * 0.5 - 15, h * 0.42, 30, 40, 8), "")
	return '<g transform="translate(%s %s) rotate(%s)">%s</g>' % (_f(x), _f(y), _f(rot), b)


def drain(x, y, s=1.0):
	b = '<ellipse cx="0" cy="0" rx="60" ry="18" fill="#050608"/><g stroke="#2a3540" stroke-width="3">' + "".join('<line x1="%s" y1="-14" x2="%s" y2="14"/>' % (_f(k), _f(k)) for k in range(-45, 50, 15)) + "</g>"
	return g(b, x, y, s)


def match_girl(x, y=FLOOR + 40, s=1.0, flip=False):
	b = path("M-40 0q-6 -80 10 -120q-20 -20 -6 -46q20 -24 44 -6q20 20 4 46q24 40 20 126z") + path("M-30 -150q-30 30 -30 90l10 0q4 -50 26 -80z")
	return g(b, x, y, s, flip)


def suitcase_stack(x, y, s=1.0):
	b = rr(-100, -60, 200, 60, 8) + rr(-80, -110, 160, 50, 8) + rr(-60, -150, 120, 40, 8) + rr(-20, -166, 40, 12, 4)
	return g(b, x, y, s)


def plant(x, y, s=1.0, flip=False):
	b = path("M-40 0l-10 -70h100l-10 70z") + path("M0 -70c-30 -60 -80 -80 -120 -70c40 10 70 40 100 80zM0 -70c10 -80 50 -120 90 -130c-30 30 -60 70 -76 130zM0 -70c-10 -70 -30 -120 -60 -150c40 20 60 70 70 150z")
	b += path("M10 -120c60 -20 100 0 130 30c-40 -14 -80 -14 -126 -10z")
	return g(b, x, y, s, flip)


def vine(scene, x0, y0, x1, y1, col=None):
	col = col or scene.p["sil"]
	d = "M%s %s C%s %s %s %s %s %s" % (_f(x0), _f(y0), _f(x0 + 80), _f(y0 - 60), _f(x1 - 80), _f(y1 + 60), _f(x1), _f(y1))
	leaves = ""
	for i in range(8):
		t = i / 8
		lx = x0 + (x1 - x0) * t
		ly = y0 + (y1 - y0) * t + math.sin(t * 6) * 20
		leaves += '<ellipse cx="%s" cy="%s" rx="14" ry="6" transform="rotate(%s %s %s)"/>' % (_f(lx), _f(ly), _f(i * 40), _f(lx), _f(ly))
	return '<path d="%s" fill="none" stroke="%s" stroke-width="6"/>' % (d, col) + leaves


# ================================================================ 地下室（策划案 25）
def boiler(x, y=FLOOR + 30, s=1.0, fire="#ff5a2a"):
	"""老锅炉：矮胖的铁罐 + 压力表 + 往上走的管子，炉门一条红缝"""
	b = rr(-110, -300, 220, 300, 40) + ell(0, -300, 110, 34)
	b += rr(-18, -520, 36, 230, 6) + rr(-18, -540, 160, 36, 8)
	b += '<rect x="-60" y="-120" width="120" height="40" rx="6" fill="%s"/>' % fire
	b += '<circle cx="50" cy="-220" r="30" fill="#e8e2d2"/><line x1="50" y1="-220" x2="70" y2="-238" stroke="#b02020" stroke-width="5"/>'
	b += path("M-120 0h240v14h-240z")
	return g(b, x, y, s)


def washer(x, y=FLOOR + 30, s=1.0, water="#5ab4ff"):
	"""滚筒洗衣机：方箱子 + 圆门里一圈一圈的水"""
	b = rr(-120, -300, 240, 300, 16) + rr(-120, -300, 240, 50, 10)
	b += '<circle cx="0" cy="-130" r="86" fill="#0a0e13"/><circle cx="0" cy="-130" r="70" fill="%s"/>' % water
	b += '<path d="M-60 -120q30 -30 60 0t60 0" stroke="#e6f4ff" stroke-width="8" fill="none" opacity="0.8"/>'
	b += '<circle cx="80" cy="-275" r="10" fill="#e6f4ff" opacity="0.7"/>'
	return g(b, x, y, s)


def tricycle(x, y=FLOOR + 30, s=1.0):
	b = '<circle cx="-90" cy="-50" r="50" fill="none" stroke="#000" stroke-width="12"/>'
	b += '<circle cx="80" cy="-30" r="30" fill="none" stroke="#000" stroke-width="10"/><circle cx="140" cy="-30" r="30" fill="none" stroke="#000" stroke-width="10"/>'
	b += path("M-90 -50l60 -110h40l60 130h70", 'stroke="#000" stroke-width="12" fill="none"')
	b += rr(-60, -190, 60, 16, 6) + rr(60, -110, 110, 60, 8)
	return g(b, x, y, s)
