"""怪物技能配置 · 本地服务

用法：
    python server.py              启动编辑器（自动打开浏览器）
    python server.py --no-browser 启动但不打开浏览器
    python server.py --export     只根据 JSON 重新生成 Markdown 导出

只依赖 Python 标准库。数据保存在 data/技能配置.json，
每次保存都会同步生成 技能配置_导出.md（给人和 Claude 阅读）。
元素 Tag 从 ../元素反应矩阵/data/元素反应.json 读取（只读）。
"""

import json
import os
import socket
import sys
import threading
import webbrowser
from datetime import datetime
from http.server import SimpleHTTPRequestHandler, ThreadingHTTPServer
from pathlib import Path

ROOT = Path(__file__).resolve().parent
DATA_FILE = ROOT / "data" / "技能配置.json"
EXPORT_FILE = ROOT / "技能配置_导出.md"
MATRIX_FILE = ROOT.parent / "元素反应矩阵" / "data" / "元素反应.json"
SAVE_LOCK = threading.Lock()

# 坐标约定：x 向右，y 向下；施法者在 (0,0)；生效范围按"朝上"（y 负方向）定义
ROT = {
    "上": lambda x, y: (x, y),
    "右": lambda x, y: (-y, x),
    "下": lambda x, y: (-x, -y),
    "左": lambda x, y: (y, -x),
}


def load_data():
    with open(DATA_FILE, encoding="utf-8") as f:
        return json.load(f)


def save_data(data):
    DATA_FILE.parent.mkdir(parents=True, exist_ok=True)
    if DATA_FILE.exists():
        DATA_FILE.with_suffix(".json.bak").write_bytes(DATA_FILE.read_bytes())
    tmp = DATA_FILE.with_suffix(".json.tmp")
    with open(tmp, "w", encoding="utf-8", newline="\n") as f:
        json.dump(data, f, ensure_ascii=False, indent=2)
        f.write("\n")
    os.replace(tmp, DATA_FILE)


def load_tags():
    """从元素反应矩阵读出所有 Tag：[{id, name, category, element, color}]。"""
    try:
        with open(MATRIX_FILE, encoding="utf-8") as f:
            m = json.load(f)
    except (FileNotFoundError, json.JSONDecodeError):
        return {"elements": [], "tags": []}
    elements, tags = [], []
    for el in m.get("elements", []):
        elements.append({"name": el.get("name"), "color": el.get("color", "#888")})
        for t in el.get("tags", []):
            tags.append({"id": t["id"], "name": t["name"], "category": t.get("category", "其他"),
                         "element": el.get("name"), "color": el.get("color", "#888")})
    return {"elements": elements, "tags": tags}


# ---------- 导出 ----------

def cell(text):
    return str(text if text is not None else "").replace("|", "／").replace("\r", "").replace("\n", "<br>").strip() or "—"


def default_cell(c):
    return (c.get("dmg") is None and c.get("tag", "default") == "default"
            and c.get("ground", "default") == "default" and not c.get("move"))


def cell_signature(c, tag_name):
    parts = []
    if c.get("dmg") is not None:
        parts.append(f"每段伤害 {c['dmg']}")
    tg = c.get("tag", "default")
    if tg != "default":
        parts.append("无元素" if not tg else f"元素 {tag_name(tg)}")
    gd = c.get("ground", "default")
    if gd != "default":
        parts.append("不生成地面" if not gd else f"生成 {tag_name(gd)}")
    if c.get("move"):
        mv = c["move"]
        dist = c.get("dist", 1)
        text = {"前": "沿施法方向推", "后": "朝施法者方向拉", "左": "向左推", "右": "向右推",
                "离中心": "推离中心", "向中心": "拉向中心"}.get(mv, mv)
        parts.append(f"{text} {dist} 格")
    return "，".join(parts)


