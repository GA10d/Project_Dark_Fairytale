"""对照反应矩阵工具（设计视图）和引擎规则数据（引擎真值），输出差异清单。

读：
  工具/元素反应矩阵/data/元素反应.json   （只读，绝不写）
  Game/godot/data/rules.json
写：
  文本/PM案/矩阵对照.md

比较范围（阶段 A）：攻击元素 × 地面 → 地面变成什么。另外附带地形属性（可燃、导体）对照。
用法：python Game/godot/tools/check_matrix.py   （Python 3.12，只用标准库）
"""

from __future__ import annotations

import json
import sys
from datetime import date
from pathlib import Path

ROOT = Path(__file__).resolve().parents[3]
MATRIX = ROOT / "工具" / "元素反应矩阵" / "data" / "元素反应.json"
RULES = ROOT / "Game" / "godot" / "data" / "rules.json"
OUT = ROOT / "文本" / "PM案" / "矩阵对照.md"

# 引擎地形属性 -> 矩阵属性 tag 名
PROP_MAP = {"flammable": "可燃", "conductor": "导体"}
EMPTY = "空地"


def load(path: Path) -> dict:
    with path.open(encoding="utf-8") as f:
        return json.load(f)


# ---------------------------------------------------------------- 引擎
def engine_outcome(rules: dict, el: str, gname: str):
    """按 ground_reactions 的顺序取第一条匹配的（和 rules.gd 的 element_ground 一致）。
    返回 (结果, 说明) 或 None。结果形如 "变 雾" / "爆炸" / "蔓延 荆棘"。"""
    gn = "" if gname == EMPTY else gname
    terrain = rules.get("terrain", {})
    props = set(terrain.get(gn, {}).get("props", []))
    for i, row in enumerate(rules.get("ground_reactions", [])):
        if row["el"] != el:
            continue
        if "ground" in row:
            g = row["ground"]
            if not (gn in g if isinstance(g, list) else gn == g):
                continue
        if "ground_prop" in row and row["ground_prop"] not in props:
            continue
        sp = row.get("special", "")
        where = f"ground_reactions[{i}]"
        if sp == "explode":
            return "爆炸", where + " special=explode"
        if sp == "thorn_spread":
            return f"蔓延 {row.get('to', '')}", where + " special=thorn_spread"
        if sp:
            return f"特殊 {sp}", where
        return f"变 {row.get('to') or EMPTY}", where
    return None


# ---------------------------------------------------------------- 矩阵
class Matrix:
    def __init__(self, data: dict):
        self.tags = {}
        for e in data.get("elements", []):
            for t in e.get("tags", []):
                self.tags[t["id"]] = t
        self.reactions = data.get("reactions", [])

    def name(self, tid: str) -> str:
        return self.tags.get(tid, {}).get("name", tid)

    def cat(self, tid: str) -> str:
        return self.tags.get(tid, {}).get("category", "")

    def ids_by_cat(self, cat: str) -> list[str]:
        return [tid for tid, t in self.tags.items() if t.get("category") == cat]

    def ground_props(self, tid: str) -> list[str]:
        return [self.name(p) for p in self.tags.get(tid, {}).get("props", [])]

    def outcome(self, attack_id: str, ground_id: str):
        """攻击 × 地面：先找直接写这一对的反应，再找"攻击 × 这块地面带的属性"的反应；
        同一层里取 priority 最高的。返回 (结果, 反应, 来源说明) 或 None。"""
        direct, via_prop = [], []
        prop_ids = self.tags.get(ground_id, {}).get("props", [])
        for r in self.reactions:
            pair = {r["a"], r["b"]}
            if attack_id not in pair:
                continue
            other = r["b"] if r["a"] == attack_id else r["a"]
            if other == ground_id:
                direct.append(r)
            elif other in prop_ids:
                via_prop.append(r)
        for group, src in ((direct, "直接"), (via_prop, "属性")):
            if group:
                r = max(group, key=lambda x: x.get("priority", 0))
                return self.describe(r, attack_id), r, src
        return None

    def describe(self, r: dict, attack_id: str) -> str:
        names = [self.name(p) for p in r.get("products", [])]
        cats = [self.cat(p) for p in r.get("products", [])]
        if "爆炸" in names:
            return "爆炸"
        for n, c in zip(names, cats):
            if c == "地面效果":
                return f"变 {n}"
        # 没有地面产物：看地面那一边有没有被消耗
        ground_side = "b" if r["a"] == attack_id else "a"
        consumed = r.get("consume") in ("both", ground_side)
        if consumed and self.cat(r[ground_side]) == "地面效果":
            return f"变 {EMPTY}"
        if "蔓延" in r.get("effect", ""):
            return f"蔓延 {self.name(r[ground_side])}"
        return "不变"


