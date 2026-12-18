class_name SkillDemo
extends Control
## 5×5 小棋盘：把 DemoSim 的时间线播出来（策划案 39；12 §2.3、13 §7）。
## 每一步：可点格亮 → 选点和范围亮 → 结算（移动、掉血数字、状态、地形变化、反应名）→ 停一下；全部播完停 1 秒，重来。
## 画面全在 _draw 里按时间算出来（没有节点、没有 Tween），所以两块并排的棋盘按同一个时钟走就是同步的。

const T_TARGET := 0.45
const T_AREA := 0.45
const T_RESOLVE := 1.15
const T_PAUSE := 0.35
const T_LABEL := 0.4
const T_HOLD := 1.1
const FLOOR := Color(0.11, 0.1, 0.15)
const FLOOR_B := Color(0.135, 0.125, 0.18)
const PAPER := Color("e8dcc0")
const T_ICON := {"火焰": "fire", "灶火": "fire", "火炉": "fire", "锅炉": "steam", "水洼": "puddle", "水流": "flow", "毒池": "pool", "毒雾": "gas", "雾": "fog",
	"乌云": "cloud", "冰面": "ice", "毒冰": "ice", "冰刺": "spike", "荆棘": "thorns", "高草": "grass", "低草": "sprout", "油渍": "oil", "熔蜡": "wax", "蜡块": "wall",
	"裂蜡块": "wall", "积雪": "snow", "泥": "mud", "电线": "wire", "插线板": "plug", "坑洞": "pit", "裂地板": "crack", "泡沫": "bubble", "玩具轨道": "track", "瓦坡": "slope"}
const S_ICON := [["burn", "burn", Color(1.0, 0.5, 0.2)], ["poison", "poison", Color(0.65, 0.95, 0.3)], ["wet", "wet", Color(0.4, 0.75, 1.0)],
	["shield", "shield", Color(0.85, 0.9, 1.0)], ["frozen", "ice", Color(0.65, 0.9, 1.0)], ["chill", "snowflake", Color(0.7, 0.9, 1.0)],
	["rooted", "wax", Color(1.0, 0.85, 0.55)], ["rage", "rage", Color(1.0, 0.4, 0.3)], ["scared", "fear", Color(0.8, 0.7, 1.0)], ["charmed", "thread", Color(1.0, 0.6, 0.85)]]

var tl: Dictionary = {}
var t := 0.0
var clock_key := ""          # 并排的两块用同一个 key：时间取同一个起点
var accent := Color("d9af71")
var empty_text := ""
var _segs: Array = []        # [{step, t0, t1, kind}]
var _total := 0.0
var _tex := {}
var _font: Font

static var _clocks := {}
static var _gcol := {}

func _init() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	custom_minimum_size = Vector2(180, 180)

func _ready() -> void:
	_font = UIKit.theme().default_font if UIKit.theme().default_font else ThemeDB.fallback_font

## 换一条时间线（同一条就不重来）
func show_timeline(new_tl: Dictionary, txt := "") -> void:
	empty_text = txt
	if new_tl == tl and not new_tl.is_empty(): return
	tl = new_tl
	_segs = []
	_total = 0.0
	for st in tl.get("steps", []):
		var cast: bool = st.has("pick")
		var seg := {"step": st, "t0": _total, "cast": cast}
		_total += (T_TARGET + T_AREA if cast else T_LABEL) + T_RESOLVE + T_PAUSE
		seg["t1"] = _total
		_segs.append(seg)
	_total += T_HOLD
	if clock_key != "" and not _clocks.has(clock_key): _clocks[clock_key] = Time.get_ticks_msec()
	t = 0.0
	queue_redraw()

func _process(delta: float) -> void:
	if tl.is_empty() or not is_visible_in_tree(): return
	if clock_key != "":
		t = fmod((Time.get_ticks_msec() - int(_clocks.get(clock_key, 0))) / 1000.0, maxf(_total, 0.1))
	else:
		t = fmod(t + delta, maxf(_total, 0.1))
	queue_redraw()

## 把时间定在某一刻（截图、测试用）
func seek(sec: float) -> void:
	clock_key = ""
	t = clampf(sec, 0.0, _total)
	set_process(false)
	queue_redraw()