def ascii_grid(points, marks, origin_char):
    """points: {(x,y): char}；以 (0,0) 为中心画出最小外框。"""
    xs = [p[0] for p in points] + [0]
    ys = [p[1] for p in points] + [0]
    r = max(1, max(abs(v) for v in xs + ys))
    rows = []
    for y in range(-r, r + 1):
        row = []
        for x in range(-r, r + 1):
            if (x, y) in points:
                row.append(points[(x, y)])
            elif (x, y) == (0, 0):
                row.append(origin_char)
            else:
                row.append(".")
        rows.append(" ".join(row))
    return rows


def hits_of(s):
    h = s.get("hits")
    return h if isinstance(h, list) and h else [s.get("damage", 0)]


def damage_text(s):
    h = hits_of(s)
    if len(h) == 1:
        return str(h[0])
    return f"{'+'.join(str(x) for x in h)}（{len(h)} 段，每段带一次元素）"


def skill_block(s, tag_name, w):
    t = s.get("target", {})
    mode = t.get("mode", "格子")
    area = s.get("area", {})
    kind = s.get("kind", "主动")
    w(f"#### {kind} · {s.get('name', '')}")
    w("")
    simple = (kind == "被动" and mode == "全场" and not sum(hits_of(s)) and not s.get("tag") and not s.get("ground"))
    if simple:
        w(s.get("effect") or "（还没写效果）")
        w("")
        for k, label in (("example", "例子"), ("note", "备注")):
            if s.get(k):
                w(f"**{label}：** {s[k]}")
                w("")
        return
    cost = s.get("cost", "免费")
    if cost == "心力":
        cost = f"{s.get('costAmount', 0)} 心力"
    if s.get("costNote"):
        cost += f"（{s['costNote']}）"
    w("| 消耗 | 类型 | 选点 | 伤害 | 元素攻击 | 生成地面 |")
    w("|---|---|---|---|---|---|")
    w(f"| {cell(cost)} | {cell(s.get('type'))} | {cell(mode)} | {cell(damage_text(s))} "
      f"| {cell(tag_name(s['tag']) if s.get('tag') else '无')} | {cell(tag_name(s['ground']) if s.get('ground') else '无')} |")
    w("")
    if s.get("effect"):
        w(f"**效果：** {s['effect']}")
        w("")

    if mode == "全场":
        w("范围：全场（见效果说明）。")
        w("")
    else:
        if mode == "格子":
            pts = {(c[0], c[1]): "o" for c in t.get("cells", [])}
            w("选点（`@` 施法者，`o` 可以选的格子；上下左右以施法者为准）：")
            w("")
            w("```")
            for line in ascii_grid(pts, {}, "@"):
                w(line)
            w("```")
            w("")
        elif mode == "方向":
            w("选点：选上下左右一个方向，范围从施法者算起。")
            w("")
        elif mode == "斜向":
            w("选点：选四个斜向（右上、右下、左下、左上）之一，范围从施法者算起。")
            w("")
        elif mode == "自身":
            w("选点：以施法者自己为中心。")
            w("")

        cells = area.get("cells", [])
        if not cells:
            w("生效范围：**空的**（这个技能现在打不到任何格子）。")
            w("")
            cells = None
        elif len(cells) == 1 and cells[0].get("x") == 0 and cells[0].get("y") == 0 and default_cell(cells[0]):
            w("生效范围：只有选中的这 1 格。" if mode == "格子" else "生效范围：只有施法者自己这 1 格。")
            w("")
            cells = None
        groups, pts = {}, {}
        letters = "abcdefghijklmnopqrstuvwxyz"
        for c in cells or []:
            if default_cell(c):
                ch = "X"
            else:
                sig = cell_signature(c, tag_name)
                if sig not in groups:
                    groups[sig] = letters[len(groups) % 26]
                ch = groups[sig]
            pts[(c["x"], c["y"])] = ch
    if mode == "格子" and cells is not None:
        # 以施法者为中心画一次示范：打正上方最近的可选格（没有就取第一个）
        tcells = t.get("cells", [])
        ups = sorted([c for c in tcells if c[0] == 0 and c[1] < 0], key=lambda c: -c[1])
        ex = ups[0] if ups else (tcells[0] if tcells else None)
        if ex:
            d = {(0, -1): "上", (0, 1): "下", (1, 0): "右", (-1, 0): "左"}.get(
                (0 if ex[0] == 0 else (1 if ex[0] > 0 else -1), 0 if ex[1] == 0 else (1 if ex[1] > 0 else -1)), "上")
            if ex[0] != 0 and ex[1] != 0 or not area.get("rotate", True):
                d = "上"
            board = {(c[0], c[1]): "o" for c in tcells}
            for (ax, ay), ch in pts.items():
                rx, ry = ROT[d](ax, ay)
                board[(ex[0] + rx, ex[1] + ry)] = ch
            board.pop((0, 0), None)
            w(f"示范：站在 `@`，打 ({ex[0]}, {ex[1]})（朝{d}）时的范围，`o` 是其他可选格：")
            w("")
            w("```")
            for line in ascii_grid(board, {}, "@"):
                w(line)
            w("```")
            w("")
    if mode != "全场" and cells is not None:
        origin = "@" if mode in ("方向", "斜向", "自身") else "+"
        if mode == "格子":
            head = "生效范围（以选中的格子为中心 `+`；**朝上 = 施法方向**，打其他方向时整体旋转）" if area.get("rotate", True) \
                else "生效范围（以选中的格子为中心 `+`，不随方向旋转）"
        elif mode == "方向":
            head = "生效范围（`@` 施法者；**朝上 = 选的方向**，整体旋转）"
        elif mode == "斜向":
            head = "生效范围（`@` 施法者；**朝右上 = 选的斜向**，转到其他斜向时整体旋转）"
        else:
            head = "生效范围（`@` 施法者，不旋转）"
        w(head + "：")
        w("")
        w("```")
        for line in ascii_grid(pts, {}, origin):
            w(line)
        w("```")
        w("")
        legend = ["`X` = 按技能默认值（上表的伤害和元素）"] if "X" in pts.values() else []
        legend += [f"`{ch}` = {sig}（其余按默认值）" for sig, ch in groups.items()]
        w("；".join(legend) + "。")
        w("")
    if s.get("example"):
        w(f"**例子：** {s['example']}")
        w("")
    if s.get("note"):
        w(f"**备注：** {s['note']}")
        w("")


