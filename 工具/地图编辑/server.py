"""地图编辑 · 本地服务

用法：
    python server.py              启动编辑器（自动打开浏览器）
    python server.py --no-browser 启动但不打开浏览器
    python server.py --export     只重新生成 地图_导出.md

只依赖 Python 标准库。地图就是游戏读的文件：
    Game/godot/data/maps/<id>.json   一张地图一个文件，各自带 rev
    Game/godot/data/campaign.json    出场顺序
    Game/godot/data/map_legend.json  地图字符（只读）
敌人种类读自 ../怪物技能配置/data/技能配置.json（只读）。
地形颜色参考 ../元素反应矩阵/data/元素反应.json（只读）。
删除的地图移到 _trash/，不会真删。
"""

import hashlib
import json
import os
import re
import shutil
import socket
import sys
import threading
import webbrowser
from datetime import datetime
from http.server import SimpleHTTPRequestHandler, ThreadingHTTPServer
from pathlib import Path
from urllib.parse import parse_qs, urlparse

ROOT = Path(__file__).resolve().parent
REPO = ROOT.parent.parent
GAME = REPO / "Game" / "godot"
DATA = GAME / "data"
MAPS_DIR = DATA / "maps"
LEGEND_FILE = DATA / "map_legend.json"
CAMPAIGN_FILE = DATA / "campaign.json"
SKILL_FILE = ROOT.parent / "怪物技能配置" / "data" / "技能配置.json"
MATRIX_FILE = ROOT.parent / "元素反应矩阵" / "data" / "元素反应.json"
TRASH = ROOT / "_trash"
EXPORT_FILE = ROOT / "地图_导出.md"
GODOT_EXE = "F:/Godot/Godot_v4.8-stable_win64.exe/Godot_v4.8-stable_win64.exe"

SAVE_LOCK = threading.Lock()
ID_RE = re.compile(r"^[a-z0-9_]{1,64}$")
# 新字段插入时参考的顺序；已有文件里的字段顺序永远保持不变
CANON = ["schema", "rev", "id", "room", "title", "sub", "goal", "rounds", "motto", "motto_sub",
         "music_base", "map", "enemies", "waves", "target_count", "props"]
GOALS = {"sweep": "全歼", "survive": "生存", "guard": "守护"}


class Conflict(Exception):
    pass


# ---------- 读写 ----------

def read_json(path):
    with open(path, encoding="utf-8") as f:
        return json.load(f)


def dumps(obj):
    return json.dumps(obj, ensure_ascii=False, indent=1) + "\n"


def _allowed(path):
    p = Path(path).resolve()
    if p == CAMPAIGN_FILE.resolve() or p == EXPORT_FILE.resolve():
        return True
    for d in (MAPS_DIR, TRASH):
        if p.parent == d.resolve() or d.resolve() in p.parents:
            return True
    return False


def write_text(path, text):
    """唯一的写文件入口：只允许 maps/、campaign.json、_trash/ 和导出文件。"""
    path = Path(path)
    if not _allowed(path):
        raise PermissionError(f"不允许写这个位置：{path}")
    path.parent.mkdir(parents=True, exist_ok=True)
    tmp = path.with_name(path.name + ".tmp")
    with open(tmp, "w", encoding="utf-8", newline="\n") as f:
        f.write(text)
    os.replace(tmp, path)


def to_trash(path, tag):
    TRASH.mkdir(parents=True, exist_ok=True)
    stamp = datetime.now().strftime("%Y%m%d-%H%M%S")
    dest = TRASH / f"{path.stem}.{tag}.{stamp}.json"
    n = 1
    while dest.exists():
        n += 1
        dest = TRASH / f"{path.stem}.{tag}.{stamp}-{n}.json"
    if not _allowed(dest):
        raise PermissionError("垃圾箱路径不对")
    shutil.move(str(path), str(dest))
    return dest


def map_path(mid):
    if not isinstance(mid, str) or not ID_RE.match(mid):
        raise ValueError(f"地图 id 只能用小写字母、数字、下划线：{mid!r}")
    p = (MAPS_DIR / f"{mid}.json").resolve()
    if p.parent != MAPS_DIR.resolve():
        raise ValueError("地图 id 不对")
    return p


