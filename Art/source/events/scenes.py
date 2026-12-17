"""每个事件一张插画的构图（16 §4）。一个函数 = 一个事件，函数名就是事件 id。
出图：python3 Art/source/events/build.py [事件 id ...]
"""
from kit import *
from kit import _f
import math

SCENES = {}


def scene(fn):
	SCENES[fn.__name__] = fn
	return fn


def party(sc, x, y, s=0.6, who=("moth", "hag", "ghost", "rabbit"), gap=110):
	"""四只怪物站成一排（背对镜头的剪影），给事件一个"你们在场"的感觉"""
	s = s * 1.3
	for i, w in enumerate(who):
		px = x + i * gap
		py = y + (i % 2) * 14
		sc.shadow(px, py, 50 * s / 0.6)
		if w == "moth":
			sc.add(moth_man(px, py, s * 0.75))
			sc.fore(moth_eyespots(px, py, s * 0.75))
		elif w == "hag":
			sc.add(hag(px, py, s))
			sc.fore(hag_mouths(px, py, s, "#9cff6a"))
		elif w == "ghost":
			sc.add(ghost_child(px, py, s))
		elif w == "rabbit":
			sc.add(rabbit(px, py, s, True))
		elif w == "snowman":
			sc.add(snowman(px, py, s * 0.9))
		elif w == "candle":
			sc.add(candle_girl(px, py, s))
		elif w == "seed":
			sc.add(seed_doll(px, py, s))
		elif w == "pinwheel":
			sc.add(pinwheel_doll(px, py, s * 0.9))
		elif w == "train":
			sc.add(tin_train(px, py, s * 0.8))
		elif w == "bubble":
			sc.add(bubble_doll(px, py, s * 0.85))
		elif w == "tooth":
			sc.add(tooth_fairy(px, py - 30, s * 0.85))
		elif w == "doll":
			sc.add(rag_doll(px, py, s * 0.9))


# ===================================================================== 通用
@scene
def ev_fireworks(sc=None):
	sc = Scene("any", 11, light=(470, 330), light_r=460, light_col="#ffc890")
	sc.wall(window(90, 80, 180, 220, moon=False, sky="#2b2550"))
	sc.add_far(shelf(760, 250, 280, 1.0, ("book", "jar", "clock")))
	sc.add(table(470, FLOOR + 110, 1.0, cloth=True))
	sc.shadow(470, FLOOR + 110, 230)
	sc.add(cake(470, FLOOR - 62, 0.9, 5))
	for (fx, fy, c) in ((300, 170, "#ff9ad5"), (520, 120, "#ffd36a"), (690, 200, "#9ad8ff")):
		sc.fore(firework(fx, fy, 70, c, 16, sc.rng))
		sc.glow(fx, fy, 120, c, 0.55)
	sc.add(bomb(210, FLOOR + 150, 0.9)); sc.shadow(210, FLOOR + 150, 40)
	sc.fore(spark(234, FLOOR + 150 - 104, 1.1)); sc.glow(234, FLOOR + 46, 50, "#ffb050")
	sc.add(moth_man(790, FLOOR + 160, 0.55)); sc.fore(moth_eyespots(790, FLOOR + 160, 0.55)); sc.shadow(790, FLOOR + 160, 50)
	sc.add(rabbit(110, FLOOR + 170, 0.6, True)); sc.shadow(110, FLOOR + 170, 40)
	return sc


@scene
def ev_air_raid(sc=None):
	sc = Scene("nursery", 12, light=(480, 230), light_r=520, light_col="#ffcf8a")
	sc.wall(window(340, 60, 280, 230, moon=True))
	# 纸飞机和落下来的炸弹
	sc.add(g(path("M0 0l120 -30l-60 50l-10 -14zM50 6l-6 30l-4 -26z"), 560, 170, 1.0, rot=-8))
	for (bx, by, rot) in ((300, 300, 20), (430, 380, -15), (650, 340, 10), (760, 260, -25)):
		sc.add(bomb(bx, by, 0.55, rot))
		sc.fore(spark(bx + 14, by - 64, 0.7))
		sc.glow(bx + 14, by - 64, 30, "#ffb050")
	caption_marks(sc, [(250, 660, 60), (480, 690, 64), (720, 650, 58)])
	# 纸箱司令部
	sc.add(path("M90 %d v-150 l20 -30 h220 l-20 30 v150z" % (FLOOR + 100)))
	sc.fore('<text x="150" y="%d" font-family="WenQuanYi Zen Hei" font-size="30" fill="%s" opacity="0.8" transform="rotate(-4 150 %d)">司令部</text>' % (FLOOR + 10, sc.p["accent"], FLOOR + 10))
	sc.add(toy_soldier(380, FLOOR + 110, 0.9)); sc.shadow(380, FLOOR + 110, 40)
	sc.add(toy_soldier(860, FLOOR + 150, 0.7, True)); sc.shadow(860, FLOOR + 150, 30)
	return sc


@scene
def ev_lost_found(sc=None):
	sc = Scene("any", 13, light=(480, 360), light_r=420)
	sc.add_far(door(160, FLOOR + 10, 0.9))
	sc.add(path("M300 %d l-20 -170 h400 l-20 170z" % (FLOOR + 120)))
	sc.add(path("M280 %d l-60 -60 l40 -20 l40 80z M680 %d l60 -60 l-40 -20 l-40 80z" % (FLOOR - 50, FLOOR - 50)))
	sc.fore('<text x="380" y="%d" font-family="WenQuanYi Zen Hei" font-size="34" fill="%s" opacity="0.75">失物招领</text>' % (FLOOR + 40, sc.p["glow"]))
	sc.add(teddy(380, FLOOR - 40, 0.55, missing_arm=True))
	sc.add(umbrella(560, FLOOR - 40, 0.6, rot=18))
	sc.add(g(path("M0 0q-30 -10 -30 -50v-40h20v30h8v-50h14v50h8v-50h14v50h8v-40h14v60q0 30 -20 40z"), 470, FLOOR - 50, 0.9))
	sc.glow(480, FLOOR - 60, 200, sc.p["glow"], 0.4)
	party(sc, 120, FLOOR + 160, 0.5, ("ghost", "rabbit"), 120)
	return sc


@scene
def ev_night_nurse(sc=None):
	sc = Scene("any", 14, light=(520, 260), light_r=440, light_col="#d8f0ff")
	sc.add_far(door(160, FLOOR + 10, 0.9, 0.4, "#d8f0ff"))
	sc.add_far(door(820, FLOOR + 10, 0.9))
	# 推车
	sc.add(rr(400, FLOOR - 20, 240, 14, 3) + rr(400, FLOOR + 60, 240, 12, 3) + rr(410, FLOOR - 20, 10, 100, 2) + rr(620, FLOOR - 20, 10, 100, 2) + circ(420, FLOOR + 90, 14) + circ(620, FLOOR + 90, 14))
	for i, bx in enumerate((430, 470, 520, 570, 605)):
		sc.add(bottle(bx, FLOOR - 20, 0.45 + (i % 2) * 0.1))
	# 护士：长裙、帽子，脸上一个画出来的微笑
	sc.add(g(path("M-60 0q10 -200 30 -260q-20 -60 30 -80q50 20 30 80q20 60 30 260z") + rr(-34, -378, 68, 18, 4) + path("M-30 -250l-60 100l8 6l60 -90z"), 700, FLOOR + 110, 1.0))
	sc.fore('<path d="M684 %d q16 14 32 0" stroke="%s" stroke-width="3" fill="none"/>' % (FLOOR - 165, "#ffe6e6"))
	sc.shadow(700, FLOOR + 110, 70)
	party(sc, 120, FLOOR + 170, 0.5, ("hag", "ghost"), 130)
	return sc


@scene
def ev_tea_party(sc=None):
	sc = Scene("nursery", 15, light=(480, 300), light_r=460, light_col="#ffd9a0")
	sc.wall(frame(420, 120, 120, 90, "#3b2f2a"))
	sc.add(table(480, FLOOR + 120, 0.95))
	sc.shadow(480, FLOOR + 120, 220)
	for i, cx in enumerate((330, 410, 550, 630)):
		sc.add(g(path("M-18 0q-6 -26 0 -34h36q6 8 0 34z") + path("M18 -26q14 0 14 10q0 10 -14 10", 'fill="none" stroke="#0b0a10" stroke-width="4"'), cx, FLOOR - 52, 1.0))
	sc.add(g(path("M-26 0q-10 -40 0 -50h52q10 10 0 50z") + path("M26 -40q20 0 20 14q0 14 -20 14", 'fill="none" stroke="#0b0a10" stroke-width="5"'), 480, FLOOR - 52, 1.1))
	sc.glow(480, FLOOR - 110, 60, "#ffcf8a", 0.6)
	sc.fore('<path d="M470 %d q8 -20 0 -40 q-8 -20 4 -40" stroke="#fff3dc" stroke-opacity="0.5" stroke-width="3" fill="none"/>' % (FLOOR - 112))
	sc.add(teddy(240, FLOOR + 60, 0.6)); sc.add(doll(720, FLOOR + 60, 0.75, True)); sc.add(rabbit(160, FLOOR + 80, 0.5, False, key=False))
	sc.add(chair(820, FLOOR + 90, 0.8, True))
	sc.fore(photo(790, FLOOR - 120, 60, 70, -10, cut=False, inner="#7a6a58"))
	return sc


@scene
def ev_jack_box(sc=None):
	sc = Scene("any", 16, light=(480, 320), light_r=420, light_col="#ffc8a0")
	sc.add(rr(380, FLOOR - 40, 200, 160, 6) + rr(370, FLOOR - 52, 220, 16, 4))
	sc.add(path("M590 %d h50 v14 h-30 v30 h-14 v-30 h-6z" % (FLOOR + 20)))
	# 弹簧和小丑
	d = "M480 %d" % (FLOOR - 52)
	for i in range(8):
		d += " q%d -14 0 -28" % (40 if i % 2 else -40)
	sc.add(path(d, 'fill="none" stroke="#0b0a10" stroke-width="10"'))
	sc.add(circ(480, FLOOR - 310, 56) + path("M424 %d l-30 -60 l40 30 l20 -60 l26 56 l26 -56 l20 60 l40 -30 l-30 60z" % (FLOOR - 340)))
	sc.fore('<path d="M450 %d q30 30 60 0" stroke="#ff6a6a" stroke-width="5" fill="none"/>' % (FLOOR - 300))
	eyes_glow(sc, 480, FLOOR - 322, 34, 6, "#fff0a0")
	sc.glow(480, FLOOR - 310, 160, "#ffb0a0", 0.35)
	party(sc, 120, FLOOR + 160, 0.5, ("moth", "rabbit"), 140)
	party(sc, 720, FLOOR + 170, 0.5, ("hag", "ghost"), 120)
	return sc


@scene
def ev_stopped_clock(sc=None):
	sc = Scene("any", 17, light=(480, 260), light_r=380, light_col="#e6d8b8")
	sc.wall(frame(170, 150, 110, 140, "#3a3040"))
	sc.wall(frame(700, 130, 90, 120, "#3a3040"))
	sc.add(clock_tall(480, FLOOR + 120, 1.15, "#e8dfc8"))
	sc.shadow(480, FLOOR + 120, 90)
	# 3:17 的指针（覆盖默认指针）
	cy = FLOOR + 120 - 290 * 1.15
	sc.fore('<g stroke="#120e14" stroke-width="6" stroke-linecap="round"><line x1="480" y1="%s" x2="514" y2="%s"/><line x1="480" y1="%s" x2="496" y2="%s"/></g>' % (_f(cy), _f(cy + 10), _f(cy), _f(cy - 40)))
	sc.fore('<rect x="530" y="%s" width="46" height="40" fill="#ffe680" opacity="0.85" transform="rotate(8 553 %s)"/>' % (_f(cy + 120), _f(cy + 140)))
	sc.glow(480, cy, 120, "#f4ead0", 0.5)
	party(sc, 140, FLOOR + 170, 0.45, ("ghost", "hag"), 120)
	return sc


@scene
def ev_vending(sc=None):
	sc = Scene("kitchen", 18, light=(480, 300), light_r=460, light_col="#ffc0d8")
	sc.add(rr(360, FLOOR - 340, 240, 460, 16))
	sc.add('<rect x="384" y="%d" width="150" height="250" rx="6" fill="#ffd6e8" opacity="0.25"/>' % (FLOOR - 316))
	for r_ in range(4):
		for c_ in range(3):
			sc.fore('<circle cx="%d" cy="%d" r="12" fill="%s" opacity="0.85"/>' % (412 + c_ * 46, FLOOR - 280 + r_ * 58, ("#ff8ac0", "#ffd36a", "#9ad8ff")[(r_ + c_) % 3]))
	sc.add(rr(548, FLOOR - 270, 36, 60, 4))
	sc.glow(470, FLOOR - 200, 240, "#ffb0d8", 0.5)
	for i in range(6):
		cx = 300 + sc.rng.uniform(0, 360); cy = FLOOR + 140 + sc.rng.uniform(-20, 30)
		sc.fore('<circle cx="%s" cy="%s" r="9" fill="%s"/>' % (_f(cx), _f(cy), ("#ff8ac0", "#ffd36a", "#9ad8ff")[i % 3]))
	party(sc, 110, FLOOR + 170, 0.5, ("rabbit", "ghost"), 130)
	sc.add(teddy(790, FLOOR + 150, 0.6, True, missing_arm=True)); sc.shadow(790, FLOOR + 150, 40)
	return sc


@scene
def ev_nightmare_contract(sc=None):
	sc = Scene("any", 19, light=(480, 560), light_r=420, light_col="#ffd27a")
	sc.add_far(door(480, FLOOR + 10, 1.0, 0.08, "#ffd27a"))
	sc.beam([(470, FLOOR + 10), (500, FLOOR + 10), (640, 720), (360, 720)], 0.35)
	sc.fore('<g transform="translate(420 %d) rotate(-6)"><rect width="140" height="90" fill="#efe3c8"/>' % (FLOOR + 60) + "".join('<line x1="12" y1="%d" x2="128" y2="%d" stroke="#5a4a3a" stroke-width="2"/>' % (14 + k * 9, 14 + k * 9) for k in range(7)) + '<path d="M70 80 q10 -12 20 0 q10 -10 22 2" stroke="#c03030" stroke-width="3" fill="none"/></g>')
	hand_ = hand(480, FLOOR + 20, 0.5, rot=-180)
	party(sc, 120, FLOOR + 170, 0.5, ("moth", "hag"), 130)
	party(sc, 700, FLOOR + 170, 0.5, ("ghost", "rabbit"), 130)
	eyes_glow(sc, 480, FLOOR - 170, 22, 5, "#ff3b2a")
	return sc


@scene
def ev_doll_hospital(sc=None):
	sc = Scene("any", 20, light=(480, 230), light_r=440, light_col="#e8f6ff")
	sc.add(lamp(480, 60, 1.2))
	sc.beam([(440, 190), (520, 190), (660, FLOOR + 80), (300, FLOOR + 80)], 0.3)
	sc.add(rr(280, FLOOR - 20, 400, 30, 6) + rr(300, FLOOR + 10, 14, 120, 3) + rr(646, FLOOR + 10, 14, 120, 3))
	sc.add(g(path("M0 0q-80 -10 -110 -40q-10 -30 20 -40q60 -10 90 30q30 -40 90 -30q30 10 20 40q-30 30 -110 40z"), 480, FLOOR - 18, 1.0))
	sc.fore('<path d="M420 %d l20 10 l20 -10 l20 10 l20 -10 l20 10" stroke="%s" stroke-width="3" fill="none"/>' % (FLOOR - 50, sc.p["accent"]))
	for i, x in enumerate((150, 230, 740, 820)):
		f = [teddy, doll, rabbit, teddy][i]
		sc.add(f(x, FLOOR + 140 + (i % 2) * 20, 0.55, i > 1) if f is not rabbit else rabbit(x, FLOOR + 150, 0.5, True, key=False))
		sc.shadow(x, FLOOR + 140 + (i % 2) * 20, 34)
	sc.fore(g('<path d="M0 0l60 -6" stroke="#dfe6ee" stroke-width="3"/><path d="M60 -6 q30 -10 40 20" stroke="#dfe6ee" stroke-width="1.5" fill="none"/>', 560, FLOOR - 30, 1.0))
	return sc


@scene
def ev_hide_seek(sc=None):
	sc = Scene("nursery", 21, light=(560, 280), light_r=460)
	sc.add(wardrobe(560, FLOOR + 80, 1.15, ajar=True))
	sc.shadow(560, FLOOR + 80, 140)
	eyes_glow(sc, 572, FLOOR - 170, 14, 4, "#fff2b0")
	sc.add(bed(200, FLOOR + 140, 0.8, True))
	sc.add(hand(160, FLOOR + 150, 0.35, rot=0))
	sc.add(plant(850, FLOOR + 110, 0.9, True))
	sc.add(teddy(330, FLOOR + 160, 0.5)); sc.shadow(330, FLOOR + 160, 30)
	for k, (tx, ty) in enumerate(((680, 300), (720, 360), (760, 420))):
		sc.fore('<text x="%d" y="%d" font-family="WenQuanYi Zen Hei" font-size="%d" fill="%s" opacity="%s">%s</text>' % (tx, ty, 34 - k * 6, sc.p["glow"], _f(0.8 - k * 0.2), ["九十七", "九十八", "九十九"][k]))
	return sc


@scene
def ev_campfire(sc=None):
	sc = Scene("any", 22, light=(480, FLOOR + 60), light_r=520, light_col="#ffaa55")
	sc.wall(window(380, 80, 200, 200, moon=True))
	# 篝火
	sc.add(path("M400 %d l80 -30 l80 30 l-20 10 l-60 -20 l-60 20z" % (FLOOR + 110)))
	for (fx, fs, c) in ((480, 3.2, "#ffb04a"), (460, 2.0, "#ff7a2a"), (500, 2.2, "#ffd36a")):
		sc.fore(flame(fx, FLOOR + 90, fs, c))
	sc.glow(480, FLOOR + 40, 260, "#ff9a40", 0.8)
	sc.fore(g(path("M-30 0l60 -14l6 10l-60 14z", 'fill="#f2e8d8"') + '<path d="M-20 -4h40" stroke="#4a6aa0" stroke-width="2"/>', 430, FLOOR + 106, 1.0, rot=-20))
	party(sc, 180, FLOOR + 150, 0.6, ("moth", "hag"), 140)
	party(sc, 640, FLOOR + 150, 0.6, ("ghost", "rabbit"), 140)
	return sc


# ===================================================================== 儿童房
@scene
def ev_toy_blocks(sc=None):
	sc = Scene("nursery", 23, light=(330, 230), light_r=460)
	sc.wall(window(200, 90, 200, 240, moon=True))
	# 积木塔（歪的）
	x, y = 560, FLOOR + 110
	for i in range(11):
		w_ = 90 - i * 3
		sc.add('<rect x="%s" y="%s" width="%s" height="44" rx="3" transform="rotate(%s %s %s)"/>' % (_f(x - w_ / 2 + i * 4), _f(y - 44 * (i + 1)), _f(w_), _f((i % 3 - 1) * 3), _f(x + i * 4), _f(y - 44 * i - 22)))
	sc.fore('<text x="%d" y="%d" font-family="WenQuanYi Zen Hei" font-size="20" fill="%s" opacity="0.85" transform="rotate(4 %d %d)">不许推</text>' % (x + 18, y - 44 * 11 + 28, sc.p["glow"], x + 40, y - 460))
	sc.shadow(x, y, 90)
	sc.add(blocks(780, FLOOR + 140, 0.7, 5, sc.rng)); sc.shadow(780, FLOOR + 140, 80)
	sc.add(blocks(330, FLOOR + 160, 0.6, 3, sc.rng))
	party(sc, 120, FLOOR + 170, 0.5, ("rabbit",), 0)
	sc.add(teddy(220, FLOOR + 150, 0.5)); sc.shadow(220, FLOOR + 150, 30)
	return sc


@scene
def ev_dandelion(sc=None):
	sc = Scene("nursery", 24, light=(480, 220), light_r=480, light_col="#f6f0c8")
	sc.wall(window(300, 60, 360, 300, moon=True, curtains=True))
	sc.add(rr(260, 360, 440, 18, 4))
	sc.add(path("M430 360 l-14 -70 h128 l-14 70z"))
	sc.add(path("M480 290 q-10 -80 10 -150", 'fill="none" stroke="#0b0a10" stroke-width="8"'))
	for i in range(90):
		a = sc.rng.random() * math.tau
		r_ = 40 + sc.rng.random() * 56
		px, py = 490 + math.cos(a) * r_, 140 + math.sin(a) * r_
		sc.fore('<path d="M490 140 L%s %s" stroke="#eef3e0" stroke-opacity="0.35" stroke-width="1.2"/><circle cx="%s" cy="%s" r="3" fill="#f4f6e8" opacity="0.8"/>' % (_f(px), _f(py), _f(px), _f(py)))
	sc.glow(490, 140, 140, "#f6f0c8", 0.6)
	for i in range(18):
		sx, sy = sc.rng.uniform(80, 900), sc.rng.uniform(200, 640)
		sc.fore('<g transform="translate(%s %s) rotate(%s)" stroke="#f4f6e8" stroke-opacity="0.7" stroke-width="1.4"><line x1="0" y1="0" x2="0" y2="14"/><line x1="0" y1="0" x2="-7" y2="-6"/><line x1="0" y1="0" x2="7" y2="-6"/><line x1="0" y1="0" x2="0" y2="-8"/></g>' % (_f(sx), _f(sy), _f(sc.rng.uniform(-30, 30))))
	sc.add(grass(0, 960, FLOOR + 150, 30, sc.rng, 7))
	party(sc, 150, FLOOR + 170, 0.5, ("moth", "ghost"), 520)
	return sc


@scene
def ev_paper_plane(sc=None):
	sc = Scene("nursery", 25, light=(480, 300), light_r=480)
	sc.wall(window(620, 80, 200, 240, moon=True))
	sc.add_far(crib(230, FLOOR + 20, 0.9))
	sc.fore(g('<path d="M0 0l160 -40l-80 70l-14 -18z" fill="#efe8d8"/><path d="M66 12l-8 40l-6 -36z" fill="#cfc4b0"/><path d="M20 -10l120 -26" stroke="#7a6a5a" stroke-width="1.5"/>', 420, FLOOR + 120, 1.2, rot=-10))
	sc.fore('<text x="455" y="%d" font-family="WenQuanYi Zen Hei" font-size="22" fill="#5a2a2a" transform="rotate(-24 455 %d)">救救我</text>' % (FLOOR + 92, FLOOR + 92))
	sc.shadow(500, FLOOR + 140, 90)
	party(sc, 140, FLOOR + 170, 0.5, ("rabbit", "hag"), 110)
	party(sc, 760, FLOOR + 170, 0.5, ("ghost",), 0)
	return sc


@scene
def ev_rocking_horse(sc=None):
	sc = Scene("nursery", 26, light=(420, 260), light_r=480, light_col="#ffe0a0")
	sc.wall(window(160, 80, 190, 240, moon=True))
	sc.wall('<g opacity="0.35"><path d="M560 230 q120 -40 260 10 v120 h-260z" fill="#c9d98a"/><circle cx="760" cy="200" r="26" fill="#fff3c0"/></g>')
	sc.add(rocking_horse(520, FLOOR + 120, 1.3))
	sc.shadow(520, FLOOR + 120, 200)
	eyes_glow(sc, 620, FLOOR - 180, 1, 5, "#fff2b0")
	sc.add(teddy(820, FLOOR + 150, 0.55, True)); sc.shadow(820, FLOOR + 150, 30)
	party(sc, 120, FLOOR + 170, 0.5, ("rabbit",), 0)
	return sc


@scene
def ev_growth_chart(sc=None):
	sc = Scene("nursery", 27, light=(480, 300), light_r=420)
	sc.wall('<rect x="380" y="40" width="200" height="%d" fill="#0c0b10"/><rect x="400" y="60" width="160" height="%d" fill="#3d4a5a"/>' % (FLOOR - 30, FLOOR - 60))
	for i, (hy, w_) in enumerate(((470, 40), (440, 40), (410, 44), (390, 40), (372, 40), (356, 42))):
		sc.fore('<line x1="380" y1="%d" x2="%d" y2="%d" stroke="%s" stroke-width="3"/>' % (hy, 380 + w_, hy, sc.p["glow"]))
	sc.fore('<line x1="380" y1="110" x2="440" y2="110" stroke="#ff6a5a" stroke-width="4"/><text x="446" y="116" font-family="WenQuanYi Zen Hei" font-size="16" fill="#ff8a7a">今天</text>')
	sc.add(adult(700, FLOOR + 80, 0.75))
	sc.shadow(700, FLOOR + 80, 80)
	party(sc, 120, FLOOR + 170, 0.5, ("ghost", "rabbit"), 120)
	return sc


@scene
def ev_pillow_fort(sc=None):
	sc = Scene("nursery", 28, light=(480, 420), light_r=420, light_col="#ffd590")
	sc.wall(window(100, 70, 180, 220, moon=True))
	sc.add(bed(480, FLOOR + 140, 1.4))
	for (px, py, r_) in ((330, FLOOR - 40, -10), (480, FLOOR - 70, 4), (630, FLOOR - 40, 12), (400, FLOOR - 110, -6), (560, FLOOR - 112, 8), (480, FLOOR - 150, 0)):
		sc.add(pillow(px, py, 0.9, r_))
	sc.add(path("M440 %d q40 -50 80 0z" % (FLOOR + 10), 'fill="#000"'))
	sc.glow(480, FLOOR - 10, 80, "#ffcf80", 0.8)
	sc.fore('<rect x="430" y="%d" width="100" height="30" fill="#efe3c8" transform="rotate(-5 480 %d)"/><text x="440" y="%d" font-family="WenQuanYi Zen Hei" font-size="15" fill="#5a2a2a" transform="rotate(-5 480 %d)">大人不许进</text>' % (FLOOR - 190, FLOOR - 175, FLOOR - 170, FLOOR - 175))
	eyes_glow(sc, 480, FLOOR - 10, 12, 3, "#fff2b0")
	return sc


# ===================================================================== 浴室
@scene
def ev_rubber_duck(sc=None):
	sc = Scene("bathroom", 31, light=(480, 260), light_r=460)
	sc.add(bathtub(480, FLOOR + 120, 1.3))
	sc.shadow(480, FLOOR + 120, 280)
	sc.wall('<rect x="190" y="%d" width="580" height="30" fill="#7ac0e0" opacity="0.3"/>' % (FLOOR - 90))
	for i in range(9):
		dx = 230 + i * 58
		sc.add(duck(dx, FLOOR - 70 + (i % 2) * 6, 0.42, i % 3 == 0))
	sc.fore('<g fill="#ff4a3a">%s</g>' % (circ(458 + 58 * 4 - 230 + 230 - 6, FLOOR - 104, 3)))
	sc.glow(478, FLOOR - 104, 20, "#ff4a3a", 0.8)
	party(sc, 120, FLOOR + 170, 0.5, ("ghost",), 0)
	sc.add(toothbrush_cup(840, FLOOR + 40, 0.6))
	return sc


@scene
def ev_hairdryer(sc=None):
	sc = Scene("bathroom", 32, light=(520, 300), light_r=440, light_col="#c8f0ff")
	sc.add(bathtub(500, FLOOR + 120, 1.2))
	sc.shadow(500, FLOOR + 120, 260)
	sc.wall('<rect x="250" y="%d" width="500" height="26" fill="#7ac0e0" opacity="0.3"/>' % (FLOOR - 70))
	sc.add(g(path("M0 0l-40 -20q-30 -30 0 -50l60 -10q30 0 30 30l-6 30l-20 4l10 50l-24 4z"), 300, FLOOR - 70, 1.2))
	sc.add('<path d="M290 %d q-80 40 -120 -60 q-30 -80 -100 -100" fill="none" stroke="#0b0a10" stroke-width="5"/>' % (FLOOR - 20))
	for k in range(5):
		x0 = 330 + k * 60
		sc.fore('<path d="M%d %d l12 -18 l-8 -4 l14 -22" stroke="#e8f6ff" stroke-width="2.5" fill="none" opacity="0.8"/>' % (x0, FLOOR - 62))
	sc.glow(450, FLOOR - 80, 160, "#bfefff", 0.6)
	party(sc, 760, FLOOR + 170, 0.5, ("rabbit", "ghost"), 110)
	return sc


@scene
def ev_medicine_cabinet(sc=None):
	sc = Scene("bathroom", 33, light=(480, 260), light_r=440, light_col="#e6fff4")
	sc.wall('<rect x="300" y="60" width="360" height="300" fill="#0b1014"/><rect x="318" y="78" width="324" height="264" fill="#20333a"/>')
	sc.wall('<path d="M318 78 l-120 40 v260 l120 -36z" fill="#3a6a80" opacity="0.8"/>')
	for row, yy in enumerate((170, 260, 342)):
		sc.wall('<rect x="318" y="%d" width="324" height="8" fill="#0b1014"/>' % yy)
	labels = ["不怕", "不疼", "睡着", "长大"]
	for i, (bx, by) in enumerate(((370, 170), (450, 170), (540, 260), (600, 342))):
		sc.add(bottle(bx, by, 0.55 + (0.15 if i == 3 else 0)))
		sc.fore('<rect x="%d" y="%d" width="40" height="18" fill="#efe8d8"/><text x="%d" y="%d" font-family="WenQuanYi Zen Hei" font-size="13" fill="#3a2a2a">%s</text>' % (bx - 20, by - 50, bx - 15, by - 36, labels[i]))
	sc.add(sink_mirror(480, FLOOR + 80, 0.9, "#203038"))
	sc.glow(600, 300, 70, "#c0ffd8", 0.5)
	party(sc, 120, FLOOR + 170, 0.5, ("hag",), 0)
	return sc


@scene
def ev_bubble_bath(sc=None):
	sc = Scene("bathroom", 34, light=(480, 300), light_r=480, light_col="#e8f8ff")
	sc.add(bathtub(480, FLOOR + 110, 1.3))
	for i in range(36):
		bx = 210 + sc.rng.random() * 540
		by = FLOOR - 70 - sc.rng.random() * 220 * (1 - abs(bx - 480) / 400)
		r_ = 10 + sc.rng.random() * 30
		sc.fore('<circle cx="%s" cy="%s" r="%s" fill="#dff6ff" fill-opacity="0.12" stroke="#eaffff" stroke-opacity="0.6" stroke-width="2"/><circle cx="%s" cy="%s" r="%s" fill="#fff" opacity="0.6"/>' % (_f(bx), _f(by), _f(r_), _f(bx - r_ * 0.4), _f(by - r_ * 0.4), _f(r_ * 0.18)))
	sc.fore(g(ghost_child(0, 0, 0.25), 470, FLOOR - 180, 1.0, extra='fill="#1c3440" opacity="0.7"'))
	sc.glow(480, FLOOR - 140, 220, "#cfefff", 0.4)
	party(sc, 820, FLOOR + 170, 0.5, ("ghost",), 0)
	return sc


@scene
def ev_water_heater(sc=None):
	sc = Scene("bathroom", 35, light=(470, 280), light_r=420, light_col="#ffd2a0")
	sc.add(rr(380, 120, 200, 380, 90))
	sc.add('<path d="M430 500 v60 M530 500 v60" stroke="#0b0a10" stroke-width="14"/>')
	sc.fore('<circle cx="480" cy="250" r="44" fill="#efe8d8"/><path d="M450 270 a40 40 0 0 1 60 0" stroke="#c03030" stroke-width="6" fill="none"/><line x1="480" y1="250" x2="512" y2="226" stroke="#1a1210" stroke-width="5"/>')
	sc.fore('<rect x="560" y="330" width="80" height="100" fill="#efe3c8" transform="rotate(6 600 380)"/><g stroke="#7a6a5a" stroke-width="2">' + "".join('<line x1="570" y1="%d" x2="630" y2="%d" transform="rotate(6 600 380)"/>' % (350 + k * 12, 350 + k * 12) for k in range(6)) + "</g>")
	for k in range(4):
		sc.fore('<path d="M%d 110 q-20 -30 0 -60 q20 -30 0 -60" stroke="#f4f0e8" stroke-opacity="%s" stroke-width="8" fill="none" filter="url(#blur6)"/>' % (430 + k * 30, _f(0.4 - k * 0.07)))
	sc.glow(480, 250, 160, "#ffd0a0", 0.4)
	party(sc, 120, FLOOR + 170, 0.5, ("rabbit", "moth"), 140)
	return sc


@scene
def ev_toothbrushes(sc=None):
	sc = Scene("bathroom", 36, light=(480, 300), light_r=360, light_col="#dff4ff")
	sc.add(sink_mirror(480, FLOOR + 100, 1.2, "#223a44"))
	sc.add(toothbrush_cup(480, FLOOR - 104, 1.0, 5))
	sc.fore(drops(sc, 555, FLOOR - 270, FLOOR - 170, 4, "#bfe8ff") or "")
	sc.glow(480, FLOOR - 200, 140, "#dff4ff", 0.5)
	eyes_glow(sc, 470, 160, 20, 4, "#9ff0ff")
	party(sc, 140, FLOOR + 170, 0.45, ("hag", "ghost"), 110)
	return sc


# ===================================================================== 厨房
@scene
def ev_popcorn(sc=None):
	sc = Scene("kitchen", 41, light=(480, 300), light_r=460, light_col="#ffe2a0")
	sc.add(popcorn_machine(480, FLOOR + 120, 1.1))
	sc.shadow(480, FLOOR + 120, 140)
	for i in range(40):
		px = 400 + sc.rng.uniform(0, 160); py = FLOOR - 220 + sc.rng.uniform(0, 160)
		sc.fore('<g fill="#fff4d6" opacity="0.9">%s</g>' % popcorn(px, py, 6))
	for i in range(18):
		a = sc.rng.uniform(-2.6, -0.5); d = sc.rng.uniform(140, 330)
		px = 480 + math.cos(a) * d; py = FLOOR - 260 + math.sin(a) * d * 0.7
		sc.fore('<g fill="#fff4d6">%s</g>' % popcorn(px, py, 7))
		sc.glow(px, py, 26, "#ffe7a0", 0.5)
	sc.glow(480, FLOOR - 160, 200, "#ffe0a0", 0.6)
	party(sc, 120, FLOOR + 170, 0.5, ("moth", "rabbit"), 120)
	party(sc, 740, FLOOR + 170, 0.5, ("ghost", "hag"), 110)
	return sc


@scene
def ev_gingerbread(sc=None):
	sc = Scene("kitchen", 42, light=(480, 400), light_r=420, light_col="#ffa850")
	sc.add(stove(480, FLOOR + 110, 1.3, "#ff8a3c"))
	sc.shadow(480, FLOOR + 110, 200)
	sc.glow(480, FLOOR - 60, 220, "#ff9a40", 0.7)
	sc.fore(g(gingerbread(0, 0, 0.9), 480, FLOOR - 4, 1.0, extra='fill="#3a1a0a"'))
	sc.fore('<g fill="#fff">%s%s</g>' % (circ(470, FLOOR - 108, 3), circ(490, FLOOR - 108, 3)))
	sc.fore('<rect x="530" y="%d" width="70" height="30" rx="4" fill="#120806"/><text x="540" y="%d" font-family="monospace" font-size="22" fill="#ff5a3a">99:00</text>' % (FLOOR - 296, FLOOR - 274))
	party(sc, 110, FLOOR + 170, 0.5, ("moth",), 0)
	party(sc, 820, FLOOR + 170, 0.5, ("ghost",), 0)
	return sc


@scene
def ev_kettle(sc=None):
	sc = Scene("kitchen", 43, light=(480, 330), light_r=420, light_col="#ffb070")
	sc.add(stove(480, FLOOR + 120, 1.2, "#ff7a3c", flames=False))
	sc.add(kettle(470, FLOOR - 200, 1.1))
	sc.fore(flame(440, FLOOR - 196, 1.0, "#6ab0ff") + flame(480, FLOOR - 196, 1.2, "#6ab0ff") + flame(520, FLOOR - 196, 1.0, "#6ab0ff"))
	sc.glow(480, FLOOR - 200, 80, "#6ab0ff", 0.6)
	for k in range(5):
		sc.fore('<path d="M%d %d q30 -40 10 -80 q-20 -40 20 -80" stroke="#f4f0e8" stroke-opacity="0.35" stroke-width="10" fill="none" filter="url(#blur6)"/>' % (620 + k * 20, FLOOR - 300 - k * 10))
	sc.fore('<text x="640" y="%d" font-family="WenQuanYi Zen Hei" font-size="40" fill="%s" opacity="0.7" transform="rotate(-8 640 %d)">谁——来——</text>' % (FLOOR - 340, sc.p["glow"], FLOOR - 340))
	party(sc, 120, FLOOR + 170, 0.5, ("ghost", "hag"), 120)
	return sc


