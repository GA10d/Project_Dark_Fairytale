class_name BoardView
extends Node3D
## 棋盘画面：连续地板、家具、特殊地形（草、火焰、水洼、毒池、雾、乌云、荆棘）、格子标记。

const TILE := 1.0

var pointer := Vector2i(-99,-99)
var s: GState
var terrain := {}     # cell -> Node3D
var props := {}       # cell -> Node3D
var marks := {}       # layer -> Array[MeshInstance3D]
var mark_pool: Array = []
var fire_sounds := 0
var labels := {}      # layer -> Array[Node3D]
var blocks: Node3D    # Ctrl 战术视图（40 §2）：家具换成的白色方块
## 战斗可读性（棋盘提亮、格线、舞台光，见 stage.gd _readable）。安全屋关掉
var readable := true
## 地形底座的参数（data/scenery.json readability.terrain，按房子合并好）；空 = 不画
var base_style := {}
const BASE_PATTERN := {"none": 0, "dots": 1, "streaks": 2, "cross": 3, "stripes": 4, "waves": 5, "lines": 6}

func setup(state: GState) -> void:
	s = state
	for c in get_children(): c.queue_free()
	terrain.clear(); props.clear(); marks.clear(); mark_pool.clear(); labels.clear()
	blocks = null
	fire_sounds = 0
	base_style = {}
	if readable:
		var r: Dictionary = preload("res://night/stage.gd").readability(s.room_type)
		var tb = r.get("terrain", {})
		if r.get("on", true) and tb is Dictionary and tb.get("on", true): base_style = tb
	_build_tiles()
	for c in s.props: _add_prop(c, s.props[c])
	for c in s.ground: set_ground(c, s.ground[c], false)

func cell_pos(c: Vector2i, y := 0.0) -> Vector3:
	return Vector3((c.x - s.w / 2.0 + 0.5) * TILE, y, (c.y - s.h / 2.0 + 0.5) * TILE)

func world_cell(p: Vector3) -> Vector2i:
	return Vector2i(floori(p.x / TILE + s.w / 2.0), floori(p.z / TILE + s.h / 2.0))

# ---------------------------------------------------------------- 格子与家具
func _build_tiles() -> void:
	var stage := preload("res://night/stage.gd").new()
	add_child(stage)
	stage.readable = readable
	stage.build(s.w, s.room_type)
	# 漂浮灰尘
	var dust := FX.particles({"amount": 90, "life": 9.0, "box": Vector3(s.w * 0.6, 1.6, s.h * 0.6), "dir": Vector3(0.3, 0.2, 0.1),
		"spread": 180.0, "v0": 0.02, "v1": 0.08, "s0": 0.012, "s1": 0.03, "turb": 0.3,
		"colors": [Color(1, 1, 1, 0), Color(1, 1, 1, 0.8), Color(1, 1, 1, 0)], "mat": FX.glow_mat(Color(0.7, 0.75, 1.0), 1.2)})
	dust.position = Vector3(0, 1.6, 0)
	dust.preprocess = 8.0
	add_child(dust)

func _add_prop(c: Vector2i, model: String) -> void:
	var n := preload("res://night/props.gd").place(s.w,c,model,cell_pos(c),s.room_type)
	add_child(n)
	props[c] = n

## Ctrl 战术视图（40 §2，喵喵的结合的「简化视图」）：家具藏起来，每个被家具占着的格子换成一块白色方块，
## 一眼看清哪里能走、哪里挡视线。地形（火、水、草……）照常画
func set_tactical(on: bool) -> void:
	if on and blocks == null:
		blocks = Node3D.new()
		var mt := StandardMaterial3D.new()
		mt.albedo_color = Color(0.93, 0.9, 0.86)
		mt.roughness = 0.9
		for c in props:
			var b := _box(Vector3(TILE * 0.9, 0.42, TILE * 0.9), cell_pos(c, 0.21), mt)
			b.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
			blocks.add_child(b)
		add_child(blocks)
	if blocks: blocks.visible = on
	for c in props:
		var n: Node3D = props[c]
		if is_instance_valid(n): n.visible = not on

# ---------------------------------------------------------------- 地形
func set_ground(c: Vector2i, gname: String, animate := true) -> void:
	var old: Node3D = terrain.get(c)
	if old:
		terrain.erase(c)
		if old.has_meta("pool"):
			old.visible = false
			old.queue_free()
			_shore(c)
		else:
			var ob := old.get_node_or_null("Base")
			if ob: ob.visible = false      # 底座马上换成新地形的，不跟着旧模型慢慢收
			_retire(old, animate)
	if gname == "":
		_link_bases(c)
		return
	var n := _make_ground(gname, c)
	var base := _make_base(gname)
	if n == null and base == null: return
	if n == null: n = Node3D.new()      # 没有模型的地形（毒冰……）至少有底座
	if base: n.add_child(base)
	n.position = cell_pos(c)
	add_child(n)
	terrain[c] = n
	_link_bases(c)
	if n.has_meta("pool"):
		_shore(c)
		if animate: ripple(c)
		return
	if animate:
		n.scale = Vector3(0.2, 0.2, 0.2)
		var tw := n.create_tween()
		tw.tween_property(n, "scale", Vector3.ONE, 0.45).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)

## 着色器预热（修出招 / 击杀偶尔卡一下）：开场黑幕后面把每种地形（技能会临时铺出来的火、水、毒池、冰、蜡……）
## 在 at（地板下面，看不见）各摆一份，第一次编译放在开场；配合 FX.keep_alive，之后技能铺地形不再现编
func warm_grounds(at: Vector3) -> void:
	var keep_sounds := fire_sounds
	fire_sounds = 99      # 预热的火不出声
	var seen := {}
	for gname in Rules.DB.get("terrain", {}):
		var key := Rules.base_name(str(gname))
		if seen.has(key): continue
		seen[key] = true
		if seen.size() % 3 == 0:
			# 分几帧摆（一帧只编两三种），标题卡动画不整个停住
			fire_sounds = keep_sounds
			await get_tree().process_frame
			if not is_inside_tree(): return
			keep_sounds = fire_sounds
			fire_sounds = 99
		var n := _make_ground(str(gname), Vector2i(-50, -50))
		var base := _make_base(str(gname))
		if n == null and base == null: continue
		if n == null: n = Node3D.new()
		if base: n.add_child(base)
		add_child(n)
		n.global_position = at
		get_tree().create_timer(0.8, false).timeout.connect(n.queue_free)
	fire_sounds = keep_sounds

## 地形底座：地板上垫一块这种地形自己颜色的底（Into the Breach / Fire Emblem 式：先看颜色就知道是什么地），
## 颜色、花纹都在 data/scenery.json readability.terrain。后院的地板本来就是草坪，光靠草叶分不清低草高草
func _base_look(gname: String) -> Dictionary:
	if base_style.is_empty() or gname == "": return {}
	var key := Rules.base_name(gname)
	var types: Dictionary = base_style.get("types", {})
	if types.has(key): return types[key]
	if types.has(gname): return types[gname]
	var ui: Dictionary = Rules.terrain(gname).get("ui", {})
	if ui.has("col"):
		var cc: Array = ui["col"]
		return {"col": Color(float(cc[0]), float(cc[1]), float(cc[2])).to_html(false), "pattern": "none"}
	return {}

func _make_base(gname: String) -> MeshInstance3D:
	var look := _base_look(gname)
	if look.is_empty(): return null
	var col := Color(str(look.get("col", "ffffff")))
	var edge_col := col.lerp(Color.WHITE, float(base_style.get("lighten_edge", 0.3)))
	if look.has("edge_col"): edge_col = Color(str(look["edge_col"]))
	var mi := MeshInstance3D.new()
	var pm := PlaneMesh.new(); pm.size = Vector2(TILE, TILE)
	mi.mesh = pm
	var m := FX.smat("terrain_base", {"col": col, "edge_col": edge_col,
		"fill": float(look.get("fill", base_style.get("fill", 0.3))), "edge": float(look.get("edge", base_style.get("edge", 0.85))),
		"edge_width": float(base_style.get("edge_width", 0.08)), "inset": float(base_style.get("inset", 0.86)),
		"corner": float(base_style.get("corner", 0.22)), "pattern": int(BASE_PATTERN.get(str(look.get("pattern", "none")), 0)),
		"pattern_alpha": float(look.get("pattern_alpha", base_style.get("pattern_alpha", 0.32))),
		"pattern_scale": float(base_style.get("pattern_scale", 5.0))})
	m.render_priority = -2      # 先画底座，再画水面、脚下圈、移动范围
	mi.material_override = m
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	mi.position.y = 0.004
	mi.name = "Base"
	mi.set_meta("key", Rules.base_name(gname))
	return mi