func total() -> float:
	return _total

# ---------------------------------------------------------------- 画
func _draw() -> void:
	var w := int(tl.get("w", 5))
	var h := int(tl.get("h", 5))
	var cs := floorf(minf(size.x / w, size.y / h))
	var off := ((size - Vector2(w, h) * cs) * 0.5).floor()
	# 纸底板
	var board := Rect2(off - Vector2(6, 6), Vector2(w, h) * cs + Vector2(12, 12))
	draw_rect(Rect2(board.position + Vector2(3, 5), board.size), Color(0, 0, 0, 0.45))
	draw_rect(board, Color(0.2, 0.17, 0.14))
	draw_rect(board.grow(-2), Color(0.06, 0.06, 0.09))
	if tl.is_empty():
		for y in h:
			for x in w: _cell_bg(Rect2(off + Vector2(x, y) * cs, Vector2(cs, cs)), x, y)
		if empty_text != "": _text_center(empty_text, off + Vector2(w, h) * cs * 0.5, 15, Color(0.7, 0.72, 0.8))
		return
	var seg: Dictionary = _segs[-1]
	var local := 0.0
	var holding := t >= _total - T_HOLD
	for sg in _segs:
		if t >= sg["t0"] and t < sg["t1"]:
			seg = sg
			local = t - float(sg["t0"])
	if holding:
		seg = _segs[-1]
		local = float(seg["t1"]) - float(seg["t0"])
	var st: Dictionary = seg["step"]
	var pre := (T_TARGET + T_AREA) if seg["cast"] else T_LABEL
	var k := clampf((local - pre) / T_RESOLVE, 0.0, 1.0)     # 结算进度
	var ke := _ease(k)
	var before: Dictionary = st["before"]
	var after: Dictionary = st["after"]
	# 地面
	for y in h:
		for x in w:
			var c := Vector2i(x, y)
			var r := Rect2(off + Vector2(x, y) * cs, Vector2(cs, cs))
			_cell_bg(r, x, y)
			var g0: String = before["ground"].get(c, "")
			var g1: String = after["ground"].get(c, "")
			if g0 == g1: _ground(r, g0, 1.0, int((after if k >= 0.5 else before)["gtime"].get(c, 0)))
			else:
				if g0 != "": _ground(r, g0, 1.0 - ke, int(before["gtime"].get(c, 0)))
				if g1 != "": _ground(r, g1, ke, int(after["gtime"].get(c, 0)))
			if before["props"].has(c): _prop(r)
	# 可点格、范围
	if seg["cast"] and not holding:
		var ta := clampf(local / T_TARGET, 0.0, 1.0)
		var aa := clampf((local - T_TARGET) / T_AREA, 0.0, 1.0)
		var fade := 1.0 - clampf((local - pre - T_RESOLVE * 0.6) / (T_RESOLVE * 0.4), 0.0, 1.0)
		for c in st.get("targets", []):
			var r2 := Rect2(off + Vector2(c) * cs, Vector2(cs, cs)).grow(-3)
			draw_rect(r2, Color(accent.r, accent.g, accent.b, 0.22 * ta * (1.0 - aa * 0.6)), false, 2.0)
		if aa > 0.0:
			var ac := _area_col(st)
			for c in st.get("area", []):
				if c.x < 0 or c.y < 0 or c.x >= w or c.y >= h: continue
				var r3 := Rect2(off + Vector2(c) * cs, Vector2(cs, cs)).grow(-2)
				draw_rect(r3, Color(ac.r, ac.g, ac.b, 0.34 * aa * fade))
				draw_rect(r3, Color(ac.r, ac.g, ac.b, 0.8 * aa * fade), false, 2.0)
			var p: Vector2i = st.get("pick", Vector2i(-9, -9))
			if p.x >= 0 and p.x < w and p.y >= 0 and p.y < h:
				var pc := off + (Vector2(p) + Vector2(0.5, 0.5)) * cs
				var rr := cs * (0.42 - 0.06 * sin(aa * PI))
				draw_arc(pc, rr, 0, TAU, 32, Color(1, 0.95, 0.8, 0.9 * aa * fade), 2.5)
				for d in [Vector2(1, 0), Vector2(-1, 0), Vector2(0, 1), Vector2(0, -1)]:
					draw_line(pc + d * rr * 0.7, pc + d * rr * 1.15, Color(1, 0.95, 0.8, 0.9 * aa * fade), 2.0)
			# 射击 / 抛射的轨迹：从施法者到选点
			var caster := _unit(before, int(tl.get("caster", 1)))
			if not caster.is_empty() and p.x >= 0 and aa > 0.3:
				var a0: Vector2 = off + (Vector2(caster["pos"]) + Vector2(0.5, 0.5)) * cs
				var a1: Vector2 = off + (Vector2(p) + Vector2(0.5, 0.5)) * cs
				_dash(a0, a1, Color(ac.r, ac.g, ac.b, 0.7 * aa * fade), cs)
	# 单位
	var paths := {}
	for e in st.get("ev", []):
		if e["t"] == "path" and e["path"].size() >= 2:
			if not paths.has(e["uid"]): paths[e["uid"]] = []
			for q in e["path"]:
				if paths[e["uid"]].is_empty() or paths[e["uid"]][-1] != q: paths[e["uid"]].append(q)
	var au := {}
	for u in after["units"]: au[u["uid"]] = u
	# 敌人正在放的攻击：红色虚线箭头指到要打的格子（40 以后只在演示的单步里出现）
	for u in (after if k >= 0.5 else before)["units"]:
		if u.get("aim") == null or not u["alive"]: continue
		var a0 := off + (Vector2(u["pos"]) + Vector2(0.5, 0.5)) * cs
		var a1 := off + (Vector2(u["aim"]) + Vector2(0.5, 0.5)) * cs
		_dash(a0, a1, Color(1.0, 0.35, 0.3, 0.9), cs)
		var dv := (a1 - a0).normalized()
		draw_colored_polygon(PackedVector2Array([a1 + dv * 7.0, a1 - dv * 5.0 + dv.orthogonal() * 6.0, a1 - dv * 5.0 - dv.orthogonal() * 6.0]), Color(1.0, 0.35, 0.3, 0.95))
		var ar := Rect2(off + Vector2(u["aim"]) * cs, Vector2(cs, cs)).grow(-4)
		draw_rect(ar, Color(1.0, 0.3, 0.25, 0.7), false, 2.0)
	var drawn := {}
	for u in before["units"]:
		drawn[u["uid"]] = true
		if not u["alive"]: continue
		var v: Dictionary = au.get(u["uid"], u)
		var pos := _along(paths.get(u["uid"], []), Vector2(u["pos"]), Vector2(v["pos"]), ke)
		var alpha := 1.0 if v["alive"] else 1.0 - clampf((k - 0.55) / 0.45, 0.0, 1.0)
		var hp := lerpf(float(u["hp"]), float(v["hp"]), clampf(k * 2.0, 0.0, 1.0))
		_unit_token(off + (pos + Vector2(0.5, 0.5)) * cs, cs, u, v if k >= 0.5 else u, hp, alpha, u["uid"] == int(tl.get("caster", -1)))
		# 掉血 / 回血数字
		var dh := int(v["hp"]) - int(u["hp"])
		if dh != 0 and k > 0.05 and k < 1.0:
			var fp: Vector2 = off + (Vector2(v["pos"]) + Vector2(0.5, 0.1)) * cs - Vector2(0, 18.0 * k)
			_text_center(("%+d" % dh), fp, int(cs * 0.34), Color(1.0, 0.4, 0.35, 1.0 - k * 0.5) if dh < 0 else Color(0.5, 1.0, 0.6, 1.0 - k * 0.5), true)
	for u in after["units"]:
		if drawn.has(u["uid"]) or not u["alive"]: continue
		var a2 := clampf((k - 0.3) / 0.5, 0.0, 1.0)     # 生成出来的单位
		if a2 > 0.0: _unit_token(off + (Vector2(u["pos"]) + Vector2(0.5, 0.5)) * cs, cs, u, u, float(u["hp"]), a2, false)
	# 反应名、爆炸、电
	for e in st.get("ev", []):
		var c: Vector2i = e.get("cell", Vector2i(-99, -99))
		if c.x < 0 or c.y < 0 or c.x >= w or c.y >= h: continue
		var cc := off + (Vector2(c) + Vector2(0.5, 0.5)) * cs
		match e["t"]:
			"boom":
				if k > 0.15 and k < 0.75:
					var bk := (k - 0.15) / 0.6
					draw_circle(cc, cs * (0.3 + 0.9 * bk), Color(1.0, 0.6, 0.2, 0.5 * (1.0 - bk)))
			"zap":
				if k > 0.1 and k < 0.6:
					_bolt(cc, cs)
		if str(e.get("txt", "")) != "" and k > 0.2:
			var col := Color(1.0, 0.85, 0.45) if e["t"] in ["react", "boom"] else (Color(0.75, 0.85, 1.0) if e["t"] == "passive" else Color(0.95, 0.75, 1.0))
			_tag(str(e["txt"]), cc - Vector2(0, cs * 0.55 + 6.0 * minf(1.0, (k - 0.2) * 3.0)), col, minf(1.0, (k - 0.2) * 4.0))
	# 心力（遗物：早饭、怦怦跳……）、移动力（旱冰鞋、新鞋子）：两边只差这个时才写出来
	if tl.get("show_heart", false) or (int(before["heart"]) != int(after["heart"]) and not seg["cast"]):
		var hv := int(after["heart"]) if k >= 0.5 else int(before["heart"])
		_tag("心力 %d" % hv, off + Vector2(w * cs - 34, 12), Color(1, 0.55, 0.62), 1.0)
	if tl.get("show_move", false):
		for u in (after if k >= 0.5 else before)["units"]:
			if u["side"] == "hero" and u["alive"] and u["uid"] == int(tl.get("caster", -1)):
				_tag("移动 %d" % int(u.get("move", 0)), off + (Vector2(u["pos"]) + Vector2(0.5, 0.0)) * cs - Vector2(0, 4), Color(0.6, 0.8, 1.0), 1.0)
	# 这一步叫什么（非施法步骤在开头亮一下："过了一轮""开战"……）
	if not seg["cast"] and str(st.get("label", "")) != "" and not holding:
		var la := 1.0 - clampf((local - T_LABEL - T_RESOLVE) / 0.3, 0.0, 1.0)
		_ribbon(str(st["label"]), off + Vector2(w * cs * 0.5, h * cs - 14), la)