def rev_of(d):
    try:
        return int(d.get("rev", 0))
    except (TypeError, ValueError):
        return 0


def _canon_index(k):
    return CANON.index(k) if k in CANON else None


def ordered(new, old_keys):
    """按旧文件的字段顺序排列；新字段按 CANON 插到合适的位置，未知字段放最后。"""
    keys = [k for k in old_keys if k in new]
    for k in new:
        if k in keys:
            continue
        ci = _canon_index(k)
        if ci is None:
            keys.append(k)
            continue
        pos = 0
        for i, kk in enumerate(keys):
            ki = _canon_index(kk)
            if ki is not None and ki < ci:
                pos = i + 1
        keys.insert(pos, k)
    out = {k: new[k] for k in keys}
    if isinstance(out.get("enemies"), list):
        es = []
        for e in out["enemies"]:
            if isinstance(e, dict):
                head = {k: e[k] for k in ("kind", "pos") if k in e}
                head.update({k: v for k, v in e.items() if k not in head})
                es.append(head)
            else:
                es.append(e)
        out["enemies"] = es
    return out


def check_shape(m):
    if not isinstance(m, dict):
        raise ValueError("地图数据格式不对")
    rows = m.get("map")
    if not isinstance(rows, list) or not rows or not all(isinstance(r, str) for r in rows):
        raise ValueError("map 必须是非空的字符串数组")
    if not isinstance(m.get("enemies", []), list):
        raise ValueError("enemies 必须是数组")
    for k in ("waves", "target_count", "props"):
        if k in m and not isinstance(m[k], dict):
            raise ValueError(f"{k} 必须是对象")


def save_map(m, force=False, create=False):
    """保存一张地图。返回 (rev, changed)。rev 不一致抛 Conflict。"""
    check_shape(m)
    mid = m.get("id")
    path = map_path(mid)
    with SAVE_LOCK:
        old = read_json(path) if path.exists() else None
        if create and old is not None:
            raise FileExistsError(f"已经有叫 {mid} 的地图了")
        cur = rev_of(old) if old else 0
        if old is not None and not force and rev_of(m) != cur:
            raise Conflict(cur)
        body = {k: v for k, v in m.items() if k != "rev"}
        old_body = {k: v for k, v in old.items() if k != "rev"} if old else None
        if old_body is not None and body == old_body and not force:
            return cur, False          # 内容没变：不写文件，rev 不动
        body["rev"] = cur + 1
        if "schema" not in body:
            body["schema"] = 1
        out = ordered(body, list(old.keys()) if old else [])
        if old is not None:
            # 上一版留一份，强制覆盖后还能找回
            write_text(TRASH / "_last" / f"{mid}.json", dumps(old))
        write_text(path, dumps(out))
        return out["rev"], True


def list_ids():
    if not MAPS_DIR.exists():
        return []
    return sorted(p.stem for p in MAPS_DIR.glob("*.json") if ID_RE.match(p.stem))


def load_legend():
    try:
        lg = read_json(LEGEND_FILE)
    except (FileNotFoundError, json.JSONDecodeError):
        lg = {}
    # 地形名 → 元素颜色（矩阵里同名的地面 Tag），只用来上色
    colors = {}
    try:
        mx = read_json(MATRIX_FILE)
        for el in mx.get("elements", []):
            colors.setdefault(el.get("name"), el.get("color", "#888"))
            for t in el.get("tags", []):
                colors[t.get("name")] = el.get("color", "#888")
    except (FileNotFoundError, json.JSONDecodeError):
        pass
    return {"legend": lg, "tag_colors": colors}


def load_enemies():
    try:
        d = read_json(SKILL_FILE)
    except (FileNotFoundError, json.JSONDecodeError):
        return []
    out = []
    for u in d.get("units", []):
        if u.get("side") != "敌人":
            continue
        uid = str(u.get("id", ""))
        kind = uid[2:] if uid.startswith("u_") else uid
        out.append({"kind": kind, "id": uid, "name": u.get("name", kind), "element": u.get("element", ""),
                    "hp": u.get("hp"), "move": u.get("move")})
    return out