func _base_key(c: Vector2i) -> String:
	var n: Node3D = terrain.get(c)
	if n == null: return ""
	var b := n.get_node_or_null("Base")
	return str(b.get_meta("key", "")) if b else ""

## 同种地形连成一片：底座伸到格线外接上邻格，只描一圈外框（和 _shore 一样，每次改地形把周围 9 格重算）
func _link_bases(center: Vector2i) -> void:
	for i in range(-1, 2):
		for j in range(-1, 2):
			var c := center + Vector2i(i, j)
			var key := _base_key(c)
			if key == "": continue
			var mat := (terrain[c].get_node("Base") as MeshInstance3D).material_override as ShaderMaterial
			var same := func(d: Vector2i) -> float: return 1.0 if _base_key(c + d) == key else 0.0
			mat.set_shader_parameter("sides", Vector4(same.call(Vector2i(0, -1)), same.call(Vector2i(1, 0)), same.call(Vector2i(0, 1)), same.call(Vector2i(-1, 0))))
			mat.set_shader_parameter("corners", Vector4(same.call(Vector2i(1, -1)), same.call(Vector2i(1, 1)), same.call(Vector2i(-1, 1)), same.call(Vector2i(-1, -1))))

func _retire(n: Node3D, animate: bool) -> void:
	if not animate:
		n.queue_free(); return
	for p in n.find_children("*", "GPUParticles3D", true, false):
		p.emitting = false
	var tw := n.create_tween()
	tw.tween_property(n, "scale", Vector3(1.0, 0.05, 1.0), 0.5).set_ease(Tween.EASE_IN)
	tw.tween_interval(1.5)
	tw.tween_callback(n.queue_free)

func _make_ground(gname: String, c: Vector2i) -> Node3D:
	match gname:
		"低草": return _grass(48, 0.157, Color(0.05, 0.1, 0.04), Color(0.65, 0.71, 0.36))
		"高草": return _grass(74, 0.44, Color(0.02, 0.06, 0.03), Color(0.44, 0.61, 0.32))
		"火焰": return _fire()
		"水洼": return _liquid(Color(0.02, 0.05, 0.08), Color(0.1, 0.27, 0.38), Color(0, 0, 0))
		"毒池": return _poison_pool()
		"雾": return _fog(Color(0.75, 0.78, 0.85, 0.32), Color(0.8, 0.82, 0.9))
		"毒雾": return _fog(Color(0.58, 0.69, 0.15, 0.34), Color(0.4, 0.8, 0.2))
		"乌云": return _cloud()
		"荆棘": return _thorns()
		"火炉": return _stove()
		"锅炉": return _boiler()
		"灶火": return _stove_fire()
		"电线": return _wire(c)
		"插线板": return _strip()
	if Rules.terrain(gname).get("unquenchable", false): return _stove_fire()
	# 地形批次 A（P4-B）：白模。方向变体（水流→、玩具轨道↑……）按本体画，箭头读规则表的 conveyor
	var dv = Rules.terrain(gname).get("conveyor", [0, 1])
	var dir := Vector2i(int(dv[0]), int(dv[1]))
	match Rules.base_name(gname):
		"冰面": return _ice()
		"冰刺": return _spikes()
		"水流": return _flow(dir)
		"熔蜡": return _liquid(Color(0.35, 0.28, 0.18), Color(0.95, 0.85, 0.62), Color(0.25, 0.15, 0.02))
		"蜡块": return _wax_block(1.0)
		"裂蜡块": return _wax_block(0.6)
		"坑洞": return _pit()
		"裂地板": return _cracks()
		"玩具轨道": return _track(dir)
		"泥": return _liquid(Color(0.08, 0.05, 0.02), Color(0.32, 0.22, 0.12), Color(0, 0, 0))
		"泡沫": return _foam()
		"油渍": return _oil()
		"积雪": return _snow()
		"瓦坡": return _slope(dir)
	return null

static func _mat(col: Color, rough := 0.6, metal := 0.0, alpha := 1.0) -> StandardMaterial3D:
	var m := StandardMaterial3D.new()
	m.albedo_color = Color(col.r, col.g, col.b, alpha)
	m.roughness = rough; m.metallic = metal
	if alpha < 1.0: m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	return m

func _box(size: Vector3, pos: Vector3, mat: Material, rot_y := 0.0) -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	var bm := BoxMesh.new(); bm.size = size
	mi.mesh = bm; mi.material_override = mat
	mi.position = pos; mi.rotation.y = rot_y
	return mi

## 泡沫（15 §3）：一层浅色的肥皂水，上面堆着大大小小、带一点虹彩的泡泡
func _foam() -> Node3D:
	var n := _liquid(Color(0.06, 0.09, 0.13), Color(0.32, 0.42, 0.52), Color(0.02, 0.03, 0.05))
	var tints := [Color(0.78, 0.86, 0.95), Color(0.72, 0.82, 0.92), Color(0.9, 0.78, 0.88), Color(0.76, 0.9, 0.86)]
	for i in 11:
		var mi := MeshInstance3D.new()
		var sm := SphereMesh.new()
		var r := randf_range(0.035, 0.11) if i > 2 else randf_range(0.11, 0.16)
		sm.radius = r; sm.height = r * 1.7; sm.radial_segments = 12; sm.rings = 6
		mi.mesh = sm
		var m := _mat(tints[i % tints.size()], 0.08, 0.0, 0.38)
		m.metallic_specular = 0.9
		m.rim_enabled = true; m.rim = 0.8; m.rim_tint = 0.2
		mi.material_override = m
		mi.position = Vector3(randf_range(-0.36, 0.36), r * 0.55, randf_range(-0.36, 0.36))
		mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		n.add_child(mi)
	return n

## 油渍（17 §2）：一摊发黑的琥珀色油，表面浮着几圈彩虹色的油膜
func _oil() -> Node3D:
	var n := _liquid(Color(0.05, 0.025, 0.0), Color(0.46, 0.22, 0.03), Color(0.1, 0.035, 0.0))
	var tints := [Color(0.55, 0.35, 0.75), Color(0.25, 0.6, 0.55), Color(0.75, 0.6, 0.25), Color(0.4, 0.45, 0.8)]
	for i in 5:
		var mi := MeshInstance3D.new()
		var cm := CylinderMesh.new()
		var r := randf_range(0.06, 0.16)
		cm.top_radius = r; cm.bottom_radius = r; cm.height = 0.004; cm.radial_segments = 16; cm.rings = 1
		mi.mesh = cm
		var m := _mat(tints[i % tints.size()], 0.05, 0.6, 0.28)
		m.rim_enabled = true; m.rim = 0.6
		mi.material_override = m
		mi.position = Vector3(randf_range(-0.3, 0.3), 0.02, randf_range(-0.3, 0.3))
		mi.scale = Vector3(1.0, 1.0, randf_range(0.5, 1.0))
		mi.rotation.y = randf_range(0.0, PI)
		mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		n.add_child(mi)
	return n

