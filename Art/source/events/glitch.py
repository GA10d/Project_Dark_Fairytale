"""故障房的事件插画和门画（策划案 25 §7、§8）：程序画的报错窗口、控制台、占位图、缺失贴图。

和别的事件插画（kit.py / scenes.py 的剪纸剪影）不一样：这里故意画成"游戏没做完"的样子——
灰白模、洋红黑格子、等宽字、调试文字，再叠一层故障（RGB 错位、横向切片错开、扫描线、色块）。
窗口和按钮都是自己拼的通用样式，不照抄任何真实系统的界面。

用法：python3 Art/source/events/glitch.py
输出：Game/godot/assets/events/ev_gl_*.jpg（960×720）和 Game/godot/assets/doors/glitch.png（576×400）。
同样的代码永远画出同样的图（每张图一个固定种子）。
"""
import os
import random

from PIL import Image, ImageChops, ImageDraw, ImageFont

ROOT = os.path.abspath(os.path.join(os.path.dirname(__file__), "..", "..", ".."))
EV_DIR = os.path.join(ROOT, "Game", "godot", "assets", "events")
DOOR_DIR = os.path.join(ROOT, "Game", "godot", "assets", "doors")
W, H = 960, 720

CJK = "/usr/share/fonts/truetype/wqy/wqy-zenhei.ttc"
MONO = "/usr/share/fonts/truetype/dejavu/DejaVuSansMono.ttf"
MONO_B = "/usr/share/fonts/truetype/dejavu/DejaVuSansMono-Bold.ttf"

MAGENTA = (255, 0, 255)
CYAN = (0, 255, 255)
GREEN = (0, 255, 102)
BLACK = (0, 0, 0)
GREY = (150, 150, 155)


def font(size, mono=False, bold=False):
	path = (MONO_B if bold else MONO) if mono else CJK
	if not os.path.exists(path):
		path = CJK
	return ImageFont.truetype(path, size)


# ---------------------------------------------------------------- 基础画法
def checker(d, box, cell, a=MAGENTA, b=BLACK):
	x0, y0, x1, y1 = box
	for j, y in enumerate(range(y0, y1, cell)):
		for i, x in enumerate(range(x0, x1, cell)):
			d.rectangle([x, y, min(x + cell, x1) - 1, min(y + cell, y1) - 1], fill=a if (i + j) % 2 == 0 else b)


def grid(d, box, step, col, width=1):
	x0, y0, x1, y1 = box
	for x in range(x0, x1 + 1, step):
		d.line([x, y0, x, y1], fill=col, width=width)
	for y in range(y0, y1 + 1, step):
		d.line([x0, y, x1, y], fill=col, width=width)


def window(d, box, title, body=(32, 32, 36), bar=(70, 70, 78), title_col=(225, 225, 230), fsize=22):
	"""一个通用的窗口：灰色标题栏 + 右边一个 [x]"""
	x0, y0, x1, y1 = box
	d.rectangle([x0 + 8, y0 + 8, x1 + 8, y1 + 8], fill=(0, 0, 0))            # 硬阴影
	d.rectangle(box, fill=body, outline=(110, 110, 120), width=2)
	d.rectangle([x0, y0, x1, y0 + 38], fill=bar)
	d.text((x0 + 14, y0 + 7), title, font=font(fsize), fill=title_col)
	d.text((x1 - 44, y0 + 6), "[x]", font=font(22, mono=True), fill=title_col)


def button(d, box, label, hot=False):
	x0, y0, x1, y1 = box
	d.rectangle(box, fill=(80, 80, 88) if not hot else (110, 40, 120), outline=(190, 190, 200) if not hot else MAGENTA, width=2)
	f = font(22)
	tw = d.textlength(label, font=f)
	d.text(((x0 + x1 - tw) / 2, (y0 + y1) / 2 - 13), label, font=f, fill=(235, 235, 240))