def campaign_text():
    try:
        return CAMPAIGN_FILE.read_text(encoding="utf-8")
    except FileNotFoundError:
        return '{"schema": 1, "demo": []}'


def campaign_hash(text):
    return hashlib.sha1(text.encode("utf-8")).hexdigest()[:12]


def load_campaign():
    t = campaign_text()
    return {"data": json.loads(t), "hash": campaign_hash(t)}


def save_campaign(data, base, force=False):
    if not isinstance(data, dict):
        raise ValueError("campaign 格式不对")
    for k, v in data.items():
        if k != "schema" and not (isinstance(v, list) and all(isinstance(x, str) for x in v)):
            raise ValueError(f"campaign.{k} 必须是地图 id 数组")
    with SAVE_LOCK:
        t = campaign_text()
        if not force and base != campaign_hash(t):
            raise Conflict(campaign_hash(t))
        old = json.loads(t)
        if old == data and list(old.keys()) == list(data.keys()):
            return campaign_hash(t), False
        out = ordered(data, list(old.keys()))
        text = dumps(out)
        write_text(CAMPAIGN_FILE, text)
        return campaign_hash(text), True


def campaign_replace(fn):
    """在 campaign 的每个列表上做修改（删除 / 改名地图时用）。返回是否改了。"""
    with SAVE_LOCK:
        t = campaign_text()
        data = json.loads(t)
        changed = False
        for k, v in data.items():
            if isinstance(v, list):
                nv = fn(v)
                if nv != v:
                    data[k] = nv
                    changed = True
        if changed:
            write_text(CAMPAIGN_FILE, dumps(data))
        return changed


# ---------- 校验（和页面上的规则一致，导出时用） ----------

def validate(m, legend, enemy_kinds=None):
    errs = []
    rows = m.get("map") or []
    if not rows:
        return ["地图是空的"]
    w = len(rows[0])
    if any(len(r) != w for r in rows):
        errs.append("每一行长度不一样")
    block = legend.get("block", "#")
    floor = legend.get("floor", ".")
    spawn = legend.get("spawn", "S")
    deploy = legend.get("deploy", "P")
    guard = legend.get("guard", "G")
    known = {block, floor, spawn, deploy, guard, *legend.get("ground", {}).keys()}
    count = {}
    bad = set()
    for r in rows:
        for ch in r:
            count[ch] = count.get(ch, 0) + 1
            if ch not in known:
                bad.add(ch)
    if bad:
        errs.append("legend 里没有的字符：" + " ".join(sorted(bad)))
    if count.get(deploy, 0) < 3:
        errs.append(f"部署格只有 {count.get(deploy, 0)} 个（至少 3 个）")
    goal = m.get("goal", "sweep")
    if goal in ("survive", "guard") and not count.get(spawn):
        errs.append(f"{goal} 需要出生点")
    if goal == "guard" and not count.get(guard):
        errs.append("guard 需要守护目标")
    if goal in ("survive", "guard") and int(m.get("rounds") or 0) <= 0:
        errs.append(f"{goal} 需要回合数 rounds > 0")
    if goal not in GOALS:
        errs.append(f"goal 不认识：{goal}")
    waves = m.get("waves") or {}
    if any(waves.values()) and not count.get(spawn):
        errs.append("有增援波次但没有出生点")
    seen = set()
    for e in m.get("enemies", []):
        try:
            x, y = int(e["pos"][0]), int(e["pos"][1])
        except (KeyError, IndexError, TypeError, ValueError):
            errs.append(f"敌人位置格式不对：{e}")
            continue
        if not (0 <= y < len(rows) and 0 <= x < len(rows[y])):
            errs.append(f"敌人 {e.get('kind')} 在地图外 ({x},{y})")
            continue
        ch = rows[y][x]
        if ch in (block, deploy, guard):
            what = {block: "障碍", deploy: "部署格", guard: "守护目标"}[ch]
            errs.append(f"敌人 {e.get('kind')} 放在{what}上 ({x},{y})")
        if (x, y) in seen:
            errs.append(f"两个敌人叠在 ({x},{y})")
        seen.add((x, y))
        if enemy_kinds is not None and e.get("kind") not in enemy_kinds:
            errs.append(f"未知敌人：{e.get('kind')}")
    if enemy_kinds is not None:
        for r, ks in waves.items():
            for k in ks:
                if k not in enemy_kinds:
                    errs.append(f"第 {r} 回合增援里有未知敌人：{k}")
    for key in (m.get("props") or {}):
        try:
            x, y = (int(v) for v in key.split(","))
            if rows[y][x] != block:
                errs.append(f"家具 {key} 不在障碍格上")
        except (ValueError, IndexError):
            errs.append(f"家具坐标不对：{key}")
    return errs