## 积雪（屋顶）：盖满一格的软雪堆，几团鼓包，表面有几点闪光。和冰面（贴地、透明的蓝）、泡沫（水上的泡泡）分开：雪是不透明的哑光白，鼓起来
func _snow() -> Node3D:
	var n := Node3D.new()
	var white := _mat(Color(0.86, 0.9, 0.97), 0.95)
	white.emission_enabled = true
	white.emission = Color(0.55, 0.62, 0.78)
	white.emission_energy_multiplier = 0.12
	var shade := _mat(Color(0.66, 0.73, 0.86), 0.95)
	var mounds := [[Vector3(0, 0, 0), Vector3(0.96, 0.12, 0.96), white]]
	for sx in [-1, 1]:
		for sz in [-1, 1]:     # 四个角也盖上，整格是雪，不是一个圆垫子
			mounds.append([Vector3(sx * 0.3, 0.0, sz * 0.3), Vector3(randf_range(0.36, 0.44), randf_range(0.08, 0.12), randf_range(0.36, 0.44)), white])
	for i in 4:
		var a := i * TAU / 4.0 + randf_range(-0.5, 0.5)
		var r := randf_range(0.1, 0.24)
		mounds.append([Vector3(cos(a) * r, 0.02, sin(a) * r), Vector3(randf_range(0.3, 0.46), randf_range(0.1, 0.2), randf_range(0.26, 0.4)), white if i % 3 else shade])
	for m in mounds:
		var mi := MeshInstance3D.new()
		var sm := SphereMesh.new()
		sm.radius = 0.5; sm.height = 1.0; sm.radial_segments = 14; sm.rings = 7
		mi.mesh = sm
		mi.material_override = m[2]
		mi.scale = m[1]
		mi.position = m[0]
		mi.rotation.y = randf() * TAU
		n.add_child(mi)
	# 闪光：几颗一明一暗的小星点
	var glint := FX.glow_mat(Color(0.9, 0.95, 1.0), 2.6)
	for i in 6:
		var q := MeshInstance3D.new()
		var qm := QuadMesh.new(); qm.size = Vector2(0.05, 0.05)
		q.mesh = qm; q.material_override = glint
		q.position = Vector3(randf_range(-0.36, 0.36), 0.0, randf_range(-0.36, 0.36))
		q.position.y = 0.08 + 0.1 * (1.0 - q.position.length() * 1.6)
		q.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		n.add_child(q)
		var tw := q.create_tween().set_loops()
		tw.tween_interval(randf_range(0.2, 2.0))
		tw.tween_property(q, "scale", Vector3.ONE * 1.6, 0.15)
		tw.tween_property(q, "scale", Vector3.ONE * 0.3, 0.5)
	return n

## 瓦坡（屋顶）：一条鼓起来的石板瓦斜坡，一排压一排往 dir 那边低下去；上面几道冰蓝的箭头往下滑（每回合把格上的单位往 dir 推一格）
func _slope(dir: Vector2i) -> Node3D:
	var n := Node3D.new()
	var root := Node3D.new()
	root.rotation.y = atan2(-float(dir.x), -float(dir.y))
	n.add_child(root)
	root.add_child(_box(Vector3(0.96, 0.05, 0.96), Vector3(0, 0.025, 0), _mat(Color(0.1, 0.11, 0.14), 0.8)))
	# 坡面：本地 -z 是下坡方向，上坡那头高 0.17
	var deck := Node3D.new()
	deck.rotation.x = -atan2(0.13, 0.92)
	deck.position.y = 0.1
	root.add_child(deck)
	var tones := [_mat(Color(0.2, 0.23, 0.31), 0.5), _mat(Color(0.16, 0.18, 0.25), 0.5), _mat(Color(0.24, 0.27, 0.36), 0.5)]
	var frost := _mat(Color(0.82, 0.88, 0.97), 0.9)
	for r in 4:
		var z := 0.345 - r * 0.23
		var off := 0.15 if r % 2 else 0.0
		var x := -0.46 - off
		var k := 0
		while x < 0.46:
			var a := maxf(x, -0.46)
			var b := minf(x + 0.3, 0.46)
			if b - a > 0.06:
				var t := _box(Vector3(b - a - 0.015, 0.035, 0.3), Vector3((a + b) * 0.5, 0.0, z), tones[(r + k) % 3])
				t.rotation.x = 0.12        # 每片瓦的下沿翘起来压住下一排
				deck.add_child(t)
			x += 0.3
			k += 1
		deck.add_child(_box(Vector3(0.9, 0.02, 0.035), Vector3(0, 0.028, z - 0.14), frost))   # 下沿积的一道白霜
	# 箭头：冰蓝、自己发光，顺坡往下走
	var glow := _mat(Color(0.6, 0.85, 1.0), 0.4)
	glow.emission_enabled = true
	glow.emission = Color(0.55, 0.85, 1.0)
	glow.emission_energy_multiplier = 1.6
	for i in 2:
		# 尖朝 -z（下坡）："∨" 的两臂往上坡张开
		var ch := Node3D.new()
		ch.add_child(_box(Vector3(0.34, 0.025, 0.085), Vector3(-0.11, 0.06, 0.08), glow, 0.75))
		ch.add_child(_box(Vector3(0.34, 0.025, 0.085), Vector3(0.11, 0.06, 0.08), glow, -0.75))
		ch.position.z = 0.22 - i * 0.36
		deck.add_child(ch)
		var tw := ch.create_tween().set_loops()
		tw.tween_property(ch, "position:z", ch.position.z - 0.36, 1.4)
		tw.tween_property(ch, "position:z", ch.position.z, 0.0)
	# 下坡那头：一小堆被推下来的雪
	for i in 3:
		var mi := MeshInstance3D.new()
		var sm := SphereMesh.new(); sm.radius = 0.5; sm.height = 1.0; sm.radial_segments = 10; sm.rings = 5
		mi.mesh = sm; mi.material_override = frost
		mi.scale = Vector3(randf_range(0.18, 0.28), 0.08, 0.12)
		mi.position = Vector3(-0.3 + i * 0.3 + randf_range(-0.05, 0.05), 0.03, -0.47)
		root.add_child(mi)
	return n

## 冰面：贴地的一块半透明冰，边上斜切，表面几道白色划痕
func _ice() -> Node3D:
	var n := Node3D.new()
	n.add_child(_box(Vector3(0.96, 0.04, 0.96), Vector3(0, 0.02, 0), _mat(Color(0.72, 0.88, 1.0), 0.05, 0.1, 0.72)))
	var scratch := _mat(Color(0.95, 0.98, 1.0), 0.3)
	for i in 3:
		n.add_child(_box(Vector3(randf_range(0.2, 0.45), 0.005, 0.015), Vector3(randf_range(-0.25, 0.25), 0.043, randf_range(-0.3, 0.3)), scratch, randf_range(-0.6, 0.6)))
	return n

## 冰刺：一簇尖锥
func _spikes() -> Node3D:
	var n := _ice()
	var m := _mat(Color(0.8, 0.92, 1.0), 0.1, 0.05, 0.85)
	for i in 7:
		var mi := MeshInstance3D.new()
		var cm := CylinderMesh.new()
		cm.top_radius = 0.0; cm.bottom_radius = randf_range(0.05, 0.09); cm.height = randf_range(0.25, 0.5)
		cm.radial_segments = 6
		mi.mesh = cm; mi.material_override = m
		mi.position = Vector3(randf_range(-0.32, 0.32), cm.height * 0.5, randf_range(-0.32, 0.32))
		mi.rotation = Vector3(randf_range(-0.25, 0.25), 0, randf_range(-0.25, 0.25))
		n.add_child(mi)
	return n

## 水流：水面 + 三道顺流移动的白色箭头
func _flow(dir: Vector2i) -> Node3D:
	var n := _liquid(Color(0.02, 0.06, 0.1), Color(0.12, 0.32, 0.45), Color(0, 0, 0))
	n.add_child(_chevrons(dir, FX.glow_mat(Color(0.75, 0.9, 1.0, 0.7), 1.3), 0.03))
	return n

func _chevrons(dir: Vector2i, mat: Material, y: float) -> Node3D:
	var root := Node3D.new()
	root.rotation.y = atan2(-float(dir.x), -float(dir.y))
	for i in 3:
		var ch := Node3D.new()
		ch.add_child(_box(Vector3(0.22, 0.01, 0.04), Vector3(-0.08, y, 0.06), mat, -0.7))
		ch.add_child(_box(Vector3(0.22, 0.01, 0.04), Vector3(0.08, y, 0.06), mat, 0.7))
		ch.position.z = 0.3 - i * 0.3
		root.add_child(ch)
		var tw := ch.create_tween().set_loops()
		tw.tween_property(ch, "position:z", ch.position.z - 0.3, 1.2)
		tw.tween_property(ch, "position:z", ch.position.z, 0.0)
	return root