func _ease(x: float) -> float:
	return 1.0 - pow(1.0 - x, 3.0)

func _cell_bg(r: Rect2, x: int, y: int) -> void:
	draw_rect(r.grow(-1), FLOOR if (x + y) % 2 == 0 else FLOOR_B)

## 地形：底色 + 小图标 + 剩余轮数（右下角小点）
func _ground(r: Rect2, g: String, a: float, left: int) -> void:
	if g == "" or a <= 0.0: return
	var col := ground_col(g)
	draw_rect(r.grow(-1), Color(col.r, col.g, col.b, 0.42 * a))
	draw_rect(r.grow(-2), Color(col.r, col.g, col.b, 0.85 * a), false, 1.5)
	var ic := _icon(str(T_ICON.get(Rules.base_name(g), Rules.terrain(g).get("ui", {}).get("icon", ""))))
	if ic:
		var isz := r.size.x * 0.42
		draw_texture_rect(ic, Rect2(r.position + Vector2(3, 3), Vector2(isz, isz)), false, Color(col.lerp(Color.WHITE, 0.4), 0.75 * a))
	if left > 0:
		for i in mini(left, 5):
			draw_circle(r.end - Vector2(6 + i * 6, 6), 2.2, Color(1, 1, 1, 0.75 * a))