@scene
def ev_fridge(sc=None):
	sc = Scene("kitchen", 44, light=(480, 300), light_r=480, light_col="#e6f6ff")
	sc.add(fridge(480, FLOOR + 110, 1.2, open_=True))
	sc.beam([(380, FLOOR - 340), (580, FLOOR - 340), (760, 720), (200, 720)], 0.3, "#e6f6ff")
	sc.shadow(480, FLOOR + 110, 140)
	sc.fore(g(hand(0, 0, 0.35, rot=0), 460, FLOOR - 90, 1.0, extra='fill="#1a2a36"'))
	sc.glow(470, FLOOR - 300, 30, "#ffffff", 0.9)
	for i in range(14):
		sc.fore('<rect x="%s" y="%s" width="10" height="10" fill="#e6f6ff" opacity="0.7" transform="rotate(45 %s %s)"/>' % (_f(sc.rng.uniform(250, 720)), _f(sc.rng.uniform(FLOOR + 100, 700)), 0, 0))
	party(sc, 110, FLOOR + 170, 0.5, ("rabbit",), 0)
	party(sc, 820, FLOOR + 170, 0.5, ("hag",), 0)
	return sc


@scene
def ev_cutlery(sc=None):
	sc = Scene("kitchen", 45, light=(480, 300), light_r=420, light_col="#f0e0c0")
	sc.add(rr(240, FLOOR - 60, 480, 200, 6))
	sc.add(path("M250 %d h460 l40 60 h-540z" % (FLOOR - 70)))
	for i in range(9):
		x = 300 + i * 46
		sc.add(knife_fork(x, FLOOR - 70, 0.9 + (0.25 if i == 4 else 0), (i - 4) * 2))
	sc.glow(480, FLOOR - 180, 200, "#f0e8d8", 0.45)
	eyes_glow(sc, 480, FLOOR - 230, 10, 3, "#ffd060")
	party(sc, 110, FLOOR + 170, 0.5, ("moth",), 0)
	party(sc, 840, FLOOR + 170, 0.5, ("rabbit",), 0)
	return sc


@scene
def ev_soup(sc=None):
	sc = Scene("kitchen", 46, light=(480, 360), light_r=440, light_col="#ffc070")
	sc.add(stove(480, FLOOR + 120, 1.25, "#ff7a3c", flames=False))
	sc.add(pot(480, FLOOR - 205, 1.0))
	sc.fore(flame(430, FLOOR - 200, 1.2, "#ff9a40") + flame(480, FLOOR - 200, 1.5, "#ffb04a") + flame(530, FLOOR - 200, 1.2, "#ff9a40"))
	sc.glow(480, FLOOR - 210, 120, "#ff9a40", 0.6)
	for k in range(4):
		sc.fore('<path d="M%d %d q-20 -40 0 -80 q20 -40 0 -80" stroke="#fff0d8" stroke-opacity="0.35" stroke-width="10" fill="none" filter="url(#blur6)"/>' % (430 + k * 30, FLOOR - 340))
	sc.add(g(rr(-6, -180, 12, 160, 4) + ell(0, -10, 30, 16), 580, FLOOR - 250, 1.0, rot=30))
	party(sc, 100, FLOOR + 170, 0.5, ("moth", "hag"), 110)
	party(sc, 760, FLOOR + 170, 0.5, ("ghost", "rabbit"), 110)
	return sc


@scene
def ev_spilled_oil(sc=None):
	sc = Scene("kitchen", 93, light=(560, 330), light_r=460, light_col="#ffa050")
	sc.add(stove(640, FLOOR + 110, 1.15, "#ff7a3c", flames=True))
	sc.shadow(640, FLOOR + 110, 160)
	# 炉子边上翻倒的油锅，油从锅口一路流到画面左边
	sc.add(g(pot(0, 0, 0.9), 470, FLOOR + 70, 1.0, rot=-35))
	sc.add('<path d="M470 %d q-40 40 -150 46 q-140 6 -250 52 q-40 30 30 40 q170 12 300 -18 q110 -26 120 -90z" fill="#4a3008"/>' % (FLOOR + 60))
	sc.fore('<path d="M110 %d q120 -26 240 -14" stroke="#ffb050" stroke-opacity="0.7" stroke-width="6" fill="none" stroke-linecap="round"/>' % (FLOOR + 160))
	sc.fore('<path d="M200 %d q70 -14 140 -4" stroke="#b08cff" stroke-opacity="0.5" stroke-width="5" fill="none" stroke-linecap="round"/>' % (FLOOR + 140))
	sc.fore('<path d="M300 %d q50 -10 100 0" stroke="#7fe0c8" stroke-opacity="0.4" stroke-width="4" fill="none" stroke-linecap="round"/>' % (FLOOR + 125))
	sc.glow(640, FLOOR - 120, 160, "#ff8a3c", 0.55)
	sc.glow(280, FLOOR + 140, 160, "#ffb050", 0.35)
	party(sc, 820, FLOOR + 190, 0.46, ("rabbit",), 0)
	party(sc, 60, FLOOR + 60, 0.4, ("moth",), 0)
	return sc


@scene
def ev_range_hood(sc=None):
	sc = Scene("kitchen", 94, light=(480, 300), light_r=480, light_col="#f0e8dc")
	sc.add(stove(480, FLOOR + 120, 1.2, "#ff7a3c", flames=False))
	sc.add(pot(480, FLOOR - 205, 1.0))
	# 抽油烟机：一个倒扣的梯形罩子，扇叶不转
	sc.add('<path d="M340 60 h280 l60 120 h-400z"/>')
	sc.add(rr(450, 0, 60, 70, 4))
	for k in range(8):
		x = 200 + k * 80
		sc.fore('<ellipse cx="%d" cy="%d" rx="140" ry="60" fill="#f4f0e8" opacity="0.18" filter="url(#blur6)"/>' % (x, 260 + (k % 3) * 70))
	for k in range(5):
		sc.fore('<path d="M%d %d q-20 -40 0 -80 q20 -40 0 -80" stroke="#fff0d8" stroke-opacity="0.35" stroke-width="12" fill="none" filter="url(#blur6)"/>' % (430 + k * 25, FLOOR - 330))
	sc.glow(480, FLOOR - 220, 140, "#ffe8c8", 0.4)
	party(sc, 100, FLOOR + 170, 0.5, ("ghost",), 0)
	party(sc, 800, FLOOR + 170, 0.5, ("rabbit",), 0)
	return sc


# ===================================================================== 花园
@scene
def ev_hornets(sc=None):
	sc = Scene("garden", 51, light=(560, 200), light_r=520, light_col="#f0f4b0", floor=True)
	sc.add(path("M0 0h960v90l-60 20h-840l-60 -20z"))
	sc.add(nest(520, 300, 1.6))
	sc.glow(520, 220, 140, "#f0e090", 0.35)
	for i in range(16):
		x, y = 520 + sc.rng.uniform(-200, 200), 240 + sc.rng.uniform(-100, 120)
		sc.fore('<g transform="translate(%s %s)"><ellipse rx="6" ry="4" fill="#1a1608"/><ellipse cx="-2" cy="-5" rx="5" ry="3" fill="#f0f4d0" opacity="0.6"/></g>' % (_f(x), _f(y)))
	sc.add(fence(0, 960, FLOOR + 30, 140))
	sc.add(grass(0, 960, FLOOR + 140, 40, sc.rng))
	sc.add(rr(140, FLOOR - 180, 8, 340, 3))
	party(sc, 260, FLOOR + 170, 0.5, ("hag", "moth"), 140)
	return sc


@scene
def ev_mushroom_ring(sc=None):
	sc = Scene("garden", 52, light=(480, 420), light_r=480, light_col="#e8ffd0")
	sc.add_far(tree(140, FLOOR + 10, 1.0) + tree(840, FLOOR + 20, 0.9, True))
	sc.wall(moon(760, 120, 50, "#f4f0d0"))
	for i in range(14):
		a = i / 14 * math.tau
		mx, my = 480 + math.cos(a) * 240, FLOOR + 80 + math.sin(a) * 70
		sc.fore(g(mushroom(0, 0, 0.45 + 0.1 * math.sin(a)), mx, my, 1.0, extra='fill="#e8f0d8"'))
		sc.glow(mx, my - 30, 40, "#e8ffd0", 0.45)
	sc.add(grass(0, 960, FLOOR + 170, 50, sc.rng))
	for i in range(30):
		sc.fore('<circle cx="%s" cy="%s" r="2" fill="#d0ff90" opacity="0.6"/>' % (_f(sc.rng.uniform(300, 660)), _f(sc.rng.uniform(FLOOR - 200, FLOOR + 40))))
	party(sc, 150, FLOOR + 190, 0.45, ("ghost",), 0)
	return sc


@scene
def ev_sprinkler(sc=None):
	sc = Scene("garden", 53, light=(720, 150), light_r=520, light_col="#e0ecff")
	sc.wall(moon(720, 140, 60, "#f0f4ff"))
	sc.add_far(fence(0, 960, FLOOR, 120))
	sc.add(path("M470 %d h20 v-80 h-20z" % (FLOOR + 100)) + rr(450, FLOOR + 16, 60, 12, 4))
	for i in range(28):
		a = -math.pi + i / 27 * math.pi
		x2, y2 = 480 + math.cos(a) * 300, FLOOR + 10 + math.sin(a) * 200
		sc.fore('<path d="M480 %d Q%s %s %s %s" stroke="#dfeeff" stroke-opacity="0.45" stroke-width="2" stroke-dasharray="4 10" fill="none"/>' % (FLOOR + 10, _f((480 + x2) / 2), _f(y2 - 40), _f(x2), _f(y2 + 160)))
	sc.add(grass(0, 960, FLOOR + 150, 30, sc.rng))
	sc.add(g(path("M0 0q-20 -60 -60 -80q40 0 60 50q10 -60 50 -90q-30 50 -30 100z"), 200, FLOOR + 140, 0.8))
	party(sc, 760, FLOOR + 180, 0.5, ("rabbit", "ghost"), 100)
	return sc


@scene
def ev_pet_grave(sc=None):
	sc = Scene("garden", 54, light=(480, 300), light_r=460, light_col="#e8e8c8")
	sc.wall(moon(480, 160, 70, "#f4f0d8"))
	sc.add_far(fence(0, 960, FLOOR, 140))
	names = ["金鱼", "仓鼠", "小黄", "小黄二号", "小黄三号", ""]
	for i, nm in enumerate(names):
		x = 220 + i * 105
		sc.add(path("M%d %d h-60 q-10 -16 0 -30 h120 q10 14 0 30z" % (x + 30, FLOOR + 120)))
		sc.fore('<g transform="translate(%d %d) rotate(%d)"><rect x="-6" y="-80" width="12" height="80" fill="#e8d8b0"/><rect x="-26" y="-64" width="52" height="12" fill="#e8d8b0"/></g>' % (x, FLOOR + 92, (i % 3 - 1) * 5))
		if nm:
			sc.fore('<text x="%d" y="%d" font-family="WenQuanYi Zen Hei" font-size="14" fill="#efe8d0" text-anchor="middle">%s</text>' % (x, FLOOR + 115, nm))
	sc.add(grass(0, 960, FLOOR + 170, 30, sc.rng))
	party(sc, 120, FLOOR + 200, 0.45, ("ghost",), 0)
	return sc


@scene
def ev_gnome(sc=None):
	sc = Scene("garden", 55, light=(480, 280), light_r=460, light_col="#f0e8b0")
	sc.add_far(tree(830, FLOOR + 20, 1.0, True, bare=False))
	sc.add(g(path("M-36 0q-10 -60 6 -80q-8 -40 30 -120q38 80 30 120q16 20 6 80z") + path("M-30 -80q30 60 60 0q-4 40 -30 60q-26 -20 -30 -60z") + rr(30, -170, 8, 110, 3) + rr(-10, -220, 100, 56, 4), 480, FLOOR + 90, 1.4))
	sc.fore('<text x="482" y="%d" font-family="WenQuanYi Zen Hei" font-size="18" fill="%s">此处没有宝藏</text>' % (FLOOR + 90 - 266, sc.p["glow"]))
	sc.add(path("M380 %d q100 -40 200 0z" % (FLOOR + 140)))
	sc.add(g(rr(-4, -120, 8, 120, 2) + path("M-20 0h40l-6 30h-28z"), 640, FLOOR + 150, 1.0, rot=25))
	sc.add(grass(0, 960, FLOOR + 170, 30, sc.rng))
	party(sc, 120, FLOOR + 190, 0.45, ("moth", "hag"), 120)
	return sc


@scene
def ev_greenhouse(sc=None):
	sc = Scene("garden", 56, light=(480, 260), light_r=500, light_col="#f4ffd0")
	sc.wall('<g fill="none" stroke="#0a0f08" stroke-width="10"><path d="M120 %d V200 L480 60 L840 200 V%d"/>' % (FLOOR, FLOOR) + "".join('<line x1="%d" y1="%d" x2="%d" y2="%d"/>' % (x, 200 - (x - 120) * 140 / 360 if x <= 480 else 60 + (x - 480) * 140 / 360, x, FLOOR) for x in range(240, 840, 120)) + '<line x1="120" y1="320" x2="840" y2="320"/></g>')
	sc.wall('<rect x="120" y="60" width="720" height="%d" fill="#f0fff0" opacity="0.06"/>' % (FLOOR - 60))
	sc.add(plant(300, FLOOR + 90, 1.2) + plant(680, FLOOR + 100, 1.1, True))
	sc.add(vine(sc, 360, FLOOR - 100, 560, FLOOR + 60))
	sc.glow(480, 260, 200, "#f4ffd0", 0.4)
	party(sc, 480, FLOOR + 180, 0.5, ("ghost", "rabbit"), 120)
	return sc


@scene
def ev_mower(sc=None):
	sc = Scene("garden", 57, light=(500, 260), light_r=500, light_col="#e8f0c8")
	sc.wall(moon(780, 130, 55, "#f0f0d0"))
	sc.add_far(fence(0, 960, FLOOR, 130))
	# 右半边：草长到孩子的腰；左半边：割平的草茬和飞起来的草屑
	sc.add(grass(470, 960, FLOOR + 150, 190, sc.rng, density=5))
	sc.add(grass(0, 470, FLOOR + 160, 14, sc.rng, density=4))
	# 割草机：车身、扶手、两个轮子，刀片的风在车身下面转
	sc.add(g(rr(-90, -60, 180, 60, 14) + path("M60 -60 l70 -150 h18 l-72 152z") + rr(118, -224, 60, 14, 5) + circ(-60, 0, 26) + circ(60, 0, 26), 330, FLOOR + 150, 1.0))
	sc.fore('<ellipse cx="330" cy="%d" rx="140" ry="18" fill="none" stroke="#dff0b0" stroke-opacity="0.5" stroke-width="3" stroke-dasharray="20 14"/>' % (FLOOR + 158))
	sc.glow(300, FLOOR + 110, 90, "#ffcf6a", 0.45)
	for i in range(40):
		x, y = 330 + sc.rng.uniform(-260, 260), FLOOR + sc.rng.uniform(-260, 120)
		sc.fore('<rect x="%s" y="%s" width="3" height="9" fill="#cfe8a0" opacity="0.55" transform="rotate(%d %s %s)"/>' % (_f(x), _f(y), sc.rng.randint(0, 180), _f(x), _f(y)))
	party(sc, 760, FLOOR + 200, 0.48, ("rabbit", "ghost"), 110)
	return sc


@scene
def ev_dandelion_wind(sc=None):
	sc = Scene("garden", 58, light=(480, 220), light_r=520, light_col="#f4f8e8")
	sc.wall(moon(200, 140, 60, "#f4f4e0"))
	sc.add_far(fence(0, 960, FLOOR, 120))
	for i in range(9):
		x = 120 + i * 90 + sc.rng.uniform(-20, 20)
		hh = 120 + sc.rng.uniform(0, 70)
		sc.add(path("M%s %d q8 -%s -4 -%s" % (_f(x), FLOOR + 150, _f(hh / 2), _f(hh))))
		sc.fore('<circle cx="%s" cy="%s" r="20" fill="#f4f4ec" opacity="0.55"/>' % (_f(x - 4), _f(FLOOR + 150 - hh)))
	for i in range(70):
		x, y = sc.rng.uniform(0, 960), sc.rng.uniform(60, FLOOR + 100)
		sc.fore('<g transform="translate(%s %s) rotate(%d)" opacity="0.7"><line x1="0" y1="0" x2="0" y2="9" stroke="#f4f4ec" stroke-width="1"/><circle cx="0" cy="0" r="3" fill="#ffffff"/></g>' % (_f(x), _f(y), sc.rng.randint(-40, 40)))
	sc.add(grass(0, 960, FLOOR + 160, 30, sc.rng))
	sc.glow(480, 260, 220, "#f4f8e8", 0.3)
	party(sc, 760, FLOOR + 200, 0.48, ("moth", "hag"), 120)
	return sc


@scene
def ev_treehouse_sign(sc=None):
	sc = Scene("garden", 59, light=(560, 200), light_r=460, light_col="#ffd890")
	sc.wall(moon(160, 110, 50, "#f0ecd0"))
	sc.add_far(tree(600, FLOOR + 40, 1.9, bare=False))
	# 树屋：树冠里的小木屋，窗户亮着一盏灯
	sc.add(rr(440, 120, 240, 150, 6) + path("M420 130 l140 -80 l140 80z"))
	sc.wall('<rect x="530" y="160" width="60" height="50" fill="#ffd890"/>')
	sc.glow(560, 185, 70, "#ffd890", 0.75)
	sc.add(g(path("M-12 -10 q-30 -20 -20 -50 q14 -10 26 6 q-6 -30 16 -40 q10 20 -4 50 q20 -10 30 6 q-10 30 -48 28z"), 600, 175, 0.9))   # 敲窗的树枝
	# 绳梯
	for k in range(9):
		sc.add(rr(500, 280 + k * 34, 70, 7, 2))
	sc.add(rr(498, 270, 5, 310, 2) + rr(567, 270, 5, 310, 2))
	# 牌子：蜡笔字
	sc.add(g(rr(-80, -40, 160, 70, 6) + rr(-5, 30, 10, 70, 2), 380, FLOOR + 40, 1.0, rot=-6))
	sc.fore('<text x="380" y="%d" font-family="WenQuanYi Zen Hei" font-size="20" fill="#ff6a5a" text-anchor="middle" transform="rotate(-6 380 %d)">大人禁止入内</text>' % (FLOOR + 32, FLOOR + 32))
	sc.add(grass(0, 960, FLOOR + 170, 30, sc.rng))
	party(sc, 760, FLOOR + 200, 0.48, ("moth", "hag", "ghost"), 105)
	return sc


# ===================================================================== 阁楼
@scene
def ev_attic_storm(sc=None):
	sc = Scene("attic", 61, light=(480, 80), light_r=520, light_col="#e8f0ff")
	sc.wall('<polygon points="400,30 560,30 580,150 380,150" fill="#2a3560"/>')
	sc.fore('<path d="M480 40 l-20 50 l24 -4 l-30 70" stroke="#ffffff" stroke-width="5" fill="none" opacity="0.9"/>')
	sc.glow(470, 120, 200, "#dfe8ff", 0.8)
	sc.add(rafters(1))
	sc.add(suitcase_stack(780, FLOOR + 100, 1.0) + trunk(220, FLOOR + 110, 1.0))
	sc.add(teddy(330, FLOOR + 140, 0.5) + rocking_horse(640, FLOOR + 140, 0.6))
	rain(sc, 380, 580, 150, 600, 60, "#dfe8ff", 0.35)
	party(sc, 430, FLOOR + 180, 0.5, ("rabbit",), 0)
	return sc


@scene
def ev_wedding_dress(sc=None):
	sc = Scene("attic", 62, light=(480, 200), light_r=440, light_col="#f6ecd8")
	sc.add(rafters(2))
	sc.wall(window(420, 70, 120, 120, moon=True, curtains=False))
	sc.fore(g(dress_form(0, 0, 1.0), 480, FLOOR + 80, 1.2, extra='fill="#e8e0d0" opacity="0.85"'))
	sc.fore(g(path("M-70 0q-20 -200 20 -300h100q40 100 20 300z"), 480, FLOOR + 80, 1.2, extra='fill="#efe8d8" opacity="0.5"'))
	sc.add(g(path("M-30 0q0 -20 16 -20h12v20zM6 0q0 -20 16 -20h12v20z"), 480, FLOOR + 90, 1.4))
	sc.glow(480, FLOOR - 140, 200, "#f6ecd8", 0.35)
	party(sc, 140, FLOOR + 180, 0.5, ("moth",), 0)
	sc.add(trunk(800, FLOOR + 140, 0.8, open_=True))
	return sc


@scene
def ev_bats(sc=None):
	sc = Scene("attic", 63, light=(480, 320), light_r=460)
	sc.add(rafters(3))
	sc.add(rr(80, 120, 800, 20, 4))
	for i in range(9):
		x = 130 + i * 88
		sc.add(g(path("M0 0l-34 70q34 14 68 0z") + rr(-2, -6, 4, 10, 1) + path("M0 70v20q0 10 8 10", 'fill="none" stroke="#0b0a10" stroke-width="3"'), x, 140, 1.0))
		eyes_glow(sc, x, 180, 12, 3, "#ffe066")
	sc.add(trunk(780, FLOOR + 130, 0.9) + suitcase_stack(200, FLOOR + 110, 0.8))
	party(sc, 420, FLOOR + 180, 0.5, ("hag", "ghost"), 120)
	return sc


@scene
def ev_chandelier(sc=None):
	sc = Scene("attic", 64, light=(480, 230), light_r=460, light_col="#ffd890")
	sc.add(rafters(4))
	sc.add(chandelier(480, 240, 1.3))
	for k in (-110, -55, 0, 55, 110):
		fx = 480 + k * 1.3
		sc.fore(flame(fx, 240 - 26 + abs(k) * 0.05 * 1.3 - 10, 0.8, "#ffd36a"))
		sc.glow(fx, 205, 50, "#ffcf6a", 0.7)
		drops(sc, fx, 290, 470, 4, "#fff0c8")
	sc.add(path("M300 %d q180 -30 360 0 q-20 20 -360 0z" % (FLOOR + 100)))
	party(sc, 140, FLOOR + 180, 0.5, ("moth", "rabbit"), 600)
	return sc


@scene
def ev_footprints(sc=None):
	sc = Scene("attic", 65, light=(760, 330), light_r=360, light_col="#ffe6a0")
	sc.add(rafters(5))
	sc.wall('<rect x="730" y="%d" width="70" height="100" fill="#06050a"/><rect x="740" y="%d" width="50" height="86" fill="#ffd88a" opacity="0.25"/>' % (FLOOR - 100, FLOOR - 92))
	for i in range(9):
		x = 200 + i * 62; y = FLOOR + 140 - i * 16
		sc.fore('<g transform="translate(%d %d) rotate(-10)" fill="%s" opacity="0.6"><ellipse rx="10" ry="6"/><circle cx="12" cy="-4" r="3"/></g>' % (x + (i % 2) * 12, y, sc.p["glow"]))
	sc.add(stairs(160, FLOOR + 170, 0.8, 5, True))
	sc.glow(765, FLOOR - 50, 100, "#ffd88a", 0.5)
	return sc


@scene
def ev_old_radio(sc=None):
	sc = Scene("attic", 66, light=(480, 320), light_r=440, light_col="#ffd08a")
	sc.add(rafters(6))
	sc.add(table(480, FLOOR + 110, 0.9, cloth=False))
	sc.add(radio(480, FLOOR - 50, 1.0))
	sc.glow(540, FLOOR - 150, 120, "#ffb060", 0.6)
	for k in range(4):
		sc.fore('<path d="M%d %d q30 -30 0 -60" stroke="%s" stroke-width="3" fill="none" opacity="%s"/>' % (600 + k * 26, FLOOR - 170, sc.p["glow"], _f(0.8 - k * 0.18)))
	sc.fore('<text x="700" y="%d" font-family="WenQuanYi Zen Hei" font-size="34" fill="%s" opacity="0.6">♪</text>' % (FLOOR - 240, sc.p["glow"]))
	party(sc, 140, FLOOR + 180, 0.5, ("rabbit",), 0)
	party(sc, 820, FLOOR + 180, 0.5, ("ghost",), 0)
	return sc


# ===================================================================== 早先的 22 个事件
@scene
def ev_music_box(sc=None):
	sc = Scene("nursery", 71, light=(480, 330), light_r=440, light_col="#ffe2a8")
	sc.add_far(wardrobe(820, FLOOR + 10, 0.85))
	sc.add(path("M300 %d v-140 h360 v140z" % (FLOOR + 110)) + rr(290, FLOOR - 40, 380, 16, 4))
	sc.add(music_box(480, FLOOR - 40, 1.3))
	sc.glow(480, FLOOR - 160, 150, "#ffe2a8", 0.6)
	for k in range(5):
		sc.fore('<text x="%d" y="%d" font-family="WenQuanYi Zen Hei" font-size="%d" fill="%s" opacity="%s">♪</text>' % (560 + k * 50, FLOOR - 220 - k * 30 + (k % 2) * 20, 30 - k * 3, sc.p["glow"], _f(0.8 - k * 0.12)))
	party(sc, 110, FLOOR + 170, 0.5, ("rabbit", "moth"), 130)
	return sc


@scene
def ev_bath_reflection(sc=None):
	sc = Scene("bathroom", 72, light=(480, 300), light_r=460)
	sc.add(bathtub(480, FLOOR + 30, 1.4))
	sc.wall('<ellipse cx="480" cy="%d" rx="300" ry="26" fill="#8ad0f0" opacity="0.35"/>' % (FLOOR - 180))
	party(sc, 260, FLOOR + 180, 0.55, ("moth", "hag", "ghost", "rabbit"), 140)
	# 倒影：上下颠倒，少了一只
	sc.fore(g(moth_man(0, 0, 0.3) + hag(140 * 0.55, 0, 0.3) + rabbit(380 * 0.55, 0, 0.3, True), 340, FLOOR - 186, 1.0, extra='fill="#1b3a48" opacity="0.6" transform="translate(340 %d) scale(1 -1)"' % (FLOOR - 186)) if False else "")
	for i, (fx, f) in enumerate(((330, "moth"), (430, "hag"), (620, "rabbit"))):
		body = {"moth": moth_man(0, 0, 0.32), "hag": hag(0, 0, 0.42), "rabbit": rabbit(0, 0, 0.4, True)}[f]
		sc.fore('<g transform="translate(%d %d) scale(1 -1)" fill="#16323e" opacity="0.75">%s</g>' % (fx, FLOOR - 196, body))
	sc.fore('<text x="520" y="%d" font-family="WenQuanYi Zen Hei" font-size="28" fill="%s" opacity="0.6">?</text>' % (FLOOR - 150, sc.p["glow"]))
	return sc


@scene
def ev_blackout(sc=None):
	sc = Scene("any", 73, light=(480, 420), light_r=300, light_col="#ffd27a")
	sc.p["top"] = "#07060b"; sc.p["bot"] = "#14111c"
	sc.add_far(wardrobe(220, FLOOR + 10, 0.9) + fridge(780, FLOOR + 10, 0.9))
	sc.add(candle(480, FLOOR + 80, 1.4))
	sc.fore(flame(480, FLOOR - 18, 1.2, "#ffcf6a"))
	sc.glow(480, FLOOR - 30, 200, "#ffb050", 0.9)
	party(sc, 290, FLOOR + 170, 0.5, ("moth", "hag"), 120)
	party(sc, 560, FLOOR + 170, 0.5, ("ghost", "rabbit"), 120)
	eyes_glow(sc, 140, 380, 16, 4, "#ff3b2a")
	eyes_glow(sc, 860, 300, 14, 3, "#ff3b2a")
	return sc


@scene
def ev_candy_scale(sc=None):
	sc = Scene("kitchen", 74, light=(480, 260), light_r=460, light_col="#ffd2a0")
	sc.add(stove(480, FLOOR + 120, 1.2, flames=False))
	sc.add(scale(480, FLOOR - 196, 0.9, 8))
	sc.glow(480, FLOOR - 400, 140, "#ffd2a0", 0.45)
	for i in range(6):
		sc.fore('<circle cx="%s" cy="%s" r="9" fill="%s"/>' % (_f(340 + i * 14), _f(FLOOR - 410 - 30 + (i % 2) * -10), ("#ff8ac0", "#ffd36a", "#9ad8ff")[i % 3]))
	party(sc, 110, FLOOR + 170, 0.5, ("ghost",), 0)
	party(sc, 830, FLOOR + 170, 0.5, ("hag",), 0)
	return sc


@scene
def ev_ceiling_leak(sc=None):
	sc = Scene("bathroom", 75, light=(480, 140), light_r=460, light_col="#cfefff")
	sc.add(path("M300 0 q180 120 360 0z"))
	sc.add('<path d="M560 0 q-40 60 -60 90" stroke="#0b0a10" stroke-width="5" fill="none"/>')
	sc.fore('<path d="M500 86 l-8 14 l10 -2 l-10 16" stroke="#e8f6ff" stroke-width="3" fill="none"/>')
	for x in (420, 470, 520, 560):
		drops(sc, x, 120, FLOOR, 5, "#bfe8ff")
	sc.fore('<ellipse cx="490" cy="%d" rx="200" ry="34" fill="#8ad0f0" opacity="0.3"/>' % (FLOOR + 90))
	sc.add(toilet(800, FLOOR + 80, 0.9, True))
	party(sc, 120, FLOOR + 170, 0.5, ("rabbit", "ghost"), 120)
	return sc


@scene
def ev_counting_sheep(sc=None):
	sc = Scene("nursery", 76, light=(330, 240), light_r=440)
	sc.wall(window(220, 80, 200, 230, moon=True))
	sc.add(bed(560, FLOOR + 120, 1.1))
	for i in range(4):
		sc.fore(g(sheep(0, 0, 0.5), 200 + i * 140, 360 - (i % 2) * 50, 1.0, extra='fill="#e8e4d8" opacity="%s"' % _f(0.9 - i * 0.15)))
		sc.fore('<path d="M%d 380 q30 -60 60 0" stroke="#e8e4d8" stroke-opacity="0.4" stroke-dasharray="6 8" stroke-width="2" fill="none"/>' % (240 + i * 140))
	for i in range(8):
		sc.fore('<circle cx="%s" cy="%s" r="%s" fill="#e8e4d8" opacity="0.5"/>' % (_f(sc.rng.uniform(380, 760)), _f(FLOOR + 130 + sc.rng.uniform(0, 30)), _f(sc.rng.uniform(8, 18))))
	sc.fore('<text x="700" y="200" font-family="WenQuanYi Zen Hei" font-size="28" fill="%s" opacity="0.7">九十八……</text>' % sc.p["glow"])
	return sc