## 蜡块：奶油色的方块，顶上有流下来的蜡泪和一根烛芯；h < 1 = 被撞裂过，矮一截、颜色暗
func _wax_block(h: float) -> Node3D:
	var n := Node3D.new()
	var col := Color(0.96, 0.88, 0.68) if h >= 1.0 else Color(0.82, 0.72, 0.52)
	var m := _mat(col, 0.35)
	m.subsurf_scatter_enabled = true
	m.subsurf_scatter_strength = 0.6
	var hh := 0.62 * h
	n.add_child(_box(Vector3(0.82, hh, 0.82), Vector3(0, hh * 0.5, 0), m))
	for i in 4:
		var drip := MeshInstance3D.new()
		var cm := CapsuleMesh.new(); cm.radius = 0.05; cm.height = randf_range(0.18, 0.32)
		drip.mesh = cm; drip.material_override = m
		var side: Vector2i = Rules.D4[i]
		drip.position = Vector3(side.x * 0.41 + randf_range(-0.2, 0.2) * absf(side.y), hh - cm.height * 0.4, side.y * 0.41 + randf_range(-0.2, 0.2) * absf(side.x))
		n.add_child(drip)
	if h >= 1.0:
		n.add_child(_box(Vector3(0.03, 0.12, 0.03), Vector3(0, hh + 0.06, 0), _mat(Color(0.1, 0.08, 0.06))))
	else:
		var crack := _mat(Color(0.25, 0.18, 0.1))
		n.add_child(_box(Vector3(0.5, 0.02, 0.025), Vector3(0, hh + 0.005, 0), crack, 0.5))
	return n

## 坑洞：地板上一个黑洞，边上一圈碎木
func _pit() -> Node3D:
	var n := Node3D.new()
	var dark := StandardMaterial3D.new()
	dark.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	dark.albedo_color = Color(0.01, 0.01, 0.02)
	n.add_child(_box(Vector3(0.86, 0.006, 0.86), Vector3(0, 0.006, 0), dark))
	var wood := _mat(Color(0.35, 0.24, 0.15), 0.9)
	for i in 8:
		var a := i * TAU / 8.0
		n.add_child(_box(Vector3(randf_range(0.12, 0.25), 0.03, 0.05), Vector3(cos(a) * 0.43, 0.02, sin(a) * 0.43), wood, -a + randf_range(-0.4, 0.4)))
	return n

## 裂地板：地板上几道深色裂缝
func _cracks() -> Node3D:
	var n := Node3D.new()
	var m := StandardMaterial3D.new()
	m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	m.albedo_color = Color(0.03, 0.02, 0.02)
	# 底下垫一块翘起来的浅色木板，深色地板上才看得出裂缝
	n.add_child(_box(Vector3(0.9, 0.012, 0.9), Vector3(0, 0.006, 0), _mat(Color(0.42, 0.3, 0.22), 0.9)))
	var p := Vector3(-0.4, 0.014, randf_range(-0.2, 0.2))
	for i in 5:
		var q := p + Vector3(0.18, 0, randf_range(-0.16, 0.16))
		var mid := (p + q) * 0.5
		n.add_child(_box(Vector3(p.distance_to(q), 0.004, 0.05), mid, m, -atan2(q.z - p.z, q.x - p.x)))
		if i == 2: n.add_child(_box(Vector3(0.25, 0.004, 0.02), mid + Vector3(0, 0, 0.12), m, 1.2))
		p = q
	return n

## 玩具轨道：两根铁轨 + 枕木，上面有往前走的箭头
func _track(dir: Vector2i) -> Node3D:
	var n := Node3D.new()
	var root := Node3D.new()
	root.rotation.y = atan2(-float(dir.x), -float(dir.y))
	n.add_child(root)
	var wood := _mat(Color(0.55, 0.32, 0.2), 0.8)
	var rail := _mat(Color(0.75, 0.75, 0.8), 0.3, 0.8)
	for i in 4: root.add_child(_box(Vector3(0.6, 0.03, 0.08), Vector3(0, 0.015, -0.375 + i * 0.25), wood))
	for x in [-0.2, 0.2]: root.add_child(_box(Vector3(0.04, 0.05, 1.0), Vector3(x, 0.045, 0), rail))
	n.add_child(_chevrons(dir, FX.glow_mat(Color(1.0, 0.7, 0.4, 0.8), 1.2), 0.08))
	return n

func _grass(count: int, height: float, root: Color, tip: Color) -> Node3D:
	var n := Node3D.new()
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	# 一片叶子：细长三角（两面），UV.y 1=根 0=尖
	var w := 0.049
	var verts := [Vector3(-w, 0, 0), Vector3(w, 0, 0), Vector3(0.01, height, 0.02)]
	var uvs := [Vector2(0, 1), Vector2(1, 1), Vector2(0.5, 0)]
	for i in 3:
		st.set_uv(uvs[i]); st.set_normal(Vector3(0, 0.3, 1).normalized()); st.add_vertex(verts[i])
	var mesh := st.commit()
	var mm := MultiMesh.new()
	mm.transform_format = MultiMesh.TRANSFORM_3D
	mm.mesh = mesh
	mm.instance_count = count
	for i in count:
		var b := Basis(Vector3.UP, randf() * TAU)
		b = b.rotated(Vector3(randf() - 0.5, 0, randf() - 0.5).normalized(), randf_range(-0.25, 0.25))
		var sc := randf_range(0.6, 1.25)
		b = b.scaled(Vector3(sc, sc * randf_range(0.8, 1.2), sc))
		mm.set_instance_transform(i, Transform3D(b, Vector3(randf_range(-0.45, 0.45), 0, randf_range(-0.45, 0.45))))
	var mmi := MultiMeshInstance3D.new()
	mmi.multimesh = mm
	mmi.material_override = FX.smat("grass", {"root_col": root, "tip_col": tip, "sway": 0.1 if height < 0.4 else 0.16})
	mmi.name = "Grass"
	n.add_child(mmi)
	return n

const Atmosphere = preload("res://night/phenomena.gd")

func _fire() -> Node3D:
	var n := Node3D.new()
	Atmosphere.campfire(n)
	n.add_child(FX.embers(18))
	var sm2 := FX.smoke(8, Vector3(0.25, 0.05, 0.25), Color(0.06, 0.05, 0.05, 0.5), 0.8, 1.0)
	sm2.position.y = 0.7
	n.add_child(sm2)
	var l := OmniLight3D.new()
	l.light_color = Color(1.0, 0.5, 0.18); l.light_energy = 1.08; l.omni_range = 2.45
	l.shadow_enabled = false
	l.position.y = 0.6
	n.add_child(l)
	var tw := l.create_tween().set_loops()
	for i in 6:
		tw.tween_property(l, "light_energy", randf_range(.72, 1.28), randf_range(0.06, 0.16))
	if fire_sounds < 4:
		fire_sounds += 1
		Audio.loop_sfx("fire_loop", n, -14.0)
		n.tree_exiting.connect(func(): fire_sounds -= 1)
	return n

## 火炉（厨房）：挡路的铸铁灶台，齐腰高；四个炉圈烧得发红，炉门透火光（规则：不能走上去，撞上去额外燃烧，每个场景回合在旁边点一格灶火）
func _stove() -> Node3D:
	var n := Node3D.new()
	var iron := _mat(Color(0.07, 0.065, 0.07), 0.45, 0.6)
	var rim := _mat(Color(0.16, 0.14, 0.14), 0.4, 0.7)
	var hot := FX.glow_mat(Color(1.0, 0.36, 0.08), 2.4)
	var top := 0.72
	n.add_child(_box(Vector3(0.84, top - 0.08, 0.8), Vector3(0, (top - 0.08) / 2 + 0.08, 0), iron))
	n.add_child(_box(Vector3(0.9, 0.05, 0.86), Vector3(0, top, 0), rim))
	for sx in [-1, 1]:
		for sz in [-1, 1]:
			n.add_child(_box(Vector3(0.08, 0.1, 0.08), Vector3(0.36 * sx, 0.05, 0.34 * sz), rim))
	# 炉门：两扇小窗透出火光，外面一根黄铜横杆
	for sx in [-1, 1]:
		n.add_child(_box(Vector3(0.32, 0.3, 0.02), Vector3(0.2 * sx, 0.36, 0.405), rim))
		var w := _box(Vector3(0.2, 0.12, 0.02), Vector3(0.2 * sx, 0.36, 0.415), hot)
		w.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		n.add_child(w)
	n.add_child(_box(Vector3(0.6, 0.025, 0.025), Vector3(0, 0.56, 0.44), _mat(Color(0.76, 0.55, 0.27), 0.35, 0.8)))
	for k in 4:
		var c := Vector3(0.2 * (1 if k % 2 else -1), top + 0.03, 0.19 * (1 if k < 2 else -1))
		var ring := MeshInstance3D.new()
		var tm := TorusMesh.new(); tm.inner_radius = 0.09; tm.outer_radius = 0.13; tm.rings = 16; tm.ring_segments = 6
		ring.mesh = tm; ring.material_override = rim; ring.position = c
		n.add_child(ring)
		var glow := MeshInstance3D.new()
		var cm := CylinderMesh.new(); cm.top_radius = 0.09; cm.bottom_radius = 0.09; cm.height = 0.01; cm.radial_segments = 14
		glow.mesh = cm; glow.material_override = hot; glow.position = c
		glow.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		n.add_child(glow)
	# 烟囱
	var pipe := MeshInstance3D.new()
	var pm := CylinderMesh.new(); pm.top_radius = 0.06; pm.bottom_radius = 0.06; pm.height = 0.6; pm.radial_segments = 10
	pipe.mesh = pm; pipe.material_override = iron; pipe.position = Vector3(0, top + 0.3, -0.33)
	n.add_child(pipe)
	var em := FX.embers(8, Vector3(0.3, 0.05, 0.3))
	em.position.y = top
	n.add_child(em)
	var l := OmniLight3D.new()
	l.light_color = Color(1.0, 0.42, 0.14); l.light_energy = 0.9; l.omni_range = 1.8
	l.position = Vector3(0, 0.4, 0.6)
	n.add_child(l)
	return n