def export_markdown(data):
    tags = {t["id"]: t["name"] for t in load_tags()["tags"]}

    def tag_name(tid):
        return tags.get(tid, f"<缺失:{tid}>")

    units = data.get("units", [])
    lines = []
    w = lines.append
    w("# 怪物技能配置（自动导出）")
    w("")
    w("> 由 `工具/怪物技能配置` 生成，**请勿手改**：改动请在编辑器里做，或直接改 `data/技能配置.json`。")
    w(f"> 导出时间：{datetime.now().strftime('%Y-%m-%d %H:%M:%S')}")
    w("")
    w("## 读图说明")
    w("")
    w("- 每格用一个字符表示，`.` 是空格子。上下左右以施法者为准。")
    w("- **选点**：`@` 是施法者，`o` 是能选的格子。射击类技能沿直线飞，会被路上第一个单位或障碍挡住。")
    w("- **生效范围**：画的是\"朝上施放\"时的样子，往其他方向施放时整体旋转（除非标明不旋转）。`+` 是选中的格子，`@` 是施法者。")
    w("- `X` 按技能的默认伤害和元素结算；字母格子有单独的设置，图下有说明。")
    w("- 每个技能标普攻、主动或被动，各几个可以自由配。")
    w("- 元素 Tag 的效果见[元素反应矩阵](../元素反应矩阵/元素反应_导出.md)。")
    w("")

    for side in ("我方", "敌人"):
        group = [u for u in units if u.get("side", "我方") == side]
        if not group:
            continue
        w(f"## {side}")
        w("")
        w("| 名字 | 元素 | 血量 | 移动 | 技能 | 定位 |")
        w("|---|---|---|---|---|---|")
        for u in group:
            sk = u.get("skills", [])
            parts = []
            for k in ("普攻", "主动", "被动"):
                ns = [x.get("name", "") for x in sk if x.get("kind", "主动") == k]
                if ns:
                    parts.append(f"{k}：" + "、".join(ns))
            names = "；".join(parts)
            w(f"| {cell(u.get('name'))} | {cell(u.get('element'))} | {cell(u.get('hp'))} | {cell(u.get('move'))} | {cell(names)} | {cell(u.get('role'))} |")
        w("")
        for u in group:
            w(f"### {u.get('name')}")
            w("")
            meta = [f"血量 {u.get('hp')}", f"移动 {u.get('move')}"]
            if u.get("element"):
                meta.insert(0, f"元素：{u['element']}")
            if u.get("source"):
                meta.append(f"设计来源：{u['source']}")
            w("；".join(meta) + "。")
            if u.get("role"):
                w("")
                w(f"**定位：** {u['role']}")
            w("")
            if u.get("note"):
                w(f"**备注：** {u['note']}")
                w("")
            for s in u.get("skills", []):
                skill_block(s, tag_name, w)
    with open(EXPORT_FILE, "w", encoding="utf-8", newline="\n") as f:
        f.write("\n".join(lines))