func _prop(r: Rect2) -> void:
	draw_rect(r.grow(-r.size.x * 0.18), Color(0.35, 0.3, 0.28))
	draw_rect(r.grow(-r.size.x * 0.18), Color(0.55, 0.48, 0.4), false, 1.5)

static func ground_col(g: String) -> Color:
	if _gcol.is_empty():
		var f := FileAccess.open("res://data/scenery.json", FileAccess.READ)
		var d = JSON.parse_string(f.get_as_text()) if f else {}
		var types: Dictionary = d.get("readability", {}).get("default", {}).get("terrain", {}).get("types", {}) if d is Dictionary else {}
		for k in types: _gcol[k] = Color(str(types[k].get("col", "888888")))
		_gcol["_"] = Color.GRAY
	var key := Rules.base_name(g)
	if _gcol.has(key): return _gcol[key]
	var ui: Dictionary = Rules.terrain(g).get("ui", {})
	if ui.has("col"): return Color(float(ui["col"][0]), float(ui["col"][1]), float(ui["col"][2]))
	return MiniMap.GROUND_COL.get(g, Color(0.6, 0.6, 0.65))

func _area_col(st: Dictionary) -> Color:
	if st.has("foe"): return Color(1.0, 0.4, 0.35)
	var el := str(st.get("el", ""))
	if el != "" and UIKit.ELEM_COL.has(el): return UIKit.ELEM_COL[el]
	return accent