def placeholder(d, box, label="[插画待补充]"):
	"""灰色占位图：大叉 + 一行字"""
	x0, y0, x1, y1 = box
	d.rectangle(box, fill=(200, 200, 204), outline=(120, 120, 126), width=4)
	d.line([x0, y0, x1, y1], fill=(150, 150, 156), width=5)
	d.line([x0, y1, x1, y0], fill=(150, 150, 156), width=5)
	f = font(46)
	tw = d.textlength(label, font=f)
	cx, cy = (x0 + x1) / 2, (y0 + y1) / 2
	d.rectangle([cx - tw / 2 - 18, cy - 36, cx + tw / 2 + 18, cy + 36], fill=(200, 200, 204))
	d.text((cx - tw / 2, cy - 27), label, font=f, fill=(90, 90, 96))


def whitebox_floor(d, rng, horizon=300, col=(118, 118, 124), line=(92, 92, 98)):
	"""透视的灰地面网格（像编辑器里的地面）"""
	d.rectangle([0, horizon, W, H], fill=col)
	vx = W / 2
	for i in range(-14, 15):
		d.line([vx + i * 22, horizon, vx + i * 150, H], fill=line, width=2)
	y = horizon
	k = 6
	while y < H:
		d.line([0, y, W, y], fill=line, width=2)
		k *= 1.28
		y += k


# ---------------------------------------------------------------- 故障后期
def glitch(img, rng, slices=6, split=4, blocks=10, scan=True):
	img = img.convert("RGB")
	# RGB 错位：红往左、蓝往右
	if split:
		r, g, b = img.split()
		r = ImageChops.offset(r, -split, 0)
		b = ImageChops.offset(b, split, 0)
		img = Image.merge("RGB", (r, g, b))
	# 横向切片错开
	for _ in range(slices):
		h = rng.randint(4, 34)
		y = rng.randint(0, img.height - h)
		dx = rng.choice([-1, 1]) * rng.randint(8, 60)
		band = img.crop((0, y, img.width, y + h))
		img.paste(ImageChops.offset(band, dx, 0), (0, y))
	d = ImageDraw.Draw(img)
	# 故障色块
	for _ in range(blocks):
		w, h = rng.randint(10, 120), rng.randint(3, 14)
		x, y = rng.randint(0, img.width - w), rng.randint(0, img.height - h)
		d.rectangle([x, y, x + w, y + h], fill=rng.choice([MAGENTA, CYAN, GREEN, BLACK]))
	# 扫描线
	if scan:
		over = Image.new("RGB", img.size, (0, 0, 0))
		od = ImageDraw.Draw(over)
		for y in range(0, img.height, 3):
			od.line([0, y, img.width, y], fill=(40, 40, 40))
		img = ImageChops.subtract(img, over)
	return img


def save(img, name):
	path = os.path.join(EV_DIR, name + ".jpg")
	img.convert("RGB").save(path, quality=90)
	print("wrote", path)


# ---------------------------------------------------------------- 8 张事件图
def ev_gl_todo():
	rng = random.Random(2501)
	img = Image.new("RGB", (W, H), (60, 60, 66))
	d = ImageDraw.Draw(img)
	grid(d, (0, 0, W, H), 40, (68, 68, 75))
	placeholder(d, (80, 90, 880, 600))
	d.text((92, 612), "TODO: ev_gl_todo.jpg  960×720", font=font(24, mono=True), fill=(220, 220, 225))
	d.text((92, 648), "// 美术还没画，先用占位图顶一下", font=font(24), fill=(110, 230, 130))
	# 左上角的标题标签
	d.rectangle([80, 40, 300, 80], fill=(255, 220, 80))
	d.text((92, 46), "[事件标题]", font=font(26), fill=(40, 30, 10))
	save(glitch(img, rng, slices=4, split=3, blocks=6), "ev_gl_todo")