## 一根软管：沿 pts 的圆管网格（电线用）
static func _tube(pts: Array, r: float, sides := 6) -> ArrayMesh:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var rings := []
	for i in pts.size():
		var a: Vector3 = pts[maxi(i - 1, 0)]
		var b: Vector3 = pts[mini(i + 1, pts.size() - 1)]
		var tg := (b - a).normalized()
		var side := tg.cross(Vector3.UP).normalized()
		if side.length() < 0.01: side = Vector3.RIGHT
		var up := side.cross(tg).normalized()
		var ring := []
		for k in sides:
			var ang := TAU * k / sides
			ring.append(pts[i] + (side * cos(ang) + up * sin(ang)) * r)
		rings.append(ring)
	for i in rings.size() - 1:
		for k in sides:
			var k2 := (k + 1) % sides
			for v in [rings[i][k], rings[i + 1][k], rings[i + 1][k2], rings[i][k], rings[i + 1][k2], rings[i][k2]]:
				st.add_vertex(v)
	st.generate_normals()
	return st.commit()

## 电线（客厅）：一根松垮的黑色电源线蜿蜒穿过这一格（导电、能烧）。从这一格的一条边进、另一条边出：
## 邻格也是电线就朝它接过去，否则按格子奇偶横着或竖着走；中间一段绝缘皮破了露出铜丝，
## 时不时有一小点蓝白的电光顺着线溜过去
func _wire(c: Vector2i) -> Node3D:
	var n := Node3D.new()
	var dirs := []
	for d in [Vector2i(1, 0), Vector2i(-1, 0), Vector2i(0, 1), Vector2i(0, -1)]:
		if str(s.ground.get(c + d, "")) == "电线": dirs.append(d)
	if dirs.size() == 0:
		dirs = [Vector2i(1, 0), Vector2i(-1, 0)] if (c.x + c.y) % 2 == 0 else [Vector2i(0, 1), Vector2i(0, -1)]
	elif dirs.size() == 1:
		dirs.append(-dirs[0])
	var a := Vector3(dirs[0].x, 0, dirs[0].y) * 0.5
	var b := Vector3(dirs[1].x, 0, dirs[1].y) * 0.5
	var ax := (b - a).normalized()
	var perp := Vector3(-ax.z, 0, ax.x) if (b - a).length() > 0.9 else (a + b).normalized() * -1.0
	var pts := []
	var N := 14
	var ph := randf() * TAU
	for i in N + 1:
		var t := float(i) / N
		var p: Vector3
		if (b - a).length() > 0.9:     # 直穿：S 形蛇行
			p = a.lerp(b, t) + perp * sin(t * TAU * 1.0 + ph) * 0.16 * sin(t * PI)
		else:                          # 拐弯：经过格子中间附近的一条弧
			p = a.lerp(Vector3.ZERO, t * 2.0) if t < 0.5 else Vector3.ZERO.lerp(b, t * 2.0 - 1.0)
			p += perp * 0.12 * sin(t * PI)
		p.y = 0.04 + 0.014 * sin(t * 9.0 + ph) * sin(t * PI)
		pts.append(p)
	var cable := MeshInstance3D.new()
	cable.mesh = _tube(pts, 0.04, 8)
	var rubber := _mat(Color(0.05, 0.05, 0.06), 0.3)
	rubber.rim_enabled = true; rubber.rim = 0.7; rubber.rim_tint = 0.1
	cable.material_override = rubber
	n.add_child(cable)
	# 线底下地板上一道淡淡的蓝色电晕，慢慢一明一暗（一眼看出这是带电的线）
	var halo := MeshInstance3D.new()
	var hs := SurfaceTool.new()
	hs.begin(Mesh.PRIMITIVE_TRIANGLES)
	for i in pts.size() - 1:
		var q := []
		for pi in [i, i + 1]:
			var a2: Vector3 = pts[maxi(pi - 1, 0)]
			var b2: Vector3 = pts[mini(pi + 1, pts.size() - 1)]
			var sd := (b2 - a2).cross(Vector3.UP).normalized() * 0.11
			var p0: Vector3 = pts[pi]; p0.y = 0.012
			q.append([p0 - sd, p0, p0 + sd])
		for k in 2:
			var tri := [[q[0][k], 0.0 if k == 0 else 1.0], [q[1][k], 0.0 if k == 0 else 1.0], [q[1][k + 1], 1.0 if k == 0 else 0.0],
				[q[0][k], 0.0 if k == 0 else 1.0], [q[1][k + 1], 1.0 if k == 0 else 0.0], [q[0][k + 1], 1.0 if k == 0 else 0.0]]
			for v in tri:
				hs.set_color(Color(1, 1, 1, v[1]))
				hs.add_vertex(v[0])
	halo.mesh = hs.commit()
	var hm := StandardMaterial3D.new()
	hm.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	hm.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	hm.blend_mode = BaseMaterial3D.BLEND_MODE_ADD
	hm.vertex_color_use_as_albedo = true
	hm.cull_mode = BaseMaterial3D.CULL_DISABLED
	hm.albedo_color = Color(0.3, 0.55, 1.0, 0.3)
	halo.material_override = hm
	halo.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	n.add_child(halo)
	var htw := halo.create_tween().set_loops()
	htw.tween_property(hm, "albedo_color:a", 0.45, randf_range(0.9, 1.4)).set_trans(Tween.TRANS_SINE)
	htw.tween_property(hm, "albedo_color:a", 0.15, randf_range(0.9, 1.4)).set_trans(Tween.TRANS_SINE)
	# 绝缘皮裂开、露出铜丝的一小段
	var j := 6 + randi() % 3
	var cu := MeshInstance3D.new()
	cu.mesh = _tube([pts[j].lerp(pts[j + 1], 0.1), pts[j].lerp(pts[j + 1], 0.9)], 0.046, 8)
	var copper := _mat(Color(0.75, 0.42, 0.18), 0.3, 0.8)
	copper.emission_enabled = true; copper.emission = Color(0.9, 0.45, 0.15); copper.emission_energy_multiplier = 0.25
	cu.material_override = copper
	n.add_child(cu)
	# 一小团电光顺着线溜过去，隔一阵一次
	var spark := MeshInstance3D.new()
	var qm := QuadMesh.new(); qm.size = Vector2(0.12, 0.12)
	spark.mesh = qm
	spark.material_override = FX.glow_mat(Color(0.6, 0.85, 1.0), 3.0)
	spark.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	spark.scale = Vector3.ZERO
	n.add_child(spark)
	var tw := spark.create_tween().set_loops()
	tw.tween_interval(randf_range(1.0, 3.5))
	tw.tween_callback(func(): spark.scale = Vector3.ONE)
	tw.tween_method(func(v: float):
		var f := v * (pts.size() - 1)
		var i0 := mini(int(f), pts.size() - 2)
		spark.position = (pts[i0] as Vector3).lerp(pts[i0 + 1], f - i0) + Vector3(0, 0.03, 0)
		spark.scale = Vector3.ONE * (0.6 + 0.6 * randf()), 0.0, 1.0, 0.45)
	tw.tween_callback(func(): spark.scale = Vector3.ZERO)
	return n