# ---------- HTTP ----------

class Handler(SimpleHTTPRequestHandler):
    def __init__(self, *args, **kwargs):
        super().__init__(*args, directory=str(ROOT), **kwargs)

    def log_message(self, fmt, *args):
        pass

    def end_headers(self):
        self.send_header("Cache-Control", "no-store")
        super().end_headers()

    def _send_json(self, obj, status=200):
        body = json.dumps(obj, ensure_ascii=False).encode("utf-8")
        self.send_response(status)
        self.send_header("Content-Type", "application/json; charset=utf-8")
        self.send_header("Content-Length", str(len(body)))
        self.end_headers()
        self.wfile.write(body)

    def do_GET(self):
        path = self.path.split("?")[0]
        if path == "/api/data":
            try:
                self._send_json(load_data())
            except FileNotFoundError:
                self._send_json({"version": 1, "rev": 0, "units": []})
            return
        if path == "/api/tags":
            self._send_json(load_tags())
            return
        if path in ("/", ""):
            self.path = "/index.html"
        super().do_GET()

    def do_POST(self):
        if self.path.split("?")[0] != "/api/data":
            self.send_error(404)
            return
        try:
            length = int(self.headers.get("Content-Length", 0))
            data = json.loads(self.rfile.read(length).decode("utf-8"))
            if not isinstance(data, dict) or not isinstance(data.get("units"), list):
                raise ValueError("数据格式不对")
            with SAVE_LOCK:
                try:
                    current = int(load_data().get("rev", 0))
                except FileNotFoundError:
                    current = 0
                if int(data.get("rev", 0)) != current:
                    self._send_json({"ok": False, "conflict": True,
                                     "error": "数据文件已经在别处被修改过，这个页面里的是旧数据"}, status=409)
                    return
                data["rev"] = current + 1
                save_data(data)
                export_markdown(data)
            self._send_json({"ok": True, "time": datetime.now().strftime("%H:%M:%S"), "rev": data["rev"]})
        except Exception as e:  # noqa: BLE001
            self._send_json({"ok": False, "error": str(e)}, status=400)


def free_port(start=8766):
    for port in range(start, start + 50):
        with socket.socket(socket.AF_INET, socket.SOCK_STREAM) as s:
            try:
                s.bind(("127.0.0.1", port))
                return port
            except OSError:
                continue
    raise RuntimeError("找不到可用端口")


def main():
    try:
        sys.stdout.reconfigure(encoding="utf-8", errors="replace")
    except Exception:  # noqa: BLE001
        pass
    if "--export" in sys.argv:
        export_markdown(load_data())
        print(f"已导出：{EXPORT_FILE}")
        return
    port = free_port()
    url = f"http://127.0.0.1:{port}/"
    server = ThreadingHTTPServer(("127.0.0.1", port), Handler)
    print(f"怪物技能配置已启动：{url}")
    print("关闭这个窗口即可停止。")
    if "--no-browser" not in sys.argv:
        threading.Timer(0.6, lambda: webbrowser.open(url)).start()
    try:
        server.serve_forever()
    except KeyboardInterrupt:
        pass


if __name__ == "__main__":
    main()