# ---------------------------------------------------------------- 对照
def attack_to_el(name: str) -> str:
    return name[:-1] if name.endswith("攻") else name


def main() -> int:
    mx = Matrix(load(MATRIX))
    rules = load(RULES)
    terrain = rules.get("terrain", {})

    attacks = {mx.name(t): t for t in mx.ids_by_cat("攻击")}
    grounds = {mx.name(t): t for t in mx.ids_by_cat("地面效果")}
    if EMPTY not in grounds:
        grounds[EMPTY] = None
    engine_els = sorted({r["el"] for r in rules.get("ground_reactions", [])})
    all_attacks = sorted(set(attacks) | {el + "攻" for el in engine_els})
    all_grounds = list(grounds) + [g for g in terrain if g not in grounds]

    same, eng_only, mx_only, differ, no_change = [], [], [], [], []
    for an in all_attacks:
        el = attack_to_el(an)
        for gn in all_grounds:
            eo = engine_outcome(rules, el, gn)
            mo = None
            if an in attacks and grounds.get(gn):
                mo = mx.outcome(attacks[an], grounds[gn])
            if eo is None and mo is None:
                continue
            m_res = mo[0] if mo else None
            row = {
                "pair": f"{an} × {gn}",
                "engine": eo[0] if eo else "—",
                "engine_src": eo[1] if eo else "",
                "matrix": m_res or "—",
                "matrix_src": "" if mo is None else f"{mo[2]}：{mx.name(mo[1]['a'])}+{mx.name(mo[1]['b'])}（{mo[1].get('status', '')}）",
                "effect": "" if mo is None else mo[1].get("effect", ""),
            }
            if eo is None and m_res == "不变":
                no_change.append(row)       # 两边都不改地面（例如导电：引擎在代码里处理）
            elif eo is None:
                mx_only.append(row)
            elif mo is None:
                eng_only.append(row)
            elif eo[0] == m_res:
                same.append(row)
            else:
                differ.append(row)

    # 地形属性对照
    prop_rows = []
    for gn in all_grounds:
        if gn == EMPTY:
            continue
        eprops = set(terrain.get(gn, {}).get("props", []))
        e_mapped = {PROP_MAP[p] for p in eprops if p in PROP_MAP}
        m_props = set(mx.ground_props(grounds[gn])) if grounds.get(gn) else set()
        in_engine = gn in terrain
        in_matrix = bool(grounds.get(gn))
        prop_rows.append((gn, in_engine, in_matrix, sorted(e_mapped), sorted(m_props), e_mapped == m_props))

    # 不在比较范围里的矩阵反应
    attack_ids = set(attacks.values())
    ground_like = set(mx.ids_by_cat("地面效果")) | set(mx.ids_by_cat("属性"))
    out_of_scope = []
    for r in mx.reactions:
        a, b = r["a"], r["b"]
        if (a in attack_ids and b in ground_like) or (b in attack_ids and a in ground_like):
            continue
        out_of_scope.append(r)

    # ---------------------------------------------------------------- 输出
    L = []
    L.append("# 矩阵对照（引擎 rules.json ↔ 反应矩阵工具）")
    L.append("")
    L.append(f"> 由 `Game/godot/tools/check_matrix.py` 生成，{date.today().isoformat()}。不要手改，改完数据重跑脚本。")
    L.append(f"> 矩阵：`工具/元素反应矩阵/data/元素反应.json`（rev {load(MATRIX).get('rev', '?')}，只读）；引擎：`Game/godot/data/rules.json`。")
    L.append("> 范围：攻击元素 × 地面 → 地面变成什么。矩阵里\"攻击 × 属性（可燃、导体）\"的反应，按地面 tag 上的属性展开到具体地面。")
    L.append("")
    L.append("## 统计")
    L.append("")
    L.append("| 分类 | 条数 |")
    L.append("|---|---|")
    L.append(f"| 一致 | {len(same)} |")
    L.append(f"| 一致（两边都不改地面） | {len(no_change)} |")
    L.append(f"| 两边不一致 | {len(differ)} |")
    L.append(f"| 引擎有、矩阵没有 | {len(eng_only)} |")
    L.append(f"| 矩阵有、引擎没有 | {len(mx_only)} |")
    L.append(f"| 地形属性不一致 | {sum(1 for r in prop_rows if not r[5])} |")
    L.append(f"| 未比较的矩阵反应（不是攻击 × 地面） | {len(out_of_scope)} |")
    L.append("")

    def table(title: str, rows: list, note: str = "") -> None:
        L.append(f"## {title}（{len(rows)}）")
        L.append("")
        if note:
            L.append(note)
            L.append("")
        if not rows:
            L.append("（无）")
            L.append("")
            return
        L.append("| 攻击 × 地面 | 引擎 | 矩阵 | 矩阵来源 | 矩阵说明 | 引擎来源 |")
        L.append("|---|---|---|---|---|---|")
        for r in rows:
            eff = r["effect"].replace("|", "/")
            L.append(f"| {r['pair']} | {r['engine']} | {r['matrix']} | {r['matrix_src']} | {eff} | {r['engine_src']} |")
        L.append("")

    table("两边不一致", differ)
    table("矩阵有、引擎没有", mx_only, "设计已经写了、引擎还没做（或矩阵里是草案）。")
    table("引擎有、矩阵没有", eng_only, "引擎已经在做、矩阵里没写。需要补进矩阵，或者确认引擎该删。")
    table("一致", same)
    table("一致（两边都不改地面）", no_change, "矩阵写了反应但不改地面；引擎没有地面反应行。导电这类效果由引擎代码（`elec_at` / `conductor_net`）处理。")

    L.append(f"## 地形属性对照（{len(prop_rows)}）")
    L.append("")
    L.append("只比较两边都有的属性：引擎 `flammable` ↔ 矩阵「可燃」，`conductor` ↔「导体」。")
    L.append("")
    L.append("| 地形 | 引擎有 | 矩阵有 | 引擎属性 | 矩阵属性 | 一致 |")
    L.append("|---|---|---|---|---|---|")
    for gn, ie, im, ep, mp, ok in prop_rows:
        L.append(f"| {gn} | {'是' if ie else '否'} | {'是' if im else '否'} | {'、'.join(ep) or '—'} | {'、'.join(mp) or '—'} | {'是' if ok else '**否**'} |")
    L.append("")

    L.append(f"## 未比较的矩阵反应（{len(out_of_scope)}）")
    L.append("")
    L.append("不是\"攻击 × 地面\"（例如地面 × 地面、攻击 × 单位状态），阶段 A 的脚本不比较，列在这里备查。")
    L.append("")
    L.append("| A | B | 消耗 | 产物 | 状态 | 说明 |")
    L.append("|---|---|---|---|---|---|")
    for r in out_of_scope:
        prods = "、".join(mx.name(p) for p in r.get("products", [])) or "—"
        eff = r.get("effect", "").replace("|", "/")
        L.append(f"| {mx.name(r['a'])} | {mx.name(r['b'])} | {r.get('consume', '')} | {prods} | {r.get('status', '')} | {eff} |")
    L.append("")

    OUT.parent.mkdir(parents=True, exist_ok=True)
    OUT.write_text("\n".join(L), encoding="utf-8", newline="\n")

    summary = (f"一致 {len(same)}，一致(不改地面) {len(no_change)}，不一致 {len(differ)}，"
               f"引擎有矩阵没有 {len(eng_only)}，矩阵有引擎没有 {len(mx_only)}，"
               f"地形属性不一致 {sum(1 for r in prop_rows if not r[5])}，未比较 {len(out_of_scope)}")
    sys.stdout.reconfigure(encoding="utf-8")
    print("写出", OUT)
    print(summary)
    return 0


if __name__ == "__main__":
    raise SystemExit(main())