func _icon(nm: String) -> Texture2D:
	if nm == "": return null
	if not _tex.has(nm): _tex[nm] = Icons.tex(nm)
	return _tex[nm]

func _unit(sn: Dictionary, uid: int) -> Dictionary:
	for u in sn["units"]:
		if u["uid"] == uid: return u
	return {}

func _along(path: Array, a: Vector2, b: Vector2, k: float) -> Vector2:
	if path.size() < 2 or Vector2(path[-1]) != b: return a.lerp(b, k)
	var n := path.size() - 1
	var f := k * n
	var i := mini(int(f), n - 1)
	return Vector2(path[i]).lerp(Vector2(path[i + 1]), f - i)

## 一个单位：我方 = 头像纸片（元素色描边），敌人 = 白模（奶白纸团 + 两只眼睛），下面是血格，上面是状态图标
func _unit_token(c: Vector2, cs: float, u: Dictionary, st: Dictionary, hp: float, alpha: float, caster: bool) -> void:
	if alpha <= 0.0: return
	var r := cs * 0.36
	var hero: bool = u["side"] == "hero"
	var ring: Color = UnitView.ELEM_COL.get(u["kind"], accent) if hero else Color(0.85, 0.32, 0.3)
	draw_circle(c + Vector2(2, 4), r, Color(0, 0, 0, 0.45 * alpha))
	if hero:
		var tex: Texture2D = _portrait(str(u["kind"]))
		draw_circle(c, r + 2.5, Color(ring.r, ring.g, ring.b, alpha))
		draw_circle(c, r, Color(0.08, 0.07, 0.1, alpha))
		if tex: draw_texture_rect(tex, Rect2(c - Vector2(r, r) * 0.95, Vector2(r, r) * 1.9), false, Color(1, 1, 1, alpha))
		if caster: draw_arc(c, r + 5.0, -PI * 0.85, -PI * 0.15, 16, Color(1, 0.9, 0.6, 0.8 * alpha), 2.0)
	else:
		draw_circle(c, r + 2.0, Color(ring.r, ring.g, ring.b, alpha))
		draw_circle(c, r, Color(PAPER.r, PAPER.g, PAPER.b, alpha))
		draw_circle(c + Vector2(-r * 0.32, -r * 0.08), r * 0.13, Color(0.12, 0.1, 0.12, alpha))
		draw_circle(c + Vector2(r * 0.32, -r * 0.08), r * 0.13, Color(0.12, 0.1, 0.12, alpha))
		draw_line(c + Vector2(-r * 0.3, r * 0.35), c + Vector2(r * 0.3, r * 0.35), Color(0.3, 0.22, 0.2, alpha), 1.5)
	if bool(st.get("frozen", 0)) and int(st["frozen"]) > 0:
		draw_circle(c, r + 1.0, Color(0.7, 0.92, 1.0, 0.35 * alpha))
	# 血格
	var mx := int(u["max_hp"])
	var n := clampi(mx, 1, 10)
	var pw := minf(7.0, (cs * 0.8) / n - 1.5)
	var x0 := c.x - (pw + 1.5) * n * 0.5
	for i in n:
		var full := float(i) < hp - 0.01
		var pr := Rect2(Vector2(x0 + i * (pw + 1.5), c.y + r + 4), Vector2(pw, 5))
		draw_rect(pr, Color(0, 0, 0, 0.7 * alpha))
		if full: draw_rect(pr.grow(-1), (Color(0.45, 0.95, 0.55) if hero else Color(1.0, 0.4, 0.35)) * Color(1, 1, 1, alpha))
	if int(st.get("shield", 0)) > 0:
		draw_rect(Rect2(Vector2(x0 - 4, c.y + r + 3), Vector2((pw + 1.5) * n + 6, 7)), Color(0.85, 0.9, 1.0, 0.8 * alpha), false, 1.2)
	# 状态
	var icons := []
	for si in S_ICON:
		var vv = st.get(si[0], 0)
		if (vv is bool and vv) or (not vv is bool and int(vv) > 0): icons.append([si[1], si[2], vv])
	var isz := cs * 0.24
	for i in icons.size():
		var p := c + Vector2(-r + i * (isz + 1), -r - isz + 2)
		var ic := _icon(icons[i][0])
		draw_circle(p + Vector2(isz, isz) * 0.5, isz * 0.6, Color(0.05, 0.05, 0.08, 0.85 * alpha))
		if ic: draw_texture_rect(ic, Rect2(p, Vector2(isz, isz)), false, Color(icons[i][1], alpha))
		if not icons[i][2] is bool and int(icons[i][2]) > 1:
			_text_center(str(int(icons[i][2])), p + Vector2(isz, isz * 1.05), int(isz * 0.7), Color(1, 1, 1, alpha), true)