def ev_gl_console():
	rng = random.Random(2502)
	img = Image.new("RGB", (W, H), (22, 20, 28))
	d = ImageDraw.Draw(img)
	grid(d, (0, 0, W, H), 48, (30, 28, 38))
	box = (70, 70, 890, 650)
	window(d, box, "~ console", body=(6, 8, 6), bar=(52, 52, 58))
	f = font(24, mono=True)
	lines = [
		("> load_room glitch", GREEN),
		("WARN  room 'glitch' has 0 textures", (230, 210, 80)),
		("WARN  room 'glitch' is not in door pool", (230, 210, 80)),
		("> spawn child", GREEN),
		("ERROR child.tscn: file not found", (255, 90, 90)),
		("> list relics --hidden", GREEN),
		("  r_gl_god  r_gl_noclip  r_gl_undo ...", (150, 220, 160)),
		("> set calm max", GREEN),
		("  calm = 10 / 10", (150, 220, 160)),
		("> give relic", GREEN),
		("", GREEN),
		("> ", GREEN),
	]
	y = 130
	for t, c in lines:
		d.text((100, y), t, font=f, fill=c)
		y += 38
	# 光标
	d.rectangle([134, y - 38 + 4, 148, y - 38 + 30], fill=GREEN)
	save(glitch(img, rng, slices=5, split=3, blocks=8), "ev_gl_console")


def ev_gl_error():
	rng = random.Random(2503)
	img = Image.new("RGB", (W, H), (40, 52, 70))
	d = ImageDraw.Draw(img)
	# 一串叠起来的报错窗口（越后面越暗）
	for k in range(7, 0, -1):
		x, y = 60 + k * 26, 40 + k * 22
		shade = 40 + 8 * (7 - k)
		window(d, (x, y, x + 560, y + 250), "错误", body=(shade + 30, shade + 30, shade + 36), bar=(shade + 10, shade + 10, shade + 22))
	x0, y0, x1, y1 = 250, 250, 860, 620
	window(d, (x0, y0, x1, y1), "游戏遇到了一个问题", body=(214, 214, 220), bar=(60, 62, 80))
	# 通用的感叹号图标
	d.ellipse([x0 + 34, y0 + 70, x0 + 104, y0 + 140], fill=(220, 60, 60))
	d.rectangle([x0 + 64, y0 + 84, x0 + 74, y0 + 114], fill=(255, 255, 255))
	d.rectangle([x0 + 64, y0 + 120, x0 + 74, y0 + 130], fill=(255, 255, 255))
	d.text((x0 + 128, y0 + 72), "游戏遇到了一个问题，需要关闭。", font=font(26), fill=(30, 30, 36))
	d.text((x0 + 128, y0 + 112), "我们对此引起的不便表示抱歉。", font=font(22), fill=(60, 60, 66))
	d.text((x0 + 128, y0 + 168), "错误代码：0xDREAM_NOT_FOUND", font=font(22), fill=(150, 30, 30))
	d.text((x0 + 128, y0 + 200), "at nightmare.gd:404", font=font(20, mono=True), fill=(90, 90, 100))
	button(d, (x0 + 24, y1 - 70, x0 + 214, y1 - 24), "发送错误报告", hot=True)
	button(d, (x0 + 230, y1 - 70, x0 + 380, y1 - 24), "不发送")
	button(d, (x0 + 396, y1 - 70, x0 + 586, y1 - 24), "查看详细信息")
	save(glitch(img, rng, slices=4, split=3, blocks=6), "ev_gl_error")


def seven_seg(d, x, y, s, digit_on, dim, lit):
	"""一个七段数码：digit_on 是亮着的段（a..g）"""
	segs = {
		"a": [(x + s * 0.15, y), (x + s * 0.85, y + s * 0.12)],
		"b": [(x + s * 0.88, y + s * 0.1), (x + s, y + s * 0.9)],
		"c": [(x + s * 0.88, y + s * 1.1), (x + s, y + s * 1.9)],
		"d": [(x + s * 0.15, y + s * 1.88), (x + s * 0.85, y + s * 2.0)],
		"e": [(x, y + s * 1.1), (x + s * 0.12, y + s * 1.9)],
		"f": [(x, y + s * 0.1), (x + s * 0.12, y + s * 0.9)],
		"g": [(x + s * 0.15, y + s * 0.94), (x + s * 0.85, y + s * 1.06)],
	}
	for k, (p0, p1) in segs.items():
		d.rectangle([p0, p1], fill=lit if k in digit_on else dim)