# ---------- 导出 ----------

def cell(text):
    return str(text if text is not None else "").replace("|", "／").replace("\r", "").replace("\n", "<br>").strip() or "—"


def enemy_letters(kinds):
    """每种敌人一个小写字母（首字母，冲突时顺延）。敌人图里只留 # P S G，小写字母不会撞。"""
    used, out = set(), {}
    for k in kinds:
        for ch in (str(k).lower() + "abcdefghijklmnopqrstuvwxyz"):
            if ch.isalpha() and ch not in used:
                used.add(ch)
                out[k] = ch
                break
    return out


def export_markdown():
    lg = load_legend()["legend"]
    enemies = load_enemies()
    names = {e["kind"]: e["name"] for e in enemies}
    kinds = set(names)
    camp = load_campaign()["data"]
    ids = list_ids()
    maps = {}
    for mid in ids:
        try:
            maps[mid] = read_json(MAPS_DIR / f"{mid}.json")
        except (json.JSONDecodeError, OSError) as ex:
            maps[mid] = {"id": mid, "_error": str(ex)}
    ground = lg.get("ground", {})
    char_name = {lg.get("block", "#"): "障碍", lg.get("floor", "."): "空地", lg.get("spawn", "S"): "出生点",
                 lg.get("deploy", "P"): "部署格", lg.get("guard", "G"): "守护目标", **ground}

    lines = []
    w = lines.append
    w("# 地图（自动导出）")
    w("")
    w("> 由 `工具/地图编辑` 生成，**请勿手改**：改地图请用编辑器，或直接改 `Game/godot/data/maps/<id>.json`。")
    w(f"> 导出时间：{datetime.now().strftime('%Y-%m-%d %H:%M:%S')}")
    w("")
    w("## 出场顺序")
    w("")
    for k, v in camp.items():
        if isinstance(v, list):
            w(f"- **{k}**：" + (" → ".join(f"`{x}`" + ("" if x in maps else "（缺文件）") for x in v) or "（空）"))
    loose = [x for x in ids if not any(isinstance(v, list) and x in v for v in camp.values())]
    if loose:
        w(f"- 未编入：" + "、".join(f"`{x}`" for x in loose))
    w("")
    w("## 字符")
    w("")
    w("| 字符 | 含义 |")
    w("|---|---|")
    for ch, nm in char_name.items():
        w(f"| `{ch}` | {cell(nm)} |")
    w("")
    w("敌人图里：小写字母是敌人（见每张图下的说明），其余格子同地形图，地形只保留障碍 `#`、部署 `P`、出生 `S`、守护 `G`。")
    w("")

    order = [x for v in camp.values() if isinstance(v, list) for x in v if x in maps]
    order = list(dict.fromkeys(order)) + [x for x in ids if x not in order]
    for mid in order:
        m = maps[mid]
        w(f"## {mid}")
        w("")
        if "_error" in m:
            w(f"读不出来：{m['_error']}")
            w("")
            continue
        rows = m.get("map") or []
        h = len(rows)
        wd = max((len(r) for r in rows), default=0)
        goal = m.get("goal", "sweep")
        goal_text = GOALS.get(goal, goal)
        if goal in ("survive", "guard"):
            goal_text += f" {m.get('rounds', 0)} 回合"
        w("| 房间 | 标题 | 副标题 | 目标 | 大字 | 小字 | 音乐 | 尺寸 |")
        w("|---|---|---|---|---|---|---|---|")
        w(f"| {cell(m.get('room'))} | {cell(m.get('title'))} | {cell(m.get('sub'))} | {cell(goal_text)} "
          f"| {cell(m.get('motto'))} | {cell(m.get('motto_sub'))} | {cell(m.get('music_base'))} | {wd}×{h} |")
        w("")
        es = m.get("enemies", [])
        letters = enemy_letters(list(dict.fromkeys([e.get("kind") for e in es] + list(names))))
        epos = {}
        for e in es:
            try:
                epos[(int(e["pos"][0]), int(e["pos"][1]))] = letters.get(e.get("kind"), "?")
            except (KeyError, IndexError, TypeError, ValueError):
                pass
        keep = {lg.get("block", "#"), lg.get("deploy", "P"), lg.get("spawn", "S"), lg.get("guard", "G")}
        head = "   " + " ".join(str(x % 10) for x in range(wd))
        w("```")
        w(f"{'地形':<{len(head) - 2}}     敌人")
        w(f"{head}     {head}")
        for y, r in enumerate(rows):
            left = " ".join(r)
            right = " ".join(epos.get((x, y), ch if ch in keep else ".") for x, ch in enumerate(r))
            w(f"{y:>2} {left:<{wd * 2 - 1}}     {y:>2} {right}")
        w("```")
        w("")
        if es:
            cnt = {}
            for e in es:
                cnt[e.get("kind")] = cnt.get(e.get("kind"), 0) + 1
            w("初始敌人：" + "，".join(f"`{letters.get(k, '?')}` {names.get(k, k)}（{k}）×{n}" for k, n in cnt.items()) + "。")
            w("")
        waves = m.get("waves") or {}
        tc = m.get("target_count") or {}
        rounds = sorted({*waves.keys(), *tc.keys()}, key=lambda s: int(s) if str(s).isdigit() else 0)
        if rounds:
            w("| 回合 | 增援（回合末从出生点钻出） | 场上目标数 |")
            w("|---|---|---|")
            for r in rounds:
                ws = "、".join(names.get(k, k) for k in waves.get(r, [])) or "—"
                w(f"| {r} | {cell(ws)} | {cell(tc.get(r))} |")
            w("")
        if m.get("props"):
            w("固定家具：" + "，".join(f"({k}) {v}" for k, v in m["props"].items()) + "。")
            w("")
        errs = validate(m, lg, kinds)
        if errs:
            w("**校验问题：** " + "；".join(errs) + "。")
            w("")
    write_text(EXPORT_FILE, "\n".join(lines))


