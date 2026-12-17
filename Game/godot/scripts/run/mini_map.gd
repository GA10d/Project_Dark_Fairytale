class_name MiniMap
extends Control
## 任务卡上的地图缩略图（14 §3.1）：地面、障碍、出生点、部署区、开局敌人（精英星标、首领王冠）、守护物、
## 房间修正生成的地形。开战前全部可见，和棋谱一致。

const GROUND_COL := {
	"低草": Color("4d7a3a"), "高草": Color("2e5f2a"), "荆棘": Color("7a5232"), "火焰": Color("ff6a1f"),
	"水洼": Color("2f6fb5"), "毒池": Color("6fbf2a"), "雾": Color("8d93ad"), "毒雾": Color("8fbf5a"), "乌云": Color("4c4c70"),
}
const ENEMY_COL := {"crawler": Color(0.9, 0.25, 0.2), "spitter": Color(0.55, 0.95, 0.5), "roller": Color(0.9, 0.62, 0.28), "lamplighter": Color(1.0, 0.6, 0.2)}

var rows: Array = []
var card: Dictionary = {}
var zone := {}     # 布阵区（27）：开打前能摆我方的格子
var legend: Dictionary = Levels.legend

func show_card(c: Dictionary) -> void:
	card = c
	var L := Expedition.level_of(c)
	rows = L["map"]
	zone = {}
	for q in Deploy.preview_zone(L): zone[q] = true
	queue_redraw()

func _draw() -> void:
	if rows.is_empty(): return
	var h := rows.size()
	var w := str(rows[0]).length()
	var cs := floorf(minf(size.x / w, size.y / h))
	var off := (size - Vector2(w, h) * cs) * 0.5
	var ground: Dictionary = legend.get("ground", {})
	var sg: Dictionary = card.get("start_ground", {})
	draw_rect(Rect2(off - Vector2(3, 3), Vector2(w, h) * cs + Vector2(6, 6)), Color(0.02, 0.03, 0.05, 0.9))
	for y in h:
		var row := str(rows[y])
		for x in w:
			var ch := row[x]
			var r := Rect2(off + Vector2(x, y) * cs + Vector2(1, 1), Vector2(cs, cs) - Vector2(2, 2))
			var col := Color("1d2433")
			var key := "%d,%d" % [x, y]
			if ch == "#": col = Color("0a0c12")
			elif sg.has(key): col = GROUND_COL.get(sg[key], col)
			elif ground.has(ch): col = GROUND_COL.get(ground[ch], col)
			elif ch == "P" or zone.has(Vector2i(x, y)): col = Color("1f3a5c")
			draw_rect(r, col)
			if sg.has(key): draw_rect(r, Color(1, 1, 1, 0.5), false, 1.0)     # 房间修正生成的格子：白描边
			if ch == "S":
				draw_rect(r, Color("3a1a48"))
				draw_circle(r.get_center(), cs * 0.22, Color(0.8, 0.35, 1.0, 0.9))
			elif zone.has(Vector2i(x, y)):
				draw_rect(r.grow(-cs * 0.32), Color(0.45, 0.95, 0.65, 0.65))
			elif ch == "G":
				draw_circle(r.get_center(), cs * 0.3, Color(0.75, 0.92, 1.0))
	# 主目标的东西：摧毁目标（茧）、出口
	var tm: Dictionary = Expedition.TEMPLATES.get(card.get("map", ""), {})
	var gt: String = card.get("goal", {}).get("type", "")
	if gt == "assassinate":
		for q in tm.get("zones", {}).get("exit", []):
			var r := Rect2(off + Vector2(float(q[0]), float(q[1])) * cs + Vector2(1, 1), Vector2(cs, cs) - Vector2(2, 2))
			draw_rect(r, Color(1.0, 0.72, 0.3, 0.35))
			draw_rect(r, Color(1.0, 0.72, 0.3, 0.9), false, 1.5)
	if gt == "destroy":
		for o in tm.get("objects", []):
			var q := off + Vector2(float(o["pos"][0]) + 0.5, float(o["pos"][1]) + 0.5) * cs
			draw_texture_rect(Icons.tex("chrysalis"), Rect2(q - Vector2(cs, cs) * 0.42, Vector2(cs, cs) * 0.84), false, Color(0.92, 0.9, 0.84))
	for e in card.get("enemies", []):
		var p := off + Vector2(float(e["pos"][0]) + 0.5, float(e["pos"][1]) + 0.5) * cs
		var col: Color = ENEMY_COL.get(e["kind"], Color.WHITE)
		var rad := cs * (0.42 if e.get("boss", false) else 0.3)
		draw_circle(p, rad + 1.5, Color(0, 0, 0, 0.8))
		draw_circle(p, rad, col)
		if e.get("flee", false):
			draw_arc(p, rad + 3.0, 0, TAU, 20, Color(1.0, 0.75, 0.3), 2.0)
		elif e.get("boss", false) or e.get("elite", false):
			var tex := Icons.tex("crown" if e.get("boss", false) else "star")
			var s := cs * 0.5
			draw_texture_rect(tex, Rect2(p + Vector2(rad * 0.2, -rad - s * 0.6), Vector2(s, s)), false, Color(1, 0.82, 0.35) if e.get("boss", false) else Color(0.9, 0.6, 1.0))