def ev_gl_clock():
	rng = random.Random(2504)
	img = Image.new("RGB", (W, H), (8, 8, 14))
	d = ImageDraw.Draw(img)
	# 窗外的月亮（占位：一个灰圆，上面写着 moon_placeholder）
	d.ellipse([720, 60, 860, 200], fill=(170, 170, 176))
	d.text((714, 206), "moon_placeholder", font=font(18, mono=True), fill=(120, 120, 130))
	# 钟：--:--（时间没读到，所有段都暗着，只有中间的横杠亮）
	d.rectangle([120, 220, 840, 520], fill=(18, 6, 8), outline=(70, 60, 66), width=6)
	dim, lit = (48, 14, 18), (255, 50, 70)
	xs = [170, 320, 520, 670]
	for x in xs:
		seven_seg(d, x, 260, 110, "g", dim, lit)
	d.rectangle([462, 310, 482, 330], fill=lit)
	d.rectangle([462, 410, 482, 430], fill=lit)
	d.text((130, 540), "now = OS.get_time()   # 读的是你电脑上的时间", font=font(24), fill=(110, 230, 130))
	d.text((130, 584), "if 0 <= hour <= 5: print(\"该睡觉了\")", font=font(24), fill=(110, 230, 130))
	save(glitch(img, rng, slices=6, split=5, blocks=8), "ev_gl_clock")


def ev_gl_save():
	rng = random.Random(2505)
	img = Image.new("RGB", (W, H), (26, 24, 32))
	d = ImageDraw.Draw(img)
	d.text((70, 40), "读取存档", font=font(40), fill=(230, 230, 235))
	slots = [("存档 1", "儿童房 · 第一晚", False), ("存档 2", "██▓ 孩子 ▒░ 妈妈 ███", True), ("存档 3", "— 空 —", False)]
	for i, (nm, sub, bad) in enumerate(slots):
		y = 120 + i * 180
		d.rectangle([70, y, 890, y + 150], fill=(44, 42, 52), outline=MAGENTA if bad else (90, 90, 100), width=3)
		tb = (90, y + 18, 290, y + 132)
		if bad:
			checker(d, tb, 19)
		elif i == 0:
			d.rectangle(tb, fill=(30, 40, 60))
			d.ellipse([210, y + 30, 250, y + 70], fill=(240, 220, 160))
			d.rectangle([110, y + 90, 270, y + 132], fill=(18, 22, 34))
		else:
			d.rectangle(tb, fill=(60, 60, 66))
		d.text((320, y + 22), nm, font=font(32), fill=(230, 230, 235))
		d.text((320, y + 70), sub, font=font(26), fill=(255, 120, 255) if bad else (170, 170, 180))
		if bad:
			# 读到一半的进度条，后半截是乱的
			bx, by = 320, y + 112
			d.rectangle([bx, by, bx + 540, by + 22], outline=(160, 160, 170), width=2)
			d.rectangle([bx + 3, by + 3, bx + 200, by + 19], fill=(120, 220, 140))
			for k in range(14):
				xx = bx + 205 + k * 24 + rng.randint(-4, 4)
				d.rectangle([xx, by + 3 + rng.randint(0, 6), xx + rng.randint(6, 20), by + 19], fill=rng.choice([MAGENTA, CYAN, GREEN, BLACK]))
			d.text((bx + 400, y + 22), "CRC ERROR", font=font(24, mono=True, bold=True), fill=(255, 80, 80))
	save(glitch(img, rng, slices=5, split=3, blocks=8), "ev_gl_save")