## 插线板（客厅）：挡路的一大块插线板趴在地上，插满了胖胖的插头、电线往外拖；一头的红色开关亮着，
## 插口里时不时噼啪冒一下蓝白的火花
func _strip() -> Node3D:
	var n := Node3D.new()
	var shell := _mat(Color(0.72, 0.69, 0.62), 0.45)
	var shade := _mat(Color(0.45, 0.43, 0.39), 0.5)
	var dark := _mat(Color(0.05, 0.05, 0.055), 0.5)
	var cord := _mat(Color(0.035, 0.035, 0.04), 0.35)
	var brass := _mat(Color(0.72, 0.56, 0.28), 0.35, 0.8)
	var ang := 0.35 if randi() % 2 else -0.35
	var body := Node3D.new()
	body.rotation.y = ang
	body.scale = Vector3(1.08, 1.35, 1.2)
	n.add_child(body)
	body.add_child(_box(Vector3(0.86, 0.16, 0.34), Vector3(0, 0.08, 0), shell))
	body.add_child(_box(Vector3(0.88, 0.03, 0.36), Vector3(0, 0.015, 0), shade))
	# 插口：一排 5 个，三个插着东西
	var plugs := [0, 2, 3]
	for k in 5:
		var x := -0.3 + 0.15 * k
		var face := MeshInstance3D.new()
		var cm := CylinderMesh.new(); cm.top_radius = 0.055; cm.bottom_radius = 0.055; cm.height = 0.01; cm.radial_segments = 12
		face.mesh = cm; face.material_override = shade; face.position = Vector3(x, 0.165, 0)
		body.add_child(face)
		if k in plugs:
			var h := 0.16 + 0.06 * (k % 2)
			body.add_child(_box(Vector3(0.11, h, 0.13), Vector3(x, 0.17 + h / 2, 0), dark if k == 3 else shell))
			body.add_child(_box(Vector3(0.09, 0.02, 0.11), Vector3(x, 0.17 + h + 0.01, 0), shade if k != 3 else cord))
			# 插头后面拖出的电线，弯到地上再出格
			var z0 := -1.0 if k % 2 else 1.0
			var cpts := [Vector3(x, 0.17 + h * 0.6, 0.065 * z0), Vector3(x, 0.12, 0.2 * z0), Vector3(x + 0.04, 0.03, 0.32 * z0),
				Vector3(x + 0.1 * z0, 0.025, 0.46 * z0)]
			var cm2 := MeshInstance3D.new()
			cm2.mesh = _tube(cpts, 0.018, 6)
			cm2.material_override = cord
			body.add_child(cm2)
		else:
			for sx in [-1, 1]:
				body.add_child(_box(Vector3(0.012, 0.012, 0.035), Vector3(x + 0.02 * sx, 0.172, 0), dark))
	# 开关：红色的翘板灯
	var sw := _box(Vector3(0.1, 0.05, 0.12), Vector3(0.38, 0.185, 0), _mat(Color(0.3, 0.04, 0.03), 0.4))
	sw.rotation.z = 0.25
	body.add_child(sw)
	var lamp_mat := _mat(Color(1.0, 0.3, 0.15), 0.4)
	lamp_mat.emission_enabled = true; lamp_mat.emission = Color(1.0, 0.25, 0.1); lamp_mat.emission_energy_multiplier = 6.0
	var lamp := _box(Vector3(0.085, 0.03, 0.11), Vector3(0.38, 0.21, 0), lamp_mat)
	lamp.rotation.z = 0.25
	lamp.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	body.add_child(lamp)
	# 自己的电源线：从另一头拖出格
	var own := MeshInstance3D.new()
	own.mesh = _tube([Vector3(-0.43, 0.06, 0), Vector3(-0.52, 0.03, 0.05), Vector3(-0.62, 0.025, 0.02)], 0.022, 6)
	own.material_override = cord
	body.add_child(own)
	body.add_child(_box(Vector3(0.012, 0.03, 0.3), Vector3(-0.2, 0.161, 0), brass))   # 一道黄铜压条
	var l := OmniLight3D.new()
	l.light_color = Color(1.0, 0.35, 0.18); l.light_energy = 0.35; l.omni_range = 0.9
	l.position = Vector3(0.38, 0.35, 0)
	body.add_child(l)
	# 火花：插口里隔一阵噼啪一下（短闪电 + 一点亮光）
	var tm := Timer.new()
	tm.wait_time = randf_range(1.2, 2.6)
	tm.autostart = true
	n.add_child(tm)
	tm.timeout.connect(func():
		if not n.is_inside_tree(): return
		tm.wait_time = randf_range(1.2, 3.2)
		var k: int = plugs[randi() % plugs.size()]
		var base := body.to_global(Vector3(-0.3 + 0.15 * k + 0.07, 0.2, 0.0))
		FX.bolt(self, base, base + Vector3(randf_range(-0.12, 0.12), randf_range(0.08, 0.18), randf_range(-0.12, 0.12)), Color(0.65, 0.85, 1.0), 0.14, 0.04, 0.012)
		FX.flash_light(self, base + Vector3(0, 0.1, 0), Color(0.6, 0.8, 1.0), 1.6, 1.5, 0.15))
	return n

## 锅炉（地下室，27 §2）：挡路的老式铸铁锅炉，矮胖的圆罐 + 压力表 + 往上走的管子，炉门一条红缝。
## 规则：撞上去燃烧 1 层；四周 8 格的冰每轮融回水，寒潮冻不到。所以画一圈淡淡的暖光和往上飘的白汽
func _boiler() -> Node3D:
	var n := Node3D.new()
	var iron := _mat(Color(0.11, 0.08, 0.07), 0.55, 0.55)
	var rust := _mat(Color(0.32, 0.15, 0.08), 0.75, 0.3)
	var brass := _mat(Color(0.76, 0.55, 0.27), 0.35, 0.8)
	var hot := FX.glow_mat(Color(1.0, 0.32, 0.08), 2.2)
	var tank := MeshInstance3D.new()
	var cm := CylinderMesh.new(); cm.top_radius = 0.34; cm.bottom_radius = 0.38; cm.height = 0.7; cm.radial_segments = 18
	tank.mesh = cm; tank.material_override = rust; tank.position = Vector3(0, 0.39, 0)
	n.add_child(tank)
	var dome := MeshInstance3D.new()
	var sm := SphereMesh.new(); sm.radius = 0.34; sm.height = 0.36; sm.is_hemisphere = true; sm.radial_segments = 18; sm.rings = 6
	dome.mesh = sm; dome.material_override = iron; dome.position = Vector3(0, 0.74, 0)
	n.add_child(dome)
	for y in [0.16, 0.62]:
		var band := MeshInstance3D.new()
		var bm := CylinderMesh.new(); bm.top_radius = 0.37 if y < 0.5 else 0.35; bm.bottom_radius = bm.top_radius; bm.height = 0.04; bm.radial_segments = 18
		band.mesh = bm; band.material_override = iron; band.position = Vector3(0, y, 0)
		n.add_child(band)
	n.add_child(_box(Vector3(0.6, 0.04, 0.6), Vector3(0, 0.02, 0), iron))
	# 炉门：一条红缝
	var slit := _box(Vector3(0.24, 0.06, 0.02), Vector3(0, 0.26, 0.375), hot)
	slit.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	n.add_child(slit)
	n.add_child(_box(Vector3(0.3, 0.2, 0.03), Vector3(0, 0.28, 0.36), iron))
	# 压力表
	var gauge := MeshInstance3D.new()
	var gm := CylinderMesh.new(); gm.top_radius = 0.08; gm.bottom_radius = 0.08; gm.height = 0.03; gm.radial_segments = 14
	gauge.mesh = gm; gauge.material_override = _mat(Color(0.92, 0.9, 0.82), 0.4, 0.0)
	gauge.rotation_degrees = Vector3(90, 0, 0); gauge.position = Vector3(0.14, 0.56, 0.35)
	n.add_child(gauge)
	n.add_child(_box(Vector3(0.012, 0.06, 0.01), Vector3(0.15, 0.58, 0.37), _mat(Color(0.7, 0.08, 0.06), 0.5, 0.0), 0.5))
	# 管子：从顶上往后墙走
	var pipe := MeshInstance3D.new()
	var pm := CylinderMesh.new(); pm.top_radius = 0.055; pm.bottom_radius = 0.055; pm.height = 0.7; pm.radial_segments = 10
	pipe.mesh = pm; pipe.material_override = brass; pipe.position = Vector3(-0.1, 1.15, -0.05)
	n.add_child(pipe)
	var elbow := MeshInstance3D.new()
	var em2 := CylinderMesh.new(); em2.top_radius = 0.055; em2.bottom_radius = 0.055; em2.height = 0.5; em2.radial_segments = 10
	elbow.mesh = em2; elbow.material_override = brass; elbow.rotation_degrees = Vector3(90, 0, 0); elbow.position = Vector3(-0.1, 1.48, -0.28)
	n.add_child(elbow)
	var steam := FX.smoke(6, Vector3(0.12, 0.05, 0.12), Color(0.85, 0.88, 0.92, 0.28), 0.5, 0.5)
	steam.position = Vector3(0.16, 0.86, 0.0)
	n.add_child(steam)
	var l := OmniLight3D.new()
	l.light_color = Color(1.0, 0.5, 0.22); l.light_energy = 0.8; l.omni_range = 2.2
	l.position = Vector3(0, 0.35, 0.55)
	n.add_child(l)
	return n