func _portrait(kind: String) -> Texture2D:
	var key := "p_" + kind
	if not _tex.has(key):
		var tr := UIKit.portrait(kind, 64)
		_tex[key] = tr.texture
		tr.free()
	return _tex[key]

func _dash(a: Vector2, b: Vector2, col: Color, cs: float) -> void:
	var d := b - a
	var n := int(d.length() / (cs * 0.18))
	for i in n:
		if i % 2 == 1: continue
		draw_line(a + d * (float(i) / n), a + d * (float(i + 1) / n), col, 2.0)

func _bolt(c: Vector2, cs: float) -> void:
	var pts := PackedVector2Array([c + Vector2(-cs * 0.1, -cs * 0.45), c + Vector2(cs * 0.08, -cs * 0.1), c + Vector2(-cs * 0.06, -cs * 0.05), c + Vector2(cs * 0.12, cs * 0.4)])
	draw_polyline(pts, Color(1.0, 0.95, 0.45, 0.95), 3.0)

func _text_center(txt: String, at: Vector2, fs: int, col: Color, outline := false) -> void:
	var sz := _font.get_string_size(txt, HORIZONTAL_ALIGNMENT_LEFT, -1, fs)
	var p := at - Vector2(sz.x * 0.5, -fs * 0.35)
	if outline: draw_string_outline(_font, p, txt, HORIZONTAL_ALIGNMENT_LEFT, -1, fs, 4, Color(0, 0, 0, col.a * 0.85))
	draw_string(_font, p, txt, HORIZONTAL_ALIGNMENT_LEFT, -1, fs, col)

## 小纸签：反应名、被动名、心力
func _tag(txt: String, at: Vector2, col: Color, a: float) -> void:
	if a <= 0.0: return
	var fs := 13
	var sz := _font.get_string_size(txt, HORIZONTAL_ALIGNMENT_LEFT, -1, fs)
	var r := Rect2(at - Vector2(sz.x * 0.5 + 6, 10), Vector2(sz.x + 12, 19))
	draw_rect(r, Color(0.07, 0.06, 0.09, 0.88 * a))
	draw_rect(r, Color(col.r, col.g, col.b, 0.9 * a), false, 1.2)
	draw_string(_font, Vector2(r.position.x + 6, r.position.y + 14), txt, HORIZONTAL_ALIGNMENT_LEFT, -1, fs, Color(col.r, col.g, col.b, a))