def ev_gl_dev_note():
	rng = random.Random(2506)
	img = Image.new("RGB", (W, H), (96, 96, 102))
	d = ImageDraw.Draw(img)
	d.rectangle([0, 0, W, 300], fill=(150, 150, 156))
	grid(d, (0, 0, W, 300), 60, (138, 138, 144))
	checker(d, (640, 60, 820, 220), 20)            # 墙上一块缺失贴图
	d.text((640, 228), "wallpaper.png ???", font=font(18, mono=True), fill=(60, 60, 66))
	whitebox_floor(d, rng)
	# 便签纸（稍微歪着）
	note = Image.new("RGBA", (520, 400), (0, 0, 0, 0))
	nd = ImageDraw.Draw(note)
	nd.rectangle([10, 14, 510, 396], fill=(0, 0, 0, 90))
	nd.rectangle([0, 0, 500, 382], fill=(250, 228, 110, 255))
	nd.rectangle([0, 0, 500, 40], fill=(238, 210, 80, 255))
	lines = ["// 这个房间本来不该被看见。", "// 如果你看到了这行字：", "//   对不起，也谢谢你", "//   一路玩到这里。", "// 拿点东西走吧。", "", "// TODO：发布前删掉这个房间"]
	y = 60
	for t in lines:
		nd.text((24, y), t, font=font(28), fill=(70, 50, 20) if "TODO" not in t else (190, 30, 30))
		y += 44
	note = note.rotate(-5, expand=True, resample=Image.BICUBIC)
	img.paste(note, (210, 250), note)
	save(glitch(img, rng, slices=4, split=3, blocks=6), "ev_gl_dev_note")


def ev_gl_runs():
	rng = random.Random(2507)
	img = Image.new("RGB", (W, H), (20, 22, 30))
	d = ImageDraw.Draw(img)
	window(d, (70, 50, 890, 670), "runs.log", body=(12, 14, 20), bar=(52, 54, 64))
	f = font(24, mono=True)
	fc = font(24)
	res = ["输了", "输了", "输了", "赢了", "输了", "输了", "赢了", "输了", "输了", "输了", "赢了"]
	y = 110
	for i, r in enumerate(res):
		fade = 70 + i * 14
		d.text((100, y), "run_%03d" % (i + 1), font=f, fill=(fade, fade, fade + 10))
		d.text((290, y), "第 %d 次 —— %s" % (i + 1, r), font=fc, fill=(fade, fade + (40 if r == "赢了" else 0), fade))
		y += 42
	d.rectangle([90, y - 4, 870, y + 36], fill=(60, 20, 70))
	d.text((100, y), "run_???", font=f, fill=(255, 140, 255))
	d.text((290, y), "第 ? 次 —— 进行中", font=fc, fill=(255, 180, 255))
	d.text((100, y + 52), "> 它都记得。", font=fc, fill=GREEN)
	save(glitch(img, rng, slices=6, split=4, blocks=9), "ev_gl_runs")


def mannequin(d, cx, base, s, col=(170, 170, 176)):
	"""T 字姿势的白模小人（正面）"""
	d.rectangle([cx - 10 * s, base - 90 * s, cx - 3 * s, base], fill=col)          # 腿
	d.rectangle([cx + 3 * s, base - 90 * s, cx + 10 * s, base], fill=col)
	d.rectangle([cx - 14 * s, base - 150 * s, cx + 14 * s, base - 88 * s], fill=col)  # 身子
	d.rectangle([cx - 70 * s, base - 146 * s, cx + 70 * s, base - 138 * s], fill=col)  # 平伸的手
	d.ellipse([cx - 11 * s, base - 176 * s, cx + 11 * s, base - 154 * s], fill=col)  # 头


