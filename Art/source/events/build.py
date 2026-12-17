"""出事件插画：python3 Art/source/events/build.py [事件 id ...] [--sheet 路径]
SVG → PNG（rsvg-convert）→ JPG 960×720（ImageMagick，质量 86）→ Game/godot/assets/events/<id>.jpg。
--sheet：另外拼一张缩略图总览（自查用）。需要 librsvg2-bin 和 imagemagick，系统里要有文泉驿正黑（图里的手写字）。"""
import os
import subprocess
import sys
import tempfile

HERE = os.path.dirname(os.path.abspath(__file__))
sys.path.insert(0, HERE)
from scenes import SCENES  # noqa: E402

OUT = os.path.normpath(os.path.join(HERE, "../../../Game/godot/assets/events"))


def build(ids, sheet=None):
	os.makedirs(OUT, exist_ok=True)
	tmp = tempfile.mkdtemp()
	done = []
	for id_ in ids:
		sc = SCENES[id_]()
		svg = os.path.join(tmp, id_ + ".svg")
		png = os.path.join(tmp, id_ + ".png")
		sc.save(svg)
		subprocess.run(["rsvg-convert", svg, "-o", png], check=True)
		jpg = os.path.join(OUT, id_ + ".jpg")
		subprocess.run(["convert", png, "-quality", "86", "-sampling-factor", "4:2:0", "-strip", jpg], check=True)
		done.append(jpg)
		print("art", id_)
	if sheet:
		subprocess.run(["montage"] + done + ["-tile", "4x", "-geometry", "320x240+4+4", "-background", "#111", "-title", "", sheet], check=True)
		print("sheet", sheet)


if __name__ == "__main__":
	args = sys.argv[1:]
	sheet = None
	if "--sheet" in args:
		i = args.index("--sheet")
		sheet = args[i + 1]
		del args[i:i + 2]
	build(args or sorted(SCENES), sheet)
