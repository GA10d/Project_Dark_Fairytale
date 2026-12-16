"""元素反应矩阵 · 本地服务

用法：
    python server.py            启动编辑器（自动打开浏览器）
    python server.py --export   只根据 JSON 重新生成 Markdown 导出

只依赖 Python 标准库。数据保存在 data/元素反应.json，
每次保存都会同步生成 元素反应_导出.md（给人和 Claude 阅读）。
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
DATA_FILE = ROOT / "data" / "元素反应.json"
EXPORT_FILE = ROOT / "元素反应_导出.md"

CATEGORIES = ["攻击", "单位状态", "地面效果", "属性", "其他"]
SAVE_LOCK = threading.Lock()
CONSUME_TEXT = {"both": "两者", "a": "仅 {a}", "b": "仅 {b}", "none": "都不消耗"}


def load_data():
    with open(DATA_FILE, encoding="utf-8") as f:
        return json.load(f)


def save_data(data):
    DATA_FILE.parent.mkdir(parents=True, exist_ok=True)
    if DATA_FILE.exists():
        backup = DATA_FILE.with_suffix(".json.bak")
        backup.write_bytes(DATA_FILE.read_bytes())
    tmp = DATA_FILE.with_suffix(".json.tmp")
    with open(tmp, "w", encoding="utf-8", newline="\n") as f:
        json.dump(data, f, ensure_ascii=False, indent=2)
        f.write("\n")
    os.replace(tmp, DATA_FILE)


def category(t):
    """兼容旧数据：只有 layer 字段时推断类别。"""
    if t.get("category"):
        return t["category"]
    old = t.get("layer", "")
    if old in ("地面", "覆盖"):
        return "地面效果"
    return {"瞬时": "攻击", "单位状态": "单位状态"}.get(old, "其他")


def category_label(t):
    return category(t)


FX_TEXT = {"turn": "每回合", "stand": "单位站在上面", "passive": "持续效果", "note": "其他"}


def effects_text(t):
    """Tag 自身的文字效果条目；内置 Tag 用说明文字。兼容旧的 description 字段。"""
    if t.get("builtin"):
        return t.get("description", "")
    parts = [f["text"] if f.get("type") not in FX_TEXT or f.get("type") == "note" else f"{FX_TEXT[f['type']]}：{f['text']}"
             for f in t.get("effects", []) if f.get("text")]
    if not parts and t.get("description"):
        parts = [t["description"]]
    return "\n".join(parts)


def cell(text):
    """Markdown 表格单元格：去掉换行和竖线。"""
    return str(text or "").replace("|", "／").replace("\r", "").replace("\n", "<br>").strip() or "—"


def export_markdown(data):
    elements = data.get("elements", [])
    reactions = data.get("reactions", [])

    tag_name = {}
    by_cat = {c: [] for c in CATEGORIES}
    owners = {}  # 属性 id -> 带这个属性的 Tag 名字
    for el in elements:
        for t in el.get("tags", []):
            is_prop = category(t) == "属性"
            tag_name[t["id"]] = f"[{t['name']}]" if is_prop else t["name"]
            by_cat.setdefault(category(t), []).append(f"{tag_name[t['id']]}（{el['name']}）")
            for p in t.get("props", []):
                owners.setdefault(p, []).append(t["name"])

    def props_text(t):
        if category(t) == "属性":
            return ("拥有者：" + "、".join(owners.get(t["id"], []))) if owners.get(t["id"]) else "（还没有 Tag 带这个属性）"
        return "、".join(tag_name.get(p, p) for p in t.get("props", []))

    def name(tid):
        return tag_name.get(tid, f"<缺失:{tid}>")

    lines = []
    w = lines.append
    w("# 元素反应矩阵（自动导出）")
    w("")
    w(f"> 由 `工具/元素反应矩阵` 生成，**请勿手改**：改动请在编辑器里做，或直接改 `data/元素反应.json`。")
    w(f"> 导出时间：{datetime.now().strftime('%Y-%m-%d %H:%M:%S')}")
    w("")
    w("## 解析规则")
    w("")
    w("- 一个格子（连同站在上面的单位）身上的所有 Tag 放在一起看。新加入一个 Tag 时开始结算。")
    w("- 每一步找出所有**可触发**的反应：两个输入 Tag 都在场，且至少有一个是本次结算中新出现的；同一对 Tag 只会反应一次。")
    w("- 取**优先级数字最大**的反应执行：移除被消耗的输入，加入产物（产物算新出现，可以继续反应）。优先级相同时按列表顺序，并提示冲突。")
    w("- **属性**（写作 [可燃]、[导体]）：Tag 可以带属性。以属性为目标的反应，对所有带这个属性的 Tag 都成立（例：火攻＋[可燃] → 火焰，对高草、低草、荆棘都有效）。同一对 Tag 既有具体反应又有属性反应时，按优先级都可能触发；优先级相同时具体的先。")
    w("- **内置的「单位」「空地」**（元素「基础」）是兜底目标：「攻击＋单位」= 打到无状态单位上的效果，「攻击＋空地」= 落在空地上的效果。模拟时自动加入；「单位」永远不会被消耗，出现其他地面效果后「空地」自动消失。")
    w("- **攻击同时作用于单位和地面**（模拟器默认开）：格子上有单位时，一次攻击拆成两份，一份只和单位状态反应，一份只和地面效果等反应，各结算一次。")
    w("- 没有可触发的反应时结束。之后：同一 Tag 重复的合并为一个；一个格子只能有一种地面效果，新的替换旧的（可在模拟器里关闭）；「攻击」类 Tag 按自身效果结算后移除。")
    w("")

    w("## Tag 类别索引")
    w("")
    w("- **攻击**：攻击、爆炸这类一次性的效果，结算完就消失。火攻、水攻这类元素攻击 Tag 只代表“这一下带什么元素”，伤害数值和覆盖多少格由具体角色的技能决定，不写在矩阵里。")
    w("- **单位状态**：挂在敌人或队友身上。")
    w("- **地面效果**：留在格子上的地形。一个格子同时只有一种。")
    w("- **属性**：不是独立存在的东西，而是 Tag 的特性（可燃、导体……）。反应可以以属性为目标。")
    w("")
    w("| 类别 | Tag |")
    w("|---|---|")
    for c, names in by_cat.items():
        if names:
            w(f"| {c} | {cell('、'.join(names))} |")
    w("")

    w("## 元素与 Tag（单一属性）")
    w("")
    w("「自身效果」是 Tag 自己的文字条目（每回合 / 单位站在上面 / 持续效果 / 其他）。「打中 / 被…打中 / 遇到」类的条目就是下面的反应。")
    w("")
    for el in elements:
        w(f"### {el['name']}")
        if el.get("description"):
            w("")
            w(el["description"])
        w("")
        tags = el.get("tags", [])
        if not tags:
            w("（暂无 Tag）")
            w("")
            continue
        w("| Tag | 类别 | 属性 | 自身效果 | id |")
        w("|---|---|---|---|---|")
        for t in tags:
            w(f"| {cell(tag_name[t['id']])} | {cell(category_label(t))} | {cell(props_text(t))} | {cell(effects_text(t))} | `{t['id']}` |")
        w("")

    w("## 反应（按优先级从高到低）")
    w("")
    if not reactions:
        w("（暂无反应）")
    else:
        indexed = list(enumerate(reactions))
        indexed.sort(key=lambda p: (-int(p[1].get("priority", 0)), p[0]))
        w("| 优先级 | A | B | 消耗 | 产物 | 效果（自然语言） | 状态 | 备注 |")
        w("|---|---|---|---|---|---|---|---|")
        for _, r in indexed:
            a, b = name(r["a"]), name(r["b"])
            consume = CONSUME_TEXT.get(r.get("consume", "both"), "两者").format(a=a, b=b)
            products = "、".join(name(p) for p in r.get("products", [])) or "—"
            w(
                f"| {r.get('priority', 0)} | {cell(a)} | {cell(b)} | {cell(consume)} | {cell(products)} "
                f"| {cell(r.get('effect'))} | {cell(r.get('status'))} | {cell(r.get('note'))} |"
            )
    w("")

    # 覆盖率：按元素对统计已定义 / 全部组合
    w("## 覆盖率（按元素对）")
    w("")
    defined = set()
    for r in reactions:
        defined.add(tuple(sorted((r["a"], r["b"]))))
    w("| 元素 A | 元素 B | 已定义 / 全部 Tag 组合 |")
    w("|---|---|---|")
    for i, ea in enumerate(elements):
        for eb in elements[i:]:
            ta = [t["id"] for t in ea.get("tags", [])]
            tb = [t["id"] for t in eb.get("tags", [])]
            pairs = set()
            for x in ta:
                for y in tb:
                    pairs.add(tuple(sorted((x, y))))
            if not pairs:
                continue
            hit = len(pairs & defined)
            w(f"| {ea['name']} | {eb['name']} | {hit} / {len(pairs)} |")
    w("")

    with open(EXPORT_FILE, "w", encoding="utf-8", newline="\n") as f:
        f.write("\n".join(lines))


class Handler(SimpleHTTPRequestHandler):
    def __init__(self, *args, **kwargs):
        super().__init__(*args, directory=str(ROOT), **kwargs)

    def log_message(self, fmt, *args):  # 安静一点
        pass

    def _send_json(self, obj, status=200):
        body = json.dumps(obj, ensure_ascii=False).encode("utf-8")
        self.send_response(status)
        self.send_header("Content-Type", "application/json; charset=utf-8")
        self.send_header("Content-Length", str(len(body)))
        self.send_header("Cache-Control", "no-store")
        self.end_headers()
        self.wfile.write(body)

    def do_GET(self):
        if self.path.split("?")[0] == "/api/data":
            try:
                self._send_json(load_data())
            except FileNotFoundError:
                self._send_json({"version": 1, "elements": [], "reactions": []})
            return
        if self.path in ("/", ""):
            self.path = "/index.html"
        super().do_GET()

    def do_POST(self):
        if self.path.split("?")[0] != "/api/data":
            self.send_error(404)
            return
        try:
            length = int(self.headers.get("Content-Length", 0))
            data = json.loads(self.rfile.read(length).decode("utf-8"))
            if not isinstance(data, dict) or "elements" not in data or "reactions" not in data:
                raise ValueError("数据格式不对")
            with SAVE_LOCK:
                # 防止旧页面覆盖新数据：页面带着它加载时的 rev，文件已经更新过就拒绝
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


def free_port(start=8765):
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
    print(f"元素反应矩阵已启动：{url}")
    print("关闭这个窗口即可停止。")
    if "--no-browser" not in sys.argv:
        threading.Timer(0.6, lambda: webbrowser.open(url)).start()
    try:
        server.serve_forever()
    except KeyboardInterrupt:
        pass


if __name__ == "__main__":
    main()