def ev_gl_test():
	rng = random.Random(2508)
	img = Image.new("RGB", (W, H), (66, 68, 74))
	d = ImageDraw.Draw(img)
	whitebox_floor(d, rng, horizon=330)
	# 几个灰方块和一个白模小人，绿色碰撞框套着
	boxes = [(150, 430, 290, 560), (640, 400, 760, 500), (420, 520, 520, 610)]
	for b in boxes:
		d.rectangle(b, fill=(175, 175, 180), outline=(120, 120, 126), width=3)
		d.rectangle([b[0] + 14, b[1] - 10, b[2] + 14, b[3] - 10], outline=GREEN, width=2)   # 碰撞箱错位
	mannequin(d, 480, 470, 1.3)
	d.rectangle([380, 230, 580, 476], outline=GREEN, width=2)
	# 调试文字
	f = font(22, mono=True)
	dbg = ["[DEBUG] test_battle_01", "god_mode     : ON", "enemy_hp     : 1", "show_hitbox  : true", "fps          : 59.9", "build        : nightly-0000"]
	for i, t in enumerate(dbg):
		d.text((24, 20 + i * 30), t, font=f, fill=GREEN)
	d.text((24, 210), "这一场只是测试，别当真。", font=font(24), fill=(240, 240, 120))
	# 大大的 DEBUG 章
	stamp = Image.new("RGBA", (420, 140), (0, 0, 0, 0))
	sd = ImageDraw.Draw(stamp)
	sd.rectangle([4, 4, 416, 136], outline=(255, 60, 60, 230), width=8)
	sd.text((40, 18), "DEBUG", font=font(100, mono=True, bold=True), fill=(255, 60, 60, 230))
	stamp = stamp.rotate(12, expand=True, resample=Image.BICUBIC)
	img.paste(stamp, (470, 34), stamp)
	save(glitch(img, rng, slices=5, split=4, blocks=8), "ev_gl_test")


# ---------------------------------------------------------------- 门画
def door():
	rng = random.Random(2500)
	DW, DH = 576, 400
	img = Image.new("RGB", (DW, DH), (120, 120, 126))
	d = ImageDraw.Draw(img)
	# 墙：灰白模网格；踢脚线；地面
	grid(d, (0, 0, DW, 320), 32, (108, 108, 114))
	d.rectangle([0, 300, DW, 320], fill=(90, 90, 96))
	d.rectangle([0, 320, DW, DH], fill=(80, 80, 86))
	for x in range(-400, DW + 400, 48):
		d.line([DW / 2 + (x - DW / 2) * 0.35, 320, x, DH], fill=(70, 70, 76), width=2)
	# 门：灰色门框 + 缺失贴图的门板
	d.rectangle([196, 24, 380, 316], fill=(150, 150, 156))
	checker(d, (212, 40, 364, 316), 19)
	d.ellipse([336, 170, 352, 186], fill=(200, 200, 206))
	# 地上的光（门缝里透出来的洋红）
	d.polygon([(212, 320), (364, 320), (430, DH), (150, DH)], fill=(110, 40, 120))
	# 乱码字
	f = font(22, mono=True)
	d.text((16, 14), "ERR_TEXTURE_MISSING", font=f, fill=(255, 90, 255))
	d.text((16, 40), "door_glitch.png ▓▒░ 0x0000", font=font(18), fill=(0, 230, 230))
	d.text((400, 260), "未完成的房间", font=font(26), fill=(240, 240, 244))
	d.text((400, 292), "▒▓█ ?? █▓▒", font=font(20), fill=(255, 90, 255))
	img = glitch(img, rng, slices=6, split=4, blocks=7)
	img.convert("RGBA").save(os.path.join(DOOR_DIR, "glitch.png"))
	print("wrote", os.path.join(DOOR_DIR, "glitch.png"))


if __name__ == "__main__":
	for fn in [ev_gl_todo, ev_gl_console, ev_gl_error, ev_gl_clock, ev_gl_save, ev_gl_dev_note, ev_gl_runs, ev_gl_test, door]:
		fn()