## 灶火（厨房）：火炉生出来的火，扑不灭。和普通火焰分开：蓝色的根、白金色的芯、铸铁炉圈，光不怎么晃
func _stove_fire() -> Node3D:
	var n := Node3D.new()
	var rim := _mat(Color(0.12, 0.1, 0.1), 0.4, 0.7)
	var ring := MeshInstance3D.new()
	var tm := TorusMesh.new(); tm.inner_radius = 0.3; tm.outer_radius = 0.38; tm.rings = 20; tm.ring_segments = 6
	ring.mesh = tm; ring.material_override = rim; ring.position.y = 0.02
	n.add_child(ring)
	for b in 4:
		n.add_child(_box(Vector3(0.68, 0.03, 0.04), Vector3(0, 0.03, 0), rim, b * PI / 4))
	var flames := Node3D.new()
	Atmosphere.campfire(flames, [Vector3(0.08, 0.3, 1.6), Vector3(0.5, 0.9, 1.9), Vector3(1.6, 1.3, 0.55)])
	flames.scale = Vector3(1.05, 1.3, 1.05)
	n.add_child(flames)
	n.add_child(FX.embers(22, Vector3(0.35, 0.05, 0.35), Color(0.6, 0.85, 1.0)))
	var l := OmniLight3D.new()
	l.light_color = Color(0.55, 0.75, 1.0); l.light_energy = 1.3; l.omni_range = 2.6
	l.position.y = 0.7
	n.add_child(l)
	var tw := l.create_tween().set_loops()
	for i in 4:
		tw.tween_property(l, "light_energy", randf_range(1.15, 1.4), randf_range(0.2, 0.4))
	if fire_sounds < 4:
		fire_sounds += 1
		Audio.loop_sfx("fire_loop", n, -12.0)
		n.tree_exiting.connect(func(): fire_sounds -= 1)
	return n

func _liquid(deep: Color, shallow: Color, glow: Color) -> Node3D:
	var n := Node3D.new()
	var mi := MeshInstance3D.new()
	var pm := PlaneMesh.new(); pm.size = Vector2.ONE
	mi.mesh = pm
	mi.material_override = FX.smat("liquid", {"n1": FX.normal_noise(0), "n2": FX.normal_noise(1), "deep": deep, "shallow": shallow, "glow": glow})
	mi.position.y = 0.012
	mi.name = "Surface"
	n.set_meta("pool", 2 if glow.g > 0.0 else 1)
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	n.add_child(mi)
	return n

func _pool(c: Vector2i) -> float:
	var item: Node3D = terrain.get(c)
	return float(item.get_meta("pool",0)) if item else 0.

func _shore(center: Vector2i) -> void:
	# N,E,S,W / NE,SE,SW,NW. Corners fill a 2x2 interior, never bridge diagonal pools.
	for i in range(-1,2):
		for j in range(-1,2):
			var c := center + Vector2i(i,j)
			if _pool(c) == 0.: continue
			var mat := terrain[c].get_node("Surface").material_override as ShaderMaterial
			var x := Vector2i.RIGHT
			var z := Vector2i.DOWN
			mat.set_shader_parameter("sides", Vector4(_pool(c-z),_pool(c+x),_pool(c+z),_pool(c-x)))
			mat.set_shader_parameter("corners", Vector4(_pool(c+x-z),_pool(c+x+z),_pool(c-x+z),_pool(c-x-z)))

func _poison_pool() -> Node3D:
	var n := _liquid(Color(0.03, 0.07, 0.01), Color(0.25, 0.45, 0.05), Color(0.12, 0.3, 0.0))
	var bub := FX.particles({"amount": 10, "life": 1.4, "box": Vector3(0.35, 0.0, 0.35), "dir": Vector3.UP, "spread": 5.0,
		"v0": 0.05, "v1": 0.15, "s0": 0.04, "s1": 0.09, "scale_curve": [[0, 0.2], [0.8, 1.0], [1, 1.4]],
		"colors": [Color(1, 1, 1, 0.9), Color(1, 1, 1, 0)], "mat": FX.glow_mat(Color(0.55, 0.95, 0.2), 1.8)})
	bub.position.y = 0.02
	n.add_child(bub)
	var mist := FX.gas(Color(0.4, 0.7, 0.15, 0.18), 5, Vector3(0.3, 0.02, 0.3), 0.8, 3.5, 0.12)
	n.add_child(mist)
	return n

## 雾：一格一块。几层水平雾片叠成雾块（只画在本格方框里，贴地层带细框），
## 再加几团不乱飘的小烟（local 坐标、没有湍流），所以一眼看得出雾占了哪几格。
## 以前用 FogVolume + 大颗随机飘的烟：体积雾按视锥体素算，会糊出格子，烟会往外飘。
const FOG_LAYERS := [0.03, 0.2, 0.38, 0.56]

func _fog(col: Color, vol: Color) -> Node3D:
	var n := Node3D.new()
	var pm := PlaneMesh.new(); pm.size = Vector2(TILE * 0.98, TILE * 0.98)
	for i in FOG_LAYERS.size():
		var mi := MeshInstance3D.new()
		mi.mesh = pm
		mi.material_override = FX.smat("fog_tile", {"tint": Color(vol.r, vol.g, vol.b, col.a + 0.08),
			"rim_col": Color(vol.r * 1.1, vol.g * 1.1, vol.b * 1.1, 0.65), "layer": float(i) / (FOG_LAYERS.size() - 1)})
		mi.position.y = FOG_LAYERS[i]
		mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		n.add_child(mi)
	var g := FX.particles({"amount": 7, "life": 3.5, "box": Vector3(0.24, 0.08, 0.24), "dir": Vector3.UP, "spread": 4.0,
		"v0": 0.01, "v1": 0.035, "s0": 0.32, "s1": 0.46, "scale_curve": [[0, 0.6], [1, 1.0]], "local": true,
		"quad": Vector2(1, 1), "mat": FX.soft_mat(Color(col.r, col.g, col.b, col.a * 0.9), 0.3, 0.6)})
	g.position.y = 0.2
	g.preprocess = 4.0
	n.add_child(g)
	return n