func _ribbon(txt: String, at: Vector2, a: float) -> void:
	if a <= 0.0: return
	var fs := 14
	var sz := _font.get_string_size(txt, HORIZONTAL_ALIGNMENT_LEFT, -1, fs)
	var r := Rect2(at - Vector2(sz.x * 0.5 + 12, 11), Vector2(sz.x + 24, 22))
	draw_rect(r, Color(0.22, 0.16, 0.3, 0.92 * a))
	draw_rect(r, Color(accent.r, accent.g, accent.b, 0.9 * a), false, 1.2)
	draw_string(_font, Vector2(r.position.x + 12, r.position.y + 16), txt, HORIZONTAL_ALIGNMENT_LEFT, -1, fs, Color(1, 0.95, 0.85, a))

# ---------------------------------------------------------------- 拼好的小组件
## 并排的两块：左"原来 / 不带"，右"现在 / 带"，中间一个箭头；两块同一个时钟
static func pair(left: Dictionary, right: Dictionary, cap_l: String, cap_r: String, sz := 170, key := "") -> HBoxContainer:
	var h := UIKit.hbox(8, BoxContainer.ALIGNMENT_CENTER)
	h.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var ck := key if key != "" else "pair%d" % Time.get_ticks_usec()
	_clocks[ck] = Time.get_ticks_msec()
	for i in 2:
		var v := UIKit.vbox(2, BoxContainer.ALIGNMENT_CENTER)
		v.mouse_filter = Control.MOUSE_FILTER_IGNORE
		var cl := UIKit.label(cap_l if i == 0 else cap_r, 14, UIKit.DIM if i == 0 else Color(1.0, 0.85, 0.55))
		cl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		v.add_child(cl)
		var d := SkillDemo.new()
		d.custom_minimum_size = Vector2(sz, sz)
		d.clock_key = ck
		d.show_timeline(left if i == 0 else right)
		v.add_child(d)
		h.add_child(v)
		if i == 0:
			var ar := UIKit.label("→", 26, UIKit.BRASS)
			ar.size_flags_vertical = Control.SIZE_SHRINK_CENTER
			h.add_child(ar)
	return h

static func single(tl: Dictionary, sz := 170, empty := "") -> SkillDemo:
	var d := SkillDemo.new()
	d.custom_minimum_size = Vector2(sz, sz)
	d.show_timeline(tl, empty)
	return d

## 遗物悬停（13 §7）：左"没有它"、右"有了它"。演示用这一局的队伍和配装（不在一局里 = 4 只初始怪物）
static func relic_view(id: String, sz := 160, key := "relic") -> Control:
	var run := RunState.current
	var party := []
	var owned := []
	if run:
		for k in run.team: party.append({"kind": k, "loadout": run.loadouts.get(k, [])})
		owned = run.relics
	var p := DemoSim.relic(id, party, owned)
	if p.is_empty():
		var l := UIKit.label("（这件遗物不在棋盘上起作用，或者小棋盘演示不出来）" if not DemoSim.relic_offline(id) else "（这件遗物在战斗外起作用）", 14, UIKit.DIM, true)
		l.custom_minimum_size = Vector2(sz * 2, 0)
		l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		return l
	return pair(p["without"], p["with"], "没有它", "有了它", sz, key)

## 升级卡（24）：左"现在"、右"选了以后"。run 里先假装选上，算完再撤掉
static func levelup_view(run: RunState, kind: String, choice: String, sz := 170) -> Control:
	var ci := Bonds.choice_info(choice)
	if str(ci.get("kind", "")) not in ["boost", "up"]:
		var l := UIKit.label("属性卡：直接加在这只怪物身上，这一局一直有效", 15, UIKit.DIM)
		l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		return l
	var nm := str(ci["skill"])
	var before := SkillUps.ops(run).map(func(op): return ["skill_up", op])
	SkillUps.take(run, kind, nm, str(ci["kind"]))
	var after := SkillUps.ops(run).map(func(op): return ["skill_up", op])
	SkillUps.untake(run, kind, nm, str(ci["kind"]))
	var p := DemoSim.skill_change(kind, nm, before, after, run.loadouts.get(kind, []), str(ci["kind"]))
	if p.is_empty():
		var l2 := UIKit.label("（这个技能在小棋盘上演示不出来）", 15, UIKit.DIM)
		l2.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		return l2
	return pair(p["without"], p["with"], "现在的" + nm, ci.get("name", nm), sz, "levelup")