def try_export():
    try:
        export_markdown()
    except Exception as e:  # noqa: BLE001  导出失败不影响保存
        print("导出失败：", e)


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

    def _body(self):
        length = int(self.headers.get("Content-Length", 0))
        return json.loads(self.rfile.read(length).decode("utf-8")) if length else {}

    def do_GET(self):
        u = urlparse(self.path)
        q = parse_qs(u.query)
        try:
            if u.path == "/api/maps":
                out = []
                for mid in list_ids():
                    try:
                        m = read_json(MAPS_DIR / f"{mid}.json")
                        out.append({"id": mid, "title": m.get("title", ""), "room": m.get("room", ""),
                                    "goal": m.get("goal", ""), "map": m.get("map", []), "rev": rev_of(m)})
                    except (json.JSONDecodeError, OSError) as ex:
                        out.append({"id": mid, "error": str(ex), "map": []})
                return self._send_json(out)
            if u.path == "/api/map":
                mid = (q.get("id") or [""])[0]
                p = map_path(mid)
                if not p.exists():
                    return self._send_json({"ok": False, "error": f"没有地图 {mid}"}, 404)
                m = read_json(p)
                m.setdefault("rev", 0)
                return self._send_json(m)
            if u.path == "/api/legend":
                return self._send_json(load_legend())
            if u.path == "/api/enemies":
                return self._send_json(load_enemies())
            if u.path == "/api/campaign":
                return self._send_json(load_campaign())
            if u.path == "/api/info":
                return self._send_json({"godot": GODOT_EXE, "project": GAME.as_posix()})
        except ValueError as e:
            return self._send_json({"ok": False, "error": str(e)}, 400)
        if u.path in ("/", ""):
            self.path = "/index.html"
        super().do_GET()

    def do_POST(self):
        path = urlparse(self.path).path
        now = datetime.now().strftime("%H:%M:%S")
        try:
            b = self._body()
            if path == "/api/map":
                rev, changed = save_map(b.get("map"), force=bool(b.get("force")))
                if changed:
                    try_export()
                return self._send_json({"ok": True, "rev": rev, "changed": changed, "time": now})
            if path == "/api/new":
                m = b.get("map") or {}
                m.pop("rev", None)
                rev, _ = save_map(m, create=True)
                try_export()
                return self._send_json({"ok": True, "id": m["id"], "rev": rev})
            if path == "/api/copy":
                src, dst = map_path(b.get("from")), map_path(b.get("to"))
                if dst.exists():
                    raise FileExistsError(f"已经有叫 {b.get('to')} 的地图了")
                m = read_json(src)
                m.pop("rev", None)
                m["id"] = b["to"]
                rev, _ = save_map(ordered(m, list(read_json(src).keys())), create=True)
                try_export()
                return self._send_json({"ok": True, "id": b["to"], "rev": rev})
            if path == "/api/rename":
                src, dst = map_path(b.get("from")), map_path(b.get("to"))
                if dst.exists():
                    raise FileExistsError(f"已经有叫 {b.get('to')} 的地图了")
                with SAVE_LOCK:
                    m = read_json(src)
                    if not b.get("force") and rev_of(b) != rev_of(m):
                        raise Conflict(rev_of(m))
                    m["id"] = b["to"]
                    m["rev"] = rev_of(m) + 1
                    write_text(dst, dumps(ordered(m, list(m.keys()))))
                    trashed = to_trash(src, "renamed")
                camp = campaign_replace(lambda v: [b["to"] if x == b["from"] else x for x in v])
                try_export()
                return self._send_json({"ok": True, "id": b["to"], "rev": m["rev"], "campaign_changed": camp,
                                        "trash": trashed.name})
            if path == "/api/delete":
                p = map_path(b.get("id"))
                if not p.exists():
                    raise FileNotFoundError(f"没有地图 {b.get('id')}")
                with SAVE_LOCK:
                    trashed = to_trash(p, "deleted")
                camp = campaign_replace(lambda v: [x for x in v if x != b["id"]])
                try_export()
                return self._send_json({"ok": True, "trash": trashed.name, "campaign_changed": camp})
            if path == "/api/campaign":
                h, changed = save_campaign(b.get("data"), b.get("hash"), force=bool(b.get("force")))
                if changed:
                    try_export()
                return self._send_json({"ok": True, "hash": h, "changed": changed, "time": now})
            return self.send_error(404)
        except Conflict as c:
            return self._send_json({"ok": False, "conflict": True, "current": c.args[0],
                                    "error": "文件已经在别处被改过，这个页面里的是旧数据"}, 409)
        except FileExistsError as e:
            return self._send_json({"ok": False, "exists": True, "error": str(e)}, 409)
        except Exception as e:  # noqa: BLE001
            return self._send_json({"ok": False, "error": str(e)}, 400)


def free_port(start=8767):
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
        export_markdown()
        print(f"已导出：{EXPORT_FILE}")
        return
    port = free_port()
    url = f"http://127.0.0.1:{port}/"
    server = ThreadingHTTPServer(("127.0.0.1", port), Handler)
    print(f"地图编辑已启动：{url}")
    print("关闭这个窗口即可停止。")
    if "--no-browser" not in sys.argv:
        threading.Timer(0.6, lambda: webbrowser.open(url)).start()
    try:
        server.serve_forever()
    except KeyboardInterrupt:
        pass


if __name__ == "__main__":
    main()