func _cloud() -> Node3D:
	var n := _fog(Color(0.25, 0.26, 0.32, 0.25), Color(0.4, 0.42, 0.5))
	var puffs := FX.particles({"amount": 12, "life": 3.5, "box": Vector3(0.26, 0.08, 0.26), "dir": Vector3.UP, "spread": 4.0,
		"v0": 0.0, "v1": 0.02, "s0": 0.4, "s1": 0.58, "scale_curve": [[0, 0.6], [1, 1.0]], "local": true,
		"quad": Vector2(1, 1), "mat": FX.soft_mat(Color(0.13, 0.13, 0.17, 0.85), 0.3, 0.6)})
	puffs.position.y = 1.49
	puffs.preprocess = 3.0
	n.add_child(puffs)
	var rain := FX.particles({"amount": 40, "life": 0.5, "box": Vector3(0.42, 0.02, 0.42), "dir": Vector3.DOWN, "spread": 3.0,
		"v0": 3.5, "v1": 4.0, "s0": 1.0, "s1": 1.0, "quad": Vector2(0.012, 0.22),
		"colors": [Color(1, 1, 1, 0.6), Color(1, 1, 1, 0.3)], "mat": FX.glow_mat(Color(0.6, 0.7, 0.9), 0.9)})
	rain.position.y = 1.6
	n.add_child(rain)
	var l := OmniLight3D.new()
	l.light_color = Color(0.6, 0.75, 1.0); l.light_energy = 0.0; l.omni_range = 3.0
	l.position.y = 1.4
	n.add_child(l)
	var t := Timer.new()
	t.wait_time = randf_range(2.0, 4.0); t.autostart = true
	n.add_child(t)
	t.timeout.connect(func():
		if not is_instance_valid(n) or not n.is_inside_tree(): return
		t.wait_time = randf_range(2.5, 5.0)
		var p := n.global_position
		FX.bolt(n, p + Vector3(randf_range(-0.3, 0.3), 1.7, randf_range(-0.3, 0.3)), p + Vector3(randf_range(-0.2, 0.2), 0.9, 0), Color(0.6, 0.8, 1.0), 0.18, 0.12, 0.025)
		l.light_energy = 4.0
		l.create_tween().tween_property(l, "light_energy", 0.0, 0.3))
	return n

func _thorns() -> Node3D:
	var n := Node3D.new()
	var m := StandardMaterial3D.new()
	m.albedo_color = Color(0.16, 0.05, 0.08); m.roughness = 0.5
	m.emission_enabled = true; m.emission = Color(0.25, 0.0, 0.05); m.emission_energy_multiplier = 0.4
	for i in 11:
		var mi := MeshInstance3D.new()
		var cm := CylinderMesh.new()
		cm.top_radius = 0.0; cm.bottom_radius = randf_range(0.025, 0.05); cm.height = randf_range(0.25, 0.55)
		cm.radial_segments = 5; cm.rings = 1
		mi.mesh = cm
		mi.material_override = m
		mi.position = Vector3(randf_range(-0.38, 0.38), cm.height * 0.4, randf_range(-0.38, 0.38))
		mi.rotation = Vector3(randf_range(-0.6, 0.6), randf() * TAU, randf_range(-0.6, 0.6))
		n.add_child(mi)
	var vine := MeshInstance3D.new()
	var tm := TorusMesh.new(); tm.inner_radius = 0.3; tm.outer_radius = 0.36; tm.rings = 10; tm.ring_segments = 4
	vine.mesh = tm; vine.material_override = m; vine.position.y = 0.05; vine.scale = Vector3(1, 0.4, 1)
	n.add_child(vine)
	return n

## 单位踩进草里：草抖一下
func rustle(c: Vector2i) -> void:
	var n: Node3D = terrain.get(c)
	if n == null: return
	var g := n.get_node_or_null("Grass")
	if g:
		var m: ShaderMaterial = g.material_override
		m.set_shader_parameter("shiver", 1.0)
		var tw := g.create_tween()
		tw.tween_method(func(v): m.set_shader_parameter("shiver", v), 1.0, 0.0, 0.8)

## 草被点燃：先烧焦再换成火焰
func burn_grass(c: Vector2i) -> void:
	var n: Node3D = terrain.get(c)
	if n == null: return
	var g := n.get_node_or_null("Grass")
	if g:
		var m: ShaderMaterial = g.material_override
		var tw := g.create_tween()
		tw.tween_method(func(v): m.set_shader_parameter("burn", v), 0.0, 1.0, 0.35)

func ripple(c: Vector2i) -> void:
	var n: Node3D = terrain.get(c)
	if n == null: return
	var surf := n.get_node_or_null("Surface")
	if surf:
		var m: ShaderMaterial = surf.material_override
		var tw := surf.create_tween()
		tw.tween_method(func(v): m.set_shader_parameter("ripple", v), 1.0, 0.0, 1.4)

## 通电：电沿导体网传到这一格时调用。水面整片爬满电弧（按世界坐标取噪声，相邻水格的电弧连成一片），
## 乌云里闪；站着的导体单位身上缠几道电弧。水面不另加闪电模型（HDR 闪电叠在高光水面上会整格泛白，盖住电弧）。
func electrify(c: Vector2i, dur := 1.3) -> void:
	var col := Color(0.6, 0.82, 1.0)
	var n: Node3D = terrain.get(c)
	var base := cell_pos(c)
	if n and n.has_meta("pool"):
		var surf := n.get_node_or_null("Surface")
		if surf:
			var m: ShaderMaterial = surf.material_override
			if surf.has_meta("shock_tw"):
				var old_tw: Tween = surf.get_meta("shock_tw")
				if old_tw and old_tw.is_valid(): old_tw.kill()
			var tw := surf.create_tween()
			surf.set_meta("shock_tw", tw)
			tw.tween_method(func(v): m.set_shader_parameter("shock", v), 0.0, 1.0, 0.06)
			tw.tween_interval(dur * 0.45)
			tw.tween_method(func(v): m.set_shader_parameter("shock", v), 1.0, 0.0, dur * 0.55).set_ease(Tween.EASE_IN)
	if n and Rules.has_prop(s.g(c), "cloud"):
		_crackle(base, 1.45, 0.3, 0.15, 2, dur, col)
	var u = s.unit_at(c)
	if u and u.alive:
		_crackle(base, 0.55, 0.26, 0.3, 2, dur, col)

## 在 base 附近一段时间内反复跳出小闪电：y 高度，r 横向半径，dy 上下抖动
func _crackle(base: Vector3, y: float, r: float, dy: float, per: int, dur: float, col: Color) -> void:
	var rounds := 4
	for k in rounds:
		get_tree().create_timer(dur * k / rounds, false).timeout.connect(func():
			if not is_inside_tree(): return
			for i in per:
				var a := base + Vector3(randf_range(-r, r), y + randf_range(-dy, dy), randf_range(-r, r))
				var b := base + Vector3(randf_range(-r, r), y + randf_range(-dy, dy), randf_range(-r, r))
				FX.bolt(self, a, b, col, 0.16, 0.06 + dy * 0.2, 0.018))

# ---------------------------------------------------------------- 标记
func clear_marks(layer: String) -> void:
	if layer=="hover":
		pointer=Vector2i(-99,-99)
		clear_marks("aim")
	if layer=="preview": clear_marks("aim")
	for mi in marks.get(layer, []):
		mi.visible = false
		mark_pool.append(mi)
	marks[layer] = []
	for l in labels.get(layer, []):
		if is_instance_valid(l): l.queue_free()
	labels[layer] = []

func mark(layer: String, cells: Array, col: Color, mode := 0, strength := 1.0, pulse := 0.0, y := 0.02) -> void:
	if layer=="hover" and cells.size()==1: pointer=cells[0]
	if layer=="preview" and s.in_bounds(pointer):
		var world:=get_parent()
		var skill:Dictionary=world.get("sel_skill")
		if skill.get("type")=="抛射" and world._target_for(pointer)!=null:
			var actor:=s.unit(world.get("sel_uid"))
			if actor and actor.pos!=pointer:
				var start:=cell_pos(actor.pos,.84)
				var end:=cell_pos(pointer,.17)
				var delta:Vector3=(end-start).normalized()
				add_label("aim",preload("res://night/aim.gd").arc(start+delta*.21,end-delta*.27))
	if not marks.has(layer): marks[layer] = []
	for c in cells:
		var mi: MeshInstance3D
		if mark_pool.size() > 0:
			mi = mark_pool.pop_back()
		else:
			mi = MeshInstance3D.new()
			var pm := PlaneMesh.new(); pm.size = Vector2(TILE * 0.96, TILE * 0.96)
			mi.mesh = pm
			mi.material_override = FX.smat("tile_mark")
			mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
			add_child(mi)
		var m: ShaderMaterial = mi.material_override
		m.set_shader_parameter("col", col)
		m.set_shader_parameter("selected",layer=="sel")
		m.set_shader_parameter("mode", mode)
		m.set_shader_parameter("strength", strength)
		m.set_shader_parameter("pulse", pulse)
		mi.position = cell_pos(c, y + 0.002 * (marks[layer].size() % 3))
		mi.visible = true
		marks[layer].append(mi)

func add_label(layer: String, node: Node3D) -> void:
	if not labels.has(layer): labels[layer] = []
	add_child(node)
	labels[layer].append(node)
	Atmosphere.annotate.call_deferred(layer, node)