@scene
def ev_crayon_wall(sc=None):
	sc = Scene("nursery", 77, light=(480, 260), light_r=460)
	scribble(sc, [(200, 160), (240, 120), (280, 160), (240, 200), (200, 160)], "#ffd36a", 6)
	for k in range(8):
		a = k / 8 * math.tau
		scribble(sc, [(240 + math.cos(a) * 52, 160 + math.sin(a) * 52), (240 + math.cos(a) * 76, 160 + math.sin(a) * 76)], "#ffd36a", 5)
	scribble(sc, [(360, 380), (360, 270), (440, 210), (520, 270), (520, 380), (360, 380)], "#ff8a6a", 6)
	scribble(sc, [(420, 380), (420, 320), (460, 320), (460, 380)], "#ff8a6a", 5)
	for i, x in enumerate((600, 660, 720)):
		h = (90, 80, 50)[i]
		scribble(sc, [(x, 300 - h), (x, 400 - h // 3)], "#9ad8ff", 5)
		sc.fore('<circle cx="%d" cy="%d" r="16" fill="none" stroke="#9ad8ff" stroke-width="5"/>' % (x, 300 - h - 16))
		scribble(sc, [(x - 24, 330 - h // 2), (x + 24, 330 - h // 2)], "#9ad8ff", 5)
	sc.fore('<rect x="790" y="180" width="110" height="200" fill="none" stroke="#fff" stroke-opacity="0.15" stroke-dasharray="8 8"/>')
	sc.add(bed(480, FLOOR + 130, 1.1))
	sc.add(g(rr(-50, -8, 100, 16, 6) + path("M50 -8l20 8l-20 8z"), 820, FLOOR + 150, 0.8, rot=-15))
	party(sc, 120, FLOOR + 180, 0.5, ("moth",), 0)
	return sc


@scene
def ev_dead_nightlight(sc=None):
	sc = Scene("nursery", 78, light=(480, 480), light_r=260, light_col="#9fb0d0")
	sc.p["top"] = "#0a0e16"; sc.p["bot"] = "#1a2432"
	sc.add(nightlight(480, FLOOR - 40, 1.4))
	sc.fore(nightlight_cap(480, FLOOR - 64, 1.4, "#ffe2a0", lit=False))
	sc.add(bed(250, FLOOR + 110, 0.9))
	for (x, f) in ((640, teddy), (760, rocking_horse)):
		sc.add(f(x, FLOOR + 130, 0.6))
		sc.fore('<path d="M%d %d l%d -260 l60 0 z" fill="#000" opacity="0.35" filter="url(#blur6)"/>' % (x - 30, FLOOR + 130, -80))
	sc.fore('<path d="M120 %d q160 -40 320 10 l0 60 l-320 0z" fill="#000" opacity="0.55" filter="url(#blur6)"/>' % (FLOOR + 140))
	eyes_glow(sc, 260, FLOOR + 120, 16, 4, "#ff3b2a")
	party(sc, 420, FLOOR + 180, 0.5, ("rabbit",), 0)
	return sc


@scene
def ev_drain_ring(sc=None):
	sc = Scene("bathroom", 79, light=(480, 360), light_r=360, light_col="#cfefff")
	sc.add(path("M140 %d h680 q-30 200 -340 220 q-310 -20 -340 -220z" % (FLOOR - 160)))
	sc.wall('<ellipse cx="480" cy="%d" rx="300" ry="60" fill="#2a4a58"/>' % (FLOOR - 140))
	sc.fore(drain(480, FLOOR - 110, 1.3))
	sc.fore('<circle cx="500" cy="%d" r="11" fill="none" stroke="#ffd86a" stroke-width="4"/>' % (FLOOR - 112))
	sc.glow(500, FLOOR - 112, 50, "#ffd86a", 0.8)
	sc.fore(g(path("M0 0 q-10 -30 6 -40 q12 10 4 40z"), 460, FLOOR - 104, 1.2, extra='fill="#0a0e12"'))
	sc.add(rr(470, FLOOR + 40, 20, 200, 3))
	party(sc, 140, FLOOR + 180, 0.5, ("ghost", "hag"), 600)
	return sc


@scene
def ev_family_photo(sc=None):
	sc = Scene("any", 80, light=(480, 300), light_r=440, light_col="#f0e0c0")
	sc.add(rr(340, FLOOR - 40, 280, 20, 4) + path("M360 %d l-10 160h14l14 -160zM600 %d l10 160h-14l-14 -160z" % (FLOOR - 20, FLOOR - 20)))
	sc.fore('<g transform="translate(480 %d) rotate(-3)"><rect x="-130" y="-220" width="260" height="200" fill="#0a0810"/><rect x="-116" y="-206" width="210" height="172" fill="#7a9ab0"/><rect x="-116" y="-110" width="210" height="76" fill="#c8b48a"/>' % (FLOOR - 40)
		+ '<g fill="#1a1410">' + circ(-80, -150, 12) + rr(-94, -138, 28, 50, 8) + circ(-36, -154, 13) + rr(-51, -140, 30, 56, 8) + circ(8, -130, 9) + rr(-2, -122, 20, 34, 6) + '</g>'
		+ '<path d="M94 -206 v172" stroke="#fff" stroke-width="2"/></g>')
	sc.fore('<g transform="translate(700 %d) rotate(18)"><rect width="40" height="172" fill="#7a9ab0"/><rect y="96" width="40" height="76" fill="#c8b48a"/><g fill="#1a1410">%s</g></g>' % (FLOOR + 40, circ(20, 54, 12) + rr(6, 66, 28, 50, 8)))
	sc.glow(480, FLOOR - 160, 160, "#f0e0c0", 0.4)
	party(sc, 120, FLOOR + 180, 0.5, ("hag", "ghost"), 120)
	return sc


@scene
def ev_fireflies(sc=None):
	sc = Scene("attic", 81, light=(480, 300), light_r=360, light_col="#e6ff8a")
	sc.add(rafters(7))
	sc.wall(window(700, 130, 140, 140, moon=False, rain=True, curtains=False))
	sc.add(rr(300, FLOOR - 60, 360, 16, 4))
	sc.add(jar(480, FLOOR - 60, 1.4))
	sc.wall('<path d="M430 %d h100 v-110 h-100z" fill="#e6ff8a" opacity="0.08"/>' % (FLOOR - 70))
	fireflies(sc, 480, FLOOR - 140, 40, 50, 22)
	sc.fore('<rect x="446" y="%d" width="68" height="24" fill="#efe8d8" transform="rotate(-4 480 %d)"/><text x="452" y="%d" font-family="WenQuanYi Zen Hei" font-size="14" fill="#5a2a2a" transform="rotate(-4 480 %d)">不许打开</text>' % (FLOOR - 110, FLOOR - 100, FLOOR - 92, FLOOR - 100))
	party(sc, 140, FLOOR + 180, 0.5, ("rabbit", "moth"), 560)
	return sc


@scene
def ev_freezer_cake(sc=None):
	sc = Scene("kitchen", 82, light=(480, 330), light_r=460, light_col="#e6f6ff")
	sc.add(rr(260, FLOOR - 80, 440, 200, 12))
	sc.add(path("M260 %d l40 -180 h360 l40 180z" % (FLOOR - 80), 'opacity="0"'))
	sc.wall('<rect x="280" y="%d" width="400" height="40" fill="#e6f6ff" opacity="0.6"/>' % (FLOOR - 100))
	sc.add(path("M270 %d l60 -200 h300 l60 200z" % (FLOOR - 82)))
	sc.beam([(280, FLOOR - 82), (680, FLOOR - 82), (760, 0), (200, 0)], 0.25, "#e6f6ff")
	sc.fore(g(cake(0, 0, 0.8, 8), 480, FLOOR - 84, 1.0, extra='fill="#e8eef4" opacity="0.9"'))
	for i in range(8):
		sc.fore(flame(480 - 32 + i * (64 / 7) * 1.0, FLOOR - 84 - 104 * 0.8, 0.45, "#bfe8ff"))
	sc.glow(480, FLOOR - 170, 80, "#bfe8ff", 0.7)
	party(sc, 110, FLOOR + 180, 0.5, ("moth",), 0)
	party(sc, 840, FLOOR + 180, 0.5, ("ghost",), 0)
	return sc


@scene
def ev_full_tub(sc=None):
	sc = Scene("bathroom", 83, light=(480, 360), light_r=420, light_col="#bfe8ff")
	sc.add(bathtub(480, FLOOR + 120, 1.4))
	sc.wall('<ellipse cx="480" cy="%d" rx="290" ry="40" fill="#0a1a24"/><ellipse cx="480" cy="%d" rx="200" ry="22" fill="#000"/>' % (FLOOR - 76, FLOOR - 74))
	sc.add(duck(480, FLOOR - 76, 0.5))
	for k in range(4):
		sc.fore('<path d="M%d %d q-20 -40 0 -80 q20 -40 0 -80" stroke="#f4f8ff" stroke-opacity="0.3" stroke-width="10" fill="none" filter="url(#blur6)"/>' % (360 + k * 80, FLOOR - 110))
	party(sc, 140, FLOOR + 180, 0.5, ("ghost",), 0)
	return sc


@scene
def ev_humid(sc=None):
	sc = Scene("nursery", 84, light=(480, 260), light_r=460, light_col="#d8f0b0")
	sc.wall(window(380, 80, 200, 220, moon=False, rain=True, sky="#2a3a40"))
	for i in range(30):
		sc.fore('<ellipse cx="%s" cy="%s" rx="%s" ry="%s" fill="#5a7a3a" opacity="0.35" filter="url(#soft)"/>' % (_f(sc.rng.uniform(0, 960)), _f(sc.rng.uniform(20, FLOOR)), _f(sc.rng.uniform(20, 60)), _f(sc.rng.uniform(10, 40))))
	for x in range(0, 960, 30):
		drops(sc, x + sc.rng.uniform(0, 20), sc.rng.uniform(40, 200), sc.rng.uniform(300, 500), 3, "#cfe8c0")
	sc.add(bed(480, FLOOR + 120, 1.1))
	sc.add(grass(0, 960, FLOOR + 170, 18, sc.rng, 5))
	party(sc, 140, FLOOR + 180, 0.5, ("hag",), 0)
	return sc


@scene
def ev_last_match(sc=None):
	sc = Scene("kitchen", 85, light=(560, 360), light_r=420, light_col="#ffb860")
	sc.wall('<rect x="500" y="80" width="200" height="%d" fill="#1c2a40"/>' % (FLOOR - 80))
	for i in range(40):
		sc.wall('<circle cx="%s" cy="%s" r="%s" fill="#eef4ff" opacity="0.8"/>' % (_f(sc.rng.uniform(500, 700)), _f(sc.rng.uniform(80, FLOOR)), _f(sc.rng.uniform(1.5, 3.5))))
	sc.add(path("M496 %d v-%d h-24 v%d z" % (FLOOR + 20, FLOOR - 60, FLOOR - 60)))
	sc.add(girl(600, FLOOR + 60, 1.1))
	sc.fore(flame(640, FLOOR - 98, 0.8, "#ffcf6a"))
	sc.glow(640, FLOOR - 110, 160, "#ffb050", 0.9)
	for i in range(30):
		sc.fore('<circle cx="%s" cy="%s" r="2.5" fill="#eef4ff" opacity="0.7"/>' % (_f(sc.rng.uniform(300, 900)), _f(sc.rng.uniform(FLOOR - 40, 700))))
	party(sc, 120, FLOOR + 180, 0.5, ("moth", "hag"), 140)
	return sc


@scene
def ev_mirror(sc=None):
	sc = Scene("any", 86, light=(480, 300), light_r=420, light_col="#e8e0ff")
	sc.wall('<rect x="330" y="60" width="300" height="%d" rx="140" fill="#0a0810"/><rect x="350" y="80" width="260" height="%d" rx="124" fill="#2a2848"/>' % (FLOOR + 10, FLOOR - 30))
	for i, (fx, f) in enumerate(((410, "moth"), (470, "hag"), (520, "ghost"), (570, "rabbit"))):
		body = {"moth": moth_man(0, 0, 0.28), "hag": hag(0, 0, 0.4), "ghost": ghost_child(0, 0, 0.42), "rabbit": rabbit(0, 0, 0.4)}[f]
		sc.fore('<g transform="translate(%d %d)" fill="#120f22" opacity="0.85">%s</g>' % (fx, FLOOR - 40, body))
		sc.fore('<path d="M%d %d q6 6 12 0" stroke="#ff6a8a" stroke-width="2.5" fill="none"/>' % (fx - 6, FLOOR - 40 - {"moth": 76, "hag": 90, "ghost": 70, "rabbit": 52}[f]))
	sc.glow(480, 300, 180, "#e8e0ff", 0.3)
	party(sc, 260, FLOOR + 180, 0.55, ("moth", "hag", "ghost", "rabbit"), 140)
	return sc


@scene
def ev_rainstorm(sc=None):
	sc = Scene("nursery", 87, light=(480, 200), light_r=480, light_col="#dfe8ff")
	sc.wall(window(300, 50, 360, 300, moon=False, rain=True, sky="#202c48"))
	sc.fore('<path d="M600 60 l-30 60 l30 -6 l-40 80" stroke="#fff" stroke-width="4" fill="none" opacity="0.8"/>')
	rain(sc, 300, 660, 50, 350, 80, "#dfe8ff", 0.4)
	for (x, y, rx) in ((380, FLOOR + 60, 120), (620, FLOOR + 110, 160), (300, FLOOR + 150, 90)):
		sc.fore('<ellipse cx="%d" cy="%d" rx="%d" ry="%d" fill="#8ab8e8" opacity="0.28"/>' % (x, y, rx, rx // 5))
	sc.add(bed(820, FLOOR + 110, 0.8, True))
	party(sc, 120, FLOOR + 180, 0.5, ("rabbit", "ghost"), 120)
	return sc


@scene
def ev_scarecrow(sc=None):
	sc = Scene("garden", 88, light=(480, 230), light_r=480, light_col="#f0e8b0")
	sc.wall(moon(700, 140, 60, "#f4ecd0"))
	sc.add(scarecrow(480, FLOOR + 120, 1.3))
	sc.add(g(path("M0 0q-20 -10 -30 -30q20 4 30 -10q16 6 20 24q14 6 26 0q-10 16 -30 16z"), 600, FLOOR + 120 - 326, 1.2))
	sc.glow(612, FLOOR - 220, 16, "#ff3b2a", 0.6)
	sc.add(grass(0, 960, FLOOR + 160, 50, sc.rng))
	party(sc, 140, FLOOR + 190, 0.5, ("moth", "ghost"), 600)
	return sc


@scene
def ev_shower_curtain(sc=None):
	sc = Scene("bathroom", 89, light=(480, 260), light_r=440, light_col="#d8f4ff")
	sc.add(bathtub(480, FLOOR + 120, 1.3))
	sc.wall(shower_curtain(220, 740, 60, FLOOR - 50, True))
	drops(sc, 720, 120, FLOOR - 60, 6, "#bfe8ff")
	party(sc, 120, FLOOR + 180, 0.5, ("rabbit",), 0)
	party(sc, 820, FLOOR + 180, 0.5, ("ghost",), 0)
	return sc


@scene
def ev_tooth_fairy(sc=None):
	sc = Scene("nursery", 90, light=(480, 340), light_r=440)
	sc.wall(window(140, 80, 180, 220, moon=True))
	sc.add(bed(500, FLOOR + 130, 1.3))
	sc.add(pillow(360, FLOOR - 70, 1.1, -6))
	sc.fore(g(book(0, 0, 1.0, True), 520, FLOOR - 40, 1.0, extra='fill="#efe3c8"'))
	sc.fore('<g stroke="#5a3a3a" stroke-width="2">' + "".join('<line x1="%d" y1="%d" x2="%d" y2="%d"/>' % (430, FLOOR - 100 + k * 12, 505, FLOOR - 96 + k * 12) for k in range(4)) + "</g>")
	for i in range(3):
		sc.fore('<path d="M%d %d q4 -12 8 0 q4 -12 8 0 v10 q-8 8 -16 0z" fill="#f4f4f4"/>' % (620 + i * 26, FLOOR - 60))
	sc.glow(720, 220, 40, "#f6e8ff", 0.8)
	sc.fore('<g fill="#f6e8ff" opacity="0.85"><circle cx="720" cy="220" r="6"/><path d="M720 220 q-30 -30 -40 0 q20 10 40 0zM720 220 q30 -30 40 0 q-20 10 -40 0z"/></g>')
	return sc


@scene
def ev_under_bed(sc=None):
	sc = Scene("nursery", 91, light=(480, 240), light_r=420)
	sc.wall(window(380, 60, 200, 220, moon=True))
	sc.add(bed(480, FLOOR + 80, 1.5))
	sc.add(path("M180 %d h600 v80 c-40 10 -60 -10 -100 0 c-40 10 -60 -10 -100 0 c-40 10 -60 -10 -100 0 c-40 10 -60 -10 -100 0 c-40 10 -60 -10 -100 0 c-40 10 -60 -10 -100 0z" % (FLOOR - 40)))
	sc.fore('<rect x="180" y="%d" width="600" height="60" fill="#000" opacity="0.85"/>' % (FLOOR + 40))
	sc.fore(g(path("M0 0 c40 -10 80 -10 110 0 l40 -20 l6 8 l-30 22 l40 -6 v10 l-44 8 l34 8 l-4 10 l-40 -8 l20 18 l-8 6 l-30 -20 c-30 10 -70 10 -110 0z"), 400, FLOOR + 100, 1.3, extra='fill="#e8e6f0"'))
	eyes_glow(sc, 300, FLOOR + 70, 16, 4, "#ff3b2a")
	party(sc, 760, FLOOR + 190, 0.5, ("hag",), 0)
	return sc


@scene
def ev_wet_doll(sc=None):
	sc = Scene("any", 92, light=(480, 200), light_r=460, light_col="#cfe0ff")
	sc.add(door(480, FLOOR + 30, 1.3, 0.7, "#2a3a58"))
	rain(sc, 400, 600, 150, FLOOR, 50, "#cfe0ff", 0.4)
	sc.add(rr(360, FLOOR + 100, 240, 20, 4))
	sc.add(doll(480, FLOOR + 100, 0.9))
	drops(sc, 452, FLOOR + 20, FLOOR + 90, 3, "#cfe0ff")
	drops(sc, 508, FLOOR + 20, FLOOR + 90, 3, "#cfe0ff")
	sc.fore('<circle cx="468" cy="%d" r="6" fill="#e0d0b0"/><path d="M486 %d l12 12 M498 %d l-12 12" stroke="#e0d0b0" stroke-width="3"/>' % (FLOOR + 100 - 99, FLOOR + 100 - 105, FLOOR + 100 - 105))
	party(sc, 130, FLOOR + 190, 0.5, ("moth", "rabbit"), 600)
	return sc


# ===================================================================== 策划案 20：新怪物
@scene
def ev_freezer_light(sc=None):
	sc = Scene("kitchen", 201, light=(480, 300), light_r=420, light_col="#dff2ff")
	sc.p["top"] = "#0a0e16"
	sc.add_far(fridge(480, FLOOR + 10, 1.25, open_=True, light="#e8f6ff"))
	sc.beam([(400, FLOOR - 40), (560, FLOOR - 40), (720, FLOOR + 200), (240, FLOOR + 200)], 0.22, "#e6f6ff")
	# 冰柜最上层：鼓起来的塑料袋里一团雪人的轮廓
	sc.add(snowman(480, FLOOR - 160, 0.55))
	sc.fore('<path d="M410 %d q70 -150 140 0z" fill="#e6f6ff" opacity="0.18"/>' % (FLOOR - 160))
	sc.glow(470, FLOOR - 255, 10, "#8fd8ff", 0.9)
	sc.glow(492, FLOOR - 255, 10, "#8fd8ff", 0.9)
	for i in range(30):
		x, y = sc.rng.uniform(300, 660), sc.rng.uniform(FLOOR - 320, FLOOR + 120)
		sc.fore('<circle cx="%s" cy="%s" r="%s" fill="#ffffff" opacity="0.6"/>' % (_f(x), _f(y), _f(sc.rng.uniform(1.5, 3.5))))
	party(sc, 120, FLOOR + 190, 0.48, ("moth", "hag"), 110)
	return sc


@scene
def ev_frosted_window(sc=None):
	sc = Scene("any", 202, light=(480, 260), light_r=460, light_col="#d8ecff")
	sc.wall(window(330, 60, 300, 330, moon=True, sky="#1d2e4a", glow="#d8ecff"))
	# 霜花：从窗角往里长的枝杈
	for cx, cy, a0 in ((340, 70, 20), (620, 70, 110), (340, 380, -60), (620, 380, 200)):
		for k in range(7):
			a = math.radians(a0 + k * 12 + sc.rng.uniform(-6, 6))
			L = sc.rng.uniform(60, 140)
			x2, y2 = cx + math.cos(a) * L, cy + math.sin(a) * L
			sc.fore('<path d="M%s %s L%s %s" stroke="#eaf6ff" stroke-width="2" opacity="0.7"/>' % (_f(cx), _f(cy), _f(x2), _f(y2)))
			for j in range(3):
				t = (j + 1) / 4
				px, py = cx + (x2 - cx) * t, cy + (y2 - cy) * t
				sc.fore('<path d="M%s %s l%s %s" stroke="#eaf6ff" stroke-width="1.4" opacity="0.6"/>' % (_f(px), _f(py), _f(math.cos(a + 0.7) * 16), _f(math.sin(a + 0.7) * 16)))
	# 玻璃上画了一个雪人
	sc.fore('<g fill="none" stroke="#ffffff" stroke-width="3" opacity="0.75"><circle cx="480" cy="290" r="34"/><circle cx="480" cy="236" r="22"/><path d="M466 212h28l-4 -16h-20z"/></g>')
	sc.add(bed(140, FLOOR + 40, 0.8))
	party(sc, 600, FLOOR + 190, 0.48, ("ghost", "rabbit"), 120)
	return sc


@scene
def ev_half_candle(sc=None):
	sc = Scene("attic", 203, light=(480, 360), light_r=360, light_col="#ffe2a0")
	sc.add_far(rafters(203))
	# 打开的纸箱，里面站着烛泪
	sc.add(path("M300 %d h360 v-150 h-360z" % (FLOOR + 120)))
	sc.add(path("M300 %d l-70 -60 h90 l40 60z" % (FLOOR - 30)) + path("M660 %d l70 -50 h-90 l-40 50z" % (FLOOR - 30)))
	sc.add(candle_girl(480, FLOOR - 30, 0.9))
	sc.fore('<path d="M400 %d q80 30 160 0" stroke="#f6e2b0" stroke-width="5" fill="none" opacity="0.5"/>' % (FLOOR - 32))
	sc.glow(470, FLOOR - 185, 8, "#ffb35a", 0.9)
	sc.glow(490, FLOOR - 185, 8, "#ffb35a", 0.9)
	sc.glow(480, FLOOR - 120, 160, "#ffe2a0", 0.35)
	party(sc, 760, FLOOR + 200, 0.46, ("moth", "ghost"), 110)
	return sc


@scene
def ev_candle_night(sc=None):
	sc = Scene("any", 204, light=(480, 420), light_r=320, light_col="#ffd27a")
	sc.p["top"] = "#07060b"; sc.p["bot"] = "#14111c"
	sc.add_far(wardrobe(170, FLOOR + 10, 0.9))
	for i, x in enumerate((360, 430, 500, 570)):
		sc.add(candle(x, FLOOR + 80 - (i % 2) * 10, 1.1))
		sc.fore(flame(x, FLOOR + 80 - (i % 2) * 10 - 78, 0.9, "#ffcf6a"))
	for i in range(14):
		x = sc.rng.uniform(330, 600)
		sc.fore('<ellipse cx="%s" cy="%s" rx="%s" ry="4" fill="#f4e4c0" opacity="0.5"/>' % (_f(x), _f(FLOOR + 84 + sc.rng.uniform(0, 30)), _f(sc.rng.uniform(6, 16))))
	sc.glow(465, FLOOR - 10, 230, "#ffb050", 0.85)
	party(sc, 680, FLOOR + 180, 0.5, ("candle", "rabbit"), 120)
	return sc


# ===================================================================== 羁绊（策划案 21）
def _cookie(x, y, s=1.0):
	b = circ(0, 0, 34) + '<circle cx="0" cy="0" r="26" fill="none" stroke="#0b0a10" stroke-width="3" opacity="0.6"/>'
	for (dx, dy) in ((-12, -8), (10, -12), (4, 10), (-8, 12), (14, 6)):
		b += '<circle cx="%d" cy="%d" r="3" fill="#0b0a10" opacity="0.6"/>' % (dx, dy)
	return g(b, x, y, s, extra='fill="#c89a5a"')


def _bolt(x, y, s=1.0):
	return g(path("M0 0 l-30 70 h24 l-26 80 l60 -100 h-26 l30 -50z"), x, y, s, extra='fill="#f0f4ff"')


@scene
def ev_bond_thunder(sc=None):
	sc = Scene("nursery", 201, light=(360, 200), light_r=460, light_col="#cfe0ff")
	sc.wall(window(260, 60, 220, 260, moon=False, rain=True, sky="#1d2740"))
	sc.fore(_bolt(380, 80, 1.0)); sc.glow(370, 160, 160, "#dfe8ff", 0.9)
	sc.beam([(260, 320), (480, 320), (640, 700), (200, 700)], 0.18, "#cfe0ff")
	sc.add(bed(640, FLOOR + 90, 1.3))
	# 一个窝里挤着两只：一床被子底下鼓起两个包
	sc.add(path("M520 %d c20 -70 70 -90 110 -60 c30 -40 90 -30 110 20 c10 20 10 40 0 50z" % (FLOOR + 40)))
	sc.fore(eyes(590, FLOOR - 20, 12, 4, "#ffd36a")); sc.fore(eyes(700, FLOOR - 30, 12, 4, "#9cff6a"))
	sc.glow(640, FLOOR - 20, 90, "#ffcf8a", 0.4)
	party(sc, 150, FLOOR + 160, 0.5, ("moth", "ghost"), 140)
	return sc


@scene
def ev_bond_cookie(sc=None):
	sc = Scene("nursery", 202, light=(480, 300), light_r=420, light_col="#ffd8a0")
	sc.wall(window(390, 60, 180, 200, moon=True))
	sc.add(ell(480, FLOOR + 100, 230, 60)); sc.shadow(480, FLOOR + 130, 220)
	sc.fore(_cookie(480, FLOOR + 50, 1.3)); sc.glow(480, FLOOR + 50, 90, "#ffcf8a", 0.6)
	sc.fore('<path d="M478 %d l6 14 l-6 10 l8 12" stroke="#0b0a10" stroke-width="3" fill="none"/>' % (FLOOR + 22))
	sc.add(rabbit(300, FLOOR + 170, 0.75, False)); sc.shadow(300, FLOOR + 170, 50)
	sc.add(ghost_child(670, FLOOR + 170, 0.85, True)); sc.shadow(670, FLOOR + 170, 50)
	# 两只手伸向饼干
	sc.add(path("M330 %d c50 -20 90 -30 120 -40 l4 10 c-30 12 -70 24 -118 44z" % (FLOOR + 70)))
	sc.add(path("M640 %d c-50 -20 -90 -30 -120 -40 l-4 10 c30 12 70 24 118 44z" % (FLOOR + 66)))
	return sc


@scene
def ev_bond_lesson(sc=None):
	sc = Scene("any", 203, light=(300, FLOOR - 70), light_r=360, light_col="#ffe2a8")
	sc.add(table(300, FLOOR + 80, 0.9, cloth=False))
	sc.add(lamp(300, FLOOR - 120, 0.9)); sc.glow(300, FLOOR - 120, 140, "#ffe2a8", 0.9)
	sc.beam([(320, FLOOR - 120), (340, FLOOR - 110), (900, 80), (720, 40)], 0.2, "#ffe2a8")
	# 墙上的手影：说是吓人的影子，看着像一只兔子
	sc.wall(g(path("M0 0 c-40 -10 -60 -60 -30 -90 c-6 -50 0 -100 16 -110 c10 20 10 60 4 100 c10 -40 30 -80 46 -84 c6 20 -10 70 -26 96 c30 20 30 70 -10 88z"), 700, 300, 1.4, extra='fill="#000" opacity="0.55"'))
	sc.add(moth_man(520, FLOOR + 160, 0.55)); sc.fore(moth_eyespots(520, FLOOR + 160, 0.55)); sc.shadow(520, FLOOR + 160, 50)
	sc.add(ghost_child(640, FLOOR + 170, 0.6)); sc.shadow(640, FLOOR + 170, 40)
	return sc


@scene
def ev_bond_same_dream(sc=None):
	sc = Scene("any", 204, light=(480, 260), light_r=380, light_col="#b8c4ff")
	sc.add(bed(480, FLOOR + 110, 1.4))
	# 头顶一个梦泡：空荡荡的房子
	sc.fore('<g fill="none" stroke="#e8ecff" stroke-width="4" opacity="0.8">%s%s%s</g>' % (circ(480, 170, 110), circ(400, 300, 14), circ(380, 330, 8)))
	sc.fore('<path d="M430 210 v-50 l50 -40 l50 40 v50z M470 210 v-30 h20 v30" fill="none" stroke="#e8ecff" stroke-width="4" opacity="0.8"/>')
	sc.glow(480, 170, 140, "#b8c4ff", 0.5)
	sc.add(hag(400, FLOOR + 50, 0.85)); sc.fore(hag_mouths(400, FLOOR + 50, 0.85))
	sc.add(rabbit(570, FLOOR + 50, 0.85, True))
	sc.fore(eyes(408, FLOOR - 140, 12, 4, "#e8ecff")); sc.fore(eyes(576, FLOOR - 66, 12, 4, "#e8ecff"))
	return sc


@scene
def ev_bond_quarrel(sc=None):
	sc = Scene("nursery", 205, light=(480, FLOOR - 40), light_r=360, light_col="#ffcf8a")
	sc.wall(window(120, 70, 160, 200, moon=True))
	sc.add(lamp(480, FLOOR - 40, 0.8)); sc.glow(480, FLOOR - 50, 150, "#ffcf8a", 0.9)
	# 背对背坐着
	sc.add(hag(370, FLOOR + 150, 0.6, True)); sc.fore(hag_mouths(370, FLOOR + 150, 0.6, flip=True)); sc.shadow(370, FLOOR + 150, 50)
	sc.add(ghost_child(600, FLOOR + 160, 0.7)); sc.shadow(600, FLOOR + 160, 40)
	sc.fore('<text x="290" y="%d" font-family="WenQuanYi Zen Hei" font-size="34" fill="%s" opacity="0.85">哼</text>' % (FLOOR - 40, sc.p["accent"]))
	sc.fore('<text x="640" y="%d" font-family="WenQuanYi Zen Hei" font-size="34" fill="%s" opacity="0.85">哼</text>' % (FLOOR - 60, sc.p["accent"]))
	return sc


@scene
def ev_bond_duel(sc=None):
	sc = Scene("any", 206, light=(480, FLOOR + 40), light_r=420, light_col="#ffd8a0")
	sc.add(ell(480, FLOOR + 110, 330, 70)); sc.fore('<ellipse cx="480" cy="%d" rx="270" ry="50" fill="none" stroke="%s" stroke-width="4" opacity="0.5"/>' % (FLOOR + 110, sc.p["accent"]))
	sc.add(rabbit(370, FLOOR + 130, 0.7, False)); sc.shadow(370, FLOOR + 130, 50)
	sc.add(moth_man(610, FLOOR + 140, 0.5, True)); sc.fore(moth_eyespots(610, FLOOR + 140, 0.5, flip=True)); sc.shadow(610, FLOOR + 140, 50)
	# 两把塑料尺子交叉
	sc.fore(g(rr(-80, -8, 160, 16, 3) + ''.join('<rect x="%d" y="-8" width="2" height="8" fill="#0b0a10"/>' % (-70 + i * 14) for i in range(11)), 455, FLOOR - 60, 1.0, rot=-30, extra='fill="#9ad8ff"'))
	sc.fore(g(rr(-80, -8, 160, 16, 3) + ''.join('<rect x="%d" y="-8" width="2" height="8" fill="#0b0a10"/>' % (-70 + i * 14) for i in range(11)), 525, FLOOR - 60, 1.0, rot=30, extra='fill="#ffd36a"'))
	sc.glow(490, FLOOR - 60, 60, "#ffffff", 0.5)
	# 围观的
	sc.add(teddy(130, FLOOR + 190, 0.5)); sc.add(toy_soldier(830, FLOOR + 190, 0.7, True))
	sc.add(hag(230, FLOOR + 30, 0.4)); sc.add(ghost_child(760, FLOOR + 30, 0.45, True))
	return sc


@scene
def ev_sleeping_bean(sc=None):
	sc = Scene("garden", 205, light=(480, 330), light_r=420, light_col="#e8ffd0")
	sc.add_far(fence(40, 920, FLOOR - 10, 170))
	sc.add_far(tree(820, FLOOR + 10, 0.9, bare=False))
	# 台阶上翻倒的花盆，土撒了一地，豆子抱着膝盖坐在土里
	sc.add(rr(260, FLOOR + 40, 440, 40, 4) + rr(300, FLOOR, 360, 40, 4))
	sc.add(path("M330 %d l70 -40 l40 70 l-70 40z" % (FLOOR - 10)))     # 翻倒的花盆
	sc.add(path("M400 %d q60 -30 160 -6 q40 10 60 6 v20 h-220z" % (FLOOR + 4)))
	sc.add(seed_doll(520, FLOOR - 10, 0.85))
	sc.glow(520, FLOOR - 150, 120, "#c8ff8a", 0.35)
	sc.glow(508, FLOOR - 70, 6, "#fff6dc", 0.9)
	sc.glow(532, FLOOR - 70, 6, "#fff6dc", 0.9)
	sc.add(grass(0, 960, FLOOR + 160, 50, sc.rng))
	party(sc, 120, FLOOR + 200, 0.46, ("ghost", "rabbit"), 110)
	return sc


@scene
def ev_rained_pot(sc=None):
	sc = Scene("any", 206, light=(480, 250), light_r=460, light_col="#d8f0ff")
	sc.wall(window(300, 50, 360, 300, moon=False, sky="#22344a", glow="#d8f0ff"))
	rain(sc, 300, 660, 50, 350, n=90)
	# 窗台上一排花盆，冒出了叶子
	sc.add(rr(260, 350, 440, 18, 4))
	for i, x in enumerate((330, 430, 530, 630)):
		sc.add(path("M%s 350l-10 -50h60l-10 50z" % _f(x - 20)))
		if i != 2:
			sc.add(plant(x + 10, 300, 0.35 + 0.08 * (i % 2)))
		else:
			sc.add(path("M%s 300c-2 -14 2 -24 0 -32h4c2 8 -2 18 0 32z" % _f(x + 8)))
	for i in range(18):
		x = sc.rng.uniform(300, 660)
		sc.fore('<circle cx="%s" cy="%s" r="%s" fill="#cfe9ff" opacity="0.6"/>' % (_f(x), _f(sc.rng.uniform(300, 345)), _f(sc.rng.uniform(1.5, 3))))
	party(sc, 600, FLOOR + 190, 0.48, ("seed", "hag"), 120)
	return sc


@scene
def ev_windowsill_pinwheel(sc=None):
	sc = Scene("nursery", 207, light=(480, 230), light_r=460, light_col="#fff0c8")
	sc.wall(window(320, 40, 320, 300, moon=True, sky="#24344e", glow="#fff0c8"))
	sc.add(rr(280, 340, 400, 20, 4))
	# 窗台上插着的纸风车（叶轮有颜色）
	cx, cy = 480, 250
	sc.add(rr(cx - 3, cy, 6, 90, 2))
	cols = ("#d9574a", "#e8c74a", "#5a8fd6", "#6dbb6a")
	for k in range(4):
		a = math.pi / 4 + k * math.pi / 2
		ca, sa = math.cos(a), math.sin(a)
		x1, y1 = cx + ca * 70, cy + sa * 70
		x2, y2 = x1 - sa * 40, y1 + ca * 40
		sc.fore('<path d="M%s %sL%s %sL%s %sz" fill="%s" opacity="0.85"/>' % (_f(cx), _f(cy), _f(x1), _f(y1), _f(x2), _f(y2), cols[k]))
	sc.fore('<circle cx="%d" cy="%d" r="7" fill="#c8a24a"/>' % (cx, cy))
	# 风的线条
	for i in range(5):
		y = 120 + i * 40
		sc.fore('<path d="M%s %s q60 -16 120 0 t120 0" stroke="#ffffff" stroke-width="2" fill="none" opacity="0.3"/>' % (_f(140 + i * 12), _f(y)))
	sc.add(crib(150, FLOOR + 40, 0.8))
	party(sc, 600, FLOOR + 190, 0.48, ("rabbit", "moth"), 120)
	return sc


@scene
def ev_draft(sc=None):
	sc = Scene("any", 208, light=(480, 300), light_r=420, light_col="#e6eeff")
	sc.p["top"] = "#0c1018"
	sc.add_far(door(140, FLOOR + 10, 0.9))
	sc.add_far(door(820, FLOOR + 10, 0.9))
	sc.beam([(180, FLOOR - 200), (240, FLOOR - 200), (900, FLOOR + 200), (500, FLOOR + 200)], 0.12, "#e6eeff")
	# 被风卷起来的纸片
	for i in range(22):
		x, y = sc.rng.uniform(220, 880), sc.rng.uniform(FLOOR - 260, FLOOR + 120)
		r = sc.rng.uniform(-40, 40)
		sc.fore('<rect x="%s" y="%s" width="%s" height="%s" fill="#efe6d2" opacity="0.75" transform="rotate(%s %s %s)"/>' % (_f(x), _f(y), _f(sc.rng.uniform(10, 24)), _f(sc.rng.uniform(8, 16)), _f(r), _f(x), _f(y)))
	for i in range(6):
		y = FLOOR - 220 + i * 50
		sc.fore('<path d="M%s %s q80 -20 160 0 t160 0 t160 0" stroke="#ffffff" stroke-width="2.4" fill="none" opacity="0.28"/>' % (_f(200 + i * 20), _f(y)))
	party(sc, 380, FLOOR + 190, 0.48, ("pinwheel", "ghost"), 130)
	return sc



# ===================================================================== 屋顶
# 冬夜的雪屋顶：冷的月光蓝白（雪面是浅色剪纸，剪影压在上面更清楚），唯一的暖色是阁楼天窗漏出来的黄光。
PAL["roof"] = {"top": "#060b1a", "bot": "#2a4166", "floor": "#0d1526", "glow": "#dfeaff", "sil": "#050912", "mid": "#1a2944", "accent": "#ffc35a", "paper": "none"}
SNOW = "#dbe6f8"       # 月光下的雪
SNOW_LO = "#5c7298"    # 背光的雪
WARM = "#ffc35a"       # 天窗的灯


def grad(sc, stops, x1=0, y1=0, x2=0, y2=1, user=None):
	"""登记一个线性渐变，返回 url(#id)。stops = [(offset, colour, opacity)]；user = (x1, y1, x2, y2) 用画面坐标"""
	gid = "rg%d" % len(sc.defs)
	if user:
		x1, y1, x2, y2 = user
		units = ' gradientUnits="userSpaceOnUse"'
	else:
		units = ""
	st = "".join('<stop offset="%s" stop-color="%s" stop-opacity="%s"/>' % (_f(o), c, _f(a)) for o, c, a in stops)
	sc.defs.append('<linearGradient id="%s"%s x1="%s" y1="%s" x2="%s" y2="%s">%s</linearGradient>' % (gid, units, _f(x1), _f(y1), _f(x2), _f(y2), st))
	return "url(#%s)" % gid


def stars(sc, n=60, y1=320):
	out = []
	for i in range(n):
		out.append('<circle cx="%s" cy="%s" r="%s" opacity="%s"/>' % (_f(sc.rng.uniform(0, W)), _f(sc.rng.uniform(0, y1) ** 1.0), _f(sc.rng.uniform(0.6, 1.8)), _f(sc.rng.uniform(0.3, 0.9))))
	sc.wall('<g fill="#eef3ff">%s</g>' % "".join(out))


def town(sc, y, h=90, x0=-20, x1=980, windows=8, fill="#0d1628", cap="#5d7398"):
	"""远处小镇的屋顶剪影：尖屋顶、烟囱、屋脊上一条薄雪，零星几扇亮着的窗"""
	rng = sc.rng
	d, snowd, wins = "M%s %s" % (_f(x0), _f(y + 40)), "", []
	x = x0
	while x < x1:
		w = rng.uniform(60, 120)
		hh = h * rng.uniform(0.45, 1.0)
		peak = hh + w * 0.35
		d += " L%s %s L%s %s L%s %s L%s %s" % (_f(x), _f(y - hh), _f(x + w / 2), _f(y - peak), _f(x + w), _f(y - hh), _f(x + w), _f(y + 40))
		snowd += "M%s %s L%s %s L%s %s L%s %s L%s %s z" % (_f(x - 3), _f(y - hh + 1), _f(x + w / 2), _f(y - peak - 2), _f(x + w + 3), _f(y - hh + 1), _f(x + w / 2), _f(y - peak + 6), _f(x - 3), _f(y - hh + 1))
		if rng.random() < 0.5:
			cx = x + w * rng.uniform(0.6, 0.8)
			ch = rng.uniform(16, 26)
			d += ""
			wins.append('<rect x="%s" y="%s" width="10" height="%s" fill="%s"/>' % (_f(cx), _f(y - peak + (cx - x - w / 2) * 0.7 - ch), _f(ch + 10), fill))
		if rng.random() < windows / 12.0:
			wx = x + w * rng.uniform(0.25, 0.65)
			wy = y - hh * rng.uniform(0.3, 0.7)
			wins.append('<rect x="%s" y="%s" width="9" height="11" fill="%s" opacity="%s"/>' % (_f(wx), _f(wy), WARM, _f(rng.uniform(0.45, 0.85))))
		x += w + rng.uniform(-6, 10)
	d += " L%s %s z" % (_f(x), _f(y + 40))
	sc.wall('<path d="%s" fill="%s"/>' % (d, fill) + '<path d="%s" fill="%s" opacity="0.8"/>' % (snowd, cap) + "".join(wins))


def snowfall(sc, n=90, x0=0, x1=W, y0=0, y1=H, r=(1.2, 3.4), op=(0.35, 0.9), col="#f2f6ff"):
	out = []
	for i in range(n):
		out.append('<circle cx="%s" cy="%s" r="%s" opacity="%s"/>' % (_f(sc.rng.uniform(x0, x1)), _f(sc.rng.uniform(y0, y1)), _f(sc.rng.uniform(*r)), _f(sc.rng.uniform(*op))))
	sc.fore('<g fill="%s">%s</g>' % (col, "".join(out)))


def snow_plane(sc, d, y0, y1, c0=SNOW, c1=SNOW_LO, layer="wall", op=1.0):
	"""一片雪面（上亮下暗的纸片）。layer=wall：剪影站在上面；fore：盖在剪影上面（烟囱顶上的雪帽）"""
	fill = grad(sc, [(0, c0, 1), (1, c1, 1)], user=(0, y0, 0, y1))
	svg = '<path d="%s" fill="%s" opacity="%s"/>' % (d, fill, _f(op))
	if layer == "wall":
		sc.wall(svg)
	else:
		sc.fore(svg)


def tiles(sc, y0, y1, x0=0, x1=W, rows=5, op=0.22, slope=0.0):
	"""雪下面露出来的一排排瓦（细的弧线，压在雪面上）"""
	out = []
	for k in range(rows):
		yy = y0 + (y1 - y0) * (k + 0.5) / rows
		d = "M%s %s" % (_f(x0), _f(yy))
		xx = x0
		while xx < x1:
			d += " q20 %s 40 0" % _f(9 + k * 1.5)
			xx += 40
		out.append('<path d="%s" transform="translate(0 %s)"/>' % (d, _f(0)))
	sc.wall('<g fill="none" stroke="#1c2b48" stroke-width="2.5" stroke-opacity="%s">%s</g>' % (_f(op), "".join(out)))


def chimney(x, y, w=110, h=220, s=1.0, pots=True):
	"""烟囱（原点 = 底部中心）：砖身 + 一圈宽帽檐 + 两只烟囱管"""
	b = rr(-w / 2, -h, w, h, 2) + rr(-w / 2 - 10, -h - 18, w + 20, 22, 3)
	if pots:
		b += rr(-w * 0.32, -h - 52, 26, 38, 3) + rr(w * 0.08, -h - 44, 26, 30, 3)
	return g(b, x, y, s)


def chimney_snow(sc, x, y, w=110, h=220, s=1.0):
	"""烟囱帽檐上的雪 + 砖缝（盖在剪影上面）"""
	top = y - (h + 18) * s
	half = (w / 2 + 14) * s
	sc.fore('<path d="M%s %s q%s %s %s 0 q-2 10 -10 12 q%s -6 %s 0 q-8 0 -10 -12z" fill="%s"/>' % (
		_f(x - half), _f(top + 2), _f(half), _f(-16 * s), _f(half * 2), _f(-half + 10), _f(-half * 2 + 20), SNOW))
	lines = []
	for k in range(int(h / 26)):
		yb = y - k * 26 * s          # 这一排砖的底
		yt = yb - 26 * s
		lines.append('<line x1="%s" y1="%s" x2="%s" y2="%s"/>' % (_f(x - w / 2 * s + 3), _f(yt), _f(x + w / 2 * s - 3), _f(yt)))
		for bx in range(-int(w / 2) + 20 + (k % 2) * 26, int(w / 2) - 6, 52):
			lines.append('<line x1="%s" y1="%s" x2="%s" y2="%s"/>' % (_f(x + bx * s), _f(yt), _f(x + bx * s), _f(yb)))
	sc.fore('<g stroke="#2c3e60" stroke-width="2" stroke-opacity="0.55">%s</g>' % "".join(lines))


def kid(x, y, s=1.0, flip=False, reach=0.0):
	"""孩子：毛线帽上一颗绒球、睡衣外面套着大衣、围巾的一角被风吹起来。reach=0..1 一只手往上够"""
	b = circ(0, -150, 21) + path("M-22 -152 q0 -30 22 -32 q22 2 22 32z") + circ(3, -190, 9)
	b += path("M-19 -132 q19 -6 38 0 l7 78 h-52z")
	b += rr(-17, -56, 14, 56, 5) + rr(3, -56, 14, 56, 5) + ell(-11, -2, 12, 6) + ell(11, -2, 12, 6)
	b += path("M-17 -124 l-16 58 l10 3 l14 -54z")
	if reach:
		ax = 8 + 22 * reach
		ay = -126 - 74 * reach
		b += path("M14 -126 L%s %s l10 3 L22 -120z" % (_f(ax), _f(ay))) + circ(ax + 5, ay - 2, 7)
	else:
		b += path("M17 -124 l16 58 l-10 3 l-14 -54z")
	b += rr(-20, -138, 40, 12, 5) + path("M-12 -130 l-22 24 l9 5 l20 -24z")  # 围巾，一角被风吹到身后
	return g(b, x, y, s, flip)


def ladder(x0, y0, x1, y1, w=60, n=7, rail=10, rung=8):
	"""一把木梯子：从 (x0,y0)（底）到 (x1,y1)（顶），w 宽"""
	dx, dy = x1 - x0, y1 - y0
	L = math.hypot(dx, dy)
	ang = math.degrees(math.atan2(dy, dx)) + 90
	b = rr(-w / 2 - rail, -L, rail, L, 2) + rr(w / 2, -L, rail, L, 2)
	for k in range(n):
		b += rr(-w / 2, -L * (k + 0.6) / n, w, rung, 2)
	return '<g transform="translate(%s %s) rotate(%s)">%s</g>' % (_f(x0), _f(y0), _f(ang), b)


def skylight_glow(sc, pts, op=0.9):
	"""雪面上一扇亮着的天窗（暖黄的梯形 + 光晕），pts = 四个角"""
	fill = grad(sc, [(0, "#ffe7a8", 1), (1, "#e89a3a", 1)], user=(0, min(p[1] for p in pts), 0, max(p[1] for p in pts)))
	poly = " ".join("%s,%s" % (_f(a), _f(b)) for a, b in pts)
	sc.wall('<polygon points="%s" fill="%s" opacity="%s"/>' % (poly, fill, _f(op)))
	sc.wall('<polygon points="%s" fill="none" stroke="#0a0c14" stroke-width="7"/>' % poly)
	cx = sum(p[0] for p in pts) / 4
	cy = sum(p[1] for p in pts) / 4
	sc.wall('<line x1="%s" y1="%s" x2="%s" y2="%s" stroke="#0a0c14" stroke-width="5"/>' % (_f((pts[0][0] + pts[1][0]) / 2), _f((pts[0][1] + pts[1][1]) / 2), _f((pts[2][0] + pts[3][0]) / 2), _f((pts[2][1] + pts[3][1]) / 2)))
	span = max(p[0] for p in pts) - min(p[0] for p in pts)
	sc.glow(cx, cy, span * 1.5, WARM, 0.55)


@scene
def ev_low_moon(sc=None):
	sc = Scene("roof", 101, light=(560, 380), light_r=620, light_col="#eef0ff", floor=False)
	stars(sc, 70, 300)
	# 月亮：大得占了半边天，下沿已经沉到了别人家的屋顶后面
	mx, my, mr = 570, 380, 260
	mfill = grad(sc, [(0, "#fbf7e6", 1), (1, "#d9dccf", 1)], user=(0, my - mr, 0, my + mr))
	sc.defs.append('<radialGradient id="halo"><stop offset="0.55" stop-color="#eef0ff" stop-opacity="0.5"/><stop offset="1" stop-color="#eef0ff" stop-opacity="0"/></radialGradient>')
	sc.wall('<circle cx="%d" cy="%d" r="%d" fill="url(#halo)"/>' % (mx, my, mr * 1.7))
	sc.wall('<circle cx="%d" cy="%d" r="%d" fill="%s"/>' % (mx, my, mr, mfill))
	sc.wall('<g fill="#b9bfb8" opacity="0.45">%s</g>' % (ell(470, 300, 46, 34) + ell(640, 250, 30, 22) + ell(690, 400, 58, 40) + ell(540, 420, 22, 16) + ell(420, 430, 34, 22) + ell(600, 180, 16, 12)))
	# 月亮上面有个小小的人影在挥手
	sc.wall(g(circ(0, -30, 7) + path("M-7 -22 h14 l3 22 h-20z") + path("M5 -20 l14 -16 l3 3 l-13 16z"), 610, my - mr + 6, 1.0, extra='fill="#3a4258"'))
	town(sc, 600, 80, windows=5)
	# 屋脊和前面的雪坡
	snow_plane(sc, "M-10 588 Q300 570 480 576 T970 566 V730 H-10z", 570, 720)
	tiles(sc, 620, 720, rows=3, op=0.18)
	sc.add(path("M-10 590 Q300 572 480 578 T970 568 v8 Q700 580 480 586 T-10 598z"))
	sc.add(chimney(140, 600, 90, 170))
	chimney_snow(sc, 140, 600, 90, 170)
	# 孩子踮着脚站在屋脊上，一只手伸向月亮
	sc.add(kid(470, 582, 1.15, reach=1.0))
	sc.shadow(470, 584, 40)
	# 天窗在前坡上亮着，一串小脚印从天窗走到屋脊
	skylight_glow(sc, [(250, 640), (360, 636), (372, 700), (236, 706)])
	for k in range(6):
		fx = 360 + k * 20
		fy = 636 - k * 10
		sc.wall('<ellipse cx="%s" cy="%s" rx="7" ry="4" fill="#3d5277" opacity="0.7"/>' % (_f(fx + (k % 2) * 8), _f(fy)))
	party(sc, 760, 600, 0.42, ("rabbit", "ghost"), 90)
	snowfall(sc, 50, r=(1, 2.6), op=(0.3, 0.8))
	return sc


@scene
def ev_blizzard(sc=None):
	sc = Scene("roof", 102, light=(260, 160), light_r=700, light_col="#cfdcf0", floor=False)
	sc.wall('<rect width="960" height="720" fill="#8ea4c8" opacity="0.18"/>')
	# 屋面：从左往右微微往上翘的一大片雪坡
	snow_plane(sc, "M-10 470 L970 400 V730 H-10z", 400, 720, "#c9d6ec", "#4d6288")
	tiles(sc, 470, 720, rows=6, op=0.16)
	# 烟囱：被雪糊住了一半
	sc.add(chimney(640, 470, 120, 260, 1.0))
	chimney_snow(sc, 640, 470, 120, 260)
	# 迎风的一面糊满了雪，脚下堆起一道雪坎
	sc.fore('<path d="M578 214 l14 0 l-4 30 l8 26 l-10 34 l6 40 l-8 36 l10 40 l-4 50 h-14 q-16 -40 -8 -90 q-14 -40 -2 -80 q-12 -40 12 -86z" fill="%s" opacity="0.9"/>' % SNOW)
	snow_plane(sc, "M470 476 q60 -40 112 -64 v58 z", 410, 480, layer="fore")
	# 一大片一大片横着刮的雪雾
	for k in range(9):
		y = 80 + k * 75 + sc.rng.uniform(-20, 20)
		sc.fore('<ellipse cx="%s" cy="%s" rx="%s" ry="%s" fill="#e6eefc" opacity="%s" filter="url(#blur6)"/>' % (_f(sc.rng.uniform(100, 860)), _f(y), _f(sc.rng.uniform(260, 420)), _f(sc.rng.uniform(14, 30)), _f(sc.rng.uniform(0.12, 0.25))))
	party(sc, 150, 610, 0.5, ("hag", "moth"), 170)
	# 横着飞的雪：长短不一的斜线
	lines = []
	for i in range(300):
		x = sc.rng.uniform(-60, 980)
		y = sc.rng.uniform(0, 720)
		L = sc.rng.uniform(20, 90)
		lines.append('<line x1="%s" y1="%s" x2="%s" y2="%s" stroke-width="%s" stroke-opacity="%s"/>' % (_f(x), _f(y), _f(x - L), _f(y - L * 0.16), _f(sc.rng.uniform(1, 3)), _f(sc.rng.uniform(0.3, 0.85))))
	sc.fore('<g stroke="#f2f6ff" stroke-linecap="round">%s</g>' % "".join(lines))
	# 冰雹：小冰粒，砸在瓦上溅起来
	for i in range(34):
		x, y = sc.rng.uniform(0, 960), sc.rng.uniform(40, 680)
		sc.fore('<line x1="%s" y1="%s" x2="%s" y2="%s" stroke="#ffffff" stroke-opacity="0.35" stroke-width="4" stroke-linecap="round"/><circle cx="%s" cy="%s" r="%s" fill="#f8fbff"/>' % (_f(x), _f(y), _f(x - 30), _f(y - 14), _f(x), _f(y), _f(sc.rng.uniform(3, 5))))
	for (x, y) in ((300, 560), (470, 520), (820, 470), (700, 600), (120, 680), (560, 690)):
		sc.fore('<g stroke="#ffffff" stroke-width="2.5" stroke-linecap="round" opacity="0.85"><line x1="%d" y1="%d" x2="%d" y2="%d"/><line x1="%d" y1="%d" x2="%d" y2="%d"/><line x1="%d" y1="%d" x2="%d" y2="%d"/></g>' % (x - 12, y - 4, x - 20, y - 12, x, y - 6, x, y - 18, x + 12, y - 4, x + 20, y - 12))
	snowfall(sc, 120, r=(1.5, 4), op=(0.4, 0.95))
	return sc


@scene
def ev_icicles(sc=None):
	sc = Scene("roof", 103, light=(480, 330), light_r=540, light_col="#e4ecff", floor=False)
	# 屋檐下面的墙和一扇亮着的老虎窗
	sc.wall('<rect x="0" y="140" width="960" height="500" fill="#101a2e"/>')
	sc.wall('<rect x="560" y="250" width="160" height="200" fill="%s"/>' % grad(sc, [(0, "#ffe2a0", 1), (1, "#d88a34", 1)]))
	sc.wall('<g stroke="#0a0c14" stroke-width="8" fill="none"><rect x="560" y="250" width="160" height="200"/><line x1="640" y1="250" x2="640" y2="450"/><line x1="560" y1="350" x2="720" y2="350"/></g><rect x="544" y="450" width="192" height="14" fill="#0a0c14"/>')
	sc.glow(640, 350, 280, WARM, 0.6)
	# 下面一层屋顶的雪
	snow_plane(sc, "M-10 620 Q480 600 970 616 V730 H-10z", 600, 720)
	# 上面的屋檐：剪影 + 垂下来的雪檐
	sc.add(path("M-10 -10 H970 V150 H-10z") + rr(-10, 140, 980, 18, 4))
	snow_plane(sc, "M-10 100 Q480 70 970 100 V140 q-30 18 -50 4 q-40 22 -80 2 q-50 16 -90 0 q-60 20 -110 2 q-40 18 -90 2 q-50 20 -100 0 q-40 16 -80 2 q-60 22 -110 0 q-40 18 -90 2 q-40 14 -60 0 q-50 18 -130 0 V100z", 70, 160, layer="fore")
	# 一排冰溜子，最长的那根快碰到下面的雪了
	ice = grad(sc, [(0, "#eaf4ff", 0.95), (0.6, "#a9c8ec", 0.8), (1, "#dbeaff", 0.5)], 0, 0, 1, 0)
	xs = [40, 95, 150, 200, 262, 318, 372, 430, 488, 540, 600, 655, 712, 768, 820, 878, 925]
	lens = [90, 160, 70, 230, 130, 300, 190, 455, 210, 120, 260, 90, 180, 330, 140, 220, 80]
	out = []
	for x, L in zip(xs, lens):
		w = 14 + L * 0.06
		y0 = 152
		d = "M%s %s L%s %s Q%s %s %s %s L%s %s Q%s %s %s %s z" % (_f(x - w), _f(y0), _f(x + w), _f(y0), _f(x + w * 0.6), _f(y0 + L * 0.45), _f(x + w * 0.25), _f(y0 + L * 0.6), _f(x + 1), _f(y0 + L), _f(x - w * 0.5), _f(y0 + L * 0.4), _f(x - w), _f(y0))
		out.append('<path d="%s" fill="%s"/>' % (d, ice))
		out.append('<path d="M%s %s Q%s %s %s %s" stroke="#ffffff" stroke-width="2.5" fill="none" opacity="0.8"/>' % (_f(x - w * 0.4), _f(y0 + 6), _f(x - w * 0.2), _f(y0 + L * 0.5), _f(x), _f(y0 + L * 0.85)))
		for r_ in range(int(L / 60)):
			yy = y0 + 20 + r_ * 55
			out.append('<path d="M%s %s q%s 4 %s 0" stroke="#7d9cc8" stroke-width="2" fill="none" opacity="0.6"/>' % (_f(x - w * 0.7), _f(yy), _f(w * 0.7), _f(w * 1.3)))
		sc.glow(x, y0 + L, 18, "#ffffff", 0.6)
	sc.fore('<g stroke="#5a78a8" stroke-width="1.5">%s</g>' % "".join(out))
	# 叮叮当当：冰溜子碰在一起的小记号
	for (x, y) in ((345, 330), (515, 260), (790, 300)):
		sc.fore('<g stroke="#ffffff" stroke-width="2.5" stroke-linecap="round" opacity="0.85"><line x1="%d" y1="%d" x2="%d" y2="%d"/><line x1="%d" y1="%d" x2="%d" y2="%d"/><line x1="%d" y1="%d" x2="%d" y2="%d"/></g>' % (x - 14, y - 8, x - 24, y - 16, x, y - 12, x, y - 26, x + 14, y - 8, x + 24, y - 16))
	# 孩子站在最长那根旁边，还没它一半高
	sc.add(kid(360, 640, 1.05))
	sc.shadow(360, 642, 40)
	party(sc, 700, 660, 0.42, ("moth", "rabbit"), 140)
	snowfall(sc, 40, r=(1, 2.4))
	return sc


@scene
def ev_skylight(sc=None):
	sc = Scene("roof", 104, light=(490, 420), light_r=520, light_col="#ffe0a0", floor=False)
	# 从屋顶上往下看：上面一窄条夜空和屋脊，下面整片都是雪坡
	stars(sc, 30, 90)
	sc.wall(moon(840, 50, 30, "#f0f0e4"))
	town(sc, 110, 50, windows=4)
	snow_plane(sc, "M-10 118 L970 108 V730 H-10z", 110, 720, "#c6d4ec", "#6a80a8")
	tiles(sc, 130, 720, rows=9, op=0.14)
	sc.add(path("M-10 112 L970 102 v12 L-10 124z"))
	# 天窗：洞里是阁楼，地板上那盏小灯还亮着，梯子从灯旁边一直伸到窗口
	hole = [(360, 300), (600, 300), (650, 540), (310, 540)]
	poly = " ".join("%d,%d" % p for p in hole)
	sc.defs.append('<clipPath id="hole"><polygon points="%s"/></clipPath>' % poly)
	inside = grad(sc, [(0, "#1a0f08", 1), (0.55, "#5a3416", 1), (1, "#b2702a", 1)], user=(0, 300, 0, 540))
	planks = "".join('<line x1="%d" y1="300" x2="%d" y2="540"/>' % (420 + k * 40, 330 + k * 70) for k in range(-3, 6))
	lamp_ = '<g fill="#140c06">' + g(path("M-30 0l14 -44h32l14 44z") + rr(-3, 0, 6, 80, 2) + ell(0, 82, 26, 7), 545, 410, 0.9) + "</g>"
	sc.wall('<g clip-path="url(#hole)"><polygon points="%s" fill="%s"/><g stroke="#000" stroke-opacity="0.25" stroke-width="3">%s</g>%s</g>' % (poly, inside, planks, lamp_))
	sc.wall('<g clip-path="url(#hole)"><circle cx="545" cy="400" r="120" fill="%s" opacity="0.55" filter="url(#blur6)"/><path d="M518 410 l14 -44h26l14 44z" fill="#ffe6a8"/></g>' % "#ffcf70")
	sc.glow(545, 395, 160, "#ffd27a", 0.85)
	sc.wall('<g clip-path="url(#hole)"><polygon points="360,300 600,300 588,340 372,340" fill="#120a05" opacity="0.85"/><polygon points="360,300 372,340 330,540 310,540" fill="#120a05" opacity="0.7"/></g>')
	# 窗框和支起来的玻璃盖子（盖子上落了一层雪）
	sc.add('<polygon points="%s" fill="none" stroke="#000" stroke-width="18"/>' % poly)
	sc.add(path("M352 300 L608 300 L622 160 L338 160z M366 288 L594 288 L604 174 L356 174z", 'fill-rule="evenodd"'))
	sc.wall('<polygon points="366,288 594,288 604,174 356,174" fill="#2c3c5c" opacity="0.7"/><path d="M380 270 L420 190 M400 280 L450 180" stroke="#cfe0ff" stroke-width="4" opacity="0.35"/>')
	snow_plane(sc, "M334 164 q140 -26 292 -4 l-4 10 q-140 -14 -284 4z", 140, 170, layer="fore")
	sc.add(rr(354, 288, 8, 40, 2) + rr(598, 288, 8, 40, 2))
	# 梯子：从阁楼地板斜靠到窗口，最上面两格露在雪外头
	sc.add(ladder(430, 545, 455, 250, 64, 8, 9, 8))
	# 暖光从窗口漏到雪上
	sc.beam([(310, 540), (650, 540), (760, 720), (200, 720)], 0.35, "#ffcf70")
	# 孩子的一串小脚印从窗口走向屋脊
	for k in range(9):
		fx = 640 + k * 26 + (k % 2) * 10
		fy = 300 - k * 22
		sc.wall('<ellipse cx="%s" cy="%s" rx="%s" ry="%s" fill="#3e5480" opacity="0.65" transform="rotate(-40 %s %s)"/>' % (_f(fx), _f(fy), _f(9 - k * 0.5), _f(5 - k * 0.25), _f(fx), _f(fy)))
	party(sc, 110, 650, 0.48, ("rabbit",), 0)
	party(sc, 840, 660, 0.48, ("ghost",), 0)
	snowfall(sc, 50, r=(1, 2.6), op=(0.3, 0.8))
	return sc


@scene
def ev_pigeon_coop(sc=None):
	sc = Scene("roof", 105, light=(700, 150), light_r=560, light_col="#e4ecff", floor=False)
	stars(sc, 50, 380)
	sc.wall(moon(760, 120, 46, "#f2f0e2"))
	sc.glow(760, 120, 160, "#eef0ff", 0.4)
	town(sc, 520, 70, windows=6)
	snow_plane(sc, "M-10 560 Q480 540 970 556 V730 H-10z", 540, 720)
	tiles(sc, 580, 720, rows=4, op=0.16)
	# 大烟囱，帽檐上蹲着一只鸽子

	sc.add(g(ell(0, -30, 40, 26) + circ(34, -58, 16) + path("M48 -60 l14 4 l-14 4z") + path("M-36 -36 l-40 -10 l6 18z") + rr(-6, -6, 4, 10, 1) + rr(8, -6, 4, 10, 1), 400, 152, 1.1))
	sc.glow(442, 88, 14, "#ffb36a", 0.8)
	sc.fore('<circle cx="442" cy="88" r="3.5" fill="#ffb36a"/>')
	# 烟囱后面的窝：乱糟糟的树枝
	nest_c, nest_y = 590, 640
	twigs = []
	for i in range(70):
		a = sc.rng.uniform(-0.5, 0.5)
		cx = nest_c + sc.rng.uniform(-120, 120)
		cy = nest_y - 50 + sc.rng.uniform(-38, 40) * (1 - abs(cx - nest_c) / 200)
		L = sc.rng.uniform(40, 110)
		twigs.append('<line x1="%s" y1="%s" x2="%s" y2="%s" stroke-width="%s"/>' % (_f(cx - L / 2 * math.cos(a)), _f(cy - L / 2 * math.sin(a)), _f(cx + L / 2 * math.cos(a)), _f(cy + L / 2 * math.sin(a)), _f(sc.rng.uniform(2, 5))))
	sc.add(path("M460 645 q-10 -80 40 -100 q90 -20 190 0 q50 20 40 100z") + '<g stroke="%s" stroke-linecap="round">%s</g>' % (PAL["roof"]["sil"], "".join(twigs)))
	sc.fore('<g stroke="#4a5a7a" stroke-opacity="0.55" stroke-linecap="round">%s</g>' % "".join(twigs[::2]))
	# 窝躲在烟囱后面：烟囱压在窝的左边
	sc.add(chimney(330, 640, 220, 470, 1.0, pots=False))
	chimney_snow(sc, 330, 640, 220, 470)
	# 窝里的东西：羽毛、瓶盖、一把钥匙
	feather = '<path d="M0 0 q-12 -26 -2 -58 q16 26 2 58z" fill="#eef2fa"/><path d="M0 4 q-2 -30 -1 -58" stroke="#5a6a8a" stroke-width="1.6" fill="none"/>'
	for (fx, fy, r_) in ((498, 556, -64), (530, 540, -30), (688, 548, 56), (656, 536, 24), (716, 568, 84), (474, 574, -86), (610, 560, 70)):
		sc.fore('<g opacity="0.92" transform="translate(%d %d) rotate(%d)">%s</g>' % (fx, fy, r_, feather))
	for (cx, cy, c) in ((560, 548, "#c9d3e4"), (600, 556, "#e8d68a"), (630, 546, "#9fb0cc"), (548, 566, "#d0a868"), (670, 566, "#c9d3e4")):
		teeth = "".join('<circle cx="%s" cy="%s" r="2.8"/>' % (_f(cx + 16 * math.cos(k * math.tau / 14)), _f(cy + 7 * math.sin(k * math.tau / 14))) for k in range(14))
		sc.fore('<g fill="%s"><ellipse cx="%d" cy="%d" rx="16" ry="7"/>%s</g><ellipse cx="%d" cy="%d" rx="10" ry="3.5" fill="#fff" opacity="0.75"/>' % (c, cx, cy, teeth, cx - 2, cy - 1))
		sc.glow(cx, cy, 20, "#ffffff", 0.5)
	key = g(circ(0, 0, 14) + rr(10, -4, 56, 8, 2) + rr(52, 2, 6, 12, 1) + rr(42, 2, 6, 9, 1), 588, 528, 1.1, rot=-14)
	sc.fore('<g fill="%s">%s</g><circle cx="588" cy="528" r="6" fill="#3a2608"/>' % (WARM, key))
	sc.glow(612, 520, 70, WARM, 0.85)
	sc.fore(spark(648, 506, 0.7, "#fff4c8"))
	# 飘着的几根羽毛
	for (fx, fy, r_) in ((760, 380, 40), (840, 460, -20), (700, 300, 70)):
		sc.fore('<g opacity="0.7" transform="translate(%d %d) rotate(%d) scale(0.7)">%s</g>' % (fx, fy, r_, feather))
	party(sc, 120, 680, 0.42, ("hag",), 0)
	party(sc, 840, 680, 0.42, ("rabbit",), 0)
	snowfall(sc, 40, r=(1, 2.4))
	return sc


@scene
def ev_snowball_fight(sc=None):
	sc = Scene("roof", 106, light=(560, 260), light_r=560, light_col="#e4ecff", floor=False)
	stars(sc, 60, 260)
	sc.wall(moon(180, 110, 44, "#f2f0e2"))
	town(sc, 330, 60, windows=6)
	snow_plane(sc, "M-10 350 Q480 330 970 346 V730 H-10z", 330, 720)
	tiles(sc, 380, 720, rows=7, op=0.13)
	sc.add(path("M-10 352 Q480 332 970 348 v10 Q480 342 -10 362z"))
	skylight_glow(sc, [(420, 400), (520, 398), (530, 444), (410, 446)])
	# 远处雪堆后面探出来的黑影
	for (hx, hy, s_) in ((610, 410, 1.0), (690, 398, 0.85), (775, 412, 1.1)):
		sc.add(g(path("M-34 40 q-6 -60 10 -80 q24 -22 48 0 q16 20 10 80z") + path("M-20 -36 l-8 -24 l14 14z M16 -38 l10 -22 l-2 22z"), hx, hy, s_))
		eyes_glow(sc, hx, hy - 20 * s_, 14 * s_, 3.6 * s_, "#dff2ff")
	snow_plane(sc, "M520 470 q30 -60 80 -50 q30 -40 80 -20 q40 -30 90 0 q50 -20 80 30 q30 20 30 50 z", 400, 470, layer="fore")
	# 近处的雪堆，孩子躲在后面举着一个雪球
	sc.add(kid(230, 700, 1.2, reach=0.8))
	sc.fore('<circle cx="267" cy="%s" r="14" fill="%s"/>' % (_f(700 - 1.2 * 204), SNOW))
	snow_plane(sc, "M-10 730 V620 q60 -60 140 -40 q70 -50 150 -10 q80 -10 120 60 q20 30 20 120z", 560, 730, layer="fore")
	# 天上飞来飞去的雪球（带一道拖尾），一个砸在近处雪堆上炸开
	for (x0, y0, x1, y1, r_) in ((600, 360, 410, 250, 12), (690, 380, 520, 300, 10), (280, 470, 450, 330, 13), (760, 360, 640, 240, 9)):
		sc.fore('<path d="M%d %d Q%d %d %d %d" stroke="#eef4ff" stroke-opacity="0.35" stroke-width="%d" stroke-linecap="round" fill="none"/>' % (x0, y0, (x0 + x1) // 2, min(y0, y1) - 60, x1, y1, r_))
		sc.fore('<circle cx="%d" cy="%d" r="%d" fill="#f6f9ff"/>' % (x1, y1, r_ + 3))
		sc.glow(x1, y1, 30, "#ffffff", 0.5)
	for i in range(26):
		a = sc.rng.uniform(math.pi * 1.05, math.pi * 1.95)
		d = sc.rng.uniform(10, 60)
		sc.fore('<circle cx="%s" cy="%s" r="%s" fill="#f6f9ff" opacity="0.9"/>' % (_f(380 + math.cos(a) * d * 1.4), _f(590 + math.sin(a) * d), _f(sc.rng.uniform(2, 6))))
	sc.fore('<circle cx="380" cy="592" r="18" fill="#f6f9ff"/>')
	party(sc, 840, 690, 0.4, ("moth",), 0)
	snowfall(sc, 40, r=(1, 2.4))
	return sc


@scene
def ev_tv_antenna(sc=None):
	sc = Scene("roof", 107, light=(560, 230), light_r=560, light_col="#e4ecff", floor=False)
	stars(sc, 70, 420)
	sc.wall(moon(150, 110, 48, "#f2f0e2"))
	# 楼下的窗户：电视的雪花屏把整扇窗照得一闪一闪
	sc.wall('<rect x="0" y="470" width="330" height="260" fill="#0c1424"/><path d="M-10 478 L340 464 v-14 L-10 462z" fill="#070b14"/>')
	snow_plane(sc, "M-10 464 q170 -24 350 -16 v10 q-170 -4 -350 18z", 440, 470)
	sc.defs.append('<filter id="static" x="0" y="0" width="100%" height="100%"><feTurbulence type="fractalNoise" baseFrequency="0.9" numOctaves="1" seed="11"/><feColorMatrix type="matrix" values="0 0 0 0 0.75  0 0 0 0 0.85  0 0 0 0 1  0 0 0 2.2 -0.9"/></filter>')
	sc.wall('<rect x="70" y="540" width="170" height="140" fill="#5f7fb0"/><rect x="70" y="540" width="170" height="140" filter="url(#static)"/>')
	sc.wall('<g fill="#0a0e18">%s</g>' % (g(rr(-50, -60, 100, 60, 8) + path("M-30 -60 l-20 -30 M30 -60 l20 -30", 'stroke="#0a0e18" stroke-width="3"') + rr(-60, 0, 120, 30, 2), 155, 680, 1.0)))
	sc.wall('<rect x="113" y="626" width="70" height="44" rx="6" fill="#dbe8ff"/><rect x="113" y="626" width="70" height="44" rx="6" filter="url(#static)"/>')
	sc.wall('<g stroke="#0a0c14" stroke-width="9" fill="none"><rect x="70" y="540" width="170" height="140"/><line x1="155" y1="540" x2="155" y2="620"/></g>')
	sc.glow(155, 610, 220, "#b8d4ff", 0.7)
	# 屋顶的雪坡和屋檐（屋檐在左边断开，下面就是那扇窗）
	snow_plane(sc, "M330 560 Q640 520 970 500 V730 H300z", 500, 720)
	tiles(sc, 560, 720, x0=320, rows=4, op=0.16)
	sc.add(path("M300 730 L330 560 L344 562 L316 730z"))
	snow_plane(sc, "M318 566 q10 -20 30 -12 l-20 170 q-14 4 -14 -10z", 560, 720, layer="fore", op=0.9)
	# 天线：底下一截是直的，在中间被风吹折了，上面的横杆歪向一边
	bx, by, kx, ky = 640, 560, 640, 360
	ang = math.radians(28)
	tx, ty = kx + math.sin(ang) * 240, ky - math.cos(ang) * 240
	mast = '<line x1="%s" y1="%s" x2="%s" y2="%s"/><line x1="%s" y1="%s" x2="%s" y2="%s"/>' % (bx, by, kx, ky, kx, ky, _f(tx), _f(ty))
	boom = []
	ux, uy = math.cos(ang), math.sin(ang)       # 横杆方向（和上面那截杆垂直）
	for k, L in enumerate((240, 200, 170, 140, 110)):
		t = 0.25 + k * 0.18
		cx_, cy_ = kx + (tx - kx) * t, ky + (ty - ky) * t
		boom.append('<line x1="%s" y1="%s" x2="%s" y2="%s"/>' % (_f(cx_ - ux * L / 2), _f(cy_ - uy * L / 2), _f(cx_ + ux * L / 2), _f(cy_ + uy * L / 2)))
	sc.add('<g stroke="%s" stroke-width="12" stroke-linecap="round">%s</g><g stroke="%s" stroke-width="7" stroke-linecap="round">%s</g>' % (PAL["roof"]["sil"], mast, PAL["roof"]["sil"], "".join(boom)))
	sc.add(rr(600, 556, 80, 14, 3) + path("M620 556 l-40 0 l-6 10 h50z"))
	# 结在铁杆上的冰：一层浅色的壳 + 一串小冰溜子
	sc.fore('<g stroke="%s" stroke-width="4" stroke-linecap="round" opacity="0.85" transform="translate(-3 -4)">%s</g>' % (SNOW, "".join(boom) + '<line x1="%s" y1="%s" x2="%s" y2="%s"/>' % (kx, ky, _f(tx), _f(ty))))
	for k in range(5):
		t = 0.25 + k * 0.18
		cx_, cy_ = kx + (tx - kx) * t, ky + (ty - ky) * t
		for j in (-0.4, -0.15, 0.1, 0.35):
			L = (240 - k * 30) * j
			px, py = cx_ + ux * L, cy_ + uy * L
			sc.fore('<path d="M%s %s l4 %s l4 -%s z" fill="#e6f0ff" opacity="0.85"/>' % (_f(px - 4), _f(py + 3), _f(14 + abs(j) * 20), _f(14 + abs(j) * 20)))
	# 折断的地方冒着电火花，一根电线垂下去爬进楼下的窗户
	sc.fore('<path d="M%d %d q-80 120 -250 140 q-60 10 -95 40" stroke="#0a0c14" stroke-width="5" fill="none"/>' % (kx, ky + 10))
	for (sx, sy, s_) in ((kx + 10, ky - 6, 1.6), (kx - 22, ky + 16, 1.0), (kx + 26, ky + 22, 0.8)):
		sc.fore(spark(sx, sy, s_, "#fff2a0"))
	sc.fore('<path d="M%d %d l-14 -18 l10 -2 l-12 -22" stroke="#e8f6ff" stroke-width="3" fill="none"/><path d="M%d %d l18 -10 l-4 10 l20 -8" stroke="#e8f6ff" stroke-width="3" fill="none"/>' % (kx - 6, ky - 20, kx + 18, ky + 4))
	sc.glow(kx, ky, 110, "#fff2a0", 0.85)
	sc.glow(kx, ky, 40, "#ffffff", 0.9)
	party(sc, 790, 640, 0.44, ("rabbit", "hag"), 100)
	snowfall(sc, 40, r=(1, 2.4))
	return sc


@scene
def ev_chimney_soot(sc=None):
	sc = Scene("roof", 108, light=(160, 60), light_r=520, light_col="#dfe8ff", floor=False)
	# 从上面往烟囱里看：四圈砖口，往下越来越黑，最底下一点余火
	snow_plane(sc, "M-10 -10 H970 V730 H-10z", 0, 720, "#aebfdc", "#4a5f86")
	tiles(sc, 0, 720, rows=10, op=0.14)
	O = [(190, 60), (770, 60), (810, 540), (150, 540)]      # 砖口外沿
	I = [(290, 150), (670, 150), (695, 460), (265, 460)]    # 砖口内沿
	B = [(440, 280), (520, 280), (526, 350), (434, 350)]    # 远远的底
	P = lambda pts: " ".join("%d,%d" % p for p in pts)
	# 化掉的雪：砖口周围一圈湿的深色
	sc.wall('<polygon points="%s" fill="#2a3448" opacity="0.8" filter="url(#blur6)" transform="translate(480 370) scale(1.12) translate(-480 -370)"/>' % P(O))
	inner = grad(sc, [(0, "#1a110b", 1), (1, "#040202", 1)], user=(0, 150, 0, 350))
	sc.wall('<polygon points="%s" fill="%s"/>' % (P(I), inner))
	for k in range(4):
		a, b = I[k], I[(k + 1) % 4]
		c, d = B[(k + 1) % 4], B[k]
		shade = ("#22160e", "#150e09", "#0a0604", "#1a110b")[k]
		wg = grad(sc, [(0, shade, 1), (1, "#3a1408", 1)], user=(a[0], a[1], (c[0] + d[0]) / 2, (c[1] + d[1]) / 2))
		sc.wall('<polygon points="%s" fill="%s"/>' % (P([a, b, c, d]), wg))
		# 内壁上一圈圈的砖缝，往下越来越密
		for t in (0.3, 0.55, 0.75, 0.9):
			p0 = (a[0] + (d[0] - a[0]) * t, a[1] + (d[1] - a[1]) * t)
			p1 = (b[0] + (c[0] - b[0]) * t, b[1] + (c[1] - b[1]) * t)
			sc.wall('<line x1="%s" y1="%s" x2="%s" y2="%s" stroke="#000" stroke-opacity="0.5" stroke-width="2"/>' % (_f(p0[0]), _f(p0[1]), _f(p1[0]), _f(p1[1])))
	sc.wall('<polygon points="%s" fill="#5a1c08"/>' % P(B))
	sc.wall('<g fill="#ff8a3c">%s</g>' % "".join(circ(446 + sc.rng.uniform(0, 70), 290 + sc.rng.uniform(0, 52), sc.rng.uniform(1.5, 4)) for i in range(14)))
	sc.glow(480, 315, 130, "#ff7a30", 0.75)
	sc.glow(480, 315, 40, "#ffc070", 0.6)
	# 底下有东西：一对眼睛，正被烟呛得咳嗽
	eyes_glow(sc, 484, 262, 28, 6.5, "#ffe070")
	# 烟囱朝我们这一面的砖墙
	sc.add('<polygon points="150,540 810,540 830,730 130,730"/>')
	# 砖口：剪影 + 砖缝
	sc.add('<polygon points="%s %s" fill-rule="evenodd"/>' % (P(O), P(I[::-1])))
	brick = []
	for k in range(1, 4):
		t = k / 4
		lerp = lambda p, q: (p[0] + (q[0] - p[0]) * t, p[1] + (q[1] - p[1]) * t)
		ring = [lerp(O[j], I[j]) for j in range(4)]
		brick.append('<polygon points="%s" fill="none"/>' % " ".join("%s,%s" % (_f(a), _f(b)) for a, b in ring))
	for j in range(4):
		brick.append('<line x1="%d" y1="%d" x2="%d" y2="%d"/>' % (O[j] + I[j]))
	for k in range(1, 9):
		t = k / 9
		for (p0, p1, q0, q1) in ((O[0], O[1], I[0], I[1]), (O[3], O[2], I[3], I[2])):
			x0_, y0_ = p0[0] + (p1[0] - p0[0]) * t, p0[1] + (p1[1] - p0[1]) * t
			x1_, y1_ = q0[0] + (q1[0] - q0[0]) * t, q0[1] + (q1[1] - q0[1]) * t
			brick.append('<line x1="%s" y1="%s" x2="%s" y2="%s" stroke-dasharray="%s"/>' % (_f(x0_), _f(y0_), _f(x1_), _f(y1_), "28 28" if k % 2 else "0 28 28 0"))
	sc.fore('<g stroke="#3a4a6a" stroke-width="2.5" stroke-opacity="0.6" fill="none">%s</g>' % "".join(brick))
	sc.fore('<polygon points="%s" fill="none" stroke="#ff9a4a" stroke-width="3" opacity="0.35"/>' % P(I))
	# 一团一团往上冒的黑烟灰
	sc.defs.append('<filter id="puff" x="-50%" y="-50%" width="200%" height="200%"><feGaussianBlur stdDeviation="14"/></filter>')
	for (x, y, r_, op) in ((520, 210, 60, 0.7), (580, 140, 80, 0.6), (640, 70, 100, 0.5), (700, 0, 120, 0.4), (470, 120, 50, 0.4)):
		sc.fore('<circle cx="%d" cy="%d" r="%d" fill="#2a2c36" opacity="%s" filter="url(#puff)"/>' % (x, y, r_, _f(min(1, op * 1.4))))
	for i in range(50):
		sc.fore('<circle cx="%s" cy="%s" r="%s" fill="#14141a" opacity="0.85"/>' % (_f(sc.rng.uniform(440, 820)), _f(sc.rng.uniform(0, 260)), _f(sc.rng.uniform(1.5, 4.5))))
	sc.fore('<text x="720" y="210" font-family="WenQuanYi Zen Hei" font-size="44" fill="#e6ecf8" opacity="0.9" transform="rotate(12 720 210)">咳！</text><text x="300" y="120" font-family="WenQuanYi Zen Hei" font-size="30" fill="#e6ecf8" opacity="0.75" transform="rotate(-10 300 120)">咳咳……</text>')
	# 烟囱口是热的：边上的雪化了，往下淌水，冒着一点热气
	for x in (250, 420, 600, 760):
		drops(sc, x + sc.rng.uniform(-30, 30), 552, 600, 2, "#cfe0ff")
	for x in (230, 470, 730):
		sc.fore('<path d="M%d 70 q-14 -20 0 -40 q14 -20 0 -40" stroke="#ffd6a0" stroke-opacity="0.35" stroke-width="5" fill="none" filter="url(#soft)"/>' % x)
	party(sc, 70, 720, 0.5, ("rabbit",), 0)
	party(sc, 900, 730, 0.5, ("hag",), 0)
	return sc


# ===================================================================== 策划案 20 第 3 批：铁皮小火车、泡泡
@scene
def ev_toy_train(sc=None):
	sc = Scene("nursery", 209, light=(470, 380), light_r=420, light_col="#ffd8a0")
	sc.add_far(bed(560, FLOOR + 10, 1.1))
	# 床底一道暗缝，小火车顶着一团灰开出来
	sc.add(tin_train(400, FLOOR + 130, 1.25, True))
	for i in range(9):
		x, y = sc.rng.uniform(500, 640), sc.rng.uniform(FLOOR + 40, FLOOR + 120)
		sc.fore('<circle cx="%s" cy="%s" r="%s" fill="#b8b0a8" opacity="0.35"/>' % (_f(x), _f(y), _f(sc.rng.uniform(6, 16))))
	sc.glow(268, FLOOR + 50, 16, "#fff6dc", 0.9)      # 车头灯
	sc.glow(360, FLOOR - 70, 90, "#ffd8a0", 0.3)
	sc.add(blocks(760, FLOOR + 120, 0.6, 5, sc.rng))
	party(sc, 120, FLOOR + 200, 0.46, ("rabbit", "moth"), 120)
	return sc


@scene
def ev_track_set(sc=None):
	sc = Scene("any", 210, light=(480, 340), light_r=440, light_col="#ffe2b0")
	# 地上拼了一半的一圈轨道（椭圆，缺一截）
	for i in range(26):
		if 19 <= i <= 21:
			continue
		a = 2 * math.pi * i / 26
		x, y = 480 + math.cos(a) * 270, FLOOR + 90 + math.sin(a) * 70
		sc.add(g(rr(-16, -5, 32, 10, 2), x, y, 1.0, rot=math.degrees(a) + 90))
	sc.add(ell(480, FLOOR + 90, 270, 70).replace("<ellipse", '<ellipse fill="none" stroke="#0b0a10" stroke-width="5"'))
	sc.add(g(rr(-16, -5, 32, 10, 2), 690, FLOOR + 210, 1.2, rot=30))      # 那最后一截
	sc.add(rr(780, FLOOR + 10, 140, 70, 6))                                  # 盒子
	sc.glow(480, FLOOR + 80, 160, "#ffe2b0", 0.25)
	party(sc, 400, FLOOR + 175, 0.44, ("train", "ghost"), 150)
	return sc


@scene
def ev_bubble_bottle(sc=None):
	sc = Scene("bathroom", 211, light=(520, 300), light_r=420, light_col="#e0f0ff")
	sc.add_far(bathtub(330, FLOOR + 40, 1.1))
	sc.add(bottle(600, FLOOR - 20, 0.7))
	sc.add(bubble_doll(560, FLOOR - 120, 1.2))
	sc.glow(560, FLOOR - 250, 150, "#f0d8ff", 0.35)
	sc.glow(520, FLOOR - 280, 16, "#ffffff", 0.9)
	for i in range(10):
		x, y = sc.rng.uniform(150, 850), sc.rng.uniform(80, FLOOR - 40)
		sc.fore('<circle cx="%s" cy="%s" r="%s" fill="none" stroke="#e8f4ff" stroke-width="2" opacity="0.45"/>' % (_f(x), _f(y), _f(sc.rng.uniform(5, 16))))
	party(sc, 140, FLOOR + 200, 0.46, ("ghost", "hag"), 120)
	return sc


@scene
def ev_foam_flood(sc=None):
	sc = Scene("bathroom", 212, light=(480, 320), light_r=460, light_col="#eaf4ff")
	sc.add_far(door(480, FLOOR + 10, 1.0, open_=0.15, light="#eaf4ff"))
	# 门缝下挤出来的泡沫堆，越堆越高
	for i in range(60):
		x = sc.rng.gauss(470, 120)
		y = FLOOR + 40 - abs(sc.rng.gauss(0, 50)) + sc.rng.uniform(0, 120)
		r = sc.rng.uniform(10, 34)
		sc.fore('<circle cx="%s" cy="%s" r="%s" fill="#eef6ff" opacity="0.55"/>' % (_f(x), _f(y), _f(r)))
		sc.fore('<circle cx="%s" cy="%s" r="%s" fill="#ffffff" opacity="0.7"/>' % (_f(x - r * 0.35), _f(y - r * 0.35), _f(r * 0.2)))
	sc.glow(480, FLOOR + 60, 200, "#eaf4ff", 0.3)
	party(sc, 120, FLOOR + 200, 0.44, ("bubble", "rabbit"), 130)
	return sc


# ===================================================================== 新怪物第四批（策划案 20 §4.7–4.8）
@scene
def ev_pillow_tooth(sc=None):
	sc = Scene("bathroom", 213, light=(520, 300), light_r=420, light_col="#f6efd8")
	sc.add_far(sink_mirror(330, FLOOR + 10, 1.0))
	sc.add(toothbrush_cup(560, FLOOR + 20, 0.7, 3))
	sc.add(tooth_fairy(560, FLOOR - 140, 1.0))
	sc.glow(560, FLOOR - 270, 140, "#fff2c0", 0.4)
	sc.glow(612, FLOOR - 375, 14, "#ffffff", 0.9)
	party(sc, 150, FLOOR + 200, 0.46, ("moth", "ghost"), 120)
	return sc


@scene
def ev_loose_floor(sc=None):
	sc = Scene("any", 214, light=(470, 330), light_r=440, light_col="#e8d2b0")
	sc.add_far(bed(760, FLOOR + 30, 0.9))
	# 一片翘起来的地板，缝里黑漆漆的，透出一点光
	sc.glow(470, FLOOR + 40, 90, "#ffcf8a", 0.35)
	for i in range(6):
		x = 300 + i * 66
		tilt = (-16, 0, 22, -10, 0, 14)[i]
		lift = (8, 0, 22, 14, 0, 6)[i]
		sc.add(g(rr(-30, -8, 60, 16, 2), x, FLOOR + 40 - lift, 1.0, rot=tilt))
	sc.add(path("M380 %s l40 -14 l50 18 l60 -8 l16 22 l-84 12 l-66 -10z" % _f(FLOOR + 50)))
	party(sc, 150, FLOOR + 210, 0.44, ("tooth", "rabbit"), 140)
	return sc


@scene
def ev_sewing_basket(sc=None):
	sc = Scene("attic", 215, light=(500, 320), light_r=420, light_col="#ffd9b0")
	sc.add_far(dress_form(260, FLOOR + 30, 1.0))
	sc.add(path("M470 %s h180 l-16 70 h-148z" % _f(FLOOR + 10)))         # 针线筐
	for (bx, by, r) in ((690, FLOOR + 60, 22), (420, FLOOR + 80, 16), (760, FLOOR + 95, 14)):
		sc.add(circ(bx, by, r))
	sc.add(rag_doll(560, FLOOR - 10, 0.9))
	sc.glow(560, FLOOR - 130, 140, "#ffd9b0", 0.3)
	party(sc, 140, FLOOR + 200, 0.46, ("candle", "hag"), 120)
	return sc


@scene
def ev_toybox_bottom(sc=None):
	sc = Scene("any", 216, light=(480, 320), light_r=440, light_col="#ffe2c0")
	sc.add(trunk(480, FLOOR + 60, 1.2, open_=True))
	for i in range(14):
		x, y = sc.rng.gauss(480, 90), FLOOR - sc.rng.uniform(0, 40)
		sc.fore('<circle cx="%s" cy="%s" r="%s" fill="#f2ece0" opacity="0.5"/>' % (_f(x), _f(y), _f(sc.rng.uniform(6, 14))))
	sc.fore(path("M420 %s q40 -60 80 -10 q30 40 70 -20" % _f(FLOOR - 20), 'fill="none" stroke="#d84a5c" stroke-width="3" opacity="0.8"'))
	sc.glow(480, FLOOR - 30, 150, "#ffe2c0", 0.3)
	party(sc, 140, FLOOR + 200, 0.44, ("doll", "seed"), 130)
	return sc


# ===================================================================== 门外的路
# 孩子家大门外的夜路：蓝黑的夜、灰的雾、湿的黑沥青。唯一的暖色是钠灯的橙（路灯、远处人家的窗）；
# 车灯和售货机是冷白；红绿灯的红是事件本身要的，只在 ev_crosswalk 里出现。
PAL["street"] = {"top": "#03050b", "bot": "#1a2238", "floor": "#07090f", "glow": "#ff9f45", "sil": "#030409", "mid": "#121827", "accent": "#ff9f45", "paper": "none"}
ST_LAMP = "#ff9f45"     # 钠灯的橙
ST_LAMP_HI = "#ffd29a"  # 灯泡芯
ST_FOG = "#8d96a8"      # 雾
ST_ASPH = "#0a0d15"     # 沥青
ST_WALK = "#171c29"     # 人行道
ST_COLD = "#d6e4ff"     # 车灯、售货机的冷白


def st_fog_filter(sc, sd=22):
	"""登记一个大半径模糊（雾团用），返回 url(#id)"""
	fid = "stfog%d" % sd
	if not any('id="%s"' % fid in d for d in sc.defs):
		sc.defs.append('<filter id="%s" x="-60%%" y="-60%%" width="220%%" height="220%%"><feGaussianBlur stdDeviation="%d"/></filter>' % (fid, sd))
	return "url(#%s)" % fid


def st_ground(sc, hy, c0="#1d2333", c1=ST_WALK):
	"""地平线以下的一整片地（人行道），远处被雾冲淡"""
	sc.wall('<rect x="0" y="%s" width="%d" height="%s" fill="%s"/>' % (_f(hy), W, _f(H - hy + 10), grad(sc, [(0, c0, 1), (1, c1, 1)], user=(0, hy, 0, H))))


def st_road(sc, vx, vy, xl, xr, yb=H + 20, dashes=14, far="#1b2131", near=ST_ASPH, curb=True):
	"""一条往远处收拢的马路：沥青梯形（远处发灰），两边路沿，中间一条虚线。返回 x(y, side) 求路沿位置"""
	sc.wall('<polygon points="%s,%s %s,%s %s,%s %s,%s" fill="%s"/>' % (_f(vx - 3), _f(vy), _f(vx + 3), _f(vy), _f(xr), _f(yb), _f(xl), _f(yb), grad(sc, [(0, far, 1), (1, near, 1)], user=(0, vy, 0, yb))))
	if curb:
		sc.wall('<g stroke="#39415a" stroke-width="5" stroke-opacity="0.8"><line x1="%s" y1="%s" x2="%s" y2="%s"/><line x1="%s" y1="%s" x2="%s" y2="%s"/></g>' % (_f(vx - 3), _f(vy), _f(xl), _f(yb), _f(vx + 3), _f(vy), _f(xr), _f(yb)))
	cb = (xl + xr) / 2
	out = []
	for k in range(dashes):
		t0, t1 = (k / dashes) ** 2.1, ((k + 0.45) / dashes) ** 2.1
		pts = []
		for t, sgn in ((t0, -1), (t1, -1), (t1, 1), (t0, 1)):
			y = vy + (yb - vy) * t
			x = vx + (cb - vx) * t
			pts.append("%s,%s" % (_f(x + sgn * (0.5 + 9 * t)), _f(y)))
		pts = pts[:2] + pts[2:]
		out.append('<polygon points="%s"/>' % " ".join(pts))
	if dashes:
		sc.wall('<g fill="#9a9a92" opacity="0.5">%s</g>' % "".join(out))

	def edge(y, side=-1):
		t = (y - vy) / (yb - vy)
		return vx + ((xl if side < 0 else xr) - vx) * t
	return edge


def st_skyline(sc, y, h=110, x0=-20, x1=980, fill="#070a12", lit=0.18, wmin=50, wmax=130):
	"""远处的楼和平房：平顶、坡顶混着，零星几扇亮着的窗（钠灯色，偶尔一扇电视的冷蓝）"""
	rng = sc.rng
	body, wins = [], []
	x = x0
	while x < x1:
		w = rng.uniform(wmin, wmax)
		hh = h * rng.uniform(0.35, 1.0)
		if rng.random() < 0.35:
			body.append('<path d="M%s %s v%s l%s %s l%s %s v%s z"/>' % (_f(x), _f(y), _f(-hh), _f(w / 2), _f(-w * 0.32), _f(w / 2), _f(w * 0.32), _f(hh)))
		else:
			body.append(rr(x, y - hh, w, hh + 2, 0))
			if rng.random() < 0.3:
				body.append(rr(x + w * 0.2, y - hh - 14, 6, 14, 0) + rr(x + w * 0.2 - 8, y - hh - 16, 22, 3, 0))
		for cx in range(int(x + 8), int(x + w - 12), 18):
			for cy in range(int(y - hh + 12), int(y - 14), 22):
				if rng.random() < lit:
					c = "#7d93c4" if rng.random() < 0.15 else ST_LAMP
					wins.append('<rect x="%d" y="%d" width="8" height="10" fill="%s" opacity="%s"/>' % (cx, cy, c, _f(rng.uniform(0.3, 0.75))))
		x += w + rng.uniform(-4, 8)
	sc.wall('<g fill="%s">%s</g>%s' % (fill, "".join(body), "".join(wins)))


def st_lamp(x, y, h=360, s=1.0, flip=False):
	"""一根路灯（原点 = 杆子底部）：底座、往上收的杆、弯出去的灯臂、扁扁的灯罩"""
	b = rr(-14, -22, 28, 22, 3) + path("M-7 -22 L-4 %s L4 %s L7 -22z" % (_f(-h), _f(-h)))
	b += path("M-4 %s q0 -40 46 -42 h44 v10 h-44 q-38 2 -38 32z" % _f(-h + 2))
	b += path("M66 %s q34 -16 70 0 q-35 8 -70 0z" % _f(-h - 30))
	return g(b, x, y, s, flip)


def st_lamp_head(x, y, h=360, s=1.0, flip=False):
	"""路灯灯泡的位置（画光用）"""
	return (x + (-101 if flip else 101) * s, y + (-h - 27) * s)


def st_lamp_light(sc, hx, hy, gy, s=1.0, spread=0.5, op=0.4, glow=1.0, pool=True):
	"""钠灯：灯泡、光晕、往下的一锥光、地上一圈光"""
	wb = (gy - hy) * spread
	sc.beam([(hx - 22 * s, hy), (hx + 22 * s, hy), (hx + wb, gy), (hx - wb, gy)], op, ST_LAMP)
	if pool:
		pid = "stpool%d" % len(sc.defs)
		sc.defs.append('<radialGradient id="%s"><stop offset="0" stop-color="%s" stop-opacity="%s"/><stop offset="0.6" stop-color="%s" stop-opacity="%s"/><stop offset="1" stop-color="%s" stop-opacity="0"/></radialGradient>' % (pid, ST_LAMP, _f(0.55 * glow), ST_LAMP, _f(0.18 * glow), ST_LAMP))
		sc.wall('<ellipse cx="%s" cy="%s" rx="%s" ry="%s" fill="url(#%s)"/>' % (_f(hx), _f(gy), _f(wb * 1.3), _f(wb * 0.3), pid))
	sc.glow(hx, hy, 130 * s * glow, ST_LAMP, 0.75)
	sc.glow(hx, hy, 40 * s * glow, ST_LAMP_HI, 0.9)
	sc.fore('<ellipse cx="%s" cy="%s" rx="%s" ry="%s" fill="%s"/>' % (_f(hx), _f(hy - 1 * s), _f(26 * s), _f(4.5 * s), ST_LAMP_HI))


def st_blob(sc, x, y, r, op=0.8):
	"""雾里只剩一团黄的路灯"""
	sc.glow(x, y, r, ST_LAMP, op)
	sc.glow(x, y, r * 0.35, ST_LAMP_HI, min(1, op + 0.1))


def st_fog(sc, y0, y1, n=10, op=(0.10, 0.25), rx=(220, 420), ry=(18, 40), x0=-100, x1=1060, col=ST_FOG, layer="fore", sd=22):
	"""横着的一条条雾（大模糊的椭圆）"""
	f = st_fog_filter(sc, sd)
	out = []
	for i in range(n):
		out.append('<ellipse cx="%s" cy="%s" rx="%s" ry="%s" opacity="%s"/>' % (_f(sc.rng.uniform(x0, x1)), _f(sc.rng.uniform(y0, y1)), _f(sc.rng.uniform(*rx)), _f(sc.rng.uniform(*ry)), _f(sc.rng.uniform(*op))))
	svg = '<g fill="%s" filter="%s">%s</g>' % (col, f, "".join(out))
	if layer == "fore":
		sc.fore(svg)
	else:
		sc.wall(svg)


def st_reflect(sc, x, y0, L, w, op=0.7, c=ST_LAMP, n=16):
	"""湿路面上一盏灯的倒影：竖着拉长、一截一截断开的光（水面的波纹）"""
	f = st_fog_filter(sc, 5)
	sc.wall('<rect x="%s" y="%s" width="%s" height="%s" fill="%s" opacity="%s" filter="%s"/>' % (_f(x - w * 0.35), _f(y0), _f(w * 0.7), _f(L), grad(sc, [(0, c, 1), (1, c, 0)], user=(0, y0, 0, y0 + L)), _f(op * 0.5), f))
	out = []
	for i in range(n):
		t = i / n
		yy = y0 + L * t
		ww = w * (1 - 0.55 * t) * sc.rng.uniform(0.5, 1.15)
		out.append('<rect x="%s" y="%s" width="%s" height="%s" rx="2" opacity="%s"/>' % (_f(x - ww / 2 + sc.rng.uniform(-3, 3)), _f(yy), _f(ww), _f(2 + 3 * t), _f(op * (1 - t) ** 1.3)))
	sc.wall('<g fill="%s">%s</g>' % (c, "".join(out)))
	sc.wall('<ellipse cx="%s" cy="%s" rx="%s" ry="%s" fill="%s" opacity="%s" filter="%s"/>' % (_f(x), _f(y0 + 4), _f(w * 0.45), _f(w * 0.12), ST_LAMP_HI, _f(op * 0.8), f))


def st_puddle(sc, cx, cy, rx, ry, refl=(), sky=0.25):
	"""一汪水坑：黑亮的水面、一圈湿的边，refl = [(x, y, w, L)] 水里倒映的灯（画面坐标）"""
	cid = "stpd%d" % len(sc.defs)
	d = "M%s %s q%s %s %s %s q%s %s %s %s q%s %s %s %s q%s %s %s %s z" % (
		_f(cx - rx), _f(cy), _f(rx * 0.1), _f(-ry * 1.1), _f(rx * 0.9), _f(-ry), _f(rx * 0.7), _f(-ry * 0.1), _f(rx * 1.1), _f(ry * 0.05),
		_f(rx * 0.2), _f(ry * 0.9), _f(-rx * 0.8), _f(ry * 0.95), _f(-rx * 0.8), _f(ry * 0.1), _f(-rx * 1.2), _f(0))
	sc.defs.append('<clipPath id="%s"><path d="%s"/></clipPath>' % (cid, d))
	sc.wall('<path d="%s" fill="%s"/>' % (d, grad(sc, [(0, "#151b2b", 1), (1, "#020306", 1)], user=(0, cy - ry, 0, cy + ry))))
	inner = []
	for (x, y, w, L) in refl:
		inner.append('<ellipse cx="%s" cy="%s" rx="%s" ry="%s" fill="%s" opacity="0.4" filter="%s"/>' % (_f(x), _f(y + L * 0.3), _f(w * 2.2), _f(L * 0.6), ST_LAMP, st_fog_filter(sc, 8)))
		inner.append('<ellipse cx="%s" cy="%s" rx="%s" ry="%s" fill="%s" opacity="0.95"/>' % (_f(x), _f(y), _f(w), _f(w * 0.3), ST_LAMP_HI))
		for i in range(1, 9):
			t = i / 9
			ww = w * (1.3 - 0.7 * t) * sc.rng.uniform(0.6, 1.1)
			inner.append('<rect x="%s" y="%s" width="%s" height="%s" rx="1.5" fill="%s" opacity="%s"/>' % (_f(x - ww / 2), _f(y + L * t), _f(ww), _f(1.5 + 2.5 * t), ST_LAMP, _f(0.85 * (1 - t))))
	sc.wall('<g clip-path="url(#%s)">%s<path d="M%s %s h%s" stroke="#c6d2ea" stroke-width="2" opacity="%s"/></g>' % (cid, "".join(inner), _f(cx - rx * 0.6), _f(cy - ry * 0.55), _f(rx * 0.7), _f(sky)))
	sc.wall('<path d="%s" fill="none" stroke="#4a5470" stroke-width="1.5" stroke-opacity="0.35"/>' % d)


def st_bus_stop(x, y, s=1.0):
	"""公交站棚（原点 = 地上中点）：顶棚、两根立柱、后面一块挡板的框、一条长椅"""
	b = path("M-170 -262 h340 l14 18 h-368z") + rr(-166, -248, 12, 248, 2) + rr(154, -248, 12, 248, 2)
	b += rr(-156, -232, 310, 8, 1) + rr(-156, -40, 310, 6, 1) + rr(-6, -232, 8, 196, 1)
	b += rr(-130, -96, 230, 12, 3) + rr(-120, -86, 8, 86, 2) + rr(82, -86, 8, 86, 2)
	return g(b, x, y, s)


def st_bus_sign(x, y, s=1.0):
	"""站牌：一根杆子顶着一块圆牌，下面挂着一块时刻表"""
	b = rr(-6, -330, 12, 330, 2) + circ(0, -332, 38) + rr(-40, -270, 80, 96, 4)
	return g(b, x, y, s)


def st_dog(x, y, s=1.0, flip=False):
	"""一只蹲着的野狗（侧面，朝右）：尖耳朵、长嘴、前腿撑着地、尾巴盘在地上。眼睛另画：st_dog_eye"""
	b = ell(-18, -22, 26, 22) + path("M-38 -8 Q-42 -52 -10 -78 L12 -98 Q32 -72 26 -30 L24 0 H-38z")
	b += rr(8, -62, 9, 62, 3) + rr(18, -60, 8, 60, 3) + ell(-8, -3, 18, 5)
	b += ell(20, -104, 17, 14) + path("M28 -114 L62 -104 Q64 -96 56 -93 L28 -92z")
	b += path("M6 -110 L4 -136 L22 -116z M16 -114 L22 -138 L30 -114z")
	b += path("M-40 -6 q-28 2 -32 -20 q10 14 32 10z")
	b += path("M-36 -46 l-8 6 l8 -1 l-6 8 l9 -4 M-30 -64 l-8 4 l8 1")
	return g(b, x, y, s, flip)


def st_dog_eye(sc, x, y, s=1.0, flip=False, c="#7dff6a"):
	"""st_dog 那只朝外的眼睛（侧面只看得见一只）"""
	ex, ey = x + (-30 if flip else 30) * s, y - 108 * s
	sc.glow(ex, ey, 26 * s, c, 0.75)
	sc.fore('<ellipse cx="%s" cy="%s" rx="%s" ry="%s" fill="%s"/>' % (_f(ex), _f(ey), _f(4.6 * s), _f(3.2 * s), c))


def st_dog_stand(x, y, s=1.0, flip=False):
	"""一只站着的瘦狗（侧面，朝右）。眼睛另画：(x + 70s, y - 86s)"""
	b = path("M-60 -70 Q-30 -84 30 -76 Q52 -74 58 -82 L74 -98 l8 4 l2 -18 l8 16 q16 6 20 14 l-6 8 q-14 0 -24 4 l-14 18 Q48 -40 30 -40 Q-20 -36 -54 -44z")
	for (lx, ang) in ((-50, 8), (-36, -6), (24, 6), (38, -4)):
		b += '<g transform="translate(%d -48) rotate(%d)">%s</g>' % (lx, ang, rr(-4, 0, 8, 50, 3))
	b += path("M-58 -66 q-26 4 -36 30 q18 -16 36 -20z")
	return g(b, x, y, s, flip)


def st_traffic_light(x, y, h=300, s=1.0):
	"""红绿灯（原点 = 杆子底部）：一根杆、顶上一只竖着的灯箱、三只带帽檐的灯。灯心另画"""
	b = rr(-7, -h, 14, h, 2) + rr(-20, -16, 40, 16, 3)
	b += rr(-30, -h - 170, 60, 176, 10)
	for k in range(3):
		cy = -h - 142 + k * 54
		b += path("M-26 %s q26 -22 52 0 l-4 6 q-22 -14 -44 0z" % _f(cy - 18))
	return g(b, x, y, s)


def st_light_spot(sc, x, y, r, c, op=1.0):
	"""一盏信号灯的灯心 + 光"""
	sc.fore('<circle cx="%s" cy="%s" r="%s" fill="%s"/><circle cx="%s" cy="%s" r="%s" fill="#fff" opacity="0.45"/>' % (_f(x), _f(y), _f(r), c, _f(x - r * 0.25), _f(y - r * 0.25), _f(r * 0.4)))
	sc.glow(x, y, r * 7, c, 0.85 * op)


def st_home(x, y, s=1.0):
	"""孩子的家（远处）：坡屋顶的小楼、一根烟囱、门口的矮院墙和铁门"""
	b = path("M-110 0 V-150 L0 -230 L110 -150 V0z") + rr(46, -230, 22, 60, 1)
	b += rr(-220, -46, 104, 46, 1) + rr(116, -46, 104, 46, 1)
	b += path("M-116 -46 h-10 v-20 h10z M116 -46 h10 v-20 h-10z")
	return g(b, x, y, s)


def st_shadow_cast(sc, fx, fy, lx, ly, L, w0, w1, op=0.8):
	"""被身后的灯拉长的影子：从脚下 (fx,fy) 往远离光源 (lx,ly) 的方向铺开"""
	dx, dy = fx - lx, fy - ly
	n = math.hypot(dx, dy)
	dx, dy = dx / n, dy / n
	px, py = -dy, dx
	pts = [(fx + px * w0 / 2, fy + py * w0 / 2), (fx + dx * L + px * w1 / 2, fy + dy * L + py * w1 / 2), (fx + dx * L - px * w1 / 2, fy + dy * L - py * w1 / 2), (fx - px * w0 / 2, fy - py * w0 / 2)]
	sc.fore('<polygon points="%s" fill="#010205" opacity="%s" filter="url(#soft)"/>' % (" ".join("%s,%s" % (_f(a), _f(b)) for a, b in pts), _f(op)))


@scene
def ev_last_bus(sc=None):
	sc = Scene("street", 111, light=(250, 240), light_r=420, floor=False)
	hy = 410
	st_skyline(sc, hy, 120)
	st_fog(sc, hy - 60, hy + 20, 8, (0.12, 0.25), layer="wall")
	st_ground(sc, hy)
	st_road(sc, 700, hy, 380, 1500)
	# 远处的车灯：雾里两点冷白，前面拖出一点光
	for hx in (690, 712):
		sc.glow(hx, hy + 6, 70, ST_COLD, 0.85)
		sc.glow(hx, hy + 6, 16, "#ffffff", 1.0)
	sc.beam([(682, hy + 8), (720, hy + 8), (900, H), (560, H)], 0.16, ST_COLD)
	st_reflect(sc, 701, hy + 14, 120, 22, 0.35, ST_COLD, 10)
	# 路边远一点的两盏灯
	for (lx, ly, ls) in ((900, hy + 40, 0.45), (1020, hy + 90, 0.7)):
		sc.add(st_lamp(lx, ly, 360, ls, True))
		hx, hh = st_lamp_head(lx, ly, 360, ls, True)
		st_lamp_light(sc, hx, hh, ly, ls, 0.45, 0.25, 0.7)
	# 站棚 + 头顶这盏路灯
	sc.add(st_lamp(70, 690, 440, 1.0))
	hx, hh = st_lamp_head(70, 690, 440, 1.0)
	st_lamp_light(sc, hx, hh, 690, 1.0, 0.55, 0.42)
	sc.add(st_bus_stop(270, 640, 0.95))
	sc.wall('<rect x="125" y="410" width="290" height="190" fill="#3a4660" opacity="0.25"/>')
	# 挡板上的广告灯箱（冷的，空白的）
	sc.fore('<rect x="282" y="438" width="114" height="150" fill="%s" opacity="0.18"/>' % ST_COLD)
	sc.shadow(270, 642, 190)
	# 站牌 + 时刻表
	sc.add(st_bus_sign(470, 660, 0.95))
	sc.fore('<circle cx="470" cy="345" r="30" fill="#d8cdb8"/><text x="470" y="355" text-anchor="middle" font-family="WenQuanYi Zen Hei" font-size="28" fill="#0a0c14">站</text>')
	sc.fore('<rect x="436" y="406" width="68" height="80" rx="3" fill="#cdbfa6"/>' + "".join('<rect x="444" y="%d" width="%d" height="4" fill="#3a3a40" opacity="0.6"/>' % (414 + k * 9, 52 - (k % 3) * 10) for k in range(5)))
	sc.fore('<text x="470" y="476" text-anchor="middle" font-family="WenQuanYi Zen Hei" font-size="12" fill="#7a1e10">末班 23:40</text>')
	sc.glow(470, 400, 90, ST_LAMP, 0.35)
	# 坐在长椅上等车的孩子和怪物
	sc.add(kid(200, 640, 0.95))
	sc.shadow(200, 642, 40)
	party(sc, 290, 640, 0.42, ("rabbit", "ghost"), 75)
	party(sc, 600, 690, 0.5, ("hag",), 0)
	st_fog(sc, hy - 30, hy + 60, 6, (0.08, 0.18))
	return sc


@scene
def ev_headlights(sc=None):
	sc = Scene("street", 112, light=(480, 370), light_r=300, light_col="#dfe8ff", floor=False)
	hy = 372
	st_skyline(sc, hy, 90, lit=0.08)
	st_ground(sc, hy)
	st_road(sc, 480, hy, -260, 1220)
	# 路两边的灯都暗着（只剩杆子）
	for (lx, ly, ls, fl) in ((150, 560, 0.9, False), (800, 560, 0.9, True), (330, 440, 0.45, False), (640, 440, 0.45, True)):
		sc.add(st_lamp(lx, ly, 360, ls, fl))
	# 两束车灯：从路的那头扫过来，越近越宽，把雾照成两道白
	L1, L2 = (452, hy + 8), (508, hy + 8)
	sc.beam([(L1[0] - 4, L1[1]), (L1[0] + 4, L1[1]), (380, 760), (-260, 760)], 0.55, ST_COLD)
	sc.beam([(L2[0] - 4, L2[1]), (L2[0] + 4, L2[1]), (1220, 760), (580, 760)], 0.55, ST_COLD)
	sc.beam([(L1[0], L1[1]), (L2[0], L2[1]), (900, 760), (60, 760)], 0.3, ST_COLD)
	for (x, y) in (L1, L2):
		sc.glow(x, y, 200, ST_COLD, 0.8)
		sc.glow(x, y, 60, "#ffffff", 1.0)
	sc.fore('<g fill="#ffffff"><ellipse cx="%d" cy="%d" rx="12" ry="7"/><ellipse cx="%d" cy="%d" rx="12" ry="7"/></g>' % (L1 + L2))
	# 车灯照亮的雾
	st_fog(sc, hy - 80, hy + 40, 12, (0.12, 0.3), col="#c8d4ea")
	# 路上的人和影子：影子朝镜头这边拉得老长
	figs = [(300, 560, "kid"), (420, 575, "rabbit"), (560, 565, "moth"), (680, 580, "ghost")]
	for (fx, fy, w) in figs:
		st_shadow_cast(sc, fx, fy, 480, hy, 420, 26, 120)
	sc.add(kid(300, 560, 0.85))
	party(sc, 420, 575, 0.36, ("rabbit",), 0)
	party(sc, 560, 565, 0.36, ("moth",), 0)
	party(sc, 680, 580, 0.36, ("ghost",), 0)
	# 多出来的几个影子：脚下没有人
	for (fx, fy) in ((210, 610), (500, 640), (790, 620)):
		st_shadow_cast(sc, fx, fy, 480, hy, 360, 28, 120, 0.85)
	# 晃眼：车灯一圈刺白
	sc.glow(480, hy + 8, 300, "#e6eeff", 0.25)
	return sc


@scene
def ev_stray_dogs(sc=None):
	sc = Scene("street", 113, light=(470, 220), light_r=420, floor=False)
	hy = 440
	st_skyline(sc, hy, 140, lit=0.1)
	st_fog(sc, hy - 70, hy + 10, 8, (0.1, 0.22), layer="wall")
	st_ground(sc, hy, "#1a1f2d", "#0f131c")
	st_road(sc, 150, hy, -900, 120, dashes=10)
	# 正中一盏路灯，光圈里蹲着几只狗
	sc.add(st_lamp(370, 600, 430, 1.0))
	hx, hh = st_lamp_head(370, 600, 430, 1.0)
	st_lamp_light(sc, hx, hh, 610, 1.0, 0.62, 0.5)
	for (dx, dy, ds, fl) in ((370, 612, 0.85, False), (480, 624, 0.95, False), (585, 606, 0.8, False), (672, 590, 0.68, False)):
		sc.add(st_dog(dx, dy, ds, fl))
		sc.shadow(dx - 8 * ds, dy + 2, 50 * ds)
		st_dog_eye(sc, dx, dy, ds, fl)
	sc.add(st_dog_stand(250, 610, 0.85))
	sc.shadow(270, 612, 70)
	eyes_glow(sc, 250 + 92 * 0.85, 610 - 94 * 0.85, 4, 3.6, "#7dff6a")
	# 光圈外面的黑里，还有几双眼睛
	for (ex, ey) in ((760, 520), (840, 560), (110, 500), (880, 470)):
		eyes_glow(sc, ex, ey, 14, 3.2, "#6ef060")
	# 近处：孩子和怪物站在光圈边上
	sc.add(kid(790, 700, 1.05, True))
	sc.shadow(790, 702, 44)
	party(sc, 890, 712, 0.4, ("rabbit",), 0)
	party(sc, 60, 710, 0.45, ("hag",), 0)
	st_fog(sc, 560, 720, 6, (0.05, 0.12))
	return sc


@scene
def ev_street_vending(sc=None):
	sc = Scene("street", 114, light=(620, 420), light_r=360, light_col="#cfe0ff", floor=False)
	hy = 470
	st_skyline(sc, hy, 120, lit=0.06)
	st_ground(sc, hy, "#151a27", "#090c13")
	# 后面一堵墙，售货机靠着墙
	sc.wall('<rect x="300" y="250" width="680" height="%d" fill="#0c101a"/>' % (hy - 250 + 30))
	sc.wall('<g stroke="#000" stroke-opacity="0.35" stroke-width="2">%s</g>' % "".join('<line x1="300" y1="%d" x2="980" y2="%d"/>' % (y, y) for y in range(270, hy + 30, 26)))
	# 远处一盏灯，很暗
	sc.add(st_lamp(120, 520, 360, 0.6))
	hx, hh = st_lamp_head(120, 520, 360, 0.6)
	st_lamp_light(sc, hx, hh, 520, 0.6, 0.45, 0.22, 0.6)
	# 售货机：侧面是剪影，正面发冷白的光
	X0, Y0, X1, Y1 = 540, 190, 780, 620
	sc.add(path("M%d %d h-30 l-10 6 v%d h40z" % (X0, Y0 + 6, Y1 - Y0)) + rr(X0 - 6, Y0 - 8, X1 - X0 + 12, 14, 4))
	face = grad(sc, [(0, "#eef4ff", 1), (1, "#9fb2d4", 1)], user=(0, Y0, 0, Y1))
	sc.fore('<rect x="%d" y="%d" width="%d" height="%d" fill="%s"/>' % (X0, Y0, X1 - X0, Y1 - Y0, face))
	sc.fore('<rect x="%d" y="%d" width="%d" height="34" fill="#25324f"/><text x="%d" y="%d" text-anchor="middle" font-family="WenQuanYi Zen Hei" font-size="20" fill="%s">冰 镇 饮 料</text>' % (X0 + 10, Y0 + 10, X1 - X0 - 20, (X0 + X1) // 2, Y0 + 34, ST_COLD))
	# 陈列窗：四排瓶子，几瓶的颜色从来没见过
	sc.fore('<rect x="%d" y="%d" width="%d" height="250" fill="#141a2a"/>' % (X0 + 14, Y0 + 54, X1 - X0 - 28))
	odd = ["#3ad6c8", "#b46bff", "#9cff4a", "#62a8ff", "#e8f4ff", "#56e0ff", "#c4a0ff", "#2affb0"]
	bots = []
	for r_ in range(4):
		by = Y0 + 112 + r_ * 62
		for c_ in range(6):
			bx = X0 + 34 + c_ * 34
			cc = odd[(r_ * 7 + c_ * 3) % len(odd)]
			if (r_, c_) in ((0, 4), (2, 1), (3, 3)):
				cc = "url(#stodd)"
			bots.append('<path d="M%d %d v-30 q0 -8 6 -10 v-8 h6 v8 q6 2 6 10 v30z" fill="%s"/>' % (bx - 9, by, cc))
			bots.append('<rect x="%d" y="%d" width="22" height="12" rx="2" fill="#1a2238"/>' % (bx - 11, by + 6))
		bots.append('<rect x="%d" y="%d" width="%d" height="3" fill="#8a9ab8"/>' % (X0 + 14, by + 22, X1 - X0 - 28))
	sc.defs.append('<linearGradient id="stodd" x1="0" y1="0" x2="1" y2="1"><stop offset="0" stop-color="#ff7ae6"/><stop offset="0.5" stop-color="#7affd8"/><stop offset="1" stop-color="#7a8cff"/></linearGradient>')
	sc.fore("".join(bots))
	sc.fore('<rect x="%d" y="%d" width="%d" height="250" fill="#ffffff" opacity="0.08"/><path d="M%d %d l60 -60 M%d %d l90 -90" stroke="#fff" stroke-width="6" opacity="0.12"/>' % (X0 + 14, Y0 + 54, X1 - X0 - 28, X0 + 30, Y0 + 180, X0 + 40, Y0 + 280))
	# 投币口、按钮、取货口
	sc.fore('<rect x="%d" y="%d" width="34" height="56" rx="3" fill="#2a3450"/><rect x="%d" y="%d" width="4" height="22" fill="#0a0c14"/>' % (X1 - 56, Y0 + 318, X1 - 41, Y0 + 328))
	sc.fore('<rect x="%d" y="%d" width="160" height="56" rx="4" fill="#0a0d16"/>' % (X0 + 20, Y1 - 76))
	sc.fore('<rect x="%d" y="%d" width="%d" height="%d" fill="none" stroke="#0a0c14" stroke-width="8"/>' % (X0, Y0, X1 - X0, Y1 - Y0))
	sc.glow((X0 + X1) / 2, (Y0 + Y1) / 2 - 40, 360, "#bcd2ff", 0.6)
	# 光洒到地上
	sc.beam([(X0, Y1), (X1, Y1), (X1 + 160, H), (X0 - 260, H)], 0.4, "#bcd2ff")
	# 绕着光飞的小虫
	sc.fore('<g fill="#e8f0ff">%s</g>' % "".join('<circle cx="%s" cy="%s" r="%s" opacity="%s"/>' % (_f(sc.rng.uniform(X0 - 60, X1 + 60)), _f(sc.rng.uniform(Y0 - 80, Y0 + 160)), _f(sc.rng.uniform(1, 2.6)), _f(sc.rng.uniform(0.4, 0.9))) for i in range(24)))
	sc.fore('<text x="800" y="200" font-family="WenQuanYi Zen Hei" font-size="34" fill="#cfe0ff" opacity="0.8" transform="rotate(8 800 200)">嗡——</text>')
	# 孩子和怪物凑过去看
	sc.add(kid(420, 680, 1.05))
	sc.shadow(420, 682, 44)
	party(sc, 140, 690, 0.46, ("ghost", "moth"), 130)
	party(sc, 870, 700, 0.44, ("rabbit",), 0)
	return sc


@scene
def ev_rain_road(sc=None):
	sc = Scene("street", 115, light=(640, 260), light_r=380, floor=False)
	hy = 360
	vx = 380
	st_skyline(sc, hy, 110, lit=0.15)
	st_fog(sc, hy - 50, hy + 20, 8, (0.12, 0.25), layer="wall")
	st_ground(sc, hy, "#1a2030", "#0b0e16")
	edge = st_road(sc, vx, hy, 120, 1120, dashes=12, far="#1d2434", near="#06080e")
	# 左边一堵墙，墙根是人行道
	sc.wall('<polygon points="-20,40 %d,%d %d,%d -20,760" fill="#0b0f19"/>' % (vx - 6, hy - 90, vx - 6, hy + 2))
	sc.wall('<g stroke="#000" stroke-opacity="0.4" stroke-width="2">%s</g>' % "".join('<line x1="-20" y1="%d" x2="%d" y2="%s"/>' % (40 + k * 72, vx - 6, _f(hy - 90 + k * 9.2)) for k in range(11)))
	# 右边一排路灯往远处排过去，每一盏在湿路面上拉出一道倒影
	lamps = [(640, 1.0), (500, 0.56), (430, 0.34), (395, 0.2), (377, 0.12)]
	for (ly, ls) in lamps:
		lx = edge(ly, 1) + 14 * ls
		sc.add(st_lamp(lx, ly, 380, ls, True))
		hx, hh = st_lamp_head(lx, ly, 380, ls, True)
		st_lamp_light(sc, hx, hh, ly, ls, 0.4, 0.2, 0.8, pool=False)
		if ly < H:
			st_reflect(sc, hx, ly - 4 * ls, (ly - hh) * 0.9, 60 * ls, 0.7)
	# 近处的几个水坑，每个里面都有一盏灯
	st_puddle(sc, 470, 660, 170, 34, [(500, 634, 18, 56)])
	st_puddle(sc, 330, 550, 80, 15, [(342, 540, 9, 22)])
	st_puddle(sc, 640, 560, 70, 13, [(650, 550, 8, 18)])
	st_puddle(sc, 520, 470, 46, 8, [(526, 464, 5, 10)])
	# 水坑上一圈圈的涟漪
	for (cx, cy, r_) in ((430, 668, 28), (350, 552, 12)):
		sc.fore('<g fill="none" stroke="#ffc890" stroke-opacity="0.35" stroke-width="1.5"><ellipse cx="%d" cy="%d" rx="%d" ry="%s"/><ellipse cx="%d" cy="%d" rx="%d" ry="%s"/></g>' % (cx, cy, r_, _f(r_ * 0.22), cx, cy, r_ * 2, _f(r_ * 0.44)))
	# 孩子贴着墙根走，怪物跟在后面
	sc.add(kid(170, 640, 1.0))
	sc.shadow(170, 642, 40)
	st_reflect(sc, 170, 646, 70, 30, 0.12, "#8a9ab8", 8)
	party(sc, 60, 690, 0.42, ("hag",), 0)
	party(sc, 250, 590, 0.32, ("rabbit", "ghost"), 56)
	# 灯罩边上还在往下滴水
	rain(sc, 0, 960, 0, 700, 50, "#ffd0a0", 0.18)
	return sc


@scene
def ev_street_fog(sc=None):
	sc = Scene("street", 116, light=(480, 330), light_r=440, light_col="#c9a37a", floor=False)
	hy = 360
	st_skyline(sc, hy, 100, fill="#141a28", lit=0.04)
	st_ground(sc, hy, "#2a3040", "#0d1018")
	st_road(sc, 480, hy, -140, 1100, dashes=12, far="#2a3142")
	# 两排路灯：近的还看得见杆子，远的只剩一团黄
	for (lx, ly, ls, fl) in ((90, 640, 0.95, False), (870, 640, 0.95, True), (270, 480, 0.5, False), (690, 480, 0.5, True)):
		sc.add_far(st_lamp(lx, ly, 380, ls, fl))
		hx, hh = st_lamp_head(lx, ly, 380, ls, fl)
		st_blob(sc, hx, hh, 160 * ls, 0.75)
	for (bx, by, r_) in ((365, 365, 45), (595, 365, 45), (420, 345, 26), (540, 345, 26), (455, 336, 14), (505, 336, 14)):
		st_blob(sc, bx, by, r_ * 2.2, 0.7)
	# 雾：先盖住远处，再从下水道口往上冒
	st_fog(sc, hy - 70, hy + 50, 10, (0.15, 0.3), col="#7e8798")
	# 下水道盖：铁栅格，缝里往外冒白气
	mx, my = 470, 660
	sc.wall('<ellipse cx="%d" cy="%d" rx="130" ry="36" fill="#05070c"/><ellipse cx="%d" cy="%d" rx="118" ry="30" fill="#1a1e28"/>' % (mx, my, mx, my))
	sc.wall('<g stroke="#05070c" stroke-width="5">%s</g>' % "".join('<line x1="%d" y1="%d" x2="%d" y2="%d"/>' % (mx + k * 22, my - 28 + abs(k) * 1.2, mx + k * 22, my + 28 - abs(k) * 1.2) for k in range(-4, 5)))
	sc.wall('<ellipse cx="%d" cy="%d" rx="118" ry="30" fill="none" stroke="#3a4152" stroke-width="3"/>' % (mx, my))
	# 孩子和怪物站在雾里，雾已经漫过了膝盖
	sc.add(kid(240, 640, 1.05))
	sc.shadow(240, 642, 40)
	party(sc, 590, 640, 0.46, ("moth", "ghost", "rabbit"), 135)
	f = st_fog_filter(sc, 26)
	fp = st_fog_filter(sc, 12)
	sc.glow(mx, my - 10, 160, "#dfe6f2", 0.5)
	for k in range(14):
		t = k / 13
		r_ = 50 + 70 * t
		cy = my - 14 - 330 * t
		cx = mx + math.sin(t * 5) * 70 * t
		sc.fore('<ellipse cx="%s" cy="%s" rx="%s" ry="%s" fill="#d4dae6" opacity="%s" filter="%s"/>' % (_f(cx), _f(cy), _f(r_), _f(r_ * 0.45), _f(0.42 * (1 - t) ** 1.4 + 0.04), fp))
	for k in range(5):
		sc.fore('<path d="M%d %d q-18 -40 6 -80 q22 -40 -4 -90" stroke="#eef2fa" stroke-width="%d" stroke-opacity="0.25" fill="none" stroke-linecap="round" filter="%s"/>' % (mx - 80 + k * 40, my - 10, 10 + k % 2 * 6, fp))
	# 地上的雾：一层一层往上漫
	st_fog(sc, 590, 760, 12, (0.2, 0.38), rx=(260, 460), ry=(30, 60), col="#a4acbc", sd=28)
	sc.fore('<rect x="0" y="560" width="960" height="160" fill="%s" filter="%s"/>' % (grad(sc, [(0, "#a4acbc", 0), (0.5, "#a4acbc", 0.25), (1, "#b8c0ce", 0.45)], user=(0, 560, 0, 720)), f))
	# 井盖从雾里透出来一圈
	sc.fore('<ellipse cx="%d" cy="%d" rx="118" ry="30" fill="none" stroke="#1a1e28" stroke-width="4" opacity="0.4"/>' % (mx, my))
	return sc


@scene
def ev_crosswalk(sc=None):
	sc = Scene("street", 117, light=(760, 160), light_r=380, light_col="#ff5a3a", floor=False)
	# 站在路沿上看过去：一条横着的马路，斑马线像一排钢琴键，对面路口的红灯一直亮着
	st_skyline(sc, 330, 150, lit=0.14)
	sc.wall('<rect x="0" y="330" width="960" height="60" fill="#151a26"/>')
	sc.wall('<rect x="0" y="384" width="960" height="8" fill="#39415a"/>')
	sc.wall('<polygon points="0,392 960,392 960,610 0,610" fill="%s"/>' % grad(sc, [(0, "#121725", 1), (1, "#07090f", 1)], user=(0, 392, 0, 610)))
	# 斑马线：往对面收拢的白条
	vx, vy = 480, -600
	keys = []
	for k in range(-6, 7):
		xn0, xn1 = 480 + k * 78 - 28, 480 + k * 78 + 28
		pts = []
		for (xn, y) in ((xn0, 610), (xn1, 610)):
			pts.append((xn, y))
		t = (404 - 610) / (vy - 610)
		pts += [(xn1 + (vx - xn1) * t, 404), (xn0 + (vx - xn0) * t, 404)]
		keys.append('<polygon points="%s"/>' % " ".join("%s,%s" % (_f(a), _f(b)) for a, b in pts))
	sc.wall('<g fill="%s">%s</g>' % (grad(sc, [(0, "#8d93a2", 1), (1, "#d4d6dc", 1)], user=(0, 404, 0, 610)), "".join(keys)))
	sc.wall('<g fill="#000" opacity="0.22">%s</g>' % "".join('<rect x="%s" y="%s" width="%s" height="3"/>' % (_f(sc.rng.uniform(0, 940)), _f(sc.rng.uniform(410, 600)), _f(sc.rng.uniform(10, 40))) for i in range(40)))
	# 红光映在湿的白条上
	sc.wall('<ellipse cx="740" cy="470" rx="380" ry="70" fill="#ff3a2a" opacity="0.16" filter="%s"/>' % st_fog_filter(sc, 30))
	# 近处的路沿和人行道
	sc.wall('<rect x="0" y="610" width="960" height="14" fill="#3a4258"/><rect x="0" y="624" width="960" height="110" fill="%s"/>' % grad(sc, [(0, "#1a2030", 1), (1, "#0a0d14", 1)], user=(0, 624, 0, 720)))
	# 对面路口的红绿灯（红灯）和人行灯（红色小人）
	sc.add(st_traffic_light(760, 390, 150, 1.0))
	st_light_spot(sc, 760, 390 - 150 - 142, 19, "#ff3324")
	for k in (1, 2):
		sc.fore('<circle cx="760" cy="%d" r="17" fill="#1a1416"/>' % (390 - 150 - 142 + k * 54))
	sc.add(rr(220, 230, 12, 160, 2) + rr(196, 200, 60, 66, 6))
	sc.fore('<g fill="#ff3324">%s</g>' % (circ(226, 216, 6) + path("M218 224 h16 l2 24 h-4 l-1 14 h-10 l-1 -14 h-4z")))
	sc.glow(226, 233, 90, "#ff3324", 0.6)
	sc.fore('<text x="300" y="180" font-family="WenQuanYi Zen Hei" font-size="26" fill="#ff8a7a" opacity="0.65" transform="rotate(-6 300 180)">……还是红的</text>')
	# 一盏钠灯照在路口
	sc.add(st_lamp(40, 640, 480, 0.95))
	hx, hh = st_lamp_head(40, 640, 480, 0.95)
	st_lamp_light(sc, hx, hh, 640, 0.95, 0.45, 0.3, 0.8)
	# 孩子和怪物站在路沿上等
	sc.add(kid(400, 700, 1.0))
	sc.shadow(400, 702, 42)
	party(sc, 590, 700, 0.42, ("moth", "hag"), 175)
	party(sc, 210, 712, 0.44, ("rabbit",), 0)
	st_fog(sc, 300, 400, 6, (0.06, 0.14))
	return sc


@scene
def ev_home_window(sc=None):
	sc = Scene("street", 118, light=(500, 300), light_r=300, floor=False)
	stars(sc, 40, 260)
	hy = 360
	st_skyline(sc, hy, 90, lit=0.05, fill="#090c16")
	st_fog(sc, hy - 40, hy + 30, 8, (0.1, 0.22), layer="wall")
	st_ground(sc, hy, "#1a2030", "#0b0e16")
	st_road(sc, 500, hy + 6, -200, 1180, dashes=13)
	# 路的那头就是家：一栋小楼，只有一扇窗亮着，窗帘后面有个人影
	sc.add_far(st_home(500, hy + 8, 0.4))
	wx, wy, ww, wh = 479, hy - 46, 24, 28
	sc.fore('<rect x="%d" y="%d" width="%d" height="%d" fill="%s"/>' % (wx, wy, ww, wh, grad(sc, [(0, "#ffd9a0", 1), (1, ST_LAMP, 1)], user=(0, wy, 0, wy + wh))))
	sc.fore('<path d="M%d %d q8 20 2 %d h-8z M%d %d q-8 20 -2 %d h8z" fill="#d07a2a" opacity="0.9"/>' % (wx, wy, wh, wx + ww, wy, wh, ))
	sc.fore(g(circ(0, -30, 6) + path("M-8 -24 q8 -4 16 0 l3 24 h-22z"), wx + ww / 2 + 1, wy + wh, 0.7, extra='fill="#5a2e10" opacity="0.8"'))
	sc.fore('<g stroke="#0a0c14" stroke-width="3" fill="none"><rect x="%d" y="%d" width="%d" height="%d"/><line x1="%d" y1="%d" x2="%d" y2="%d"/></g>' % (wx, wy, ww, wh, wx, wy + wh // 2, wx + ww, wy + wh // 2))
	sc.glow(wx + ww / 2, wy + wh / 2, 110, ST_LAMP, 0.85)
	sc.glow(wx + ww / 2, wy + wh / 2, 34, ST_LAMP_HI, 0.9)
	# 门口的铁门开着一道缝
	sc.fore('<g stroke="#000" stroke-width="2" opacity="0.8">%s</g>' % "".join('<line x1="%s" y1="%d" x2="%s" y2="%d"/>' % (_f(x), hy - 10, _f(x), hy + 8) for x in range(450, 462, 4)))
	# 一路走过来的几盏灯
	for (lx, ly, ls, fl) in ((60, 700, 1.0, False), (900, 700, 1.0, True), (300, 470, 0.42, False), (700, 470, 0.42, True), (410, 398, 0.2, False), (590, 398, 0.2, True)):
		sc.add(st_lamp(lx, ly, 400, ls, fl))
		hx, hh = st_lamp_head(lx, ly, 400, ls, fl)
		st_lamp_light(sc, hx, hh, ly, ls, 0.45, 0.25 if ls > 0.5 else 0.3, 0.8)
	# 孩子背对着我们回头看家，一只手举起来挥
	sc.add(kid(420, 690, 1.15, True, reach=0.7))
	sc.shadow(420, 692, 46)
	party(sc, 560, 700, 0.45, ("ghost", "rabbit", "moth"), 105)
	st_fog(sc, hy - 20, hy + 70, 6, (0.06, 0.14))
	return sc


# ===================================================================== 客厅（电 / 风）
# 深夜的客厅：深蓝的屋子，唯一的大光源是没关的电视——蓝白的雪花光，一闪一闪；
# 暖色只留给小东西（台灯、硬币、插线板过载的橘光）。
PAL["living"] = {"top": "#050a18", "bot": "#1b2a4a", "floor": "#0a0f1e", "glow": "#cfe2ff", "sil": "#03050c", "mid": "#16213a", "accent": "#9cc4ff", "paper": "stripe"}
TV_BLUE = "#bcd6ff"


def static_screen(sc, x, y, w, h, seed=11, r=10, tint="#6f8fc4", layer="fore", glow=True):
	"""一块雪花屏：x, y = 左上角。底色 + 噪点 + 几道扫描线 + 一圈蓝白的光"""
	fid = "st%d" % len(sc.defs)
	sc.defs.append('<filter id="%s" x="0" y="0" width="100%%" height="100%%"><feTurbulence type="fractalNoise" baseFrequency="0.95" numOctaves="1" seed="%d"/><feColorMatrix type="matrix" values="0 0 0 0 0.85  0 0 0 0 0.92  0 0 0 0 1  0 0 0 2.4 -0.95"/></filter>' % (fid, seed))
	out = '<rect x="%s" y="%s" width="%s" height="%s" rx="%s" fill="%s"/>' % (_f(x), _f(y), _f(w), _f(h), _f(r), tint)
	out += '<rect x="%s" y="%s" width="%s" height="%s" rx="%s" filter="url(#%s)"/>' % (_f(x), _f(y), _f(w), _f(h), _f(r), fid)
	lines = "".join('<rect x="%s" y="%s" width="%s" height="%s" fill="#eef4ff" opacity="%s"/>' % (_f(x + 4), _f(y + h * t), _f(w - 8), _f(h * 0.03), _f(op)) for t, op in ((0.22, 0.35), (0.58, 0.5), (0.63, 0.25)))
	out += lines
	(sc.fore if layer == "fore" else sc.wall)(out)
	if glow:
		sc.glow(x + w / 2, y + h / 2, max(w, h) * 1.6, TV_BLUE, 0.75)


def crt_tv(w=200, h=160, legs=True, ears=True):
	"""一台老电视（剪影，原点 = 底部中心）：方盒子、右边一列旋钮、兔耳天线、四条细腿。屏幕另外画"""
	b = rr(-w / 2, -h, w, h, 14)
	if legs:
		b = g(b, 0, -40) + path("M%s -40 l-14 40 h8 l14 -40z M%s -40 l14 40 h-8 l-14 -40z" % (_f(-w / 2 + 20), _f(w / 2 - 20)))
		top = -h - 40
	else:
		top = -h
	if ears:
		b += path("M-6 %s l-60 -110 l-5 3 l58 109z M6 %s l70 -96 l5 3 l-68 95z" % (_f(top), _f(top)))
		b += ell(0, top, 22, 10) + circ(-68, top - 112, 6) + circ(78, top - 98, 6)
	return b


def screen_box(w=200, h=160, legs=True):
	"""crt_tv 的屏幕位置（相对底部中心）：返回 (x, y, w, h)"""
	base = -40 if legs else 0
	return (-w / 2 + 14, base - h + 14, w * 0.72, h - 28)


def sofa_sil(x, y, s=1.0, flip=False, w=420):
	"""一张旧沙发（背面朝墙），坐垫有点塌"""
	b = path("M%s 0 v-150 q0 -30 30 -30 h%s q30 0 30 30 v150 z" % (_f(-w / 2), _f(w - 60)))
	b += rr(-w / 2 - 34, -120, 70, 120, 26) + rr(w / 2 - 36, -120, 70, 120, 26)
	b += path("M%s -70 q%s -16 %s 0 v20 h-%s z" % (_f(-w / 2 + 30), _f((w - 60) / 4), _f((w - 60) / 2), _f((w - 60) / 2)))
	b += rr(-w / 2 - 20, -6, 14, 18, 3) + rr(w / 2 + 6, -6, 14, 18, 3)
	return g(b, x, y, s, flip)


def child_sitting(x, y, s=1.0, flip=False):
	"""孩子盘腿坐在地上（背对镜头），抱着膝盖，头发乱乱的"""
	b = circ(0, -128, 30) + path("M-30 -136 q-4 -30 30 -34 q34 4 30 34 q-8 -14 -14 -10 q-8 -14 -16 -6 q-10 -12 -16 0 q-8 -6 -14 16z")
	b += path("M-28 -100 q28 -14 56 0 l12 70 q-40 14 -80 0z")
	b += ell(0, -16, 62, 18)
	b += path("M-26 -96 l-20 50 l10 4 l18 -46z M26 -96 l20 50 l-10 4 l-18 -46z")
	return g(b, x, y, s, flip)


def remote_ctl(x, y, s=1.0, rot=0.0):
	b = rr(-14, -70, 28, 140, 10)
	return g(b, x, y, s, rot=rot)


def phone_rotary(x, y, s=1.0, lift=0.0):
	"""老式转盘电话（原点 = 底部中心）；lift 把听筒抬起来（响铃时跳）"""
	b = path("M-70 0 q-6 -50 20 -70 h100 q26 20 20 70z")
	hs = path("M-86 -78 q0 -26 22 -26 h128 q22 0 22 26 q-14 4 -26 -4 h-100 q-12 8 -26 4z")
	b += g(hs, 0, -lift, rot=-6 * lift / 20.0)
	return g(b, x, y, s)


def side_table(x, y, s=1.0, h=150):
	b = ell(0, -h, 90, 14) + rr(-8, -h, 16, h, 3) + path("M-6 -10 l-50 10 h12 l44 -6z M6 -10 l50 10 h-12 l-44 -6z")
	return g(b, x, y, s)


def plug_sil(x, y, s=1.0, rot=0.0, pins=2):
	"""一只插头（原点 = 插脚的根部，插头身子朝下）"""
	b = rr(-18, 0, 36, 44, 6) + rr(-8, 42, 16, 16, 3)
	pin = "".join(rr(px - 3, -22, 6, 24, 1) for px in ((-9, 9) if pins == 2 else (-11, 0, 11)))
	return g(b + pin, x, y, s, rot=rot)


def cord(d, w=6, c=None):
	return '<path d="%s" fill="none" stroke="%s" stroke-width="%s" stroke-linecap="round"/>' % (d, c or "#03050c", _f(w))


def coin(x, y, r=12, c="#e8c25a"):
	return '<ellipse cx="%s" cy="%s" rx="%s" ry="%s" fill="%s"/><ellipse cx="%s" cy="%s" rx="%s" ry="%s" fill="none" stroke="#7a5a1a" stroke-width="2"/>' % (_f(x), _f(y), _f(r), _f(r * 0.55), c, _f(x), _f(y), _f(r * 0.72), _f(r * 0.38))


@scene
def ev_static_tv(sc=None):
	sc = Scene("living", 201, light=(560, 330), light_r=540, light_col=TV_BLUE)
	sc.wall(frame(110, 150, 90, 110, "#1f2c48") + frame(240, 120, 70, 80, "#243250"))
	# 电视放在靠墙的矮柜上，雪花屏；孩子盘腿坐在它正前面，头和肩膀压在发亮的屏幕上
	sc.add(rr(390, FLOOR - 60, 340, 100, 6))
	sc.add(g(crt_tv(300, 230, legs=False), 560, FLOOR - 60))
	x, y, w, h = screen_box(300, 230, legs=False)
	static_screen(sc, 560 + x, FLOOR - 60 + y, w, h, seed=21, r=16)
	sc.fore('<g fill="#03050c">%s</g>' % (circ(560 + 120, FLOOR - 250, 12) + circ(560 + 120, FLOOR - 205, 12)))
	sc.beam([(450, FLOOR - 100), (660, FLOOR - 100), (960, H), (180, H)], 0.3, TV_BLUE)
	sc.shadow(520, H - 10, 130, 26, 0.75)
	sc.fore('<g fill="#03050c">%s</g>' % child_sitting(520, H - 18, 1.75))
	sc.add(cord("M730 %d q60 30 40 90 q-30 60 60 80 q50 10 140 -10" % (FLOOR - 10), 7))
	party(sc, 70, FLOOR + 175, 0.42, ("moth", "rabbit"), 120)
	return sc


# ===================================================================== 地下室（策划案 25）
def puddles(sc, n, x0, x1, y0, y1, col="#3a6a8c"):
	for i in range(n):
		px = sc.rng.uniform(x0, x1); py = sc.rng.uniform(y0, y1)
		sc.add('<ellipse cx="%s" cy="%s" rx="%s" ry="%s" fill="%s" opacity="0.55"/>' % (_f(px), _f(py), _f(sc.rng.uniform(40, 110)), _f(sc.rng.uniform(8, 16)), col))


@scene
def ev_basement_flood(sc=None):
	sc = Scene("basement", 81, light=(520, 470), light_r=380, light_col="#bfe2ff")
	sc.add_far(stairs(860, FLOOR + 20, 1.1, 8))
	sc.add('<rect x="0" y="%d" width="960" height="180" fill="#1c3b52" opacity="0.75"/>' % (FLOOR + 10))
	for k in range(6):
		sc.fore('<path d="M%d %d q40 -10 80 0 t80 0" stroke="#bfe2ff" stroke-opacity="0.25" stroke-width="4" fill="none"/>' % (60 + k * 150, FLOOR + 60 + (k % 3) * 30))
	sc.add(lamp(520, FLOOR + 70, 0.5)); sc.glow(520, FLOOR + 20, 130, "#ffe0a0", 0.8)
	sc.add(g(path("M-40 0q0 -20 30 -20h40q20 0 20 20z"), 330, FLOOR + 100, 1.0))
	party(sc, 120, FLOOR + 170, 0.45, ("ghost", "moth"), 120)
	return sc


@scene
def ev_lost_remote(sc=None):
	sc = Scene("living", 202, light=(470, 470), light_r=420, light_col="#c8d8ff")
	sc.wall(window(690, 70, 170, 220, moon=True, sky="#16223e"))
	sc.wall(curtain(690, 70, 170, 300) + curtain(690, 70, 170, 300, right=True))
	# 沙发（几种深浅的蓝灰纸）：中间那只坐垫被扔到了地上，露出底下黑黑的缝
	seams = 'fill="none" stroke="#05070f" stroke-width="4" stroke-opacity="0.8"'
	sofa = '<path d="M150 520 v-150 q0 -30 30 -30 h580 q30 0 30 30 v150z" fill="#131a2e"/>'
	sofa += '<path d="M357 344 v170 M563 344 v170" %s/>' % seams
	sofa += '<rect x="110" y="430" width="110" height="200" rx="40" fill="#18213a"/><rect x="740" y="430" width="110" height="200" rx="40" fill="#18213a"/>'
	sofa += '<rect x="190" y="560" width="580" height="70" rx="8" fill="#0f1526"/>'
	sofa += '<rect x="215" y="490" width="150" height="80" rx="26" fill="#1d2744"/><rect x="595" y="490" width="150" height="80" rx="26" fill="#1d2744"/>'
	sofa += '<rect x="365" y="510" width="230" height="56" fill="#05070d"/>'
	sc.wall(sofa)
	# 孩子跪在沙发前，一只胳膊整个伸进缝里；缝深处遥控器的红外灯一亮
	sc.add(g(rr(-90, -40, 180, 60, 24), 770, H - 30, 1.0, rot=-10))
	sc.shadow(430, H - 14, 120, 20, 0.7)
	kneel = circ(0, -150, 30) + path("M-30 -158 q-4 -30 30 -34 q34 4 30 34 q-8 -14 -14 -10 q-8 -14 -16 -6 q-10 -12 -16 0 q-8 -6 -14 16z")
	kneel += path("M-30 -120 q30 -16 60 0 l14 80 q-44 14 -88 0z") + ell(0, -26, 60, 26)
	kneel += path("M24 -112 l70 -50 l8 10 l-70 52z")
	sc.add(g(kneel, 400, H - 14, 1.2))
	eyes_glow(sc, 520, 540, 0, 4, "#ff2a1e")
	sc.fore(coin(452, 552, 8) + coin(560, 548, 7))
	sc.glow(470, 540, 140, "#cfe2ff", 0.35)
	party(sc, 70, FLOOR + 175, 0.4, ("hag",), 0)
	party(sc, 880, FLOOR + 175, 0.4, ("ghost",), 0)
	return sc


def ev_boiler_room(sc=None):
	sc = Scene("basement", 82, light=(480, 420), light_r=420, light_col="#ff9a60")
	sc.add(boiler(480, FLOOR + 90, 1.1))
	sc.shadow(480, FLOOR + 90, 160)
	sc.glow(480, FLOOR - 20, 200, "#ff6a30", 0.75)
	for k in range(3):
		sc.fore('<path d="M%d 200 q-20 -30 0 -60 q20 -30 0 -60" stroke="#f4f0e8" stroke-opacity="%s" stroke-width="10" fill="none" filter="url(#blur6)"/>' % (600 + k * 26, _f(0.35 - k * 0.08)))
	party(sc, 110, FLOOR + 170, 0.48, ("moth", "rabbit"), 130)
	return sc


@scene
def ev_late_ads(sc=None):
	sc = Scene("living", 203, light=(480, 320), light_r=520, light_col="#ffd0f0")
	sc.add(rr(300, FLOOR - 10, 360, 100, 6))
	sc.add(g(crt_tv(300, 230, legs=False), 480, FLOOR - 10))
	x, y, w, h = screen_box(300, 230, legs=False)
	sx, sy = 480 + x, FLOOR - 10 + y
	# 购物频道：粉红的底、一口转个不停的锅、大大的价钱，下面一行滚动的电话号码
	fill = grad(sc, [(0, "#ff9ad5", 1), (1, "#ffcf7a", 1)], user=(0, sy, 0, sy + h))
	sc.fore('<rect x="%s" y="%s" width="%s" height="%s" rx="16" fill="%s"/>' % (_f(sx), _f(sy), _f(w), _f(h), fill))
	sc.fore(g(path("M-50 0 q0 40 50 40 q50 0 50 -40z") + rr(50, -6, 50, 10, 4) + rr(-60, -8, 120, 10, 4), sx + w * 0.32, sy + h * 0.45, 0.9, extra='fill="#3a1a3a"'))
	for k in range(5):
		sc.fore(spark(sx + w * 0.3 + (k - 2) * 17, sy + h * 0.18 + (k % 2) * 12, 0.55, "#ffffff"))
	sc.fore('<text x="%s" y="%s" font-family="WenQuanYi Zen Hei" font-size="40" font-weight="bold" fill="#c4102a">¥99</text>' % (_f(sx + w * 0.58), _f(sy + h * 0.5)))
	sc.fore('<text x="%s" y="%s" font-family="WenQuanYi Zen Hei" font-size="20" fill="#3a1a3a">限时抢购</text>' % (_f(sx + w * 0.6), _f(sy + h * 0.25)))
	sc.fore('<rect x="%s" y="%s" width="%s" height="26" fill="#2a0a2a"/><text x="%s" y="%s" font-family="WenQuanYi Zen Hei" font-size="18" fill="#ffe27a">热线 400-800-0000 现在订购</text>' % (_f(sx), _f(sy + h - 26), _f(w), _f(sx + 6), _f(sy + h - 7)))
	sc.glow(sx + w / 2, sy + h / 2, 330, "#ffb8e8", 0.6)
	# 沙发背后伸出两只耳朵，看得入了迷；茶几上一只听筒
	sc.add(sofa_sil(480, H + 40, 1.25))
	sc.add(rabbit(712, H - 70, 0.8, key=False))
	sc.add(phone_rotary(820, FLOOR + 40, 0.8))
	sc.add(side_table(820, FLOOR + 190, 0.9, 120))
	return sc


def ev_locked_door(sc=None):
	sc = Scene("basement", 83, light=(560, 160), light_r=300, light_col="#ffd88a")
	sc.add_far(stairs(700, FLOOR + 20, 1.2, 9))
	sc.add_far(door(560, 160, 0.7, 0.0))
	sc.beam([(500, 156), (620, 156), (760, FLOOR + 40), (380, FLOOR + 40)], 0.16, "#ffd88a")
	sc.fore('<rect x="506" y="150" width="108" height="6" fill="#ffd88a"/>')
	sc.glow(560, 154, 90, "#ffd88a", 0.8)
	party(sc, 140, FLOOR + 170, 0.46, ("ghost", "hag", "rabbit"), 110)
	return sc


@scene
def ev_fish_tank(sc=None):
	sc = Scene("living", 204, light=(470, 330), light_r=460, light_col="#9ff0e8")
	# 鱼缸：发光的青绿色水，水草，几条鱼的剪影，气泵一串气泡，一根电线垂到插座
	X0, Y0, TW, TH = 290, FLOOR - 250, 360, 210
	sc.add(rr(X0 - 30, Y0 + TH, TW + 60, 170, 6))
	water = grad(sc, [(0, "#6ad8d0", 1), (1, "#1a6a7a", 1)], user=(0, Y0, 0, Y0 + TH))
	sc.wall('<rect x="%s" y="%s" width="%s" height="%s" fill="%s" opacity="0.95"/>' % (_f(X0), _f(Y0 + 18), _f(TW), _f(TH - 18), water))
	weed = ""
	for k in range(7):
		bx = X0 + 30 + k * 50
		weed += path("M%s %s q-14 -50 6 -90 q14 -30 -2 -60 l6 0 q12 34 -2 62 q-18 40 -2 88z" % (_f(bx), _f(Y0 + TH)))
	sc.wall('<g fill="#0c3a3a" opacity="0.85">%s</g>' % weed)
	fish = ""
	for (fx, fy, s_, fl) in ((X0 + 110, Y0 + 80, 1.0, False), (X0 + 240, Y0 + 130, 0.8, True), (X0 + 180, Y0 + 170, 0.6, False)):
		fish += g(ell(0, 0, 24, 12) + path("M20 0 l20 -14 v28z"), fx, fy, s_, fl)
	sc.wall('<g fill="#05202a">%s</g>' % fish)
	bub = ""
	for k in range(14):
		bub += '<circle cx="%s" cy="%s" r="%s" fill="none" stroke="#e6ffff" stroke-width="2" opacity="0.8"/>' % (_f(X0 + TW - 50 + 8 * math.sin(k)), _f(Y0 + TH - 20 - k * 13), _f(3 + (k % 3) * 1.5))
	sc.fore(bub)
	sc.fore('<rect x="%s" y="%s" width="%s" height="%s" fill="none" stroke="#03050c" stroke-width="12"/>' % (_f(X0), _f(Y0), _f(TW), _f(TH)))
	sc.fore('<rect x="%s" y="%s" width="%s" height="20" fill="#03050c"/>' % (_f(X0 - 10), _f(Y0 - 14), _f(TW + 20)))
	sc.glow(X0 + TW / 2, Y0 + TH / 2, 300, "#7ff0e0", 0.7)
	# 气泵在缸边上嗡嗡响，电线垂下来插进墙上的插座
	sc.add(rr(X0 + TW + 10, Y0 + TH - 40, 50, 40, 8))
	sc.add(cord("M%d %d q20 60 -10 120 q-20 60 60 100 q40 20 140 0" % (X0 + TW + 40, Y0 + TH), 6))
	sc.wall('<rect x="860" y="%d" width="40" height="56" rx="6" fill="#2a3450"/>' % (FLOOR - 40))
	sc.add(plug_sil(880, FLOOR - 20, 0.8))
	party(sc, 80, FLOOR + 175, 0.42, ("bubble", "ghost"), 110)
	return sc


def ev_washing_machine(sc=None):
	sc = Scene("basement", 84, light=(480, 380), light_r=360, light_col="#bfe6ff")
	sc.add(washer(480, FLOOR + 90, 1.15))
	sc.shadow(480, FLOOR + 90, 170)
	sc.glow(480, FLOOR - 60, 180, "#7ac8ff", 0.7)
	sc.fore(g(path("M-20 0q-6 -40 10 -60h24q8 30 -4 60z"), 470, FLOOR - 70, 1.0, extra='fill="#d8c8b8"'))
	party(sc, 120, FLOOR + 170, 0.46, ("hag", "moth"), 130)
	return sc


@scene
def ev_sofa_coins(sc=None):
	sc = Scene("living", 205, light=(330, 540), light_r=420, light_col="#ffe2a0", floor=False)
	sc.wall('<rect y="690" width="960" height="30" fill="#0a0f1e"/>')
	# 掀开一只坐垫：底下的沙发底板上一片宝藏——硬币、弹珠、小汽车、发卡、蜡笔、一颗纽扣眼睛
	# 沙发用几种深浅不同的蓝灰纸剪出来（贴在墙那一层，让光打在上面），坐垫一块块分得清
	seams = 'fill="none" stroke="#05070f" stroke-width="4" stroke-opacity="0.8"'
	sofa = '<path d="M90 520 v-260 q0 -40 40 -40 h700 q40 0 40 40 v260z" fill="#131a2e"/>'          # 靠背
	sofa += '<path d="M300 236 v220 M560 236 v220" %s/>' % seams
	for bx in (190, 430, 680):
		sofa += '<circle cx="%d" cy="330" r="5" fill="#0a0e1a"/>' % bx
	sofa += '<rect x="150" y="590" width="660" height="140" rx="10" fill="#0f1526"/>'               # 底座
	sofa += '<rect x="180" y="520" width="310" height="80" fill="#2a3048"/>'                        # 露出来的底板（麻布）
	sofa += '<path d="M180 520 h310 v10 h-310z" fill="#000" opacity="0.55"/>'
	sofa += '<rect x="490" y="470" width="300" height="130" rx="34" fill="#1d2744"/>'               # 右边的坐垫还在
	sofa += '<path d="M520 500 q130 -14 250 0" %s/>' % seams
	sofa += '<g transform="translate(320 395) rotate(-22)"><rect x="-150" y="-55" width="300" height="110" rx="34" fill="#243052"/><rect x="-150" y="25" width="300" height="30" rx="14" fill="#141b30"/></g>'   # 掀起来的坐垫
	sofa += '<rect x="40" y="400" width="150" height="330" rx="50" fill="#18213a"/><rect x="770" y="400" width="150" height="330" rx="50" fill="#18213a"/>'   # 扶手
	sofa += '<path d="M60 440 q55 -30 110 0 M790 440 q55 -30 110 0" %s/>' % seams
	sc.wall(sofa)
	sc.beam([(800, 600), (800, 570), (180, 520), (190, 610)], 0.4, "#ffe2a0")
	items = ""
	for (cx, cy, r) in ((230, 560, 15), (262, 578, 13), (300, 548, 12), (420, 570, 16), (452, 548, 11), (360, 588, 10)):
		items += coin(cx, cy, r)
	items += '<circle cx="330" cy="560" r="12" fill="#5ac8ff"/><circle cx="326" cy="556" r="4" fill="#ffffff"/>'
	items += g(rr(-34, -14, 68, 22, 8) + circ(-20, 10, 9) + circ(20, 10, 9), 390, 548, 0.8, rot=-12, extra='fill="#c4302a"')
	items += '<path d="M200 590 l58 -14 l3 8 l-58 14z" fill="#ff8ac0"/>'
	items += '<rect x="440" y="584" width="46" height="10" rx="4" fill="#ffd040" transform="rotate(8 463 589)"/>'
	items += '<circle cx="270" cy="536" r="9" fill="#1a1216"/><circle cx="267" cy="534" r="2" fill="#c8b890"/><circle cx="273" cy="534" r="2" fill="#c8b890"/>'
	sc.fore(items)
	for (cx, cy) in ((230, 560), (300, 548), (420, 570)):
		sc.glow(cx, cy, 60, "#ffd36a", 0.55)
	# 发条兔举着一支手电筒从右边照过来
	sc.shadow(850, H - 10, 70, 14)
	sc.add(rabbit(850, H - 10, 0.8, flip=True, key=False))
	sc.add(g(rr(-44, -11, 64, 22, 6), 812, 598, 1.0, rot=-4))
	sc.glow(772, 596, 60, "#fff2c0", 0.9)
	return sc


def ev_pickle_jars(sc=None):
	sc = Scene("basement", 85, light=(480, 300), light_r=380, light_col="#d8e8a0")
	for yy in (220, 360):
		sc.add_far(shelf(480, yy, 620, 1.0, ()))
		for k in range(6):
			sc.add_far(jar(220 + k * 104, yy - 8, 0.7))
	sc.glow(532, 330, 80, "#c8ff7a", 0.6)
	eyes_glow(sc, 532, 300, 16, 4, "#c8ff7a")
	party(sc, 160, FLOOR + 170, 0.46, ("rabbit", "ghost"), 120)
	return sc


@scene
def ev_game_console(sc=None):
	sc = Scene("living", 206, light=(480, 300), light_r=500, light_col="#b8ffcf")
	sc.add(rr(320, FLOOR - 110, 320, 120, 6))
	sc.add(g(crt_tv(270, 200, legs=False), 480, FLOOR - 110))
	x, y, w, h = screen_box(270, 200, legs=False)
	sx, sy = 480 + x, FLOOR - 110 + y
	# 屏幕上是像素小游戏：蓝天、绿地、一个跳起来的小人和三块砖
	sc.fore('<rect x="%s" y="%s" width="%s" height="%s" rx="14" fill="#5a8cff"/>' % (_f(sx), _f(sy), _f(w), _f(h)))
	px = 12
	blocks = "".join('<rect x="%s" y="%s" width="%d" height="%d" fill="%s"/>' % (_f(sx + i * px), _f(sy + h - px * 2), px, px * 2, "#3ac84a" if i % 3 else "#2a9a3a") for i in range(int(w / px)))
	blocks += "".join('<rect x="%s" y="%s" width="%d" height="%d" fill="#c86a2a" stroke="#5a2a0a" stroke-width="2"/>' % (_f(sx + w * 0.5 + k * px * 1.6), _f(sy + h * 0.35), int(px * 1.6), int(px * 1.6)) for k in range(3))
	blocks += '<rect x="%s" y="%s" width="%d" height="%d" fill="#ff3a2a"/><rect x="%s" y="%s" width="%d" height="%d" fill="#ffd0a0"/>' % (_f(sx + w * 0.22), _f(sy + h * 0.45), px * 2, px * 2, _f(sx + w * 0.22 + 4), _f(sy + h * 0.45 - px), px * 2 - 8, px)
	sc.fore(blocks)
	sc.glow(sx + w / 2, sy + h / 2, 300, "#bcd6ff", 0.6)
	# 游戏机在地毯上，两只手柄的线缠成一大团
	sc.add(rr(400, FLOOR + 30, 160, 46, 8))
	sc.fore('<rect x="420" y="%d" width="14" height="6" fill="#ff3a2a"/>' % (FLOOR + 45))
	tangle = cord("M430 %d C380 %d 300 %d 330 %d C360 %d 420 %d 380 %d C340 %d 250 %d 200 %d" % (FLOOR + 40, FLOOR + 20, FLOOR + 110, FLOOR + 150, FLOOR + 190, FLOOR + 120, FLOOR + 100, FLOOR + 80, FLOOR + 160, FLOOR + 180), 6)
	tangle += cord("M530 %d C600 %d 640 %d 590 %d C540 %d 470 %d 520 %d C570 %d 680 %d 740 %d" % (FLOOR + 40, FLOOR + 10, FLOOR + 130, FLOOR + 150, FLOOR + 170, FLOOR + 110, FLOOR + 90, FLOOR + 70, FLOOR + 140, FLOOR + 170), 6)
	tangle += cord("M330 %d C420 %d 520 %d 600 %d" % (FLOOR + 130, FLOOR + 100, FLOOR + 190, FLOOR + 140), 5)
	sc.add(tangle)
	for (cx, rot_) in ((200, -20), (740, 25)):
		sc.add(g(path("M-46 0 q-10 -30 20 -34 h52 q30 4 20 34 q-14 12 -28 -2 h-36 q-14 14 -28 2z"), cx, FLOOR + 190, 1.0, rot=rot_))
	party(sc, 80, FLOOR + 170, 0.4, ("train",), 0)
	party(sc, 860, FLOOR + 170, 0.4, ("doll",), 0)
	return sc


def ev_heating_off(sc=None):
	sc = Scene("basement", 86, light=(480, 300), light_r=420, light_col="#cfe8ff")
	sc.add_far('<g fill="#0a1016">%s</g>' % "".join(rr(330 + k * 34, 260, 22, 170, 8) for k in range(9)))
	sc.add_far(rr(300, 250, 330, 12, 4) + rr(300, 430, 330, 12, 4))
	for k in range(26):
		px = sc.rng.uniform(0, 960); py = sc.rng.uniform(0, 160)
		sc.fore('<path d="M%s %s l6 14 l6 -14z" fill="#e8f4ff" opacity="0.6"/>' % (_f(px), _f(py)))
	snowfall(sc, 60)
	party(sc, 300, FLOOR + 170, 0.46, ("moth", "hag", "ghost", "rabbit"), 100)
	return sc


@scene
def ev_phone_ring(sc=None):
	sc = Scene("living", 207, light=(480, 330), light_r=420, light_col="#e4ecff")
	sc.wall(frame(160, 160, 110, 80, "#1f2c48") + frame(700, 140, 80, 110, "#243250"))
	sc.add(lamp(300, FLOOR - 160, 1.1, lit=False))
	sc.add(side_table(480, FLOOR + 120, 1.3, 150))
	sc.add(phone_rotary(480, FLOOR + 120 - 195, 1.2, lift=22))
	sc.fore(g(circ(0, -40, 26) + "".join('<circle cx="%s" cy="%s" r="5" fill="#2a3450"/>' % (_f(18 * math.cos(a)), _f(-40 + 18 * math.sin(a))) for a in [k * 0.6 for k in range(9)]), 480, FLOOR + 120 - 195, 1.2, extra='fill="#141c30"'))
	# 弹簧电话线垂下来卷了几圈
	coil = "M400 %d" % (FLOOR - 120)
	for k in range(9):
		coil += " q-16 8 0 16 q16 8 0 16"
	sc.add('<path d="%s" fill="none" stroke="#03050c" stroke-width="5"/>' % coil)
	# 铃声：两边一圈圈的震动弧线
	rings = ""
	for k, r in enumerate((90, 130, 170)):
		op = 0.75 - k * 0.2
		rings += '<path d="M%s %s a%s %s 0 0 1 0 %s" fill="none" stroke="#eef4ff" stroke-width="5" opacity="%s" stroke-linecap="round"/>' % (_f(480 + r), _f(FLOOR - 160 - r * 0.6), _f(r * 0.5), _f(r * 0.6), _f(r * 1.2), _f(op))
		rings += '<path d="M%s %s a%s %s 0 0 0 0 %s" fill="none" stroke="#eef4ff" stroke-width="5" opacity="%s" stroke-linecap="round"/>' % (_f(480 - r), _f(FLOOR - 160 - r * 0.6), _f(r * 0.5), _f(r * 0.6), _f(r * 1.2), _f(op))
	sc.fore(rings)
	sc.fore('<text x="600" y="%d" font-family="WenQuanYi Zen Hei" font-size="34" fill="#eef4ff" opacity="0.85">铃——</text>' % (FLOOR - 250))
	sc.glow(480, FLOOR - 160, 220, "#eef4ff", 0.5)
	party(sc, 700, FLOOR + 175, 0.42, ("ghost", "moth"), 120)
	return sc


@scene
def ev_power_strip(sc=None):
	sc = Scene("living", 208, light=(480, FLOOR + 40), light_r=420, light_col="#ffb46a")
	sc.wall('<rect x="440" y="%d" width="80" height="110" rx="8" fill="#2a3450"/>' % (FLOOR - 150))
	# 插线板趴在地板上，插头上叠插头、转换器上又插转换器，线向四面八方拖出去
	sc.add(rr(250, FLOOR + 80, 460, 70, 12))
	sc.fore('<rect x="660" y="%d" width="34" height="22" rx="4" fill="#ff3a1a"/>' % (FLOOR + 94))
	sc.glow(677, FLOOR + 105, 60, "#ff5a2a", 0.8)
	for k, (px, h_) in enumerate(((300, 1), (370, 2), (440, 1), (510, 3), (580, 2))):
		yb = FLOOR + 80
		for j in range(h_):
			sc.add(rr(px - 26, yb - 62, 52, 62, 6))
			yb -= 62
			if j < h_ - 1:
				sc.add(rr(px - 6, yb - 10, 12, 10, 2))
		dr = -1 if k < 2 else (1 if k > 2 else -1)
		reach = 120 + 60 * abs(k - 2)
		sc.add(cord("M%d %d q%d -40 %d 10 q%d 70 %d %d" % (px, yb, dr * 40, dr * 80, dr * 40, dr * reach, H - yb + 10 - 40 * (k % 2)), 7))
	for d in ("M250 %d q-120 20 -200 80 q-40 30 -80 40", "M710 %d q140 10 200 70 q40 40 80 60", "M300 %d q-40 80 -160 120", "M640 %d q60 90 200 110"):
		sc.add(cord(d % (FLOOR + 120), 8))
	# 噼啪：过载的橘光、焦痕、火花
	sc.wall('<ellipse cx="510" cy="%d" rx="70" ry="24" fill="#000" opacity="0.6"/>' % (FLOOR + 76))
	for (sx_, sy_, s_) in ((510, FLOOR - 120, 1.8), (470, FLOOR - 60, 1.1), (560, FLOOR - 30, 1.2), (380, FLOOR - 70, 0.9)):
		sc.fore(spark(sx_, sy_, s_, "#fff2a0"))
	sc.fore('<path d="M500 %d l-14 -20 l12 -2 l-16 -26" stroke="#e8f6ff" stroke-width="3" fill="none"/><path d="M528 %d l18 -12 l-4 12 l22 -10" stroke="#e8f6ff" stroke-width="3" fill="none"/>' % (FLOOR - 150, FLOOR - 120))
	sc.glow(510, FLOOR - 100, 160, "#fff2a0", 0.8)
	sc.glow(480, FLOOR + 110, 260, "#ff8a3a", 0.5)
	party(sc, 90, FLOOR + 175, 0.42, ("rabbit",), 0)
	party(sc, 850, FLOOR + 175, 0.42, ("hag",), 0)
	return sc


def ev_old_tricycle(sc=None):
	sc = Scene("basement", 87, light=(470, 360), light_r=380, light_col="#e8d8b0")
	sc.add(tricycle(470, FLOOR + 100, 1.2))
	sc.shadow(500, FLOOR + 100, 170)
	sc.fore('<circle cx="430" cy="%d" r="14" fill="#e8d070"/>' % (FLOOR - 140))
	sc.glow(430, FLOOR - 140, 60, "#ffe080", 0.8)
	party(sc, 760, FLOOR + 170, 0.46, ("rabbit",), 0)
	return sc


# ===================================================================== 开局站位（策划案 28）
@scene
def ev_footsteps(sc=None):
	sc = Scene("any", 241, light=(480, FLOOR + 40), light_r=380, light_col="#ffd88a")
	sc.wall(frame(170, 140, 100, 130, "#3a3040"))
	sc.add_far(door(480, FLOOR + 10, 1.15, open_=0.0))
	# 门缝下的光，被两只脚挡住
	sc.fore('<rect x="396" y="%s" width="168" height="8" fill="#ffd88a" opacity="0.95"/>' % _f(FLOOR + 2))
	for fx in (446, 506):
		sc.fore('<rect x="%s" y="%s" width="30" height="9" rx="3" fill="#07060a"/>' % (_f(fx), _f(FLOOR + 1)))
	sc.glow(480, FLOOR + 8, 150, "#ffcf7a", 0.6)
	for k in range(4):
		sc.fore('<path d="M%s %s q8 -6 16 0" stroke="#ffd88a" stroke-width="2" fill="none" opacity="%s"/>' % (_f(420 + k * 40), _f(FLOOR + 40 + k * 12), _f(0.5 - k * 0.1)))
	party(sc, 110, FLOOR + 190, 0.46, ("moth", "hag"), 120)
	party(sc, 690, FLOOR + 190, 0.46, ("ghost", "rabbit"), 120)
	return sc


@scene
def ev_wind_clock(sc=None):
	sc = Scene("nursery", 242, light=(500, 300), light_r=420, light_col="#ffe9b8")
	sc.wall(window(110, 80, 180, 220, moon=True))
	sc.add(bed(640, FLOOR + 140, 0.85, True))
	sc.add(table(380, FLOOR + 110, 0.55, cloth=False))
	# 闹钟：两个铃、腿、发条在转
	cx, cy = 380, FLOOR - 50
	b = '<circle cx="0" cy="0" r="46" fill="#0b0a10"/><circle cx="0" cy="0" r="36" fill="#efe4c8"/>'
	b += '<circle cx="-36" cy="-42" r="18" fill="#0b0a10"/><circle cx="36" cy="-42" r="18" fill="#0b0a10"/>'
	b += '<path d="M-30 40l-12 18M30 40l12 18" stroke="#0b0a10" stroke-width="7"/>'
	b += '<path d="M0 0v-26M0 0l18 8" stroke="#120e14" stroke-width="5" stroke-linecap="round"/>'
	b += '<path d="M46 0h14m0 -10v20" stroke="#0b0a10" stroke-width="6"/>'
	sc.fore(g(b, cx, cy, 1.1, rot=-8))
	for k, (ax, ay) in enumerate(((300, cy - 90), (460, cy - 100), (270, cy - 30), (490, cy - 40))):
		sc.fore('<path d="M%s %s l%s -10" stroke="%s" stroke-width="4" stroke-linecap="round" opacity="0.8"/>' % (_f(ax), _f(ay), _f(-14 if ax < cx else 14), sc.p["glow"]))
	sc.glow(cx, cy, 160, "#ffe9b8", 0.45)
	eyes_glow(sc, 640, FLOOR + 90, 14, 4, "#ff5a3c")
	party(sc, 120, FLOOR + 175, 0.44, ("pinwheel", "train"), 150)
	return sc


# ===================================================================== 主卧 + 阁楼第二批
# 主卧：大人的卧室，半夜，暗；薰衣草色的雾，毒绿 / 藕紫点缀。
PAL["master"] = {"top": "#110b19", "bot": "#3a2a4c", "floor": "#150e1b", "glow": "#d2bfff", "sil": "#0a0710", "mid": "#271c36", "accent": "#9cff6a", "paper": "damask"}
FOG = "#cbb8ff"        # 薰衣草雾
POISON = "#9cff6a"     # 毒绿
MAUVE = "#d58ab8"      # 藕紫
LIP = "#e0405e"        # 口红


def _master(sc, wainscot=True):
	"""主卧的墙：墙裙 + 一点贴地的雾"""
	if wainscot:
		sc.wall('<rect y="%d" width="%d" height="150" fill="#000" opacity="0.22"/><rect y="%d" width="%d" height="6" fill="#000" opacity="0.35"/>' % (FLOOR - 150, W, FLOOR - 154, W))
		sc.wall('<g fill="none" stroke="#000" stroke-opacity="0.22" stroke-width="3">%s</g>' % "".join('<rect x="%d" y="%d" width="120" height="100" rx="4"/>' % (x, FLOOR - 128) for x in range(20, W, 150)))


def _fogdef(sc):
	if not any('id="fogb"' in d for d in sc.defs):
		sc.defs.append('<filter id="fogb" x="-60%" y="-60%" width="220%" height="220%"><feGaussianBlur stdDeviation="14"/></filter>')


def fog(sc, pts, r=(40, 90), col=FOG, op=(0.12, 0.28), n=6, flat=0.5, spread=24):
	"""一缕雾：沿 pts 折线撒一串很模糊的椭圆（画在最上层，会盖住剪影的脚）"""
	_fogdef(sc)
	out = []
	for (x0, y0), (x1, y1) in zip(pts, pts[1:]):
		for k in range(n):
			t = k / n
			x = x0 + (x1 - x0) * t + sc.rng.uniform(-spread, spread)
			y = y0 + (y1 - y0) * t + sc.rng.uniform(-spread, spread) * flat
			rx = sc.rng.uniform(*r)
			out.append('<ellipse cx="%s" cy="%s" rx="%s" ry="%s" opacity="%s"/>' % (_f(x), _f(y), _f(rx), _f(rx * flat), _f(sc.rng.uniform(*op))))
	sc.fore('<g fill="%s" filter="url(#fogb)">%s</g>' % (col, "".join(out)))


def fglow(sc, x, y, r, col, op=0.8):
	"""最上层的光晕（盖在前景色块上面也看得见，比如衣柜深处的眼睛）"""
	gid = "fg%d" % len(sc.defs)
	sc.defs.append('<radialGradient id="%s"><stop offset="0" stop-color="%s" stop-opacity="%s"/><stop offset="0.35" stop-color="%s" stop-opacity="%s"/><stop offset="1" stop-color="%s" stop-opacity="0"/></radialGradient>' % (gid, col, _f(op), col, _f(op * 0.35), col))
	sc.fore('<circle cx="%s" cy="%s" r="%s" fill="url(#%s)" style="mix-blend-mode:screen"/>' % (_f(x), _f(y), _f(r), gid))


def rim(sc, svg):
	"""前景里也要剪影 + 边缘光的东西（盖住别的前景色块，比如拉出来的抽屉面）"""
	sc.fore('<g filter="url(#rim)" fill="%s">%s</g>' % (sc.p["sil"], svg))


def scrawl_loop(sc, cx, cy, r, turns=4, col="#08070a", w=4.5):
	"""蜡笔乱涂的一团圈（把脸涂黑）"""
	pts = []
	n = int(turns * 16)
	for i in range(n + 1):
		a = i / 16 * math.tau + sc.rng.uniform(-0.1, 0.1)
		rr_ = r * sc.rng.uniform(0.55, 1.05)
		pts.append((cx + math.cos(a) * rr_, cy + math.sin(a) * rr_ * 0.9))
	scribble(sc, pts, col, w, 0.95, 1.5)


def perfume(x, y, s=1.0, kind=0):
	"""香水瓶剪影（原点 = 瓶底中心）；返回 (剪影, 瓶身宽, 瓶身高)"""
	if kind == 0:     # 圆肚
		b = circ(0, -22, 22) + rr(-5, -52, 10, 10, 2) + rr(-9, -64, 18, 13, 4)
		return g(b, x, y, s), 34 * s, 40 * s
	if kind == 1:     # 方瓶
		b = rr(-20, -46, 40, 46, 4) + rr(-5, -54, 10, 9, 2) + rr(-11, -70, 22, 17, 3)
		return g(b, x, y, s), 36 * s, 42 * s
	if kind == 2:     # 细高
		b = path("M-12 0v-60q0 -10 8 -14v-8h8v8q8 4 8 14v60z") + path("M-6 -82l6 -22l6 22z")
		return g(b, x, y, s), 20 * s, 56 * s
	# 带气囊的喷瓶
	b = path("M-18 0q-8 -30 0 -48h36q8 18 0 48z") + rr(-4, -58, 8, 10, 2) + path("M4 -54q24 -4 30 10", 'fill="none" stroke="#0a0710" stroke-width="3"') + ell(36, -38, 9, 12)
	return g(b, x, y, s), 32 * s, 44 * s


@scene
def ev_vanity(sc=None):
	sc = Scene("master", 301, light=(480, 250), light_r=440, light_col="#e2ccff")
	_master(sc)
	# 椭圆的梳妆镜
	sc.add(ell(480, 245, 168, 192) + rr(462, 420, 36, 52, 4))
	sc.fore('<ellipse cx="480" cy="245" rx="146" ry="170" fill="%s"/>' % grad(sc, [(0, "#5d4d7e", 1), (1, "#221a36", 1)]))
	sc.fore('<path d="M380 120 l60 -40 l-150 300 l-20 -20z" fill="#ffffff" opacity="0.07"/><path d="M560 380 l40 -30 l-80 120 l-20 -10z" fill="#ffffff" opacity="0.05"/>')
	# 口红写的数字：先写过、擦花了，又被写上一遍
	sc.fore('<path d="M372 222 q110 -26 230 -8" stroke="%s" stroke-width="34" stroke-linecap="round" fill="none" opacity="0.28" filter="url(#soft)"/>' % LIP)
	sc.fore('<text x="482" y="236" text-anchor="middle" font-family="WenQuanYi Zen Hei" font-size="50" fill="%s" opacity="0.32" filter="url(#soft)" transform="rotate(-5 482 236)">4 0 1 7 2 9</text>' % LIP)
	sc.fore('<path d="M380 206 q80 -14 200 -4" stroke="#8a78b0" stroke-width="22" stroke-linecap="round" fill="none" opacity="0.22" filter="url(#soft)"/>')
	sc.fore('<text x="478" y="282" text-anchor="middle" font-family="WenQuanYi Zen Hei" font-size="56" fill="%s" transform="rotate(-3 478 282)">4 0 1 7 2 9</text>' % LIP)
	sc.fore('<path d="M572 290 q2 18 -2 34" stroke="%s" stroke-width="4" stroke-linecap="round" fill="none" opacity="0.8"/>' % LIP)
	sc.fore('<text x="470" y="350" text-anchor="middle" font-family="WenQuanYi Zen Hei" font-size="30" fill="%s" opacity="0.55" transform="rotate(4 470 350)">4 0 1 7 . . .</text>' % LIP)
	# 台面 + 两边的抽屉 + 弯腿
	sc.add(rr(240, FLOOR - 72, 480, 18, 5) + rr(256, FLOOR - 56, 130, 96, 4) + rr(574, FLOOR - 56, 130, 96, 4) + rr(386, FLOOR - 56, 188, 26, 3))
	sc.add(path("M262 %d q-6 60 -20 110h12q18 -50 22 -110z" % (FLOOR + 40)) + path("M698 %d q6 60 20 110h-12q-18 -50 -22 -110z" % (FLOOR + 40)))
	sc.fore('<g fill="#3e3050">%s%s</g>' % (circ(321, FLOOR - 8, 5), circ(639, FLOOR - 8, 5)))
	# 一排快空了的香水瓶（瓶底只剩一点颜色）
	cols = (MAUVE, POISON, "#ffc6e0", "#b8a6ff")
	xs = (272, 304, 336, 366, 400, 432, 530, 562, 596, 628, 660, 690)
	for i, x in enumerate(xs):
		kind = (i * 7 + 1) % 4
		s = (0.95, 1.1, 0.85, 1.0)[i % 4]
		svg, bw, bh = perfume(x, FLOOR - 72, s, kind)
		sc.add(svg)
		lv = 3 + (i * 5) % 6
		sc.fore('<rect x="%s" y="%s" width="%s" height="%s" rx="2" fill="%s" opacity="0.85"/>' % (_f(x - bw / 2 + 5), _f(FLOOR - 75 - lv), _f(bw - 10), _f(lv), cols[i % 4]))
		sc.fore('<rect x="%s" y="%s" width="3" height="%s" rx="1.5" fill="#ffffff" opacity="0.28"/>' % (_f(x - bw / 2 + 6), _f(FLOOR - 72 - bh + 6), _f(bh * 0.55)))
	# 台面上躺着一支口红
	sc.fore(g(rr(-20, -6, 30, 12, 3) + '<path d="M10 -6h14l6 6l-6 6h-14z" fill="%s"/>' % LIP, 482, FLOOR - 80, 1.0, rot=-8, extra='fill="#2a2036"'))
	# 绒面圆凳
	sc.add(path("M400 %d q80 -30 160 0v26h-160z" % (FLOOR + 96)) + rr(414, FLOOR + 120, 10, 56, 3) + rr(536, FLOOR + 120, 10, 56, 3))
	sc.glow(480, 230, 230, "#e2ccff", 0.25)
	fog(sc, [(120, FLOOR + 170), (480, FLOOR + 190), (860, FLOOR + 170)], (50, 110), FOG, (0.08, 0.18))
	party(sc, 110, FLOOR + 195, 0.46, ("hag",), 0)
	party(sc, 850, FLOOR + 195, 0.46, ("bubble",), 0)
	return sc


@scene
def ev_alarm_clock(sc=None):
	sc = Scene("master", 302, light=(510, 330), light_r=420, light_col="#dcc8ff")
	_master(sc)
	sc.add_far(bed(120, FLOOR + 40, 1.25, flip=True))
	# 床头柜：桌面能看见一点（落着灰）
	sc.add(path("M392 %d l16 -22h224l16 22z" % (FLOOR - 82)) + rr(384, FLOOR - 84, 272, 14, 4) + rr(400, FLOOR - 70, 240, 150, 4))
	sc.add(rr(404, FLOOR + 80, 14, 40, 3) + rr(622, FLOOR + 80, 14, 40, 3))
	sc.fore('<path d="M402 %d h236" stroke="#2e2340" stroke-width="3"/><circle cx="520" cy="%d" r="6" fill="#3a2e4c"/>' % (FLOOR + 10, FLOOR - 30))
	sc.fore('<path d="M410 %d l14 -18h192l14 18z" fill="#b8aec8" opacity="0.22"/>' % (FLOOR - 86))
	# 双铃闹钟
	cx, cy = 500, FLOOR - 196
	b = circ(cx, cy, 72)
	b += path("M%s %s a34 34 0 0 1 64 -18z" % (_f(cx - 92), _f(cy - 52))) + path("M%s %s a34 34 0 0 0 -64 -18z" % (_f(cx + 92), _f(cy - 52)))
	b += rr(cx - 4, cy - 96, 8, 30, 2) + rr(cx - 22, cy - 100, 44, 8, 3)
	b += path("M%s %s l-22 34h12l18 -28zM%s %s l22 34h-12l-18 -28z" % (_f(cx - 38), _f(cy + 56), _f(cx + 38), _f(cy + 56)))
	sc.add(b)
	sc.fore('<circle cx="%d" cy="%d" r="58" fill="#e6dcc8"/><circle cx="%d" cy="%d" r="58" fill="none" stroke="#2a2030" stroke-width="4"/>' % (cx, cy, cx, cy))
	ticks = []
	for k in range(12):
		a = k / 12 * math.tau
		r0 = 44 if k % 3 else 38
		ticks.append('<line x1="%s" y1="%s" x2="%s" y2="%s" stroke-width="%s"/>' % (_f(cx + math.sin(a) * r0), _f(cy - math.cos(a) * r0), _f(cx + math.sin(a) * 52), _f(cy - math.cos(a) * 52), "4" if k % 3 == 0 else "2.5"))
	sc.fore('<g stroke="#2a2030" stroke-linecap="round">%s</g>' % "".join(ticks))
	ha = math.radians(6 * 30 + 59 * 0.5)   # 6:59
	ma = math.radians(59 * 6)
	sc.fore('<g stroke="#1a1420" stroke-linecap="round"><line x1="%d" y1="%d" x2="%s" y2="%s" stroke-width="6"/><line x1="%d" y1="%d" x2="%s" y2="%s" stroke-width="4"/></g><circle cx="%d" cy="%d" r="5" fill="#1a1420"/>' % (
		cx, cy, _f(cx + math.sin(ha) * 30), _f(cy - math.cos(ha) * 30), cx, cy, _f(cx + math.sin(ma) * 48), _f(cy - math.cos(ma) * 48), cx, cy))
	sc.fore('<line x1="%d" y1="%d" x2="%s" y2="%s" stroke="%s" stroke-width="2" stroke-linecap="round"/>' % (cx, cy, _f(cx + math.sin(math.radians(-90)) * 40), _f(cy), LIP))
	# 灰：钟面上一层，铃上一层
	sc.fore('<circle cx="%d" cy="%d" r="58" fill="#8a8098" opacity="0.28"/>' % (cx, cy))
	dust = []
	for i in range(90):
		a = sc.rng.uniform(0, math.tau); d = sc.rng.uniform(0, 56)
		dust.append('<circle cx="%s" cy="%s" r="%s" opacity="%s"/>' % (_f(cx + math.cos(a) * d), _f(cy + math.sin(a) * d), _f(sc.rng.uniform(0.6, 1.6)), _f(sc.rng.uniform(0.2, 0.6))))
	for i in range(40):
		x = sc.rng.uniform(410, 630); y = FLOOR - 86 - sc.rng.uniform(0, 16)
		dust.append('<circle cx="%s" cy="%s" r="%s" opacity="%s"/>' % (_f(x), _f(y), _f(sc.rng.uniform(0.6, 1.4)), _f(sc.rng.uniform(0.2, 0.5))))
	sc.fore('<g fill="#d8d0e4">%s</g>' % "".join(dust))
	# 灰里一个小小的指印（钟面右下）
	fx, fy = cx + 26, cy + 24
	sc.fore('<ellipse cx="%d" cy="%d" rx="13" ry="16" fill="#efe8da" opacity="0.9" transform="rotate(-20 %d %d)"/>' % (fx, fy, fx, fy))
	ridges = "".join('<ellipse cx="%d" cy="%d" rx="%s" ry="%s"/>' % (fx, fy + 1, _f(2.5 + k * 2.4), _f(3 + k * 3)) for k in range(5))
	sc.fore('<g fill="none" stroke="#7a6e86" stroke-width="1.3" opacity="0.85" transform="rotate(-20 %d %d)">%s</g>' % (fx, fy, ridges))
	fglow(sc, fx, fy, 34, "#f6efff", 0.35)
	sc.glow(cx, cy, 160, "#dcc8ff", 0.35)
	fog(sc, [(80, FLOOR + 170), (480, FLOOR + 185), (900, FLOOR + 165)], (50, 100), FOG, (0.08, 0.16))
	party(sc, 760, FLOOR + 200, 0.44, ("seed", "train"), 120)
	return sc


@scene
def ev_wedding_photo(sc=None):
	sc = Scene("master", 303, light=(480, 190), light_r=430, light_col="#efd8ff")
	_master(sc, wainscot=False)
	# 床头板 + 两个枕头 + 被子（床不到画面底，前面留出地板）
	sc.add(path("M220 %d v-150 q0 -36 36 -42 q224 -34 448 0 q36 6 36 42 v150z" % (FLOOR + 20)))
	sc.add(rr(200, FLOOR - 10, 560, 50, 8) + path("M190 %d q290 -24 580 0 l20 70 h-620z" % (FLOOR + 30)))
	sc.fore('<g fill="#2c2238">%s%s</g>' % (rr(262, FLOOR - 52, 196, 56, 26), rr(502, FLOOR - 52, 196, 56, 26)))
	sc.fore('<path d="M200 %d q280 -26 560 0" stroke="#2c2238" stroke-width="4" fill="none"/>' % (FLOOR + 34))
	# 两边的小床头柜 + 台灯（藕紫的光）
	for x in (120, 840):
		sc.add(rr(x - 46, FLOOR - 40, 92, 84, 4) + rr(x - 4, FLOOR - 70, 8, 30, 2) + path("M%d %d l14 -56h52l14 56z" % (x - 40, FLOOR - 70)))
		sc.glow(x, FLOOR - 96, 90, MAUVE, 0.45)
	# 结婚照
	x0, y0, w, h = 320, 60, 320, 250
	sc.add(rr(x0 - 22, y0 - 22, w + 44, h + 44, 6) + path("M%d %d l60 -26 l60 26z" % (x0 + w / 2 - 60, y0 - 22)))
	sc.fore('<rect x="%d" y="%d" width="%d" height="%d" fill="%s"/>' % (x0, y0, w, h, grad(sc, [(0, "#c8ab84", 1), (1, "#6e5440", 1)])))
	sc.fore('<rect x="%d" y="%d" width="%d" height="%d" fill="none" stroke="#e8dcc4" stroke-width="8"/>' % (x0 + 4, y0 + 4, w - 8, h - 8))
	# 新郎（左）、新娘（右）
	gx, bx_ = 420, 540
	groom = path("M%d %d q-6 -110 52 -120 h16 q58 10 52 120z" % (gx - 60, y0 + h - 4))
	sc.fore('<g fill="#2a1e18">%s%s</g>' % (groom, circ(gx, y0 + 92, 26)))
	sc.fore('<path d="M%d %d l-12 30 l12 50 l12 -50z" fill="#e8dcc4"/>' % (gx, y0 + 126))
	sc.fore('<path d="M%d %d q-60 40 -70 %d h140 q-10 -%d -70 -%d z" fill="#e2d6c2" opacity="0.55"/>' % (bx_, y0 + 72, h - 76, h - 76, h - 76))   # 头纱
	sc.fore('<path d="M%d %d q-10 -20 22 -30 h20 q32 10 22 30 l44 %d h-152z" fill="#f2eadc"/>' % (bx_ - 32, y0 + 150, h - 154))
	sc.fore('<g fill="#d8c0a0">%s%s</g>' % (circ(bx_, y0 + 94, 24), rr(bx_ - 9, y0 + 112, 18, 16, 4)))
	# 手：牵在一起（干干净净）
	sc.fore('<path d="M%d %d q30 44 54 50" stroke="#2a1e18" stroke-width="16" stroke-linecap="round" fill="none"/>' % (gx + 34, y0 + 150))
	sc.fore('<path d="M%d %d q-26 44 -46 50" stroke="#f2eadc" stroke-width="13" stroke-linecap="round" fill="none"/>' % (bx_ - 26, y0 + 156))
	sc.fore('<g fill="#e2c4a0">%s%s</g>' % (ell(480, y0 + 202, 14, 11), ell(492, y0 + 206, 12, 10)))
	fglow(sc, 486, y0 + 204, 40, "#ffe6c0", 0.45)
	# 两张脸都被黑蜡笔涂成了圈
	scrawl_loop(sc, gx, y0 + 92, 34, 5)
	scrawl_loop(sc, bx_, y0 + 94, 34, 5)
	scribble(sc, [(gx + 26, y0 + 118), (gx + 40, y0 + 132)], "#08070a", 3.5)
	# 枕头上丢着一截黑蜡笔、几粒蜡屑
	sc.fore(g(rr(-24, -6, 48, 12, 4) + '<path d="M24 -6l12 6l-12 6z"/>', 600, FLOOR - 36, 1.0, rot=12, extra='fill="#050407"'))
	sc.fore('<g fill="#141018">%s%s%s</g>' % (circ(560, FLOOR - 40, 2.5), circ(572, FLOOR - 34, 2), circ(640, FLOOR - 32, 2)))
	sc.fore('<rect x="580" y="%d" width="30" height="3" rx="1.5" fill="#ffffff" opacity="0.35" transform="rotate(12 600 %d)"/>' % (FLOOR - 41, FLOOR - 36))
	sc.glow(480, 190, 220, "#efd8ff", 0.25)
	fog(sc, [(60, FLOOR + 160), (480, FLOOR + 175), (900, FLOOR + 160)], (50, 100), FOG, (0.08, 0.16))
	party(sc, 100, FLOOR + 210, 0.46, ("pinwheel",), 0)
	party(sc, 870, FLOOR + 210, 0.46, ("ghost",), 0)
	return sc


@scene
def ev_humidifier(sc=None):
	sc = Scene("master", 304, light=(300, 330), light_r=460, light_col="#d8c8ff")
	_master(sc)
	sc.add_far(bed(520, FLOOR + 30, 1.25))
	sc.add_far(door(880, FLOOR + 10, 0.9, open_=0.14, light="#e8dcff"))
	sc.beam([(812, FLOOR + 10), (836, FLOOR + 10), (760, H), (600, H)], 0.18, "#e8dcff")
	# 地毯
	sc.wall('<ellipse cx="560" cy="%d" rx="240" ry="46" fill="#4a2c48" opacity="0.7"/>' % (FLOOR + 100))
	sc.fore('<g stroke="#6a3e60" stroke-width="2" opacity="0.6">%s</g>' % "".join('<line x1="%s" y1="%s" x2="%s" y2="%s"/>' % (_f(560 + math.cos(a) * 240), _f(FLOOR + 100 + math.sin(a) * 46), _f(560 + math.cos(a) * 254), _f(FLOOR + 100 + math.sin(a) * 52)) for a in [i / 40 * math.tau for i in range(40)]))
	# 加湿器：蛋形的身子，顶上一根出雾的嘴，一圈毒绿的指示灯
	hx, hy = 250, FLOOR + 150
	sc.add(path("M%d %d q-70 0 -64 -90 q8 -90 64 -96 q56 6 64 96 q6 90 -64 90z" % (hx, hy)) + rr(hx - 18, hy - 210, 36, 30, 8) + ell(hx, hy - 2, 60, 10))
	sc.fore('<path d="M%d %d q-40 0 -42 -50 q0 -30 42 -32 q42 2 42 32 q-2 50 -42 50z" fill="%s" opacity="0.18"/>' % (hx, hy - 20, FOG))
	sc.fore('<ellipse cx="%d" cy="%d" rx="16" ry="5" fill="none" stroke="%s" stroke-width="3"/>' % (hx, hy - 110, POISON))
	sc.glow(hx, hy - 110, 40, POISON, 0.7)
	# 雾：从嘴里冒出来，往右漫过床脚、地毯，一直到门口
	fog(sc, [(hx, hy - 220), (hx + 20, hy - 300), (hx + 120, hy - 340), (hx + 260, hy - 300)], (30, 60), "#efe6ff", (0.18, 0.35), 5, 0.8, 16)
	fog(sc, [(hx + 260, hy - 300), (560, FLOOR - 40), (660, FLOOR - 10), (720, FLOOR + 40)], (50, 90), FOG, (0.16, 0.3), 6, 0.55)
	fog(sc, [(120, FLOOR + 140), (360, FLOOR + 110), (560, FLOOR + 100), (760, FLOOR + 80), (900, FLOOR + 60)], (70, 130), FOG, (0.16, 0.32), 7, 0.45)
	fog(sc, [(380, FLOOR + 200), (700, FLOOR + 190), (940, FLOOR + 170)], (60, 120), "#b8a6ff", (0.12, 0.24), 6, 0.4)
	for i in range(6):
		x = 320 + i * 90
		sc.fore('<path d="M%d %d q30 -14 60 0 t60 0" stroke="#efe6ff" stroke-width="2.4" fill="none" opacity="0.35"/>' % (x, FLOOR + 60 - i * 6))
	party(sc, 90, FLOOR + 200, 0.44, ("bubble",), 0)
	party(sc, 800, FLOOR + 210, 0.44, ("moth",), 0)
	return sc


@scene
def ev_wardrobe(sc=None):
	sc = Scene("master", 305, light=(300, 300), light_r=440, light_col="#d6c2ff")
	_master(sc)
	# 大衣柜：左门关着，右门开了一条宽缝
	sc.add(rr(280, 70, 400, FLOOR - 40, 6) + path("M262 84 q218 -60 436 0 v-16 h-436z") + rr(296, FLOOR + 30, 22, 30, 3) + rr(642, FLOOR + 30, 22, 30, 3))
	sc.fore('<rect x="486" y="96" width="180" height="%d" fill="#030206"/>' % (FLOOR - 76))
	# 里面挂满大人的大衣
	sc.fore('<rect x="486" y="120" width="180" height="6" fill="#1c1526"/>')
	coats = []
	for i, (x, l, c) in enumerate(((506, 330, "#2c2138"), (546, 380, "#241b30"), (600, 300, "#30243e"), (640, 360, "#261d33"))):
		coats.append('<path d="M%d 122 l-4 10 q-26 6 -30 30 l-10 %d h88 l-10 -%d q-4 -24 -30 -30 l-4 -10z" fill="%s"/>' % (x, l, l, c))
		coats.append('<path d="M%d 116 q0 -10 8 -10" stroke="#3a2e4a" stroke-width="2.5" fill="none"/>' % (x - 4))
		coats.append('<path d="M%d 142 v%d" stroke="#000" stroke-opacity="0.5" stroke-width="2"/>' % (x, l - 20))
	sc.fore("".join(coats))
	# 最里面：两大衣之间黑缝里的一双眼睛
	ex, ey = 574, 240
	_fogdef(sc)
	sc.fore('<ellipse cx="%d" cy="%d" rx="52" ry="110" fill="#010003" filter="url(#fogb)"/>' % (ex - 4, ey + 40))
	fglow(sc, ex, ey, 60, POISON, 0.35)
	sc.fore('<g fill="#d8ffb0">%s%s</g>' % (path("M%d %d q13 -13 26 0 q-13 10 -26 0z" % (ex - 32, ey)), path("M%d %d q13 -4 26 0 q-13 4 -26 0z" % (ex + 6, ey))))
	sc.fore('<g fill="#0a1004">%s</g>' % circ(ex - 19, ey - 1, 4.5))
	sc.fore('<path d="M%d %d l-5 -10 M%d %d l0 -12 M%d %d l5 -10" stroke="%s" stroke-width="2.4" stroke-linecap="round" opacity="0.75"/>' % (ex + 11, ey - 8, ex + 19, ey - 8, ex + 27, ey - 8, POISON))
	# 打开的那扇门（朝外转出来）
	rim(sc, path("M672 82 l110 -30 v%d l-110 -20z" % (FLOOR + 20)))
	sc.fore('<path d="M700 %d l60 -14 M700 %d l60 -6" stroke="#2c2238" stroke-width="3"/>' % (FLOOR - 220, FLOOR - 120))
	sc.fore('<circle cx="468" cy="%d" r="7" fill="#3a2e4c"/><path d="M482 96 v%d" stroke="#1d1628" stroke-width="3"/>' % (FLOOR - 230, FLOOR - 76))
	sc.beam([(486, 96), (520, 96), (560, FLOOR + 20), (486, FLOOR + 20)], 0.0)
	fog(sc, [(60, FLOOR + 170), (480, FLOOR + 160), (900, FLOOR + 170)], (50, 110), FOG, (0.08, 0.18))
	party(sc, 120, FLOOR + 200, 0.46, ("train", "rabbit"), 130)
	return sc


def slipper(x, y, s=1.0, flip=False, op=1.0):
	"""毛绒拖鞋（侧面，鞋头朝右；原点 = 鞋底中心）"""
	rng = random.Random(int(x * 7 + y))
	b = '<rect x="-70" y="-12" width="140" height="14" rx="7" fill="#5e3a56"/>'
	b += '<path d="M-6 -10 q4 -50 46 -50 q34 0 32 46 v4z" fill="#c995b8"/>'
	fluff = []
	for i in range(26):
		a = math.pi + i / 25 * math.pi
		fx = 34 + math.cos(a) * 40
		fy = -14 + math.sin(a) * 44
		fluff.append(circ(fx + rng.uniform(-3, 3), fy + rng.uniform(-3, 3), rng.uniform(7, 12)))
	b += '<g fill="#d9a9c8">%s</g>' % "".join(fluff)
	b += '<path d="M-64 -12 q30 -18 60 -6" fill="none" stroke="#c995b8" stroke-width="8" stroke-linecap="round"/>'
	b += '<ellipse cx="-34" cy="-12" rx="28" ry="5" fill="#2a1828"/>'
	b += '<path d="M20 -40 q14 -10 30 -4" stroke="#fff" stroke-opacity="0.35" stroke-width="4" fill="none" stroke-linecap="round"/>'
	b += circ(64, -24, 12).replace("<circle", '<circle fill="#ecc0da"')
	return g(b, x, y, s, flip, extra='opacity="%s"' % _f(op))


@scene
def ev_slippers(sc=None):
	sc = Scene("master", 306, light=(420, 380), light_r=460, light_col="#d8c6ff")
	_master(sc)
	sc.add_far(bed(780, FLOOR + 40, 1.3, flip=True))
	sc.add_far(door(130, FLOOR + 10, 0.95, open_=0.16, light="#e6dcff"))
	sc.beam([(70, FLOOR + 10), (95, FLOOR + 10), (520, H), (260, H)], 0.22, "#e6dcff")
	# 朝床的那只没动过；朝门的那只一路蹭过去，地上留下一串淡淡的印子
	for i, (px, py) in enumerate(((560, FLOOR + 156), (500, FLOOR + 146), (440, FLOOR + 158), (380, FLOOR + 148))):
		sc.fore('<ellipse cx="%d" cy="%d" rx="46" ry="9" fill="%s" opacity="%s"/>' % (px, py, FOG, _f(0.16 + i * 0.05)))
	sc.shadow(640, FLOOR + 168, 80, 12, 0.6)
	sc.shadow(300, FLOOR + 160, 80, 12, 0.6)
	sc.fore(slipper(650, FLOOR + 166, 1.2))
	sc.fore(slipper(290, FLOOR + 158, 1.2, flip=True))
	for k in range(3):
		sc.fore('<path d="M%d %d q14 -16 0 -32" stroke="%s" stroke-width="3" fill="none" opacity="%s" stroke-linecap="round"/>' % (390 + k * 18, FLOOR + 130, FOG, _f(0.6 - k * 0.16)))
	fog(sc, [(60, FLOOR + 210), (480, FLOOR + 220), (900, FLOOR + 210)], (50, 100), FOG, (0.06, 0.14))
	party(sc, 880, FLOOR + 205, 0.44, ("seed",), 0)
	return sc


def zz(x, y, s, col, op):
	return '<path d="M%s %s h%s l-%s %s h%s" stroke="%s" stroke-width="%s" stroke-linecap="round" stroke-linejoin="round" fill="none" opacity="%s"/>' % (
		_f(x), _f(y), _f(30 * s), _f(30 * s), _f(34 * s), _f(30 * s), col, _f(5 * s), _f(op))


@scene
def ev_snoring(sc=None):
	sc = Scene("master", 307, light=(100, 450), light_r=320, light_col="#c4a8ff")
	sc.p["top"] = "#0c0812"
	_master(sc)
	# 床头柜 + 调暗了的台灯
	sc.add(rr(30, FLOOR - 10, 130, 90, 4) + rr(91, FLOOR - 60, 8, 50, 2) + path("M58 %d l18 -64h40l18 64z" % (FLOOR - 60)))
	sc.glow(96, FLOOR - 90, 70, "#c4a8ff", 0.35)
	sc.fore('<g fill="none" stroke="#c4a8ff" stroke-width="2" opacity="0.35">%s</g>' % "".join('<path d="M%d %d a%d %d 0 0 1 0 -%d"/>' % (150 + k * 12, FLOOR - 70 + k * 8 - 20, 20 + k * 8, 30 + k * 10, 40 + k * 20) for k in range(3)))
	# 大床 + 被子里鼓起来的一大团
	sc.add(bed(500, FLOOR + 60, 1.55))
	sc.add(path("M200 %d q20 -110 120 -150 q80 -150 220 -130 q160 20 190 170 q60 20 70 110z" % FLOOR))
	sc.fore('<g fill="none" stroke="#3e2f52" stroke-width="3" stroke-dasharray="10 8" opacity="0.7"><path d="M260 %d q160 -60 380 -30"/><path d="M330 %d q140 -120 300 -60"/><path d="M420 %d q60 -60 150 -40"/></g>' % (FLOOR - 50, FLOOR - 160, FLOOR - 240))
	# 被子边垂下来的一只大人的手
	sc.add(path("M600 %d q4 40 -6 70 l-4 34 l6 2 l8 -30 l2 34 h7 l1 -36 l6 32 h7 l-2 -34 l10 26 l6 -3 l-10 -34 q8 -40 4 -70z" % (FLOOR - 20)))
	# 鼾声：一圈一圈的声波 + Z
	for k in range(4):
		r = 70 + k * 50
		sc.fore('<path d="M%s %s a%d %d 0 0 1 %d %d" stroke="%s" stroke-width="%s" fill="none" opacity="%s" stroke-linecap="round"/>' % (_f(560 + r * 0.2), _f(FLOOR - 300 - r * 0.3), r, r, int(r * 0.9), int(r * 0.6), FOG, _f(4 - k * 0.6), _f(0.6 - k * 0.12)))
	for (x, y, s, op) in ((640, 200, 1.0, 0.85), (720, 130, 1.4, 0.7), (820, 50, 1.9, 0.55)):
		sc.fore(zz(x, y, s, "#efe6ff", op))
	fog(sc, [(60, FLOOR + 190), (480, FLOOR + 200), (900, FLOOR + 190)], (50, 100), FOG, (0.08, 0.16))
	party(sc, 250, FLOOR + 215, 0.42, ("tooth",), 0)
	party(sc, 860, FLOOR + 205, 0.42, ("seed",), 0)
	return sc


def envelope(x, y, w=80, h=50, rot=0.0, stamp="#d9574a"):
	"""一封没拆的信：信封、封口的三角、右上角一张邮票、几行地址"""
	b = '<rect x="0" y="0" width="%s" height="%s" fill="#e6dcc6"/>' % (_f(w), _f(h))
	b += '<path d="M0 0 L%s %s L%s 0" fill="none" stroke="#9a8a74" stroke-width="1.6"/>' % (_f(w / 2), _f(h * 0.55), _f(w))
	b += '<rect x="%s" y="5" width="%s" height="%s" fill="%s" stroke="#f4eee0" stroke-width="2" stroke-dasharray="2 2"/>' % (_f(w - 20), _f(14), _f(16), stamp)
	b += '<g stroke="#6a5e52" stroke-width="1.6"><line x1="%s" y1="%s" x2="%s" y2="%s"/><line x1="%s" y1="%s" x2="%s" y2="%s"/></g>' % (_f(w * 0.25), _f(h * 0.66), _f(w * 0.7), _f(h * 0.66), _f(w * 0.25), _f(h * 0.8), _f(w * 0.6), _f(h * 0.8))
	return '<g transform="translate(%s %s) rotate(%s)">%s</g>' % (_f(x), _f(y), _f(rot), b)


@scene
def ev_letters(sc=None):
	sc = Scene("master", 308, light=(420, 330), light_r=440, light_col="#e0cdff")
	_master(sc)
	# 五斗柜（上面四层关着），柜顶一盏小台灯
	sc.add(rr(290, 250, 380, 300, 4) + rr(276, 238, 408, 16, 4) + lamp(380, 118, 0.9))
	sc.glow(380, 100, 90, "#ffd8b0", 0.45)
	sc.fore('<g stroke="#2c2238" stroke-width="3">%s</g><g fill="#3e3050">%s</g>' % (
		"".join('<line x1="296" y1="%d" x2="664" y2="%d"/>' % (y, y) for y in (318, 384, 450)),
		"".join(circ(x, y, 5) for y in (286, 352, 418, 484) for x in (400, 560))))
	# 最下层的抽屉拉出来了：里面塞满没拆的信
	sc.fore('<path d="M300 516 h360 l40 86 h-440z" fill="#06040a"/>')
	stamps = ("#7a8fd6", "#d9574a", "#6dbb6a", "#e8c74a", "#c58ad6", "#e88a5a")
	rng = sc.rng
	letters = []
	for row in range(3):
		for i in range(9):
			x = 290 + i * 44 + rng.uniform(-8, 8) - row * 6
			y = 506 + row * 22 + rng.uniform(-10, 6)
			letters.append(envelope(x, y, 78, 50, rng.uniform(-24, 24), stamps[(i + row * 3) % 6]))
	sc.fore("".join(letters))
	rim(sc, path("M250 596 h460 v88 h-460z"))
	sc.fore('<rect x="250" y="596" width="460" height="6" fill="#3a2e4c" opacity="0.7"/><rect x="450" y="630" width="60" height="12" rx="6" fill="#3e3050"/>')
	# 掉到地上的几封
	sc.fore(envelope(160, 626, 78, 50, -18, "#7a8fd6") + envelope(730, 612, 78, 50, 22, "#e8c74a") + envelope(790, 660, 78, 50, -6, "#d9574a"))
	sc.glow(480, 520, 160, "#e0cdff", 0.3)
	party(sc, 90, FLOOR + 200, 0.44, ("doll",), 0)
	party(sc, 880, FLOOR + 190, 0.44, ("pinwheel",), 0)
	return sc


@scene
def ev_attic_fan(sc=None):
	sc = Scene("attic", 309, light=(480, 320), light_r=440, light_col="#f2e6c8")
	cx, cy = 480, 300
	# 墙上被甩出来的一圈圈灰
	rings = []
	for k, r in enumerate((150, 190, 236, 290, 350)):
		da = 12 + k * 4
		rings.append('<circle cx="%d" cy="%d" r="%d" fill="none" stroke="#c8bca8" stroke-width="%s" stroke-dasharray="%d %d" stroke-dashoffset="%d" opacity="%s"/>' % (cx, cy, r, _f(5 - k * 0.6), da, da // 2 + 4, k * 13, _f(0.42 - k * 0.06)))
	for i in range(160):
		a = sc.rng.uniform(0, math.tau); r = sc.rng.choice((150, 190, 236, 290, 350)) + sc.rng.uniform(-8, 8)
		rings.append('<circle cx="%s" cy="%s" r="%s" fill="#d8ccb6" opacity="%s"/>' % (_f(cx + math.cos(a) * r), _f(cy + math.sin(a) * r), _f(sc.rng.uniform(1, 3)), _f(sc.rng.uniform(0.15, 0.45))))
	sc.wall("".join(rings))
	sc.add(rafters(9))
	sc.wall(window(780, 70, 110, 110, moon=True, curtains=False))
	# 木箱上的旧台扇
	sc.add(rr(370, FLOOR - 30, 220, 130, 4) + rr(360, FLOOR - 40, 240, 14, 3))
	sc.add(path("M420 %d q60 -30 120 0z" % (FLOOR - 40)) + rr(472, cy + 70, 16, FLOOR - 40 - cy - 70, 4) + ell(cx, cy + 74, 34, 22))
	sc.add(ring(cx, cy, 118, 8) + ring(cx, cy, 70, 4) + ''.join(g(rr(-2, -118, 4, 236, 2), cx, cy, 1.0, rot=k * 30) for k in range(6)))
	# 转得飞快的扇叶：一团糊的圆 + 甩开的弧线
	sc.fore('<circle cx="%d" cy="%d" r="104" fill="#120e18" opacity="0.55" filter="url(#soft)"/>' % (cx, cy))
	arcs = []
	for k in range(5):
		r = 40 + k * 15
		a0 = k * 70
		x1, y1 = cx + math.cos(math.radians(a0)) * r, cy + math.sin(math.radians(a0)) * r
		x2, y2 = cx + math.cos(math.radians(a0 + 120)) * r, cy + math.sin(math.radians(a0 + 120)) * r
		arcs.append('<path d="M%s %s A%d %d 0 0 1 %s %s"/>' % (_f(x1), _f(y1), r, r, _f(x2), _f(y2)))
	sc.fore('<g fill="none" stroke="%s" stroke-width="4" stroke-linecap="round" opacity="0.6">%s</g>' % (sc.p["glow"], "".join(arcs)))
	sc.fore('<circle cx="%d" cy="%d" r="16" fill="#0d0a13"/><circle cx="%d" cy="%d" r="6" fill="#6a5e78"/>' % (cx, cy, cx, cy))
	sc.glow(cx, cy, 200, "#f2e6c8", 0.25)
	# 甩出去的灰（顺着转的方向）
	for i in range(30):
		a = sc.rng.uniform(0, math.tau); r = sc.rng.uniform(120, 200)
		x, y = cx + math.cos(a) * r, cy + math.sin(a) * r
		tx, ty = -math.sin(a) * 14, math.cos(a) * 14
		sc.fore('<line x1="%s" y1="%s" x2="%s" y2="%s" stroke="#e8dcc4" stroke-width="2" stroke-linecap="round" opacity="0.5"/>' % (_f(x), _f(y), _f(x + tx), _f(y + ty)))
	# 电线：从底座垂下木箱，在地上拐个弯，插头躺在地上
	sc.add(path("M520 %d q60 0 70 40 q10 120 60 150 q30 16 50 6" % (FLOOR - 50), 'fill="none" stroke="%s" stroke-width="6"' % sc.p["sil"]))
	sc.add(g(rr(-30, -16, 34, 30, 6) + rr(4, -10, 26, 5, 2) + rr(4, 4, 26, 5, 2), 725, FLOOR + 140, 1.1, rot=-10))
	sc.fore(g('<rect x="4" y="-10" width="26" height="5" rx="2"/><rect x="4" y="4" width="26" height="5" rx="2"/>', 725, FLOOR + 140, 1.1, rot=-10, extra='fill="#c8b890" opacity="0.8"'))
	party(sc, 130, FLOOR + 200, 0.46, ("pinwheel",), 0)
	party(sc, 880, FLOOR + 200, 0.44, ("moth",), 0)
	return sc


@scene
def ev_fairy_lights(sc=None):
	sc = Scene("attic", 310, light=(480, 360), light_r=420, light_col="#ffd8a0")
	sc.add(rafters(10))
	sc.wall(window(140, 90, 100, 100, moon=True, curtains=False))
	# 纸箱：四片盖子翻开
	bx0, bx1, top = 330, 630, FLOOR - 30
	sc.add(rr(bx0, top, bx1 - bx0, 190, 4))
	sc.add(path("M%d %d l-50 -60 h150 l10 60z" % (bx0, top)) + path("M%d %d l50 -64 h-150 l-10 64z" % (bx1, top)))
	sc.add(path("M%d %d l20 -40 h%d l20 40z" % (bx0 + 60, top, bx1 - bx0 - 160)))
	# 缠成死结的一团灯串
	rng = sc.rng
	wires, pts = [], []
	tx, ty = 480, top - 50
	for k in range(26):
		a0 = rng.uniform(0, math.tau); r0 = rng.uniform(30, 100)
		a1 = a0 + rng.uniform(1.5, 3.5); r1 = rng.uniform(30, 100)
		x0, y0 = tx + math.cos(a0) * r0 * 1.6, ty + math.sin(a0) * r0 * 0.95
		x1, y1 = tx + math.cos(a1) * r1 * 1.6, ty + math.sin(a1) * r1 * 0.95
		c1 = (tx + rng.uniform(-180, 180), ty + rng.uniform(-150, 70))
		c2 = (tx + rng.uniform(-180, 180), ty + rng.uniform(-150, 70))
		wires.append('<path d="M%s %s C%s %s %s %s %s %s"/>' % (_f(x0), _f(y0), _f(c1[0]), _f(c1[1]), _f(c2[0]), _f(c2[1]), _f(x1), _f(y1)))
		for t in (0.3, 0.7):
			mt = 1 - t
			px = mt ** 3 * x0 + 3 * mt * mt * t * c1[0] + 3 * mt * t * t * c2[0] + t ** 3 * x1
			py = mt ** 3 * y0 + 3 * mt * mt * t * c1[1] + 3 * mt * t * t * c2[1] + t ** 3 * y1
			pts.append((px, py))
	# 垂到箱子外面的两根
	wires.append('<path d="M%d %d q-20 60 -70 90 q-40 30 -90 40"/>' % (bx0 + 20, top - 10))
	wires.append('<path d="M%d %d q30 80 80 110 q40 20 80 30"/>' % (bx1 - 30, top - 4))
	for (x, y) in ((bx0 - 30, top + 50), (bx0 - 120, top + 110), (bx1 + 30, top + 70), (bx1 + 110, top + 126)):
		pts.append((x, y))
	sc.fore('<g fill="none" stroke="#0a0810" stroke-width="3.5" stroke-linecap="round">%s</g>' % "".join(wires))
	cols = ("#ff5a6a", "#ffd36a", "#7ad8ff", POISON, "#ff9ad5")
	bulbs = []
	for i, (x, y) in enumerate(pts):
		c = cols[i % 5]
		lit = rng.random() < 0.7
		if lit:
			sc.glow(x, y, rng.uniform(22, 36), c, 0.8)
		bulbs.append('<ellipse cx="%s" cy="%s" rx="6.5" ry="10" fill="%s" opacity="%s" transform="rotate(%s %s %s)"/>' % (_f(x), _f(y), c, "1" if lit else "0.3", _f(rng.uniform(-60, 60)), _f(x), _f(y)))
	sc.fore("".join(bulbs))
	# 胶带 + 标签：明年再挂
	sc.fore('<rect x="%d" y="%d" width="%d" height="16" fill="#c8b490" opacity="0.35"/>' % (bx0, top + 2, bx1 - bx0))
	sc.fore('<g transform="rotate(-3 480 %d)"><rect x="380" y="%d" width="200" height="64" rx="3" fill="#e8dcc0"/><rect x="380" y="%d" width="200" height="64" rx="3" fill="none" stroke="#b8a888" stroke-width="2"/><text x="480" y="%d" text-anchor="middle" font-family="WenQuanYi Zen Hei" font-size="38" fill="#1a1418">明年再挂</text></g>' % (top + 90, top + 58, top + 58, top + 104))
	party(sc, 110, FLOOR + 200, 0.46, ("candle",), 0)
	party(sc, 860, FLOOR + 200, 0.46, ("bubble",), 0)
	return sc


@scene
def ev_dust_sheet(sc=None):
	sc = Scene("attic", 311, light=(560, 230), light_r=460, light_col="#e4e6ff")
	sc.add(rafters(11))
	sc.wall(window(540, 70, 110, 110, moon=True, curtains=False, sky="#24304e"))
	sc.beam([(560, 180), (640, 180), (760, FLOOR + 120), (430, FLOOR + 120)], 0.18, "#e4e6ff")
	sheet = grad(sc, [(0, "#e8e4f0", 1), (1, "#8c86a0", 1)])
	sheet2 = grad(sc, [(0, "#d8d4e4", 1), (1, "#6e6884", 1)])
	folds = 'fill="none" stroke="#5c5672" stroke-width="2.5" opacity="0.55" stroke-linecap="round"'
	# 左：盖着的高衣柜（或者穿衣镜）
	for (x, y, rx) in ((190, FLOOR + 70, 120), (780, FLOOR + 80, 150), (480, FLOOR + 110, 160)):
		sc.shadow(x, y, rx, 18, 0.6)
	sc.fore('<path d="M110 %d l14 -320 q66 -20 132 0 l14 320 q-40 10 -80 -4 q-40 12 -80 4z" fill="%s"/>' % (FLOOR + 70, sheet2))
	sc.fore('<path d="M150 %d q10 -150 0 -300 M220 %d q-8 -160 6 -300" %s/>' % (FLOOR + 60, FLOOR + 64, folds))
	# 右：盖着的扶手椅
	sc.fore('<path d="M650 %d q-10 -80 10 -110 q-10 -110 60 -130 q60 -10 110 10 q40 30 30 120 q30 30 20 110 q-60 14 -120 0 q-60 14 -110 0z" fill="%s"/>' % (FLOOR + 80, sheet2))
	sc.fore('<path d="M690 %d q30 -60 0 -200 M760 %d q10 -80 30 -190 M690 %d q60 -20 120 0" %s/>' % (FLOOR + 76, FLOOR + 76, FLOOR - 20, folds))
	# 中间：一张盖着的长沙发，白布正在慢慢鼓起来
	low = "M330 %d q-10 -70 20 -100 q60 -20 130 -20 q70 0 130 20 q30 30 20 100" % (FLOOR + 110)
	sc.fore('<path d="M320 %d q-14 -60 20 -110 q50 -80 140 -96 q90 16 140 96 q34 50 20 110 q-40 12 -80 -6 q-40 14 -80 0 q-40 14 -80 0 q-30 10 -80 6z" fill="%s"/>' % (FLOOR + 112, sheet))
	sc.fore('<path d="M390 %d q10 -90 60 -150 M570 %d q-6 -90 -56 -150 M480 %d q6 -50 -2 -96" %s/>' % (FLOOR + 100, FLOOR + 100, FLOOR + 104, folds))
	# 布底下的一条黑缝
	sc.fore('<path d="M340 %d q140 12 280 0 l-6 8 q-134 10 -268 0z" fill="#06050a" opacity="0.8"/>' % (FLOOR + 106))
	sc.fore('<path d="%s" fill="none" stroke="#f4f0ff" stroke-width="3" stroke-dasharray="9 9" opacity="0.55"/>' % low)
	# 呼吸：一圈圈往上的弧线
	for k in range(3):
		w = 70 + k * 34
		sc.fore('<path d="M%d %d q%d -%d %d 0" stroke="#efeaff" stroke-width="%s" fill="none" opacity="%s" stroke-linecap="round"/>' % (480 - w, FLOOR - 92 - k * 24, w, 40 + k * 10, w * 2, _f(4 - k * 0.9), _f(0.6 - k * 0.15)))
	fglow(sc, 480, FLOOR - 40, 200, "#e4e6ff", 0.18)
	party(sc, 80, FLOOR + 200, 0.44, ("rabbit",), 0)
	party(sc, 890, FLOOR + 200, 0.44, ("ghost",), 0)
	return sc


@scene
def ev_guest_boss(sc=None):
	"""串门的礼物（16 §7）：门口一个系缎带的大盒子，金币从盒底漏出来；半开的门缝外面，两种颜色的眼睛：今晚有别的房子的东西也要来"""
	sc = Scene("any", 333, light=(480, 420), light_r=480, light_col="#ffd9a0")
	sc.add_far(door(690, FLOOR + 10, 1.05, 0.22, "#9fd8ff"))
	sc.beam([(690, FLOOR + 10), (722, FLOOR + 10), (860, 720), (640, 720)], 0.22)
	eyes_glow(sc, 700, FLOOR - 200, 18, 5, "#ff3b2a")
	eyes_glow(sc, 712, FLOOR - 120, 14, 4, "#8fe0ff")
	# 盒子：大，缎带是暗红色的，蝴蝶结垂下来一张卡片
	sc.shadow(420, FLOOR + 120, 190)
	sc.add(gift(420, FLOOR + 120, 2.1))
	sc.fore('<rect x="404" y="%d" width="32" height="%d" fill="#b0283a"/>' % (FLOOR + 120 - 202, 202))
	sc.fore('<rect x="314" y="%d" width="212" height="22" fill="#b0283a"/>' % (FLOOR + 120 - 96))
	sc.fore('<path d="M420 %d c-50 -70 -120 -60 -96 -16 c14 22 70 20 96 16z M420 %d c50 -70 120 -60 96 -16 c-14 22 -70 20 -96 16z" fill="#c8304a"/>' % (FLOOR + 120 - 200, FLOOR + 120 - 200))
	sc.fore('<path d="M420 %d l-30 70 M420 %d l26 74" stroke="#c8304a" stroke-width="10" stroke-linecap="round"/>' % (FLOOR + 120 - 200, FLOOR + 120 - 200))
	sc.fore('<g transform="translate(470 %d) rotate(12)"><rect width="74" height="50" fill="#efe3c8"/><path d="M10 16h54M10 26h44M10 36h50" stroke="#5a4a3a" stroke-width="2.5"/></g>' % (FLOOR - 70))
	sc.fore('<path d="M446 %d q20 4 30 16" stroke="#efe3c8" stroke-width="2" fill="none"/>' % (FLOOR - 90))
	# 金币：从盒子角上漏出来，一路撒到镜头前
	for (cx, cy, r) in ((300, 132, 13), (276, 150, 12), (250, 166, 14), (318, 158, 11), (220, 180, 12), (540, 140, 13), (566, 160, 12), (520, 168, 11), (600, 178, 14), (190, 200, 15), (640, 204, 13), (360, 176, 12)):
		sc.fore(coin(cx, FLOOR + cy, r))
		sc.glow(cx, FLOOR + cy, r * 2.4, "#ffd36a", 0.25)
	# 盒子缝里透出来的光
	sc.fore('<path d="M316 %d h208" stroke="#ffe7a8" stroke-width="3" opacity="0.8"/>' % (FLOOR + 120 - 160))
	sc.glow(420, FLOOR - 40, 150, "#ffe0a0", 0.35)
	party(sc, 40, FLOOR + 210, 0.46, ("moth", "hag"), 120)
	party(sc, 760, FLOOR + 210, 0.46, ("ghost", "rabbit"), 120)
	return sc
