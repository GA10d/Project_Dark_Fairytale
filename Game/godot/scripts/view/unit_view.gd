class_name UnitView
extends Node3D
## 单位画面：模型、待机动作、移动、受击、头顶状态图标、燃烧/潮湿/中毒/护盾特效、火焰翅膀、死亡溶解。

const ELEM_COL := {
	"fire01": Color(1.0, 0.45, 0.12), "poison01": Color(0.6, 0.9, 0.2), "water01": Color(0.3, 0.7, 1.0), "elec01": Color(1.0, 0.92, 0.35),
	"frost01": Color(0.62, 0.88, 1.0), "wax01": Color(1.0, 0.78, 0.5), "grass01": Color(0.55, 0.9, 0.4), "wind01": Color(0.85, 0.93, 1.0),
	"train01": Color(0.95, 0.4, 0.3), "bubble01": Color(0.8, 0.92, 1.0),
	"tooth01": Color(0.95, 0.93, 0.85), "doll01": Color(0.85, 0.3, 0.38), "decoy": Color(0.85, 0.3, 0.38),
	"crawler": Color(0.9, 0.2, 0.15), "spitter": Color(0.55, 0.95, 0.5), "roller": Color(0.85, 0.6, 0.25), "lamplighter": Color(1.0, 0.55, 0.15),
	"globe": Color(0.75, 0.9, 1.0), "cocoon": Color(0.85, 0.82, 0.76),
	"puffball": Color(0.85, 0.95, 0.55), "windup": Color(0.95, 0.75, 0.35), "moldbear": Color(0.55, 0.8, 0.35),
	"bubbler": Color(0.6, 0.85, 1.0), "sparker": Color(1.0, 0.9, 0.35), "soapbug": Color(1.0, 0.75, 0.85),
	"bedbeast": Color(1.0, 0.84, 0.42), "drainer": Color(0.45, 0.88, 1.0),
	"oilcan": Color(0.95, 0.66, 0.24), "kettle": Color(1.0, 0.58, 0.32), "bellows": Color(1.0, 0.48, 0.14), "cook": Color(1.0, 0.32, 0.16),
	"vine": Color(0.5, 0.85, 0.3), "flytrap": Color(0.62, 0.9, 0.32), "sunflower": Color(0.8, 0.9, 0.3),
	"oak": Color(0.62, 0.7, 0.22), "oak2": Color(0.7, 0.66, 0.2), "oak3": Color(0.86, 0.6, 0.18),
	"pigeon": Color(0.7, 0.78, 0.9), "icicle": Color(0.6, 0.85, 1.0), "snowman": Color(0.8, 0.9, 1.0), "snowball": Color(0.78, 0.86, 0.95),
	"vane": Color(0.45, 0.85, 0.75), "vane2": Color(0.62, 0.9, 1.0), "snowking": Color(0.7, 0.88, 1.0), "blackcat": Color(0.82, 1.0, 0.3),
	"tv": Color(0.72, 0.86, 1.0), "floorfan": Color(0.85, 0.93, 1.0), "remote": Color(1.0, 0.35, 0.3), "mouse": Color(1.0, 0.42, 0.36), "roomba": Color(0.4, 1.0, 0.85),
	"crt": Color(0.7, 0.85, 1.0), "octoplug": Color(1.0, 0.55, 0.25), "plug": Color(1.0, 0.92, 0.45), "sofa": Color(1.0, 0.82, 0.35),
	"fan": Color(0.7, 0.9, 1.0), "lights": Color(1.0, 0.85, 0.35), "radio": Color(1.0, 0.72, 0.3),
	"perfume": Color(0.78, 0.6, 1.0), "sheep": Color(0.84, 0.8, 1.0), "slipper": Color(1.0, 0.7, 0.85), "sleeper": Color(0.72, 0.66, 0.95),
	"mirror": Color(0.88, 0.72, 1.0), "mirror2": Color(1.0, 0.5, 0.7), "hatstand": Color(0.8, 0.74, 1.0),
	"slug": Color(0.6, 0.85, 0.75), "leakpipe": Color(0.5, 0.75, 1.0), "freezer": Color(0.75, 0.92, 1.0),
	"furnace": Color(1.0, 0.42, 0.18), "icebox": Color(0.62, 0.9, 1.0), "washer": Color(0.55, 0.8, 1.0), "washer2": Color(0.92, 0.92, 1.0),
	"stray": Color(0.55, 1.0, 0.35), "lamppost": Color(1.0, 0.78, 0.38), "umbrella": Color(0.72, 0.78, 0.95), "car": Color(1.0, 0.8, 0.45),
	"car2": Color(1.0, 0.6, 0.32), "light_green": Color(0.35, 1.0, 0.55), "light_red": Color(1.0, 0.3, 0.22), "streetman": Color(0.85, 0.82, 0.72),
	"glitch": Color(1.0, 0.0, 1.0), "glitch_echo": Color(0.0, 1.0, 1.0), "glitch_boss": Color(1.0, 0.0, 1.0), "glitch_boss2": Color(1.0, 0.0, 1.0),
}
const HEIGHT := {"fire01": 1.45, "poison01": 1.25, "water01": 1.25, "elec01": 1.09, "frost01": 1.2, "wax01": 1.18, "grass01": 1.0, "wind01": 1.3, "train01": 0.95, "bubble01": 1.0, "tooth01": 1.0, "doll01": 1.0, "decoy": 0.72, "crawler": 0.56, "spitter": 0.65, "roller": 0.65, "lamplighter": 1.52, "globe": 0.85, "cocoon": 0.95,
	"puffball": 0.95, "windup": 1.05, "moldbear": 0.9, "bubbler": 1.0, "sparker": 0.5, "soapbug": 0.6, "bedbeast": 0.6, "drainer": 0.75,
	"oilcan": 0.6, "kettle": 0.55, "bellows": 0.68, "cook": 1.45,
	"vine": 0.62, "flytrap": 0.78, "sunflower": 1.15, "oak": 2.0, "oak2": 2.05, "oak3": 2.05,
	"shade": 1.65, "kite": 1.35, "bigbubble": 0.88, "midbubble": 0.62, "faucet_cold": 0.82, "faucet_hot": 0.82, "salt": 0.6, "pepper": 0.68,
	"cooker": 0.7, "trunk": 0.7, "ratking": 0.48, "spiderqueen": 0.75, "eggsac": 0.9, "crow": 0.5,
	"scarecrow": 1.77, "scarecrow2": 1.8, "shroom": 1.06, "shroom2": 1.2,
	"pigeon": 0.6, "icicle": 0.62, "snowman": 0.7, "snowball": 0.46, "vane": 1.75, "vane2": 1.65, "snowking": 1.65, "blackcat": 1.52,
	"tv": 0.9, "floorfan": 1.05, "remote": 0.3, "mouse": 0.3, "roomba": 0.22, "crt": 1.2, "octoplug": 0.85, "plug": 0.6, "sofa": 0.8,
	"fan": 0.68, "lights": 0.66, "radio": 0.62, "perfume": 0.62, "sheep": 0.55, "slipper": 0.45,
	"sleeper": 1.25, "mirror": 1.5, "mirror2": 1.5, "hatstand": 1.65,
	"slug": 0.42, "leakpipe": 0.85, "freezer": 0.95, "furnace": 1.5, "icebox": 1.45, "washer": 1.3, "washer2": 1.3,
	"stray": 0.64, "lamppost": 1.42, "umbrella": 1.05, "car": 0.64, "car2": 0.64, "light_green": 1.5, "light_red": 1.5, "streetman": 1.74,
	"glitch": 0.95, "glitch_echo": 0.95, "glitch_boss": 1.75, "glitch_boss2": 1.75}
## 故障体（策划案 26 §8）待机时偶尔闪成的别的敌人（都有 GLB）
const GHOST_POOL := ["crawler", "spitter", "roller", "oilcan", "kettle", "sparker", "puffball", "pigeon", "snowman", "bellows", "soapbug", "vine", "icicle", "moldbear"]
## 夜景里太暗、看不清轮廓的单位：[边光颜色, 边光强度, 底亮, 边光宽窄（越大越细）]（shaders/rim）
## 影子只描一圈细边、身体保持黑，还是"一团影子"
const RIM := {"crow": [Color(0.62, 0.74, 1.0), 0.9, 0.1, 2.4], "shade": [Color(0.7, 0.55, 1.0), 1.1, 0.02, 3.2],
	"oak": [Color(0.78, 0.92, 0.6), 0.8, 0.03, 2.8], "oak2": [Color(0.78, 0.92, 0.6), 0.8, 0.03, 2.8], "oak3": [Color(1.0, 0.78, 0.5), 0.8, 0.03, 2.8],
	"blackcat": [Color(0.7, 0.8, 1.0), 0.8, 0.03, 2.8], "pigeon": [Color(0.62, 0.74, 1.0), 0.7, 0.06, 2.6], "vane": [Color(0.62, 0.8, 1.0), 0.7, 0.04, 2.8], "vane2": [Color(0.62, 0.8, 1.0), 0.7, 0.04, 2.8],
	"hatstand": [Color(0.72, 0.62, 1.0), 0.8, 0.03, 2.8],
	"stray": [Color(0.62, 0.8, 1.0), 0.8, 0.05, 2.6], "umbrella": [Color(0.62, 0.74, 1.0), 0.8, 0.05, 2.6], "streetman": [Color(0.7, 0.75, 1.0), 0.8, 0.04, 2.8],
	"lamppost": [Color(1.0, 0.85, 0.6), 0.6, 0.03, 2.8], "light_green": [Color(0.62, 0.8, 1.0), 0.6, 0.03, 2.8], "light_red": [Color(0.62, 0.8, 1.0), 0.6, 0.03, 2.8]}

## 单位的可读性参数（边光、脚下圈）
static var STYLE: Dictionary = preload("res://night/stage.gd").READABILITY.get("units", {})

var uid := 0
var kind := ""
var side := ""
var model: Node3D
var hp := 1
var max_hp := 1
var shield := 0
var burn := 0
var poison := 0
var wet := false
var chill := 0
var frozen := 0
var bubbled := false      # 困泡：冻结画成泡泡
var rooted := 0
var rage := 0
var dead := false
var t := 0.0
var cam: Camera3D
var status_root: Node3D
var flash_mat: StandardMaterial3D
var fx := {}
var wings: Node3D
var busy := false
var rest := {}   # 部件的初始变换
var affix := ""  # 精英词缀（15 §6）：星标旁边加词缀图标
var clock := 0   # Boss 时钟（15 §7）：还有几轮放大招；0 = 没有时钟
var order := 0   # 行动顺序（38 §3 → 40 §3）：敌方回合第几个行动；0 = 不显示（只在 Ctrl 总览、右键查看时显示）
var scared := 0  # 恐惧（40 §4）：下一次轮到它时只逃不打
var charmed := 0 # 傀儡（40 §4）：下一次轮到它时打自己人
var token: Node3D            # Ctrl 战术视图（40 §2）：模型换成一枚扁平的棋子
var rank := ""   # boss（首领：放大、王冠）/ elite（精英：略大、星标）
var glow: OmniLight3D       # 电视屏幕 / 鼠标肚皮的光（待机时闪）
var screen_mat: ShaderMaterial
var glitch := "" # 故障单位（26）：原种类；"" = 普通单位。kind 是画面上的样子（变形后的种类 / 扮成的我方怪物）
var glitch_mat: ShaderMaterial
var ghosts: Array = []       # 待机闪烁用的别的敌人模型（藏着，轮流露一下）
var ghost_on: Node3D
var ghost_t := 0.0           # 到下一次闪烁
var ghost_left := 0.0        # 这一次还露多久

func setup(u, camera: Camera3D) -> void:
	uid = u.uid; side = u.side
	kind = u.mask if u.mask != "" else u.kind
	glitch = u.glitch
	hp = u.hp; max_hp = u.max_hp; shield = u.shield; burn = u.burn; poison = u.poison; wet = u.wet; rage = u.rage; chill = u.chill; frozen = u.frozen; bubbled = u.bubbled; rooted = u.rooted
	scared = u.scared; charmed = u.charmed
	cam = camera
	t = randf() * 10.0
	model = Models.make(kind)
	add_child(model)
	rank = "boss" if u.boss else ("flee" if u.flee else ("elite" if u.elite else ""))
	affix = u.affix; clock = u.clock
	if rank != "": model.scale = Vector3.ONE * (1.4 if rank == "boss" else 1.12)
	for p in ["Body", "Head", "ArmL", "ArmR", "LegL", "LegR", "Cloak", "Lantern", "Skirt", "Torso", "Bell", "Tentacles", "Key", "EarL", "EarR", "Jaw", "Abdomen", "Shell", "Pole", "Glass", "Sleeper", "Seeds", "Stem", "Core", "Orbit", "Spark", "EyeL", "EyeR", "Hat", "Spout", "Drip", "Steam", "Lid", "Nozzle", "Apron", "Ladle", "Pot", "Whip", "JawU", "JawL", "Petals", "LeafL", "LeafR", "Crown", "Root_1", "Root_2", "Scarf", "Wick", "Sprout", "Wheel", "Tail", "Leg_1", "Leg_2", "Leg_3", "Leg_4", "Leg_5", "Leg_6", "Leg_7", "Leg_8", "WingL", "WingR", "Lance", "LegFL", "LegFR", "LegBL", "LegBR", "Chimney", "Soldier", "Wand", "Wheel_1", "Wheel_2", "Wheel_3", "Wheel_4", "WheelFL", "WheelFR", "WheelBL", "WheelBR", "Door", "Glow", "LanternCore", "Valve", "Spray", "Frost", "Fire", "Drum", "Blades", "Glow2", "Antenna", "Bulb", "Mist", "Blanket", "Breath", "Ghost", "Coat", "Fog", "Screen", "Light", "Brush_1", "Brush_2", "Cord"]:
		var n := Models.part(model, p)
		if n: rest[p] = n.transform
	flash_mat = StandardMaterial3D.new()
	flash_mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	flash_mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	flash_mat.albedo_color = Color(1, 1, 1, 0)
	# 可读性（data/scenery.json readability.units）：每个单位一圈很淡的阵营色边光，轮廓从地面上分出来；
	# 太黑的单位（RIM）用自己的月光描边
	var team_rim: Array = STYLE.get("rim_hero" if side == "hero" else "rim_enemy", [])
	if RIM.has(kind):
		var rim: Array = RIM[kind]
		flash_mat.next_pass = FX.smat("rim", {"col": rim[0], "strength": rim[1], "fill": rim[2], "power": rim[3]})
	elif team_rim.size() >= 4 and float(team_rim[1]) > 0.0:
		flash_mat.next_pass = FX.smat("rim", {"col": Color(str(team_rim[0])), "strength": float(team_rim[1]), "fill": float(team_rim[2]), "power": float(team_rim[3])})
	for mi in model.find_children("*", "MeshInstance3D", true, false):
		mi.material_overlay = flash_mat
	if glitch != "": _glitchify()
	# 敌人：脚下一圈暗红光，我方：元素色
	if kind in ["fire01","lamplighter","globe","lamppost"]:
		var socket := part("Sleeper" if kind == "globe" else "LanternCore")
		if socket:
			var spill := OmniLight3D.new()
			spill.position.y = -.07 if kind == "lamppost" else .09   # 路灯：灯泡在灯罩底下，光往下洒
			spill.light_color = Color("ff993f")
			spill.light_energy = .24 if kind == "globe" else (.4 if kind == "lamppost" else .12)
			spill.omni_range = 1.5 if kind == "lamppost" else .85
			socket.add_child(spill)
	_device_glow()
	var footprint := MeshInstance3D.new()
	var flat := PlaneMesh.new()
	flat.size = Vector2(1.055,1.11)
	footprint.mesh = flat
	var contact := ShaderMaterial.new()
	contact.shader = preload("res://night/contact.gdshader")
	footprint.material_override = contact
	footprint.position.y = .013
	footprint.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(footprint)
	var ring := MeshInstance3D.new()
	var pm := PlaneMesh.new(); pm.size = Vector2(0.95, 0.95)
	ring.mesh = pm
	# 脚下的圈：我方元素色，敌方统一红色（Sunderfolk 式：一眼分敌我），亮度在 readability.units 里调
	var ring_col: Color = ELEM_COL.get(kind, Color.WHITE) * (0.55 if side == "hero" else 0.4)
	if side != "hero" and STYLE.has("ring_enemy"): ring_col = Color(str(STYLE["ring_enemy"]))
	ring.material_override = FX.smat("tile_mark", {"col": ring_col * float(STYLE.get("ring_hero_gain" if side == "hero" else "ring_enemy_gain", 1.0)), "mode": int(STYLE.get("ring_mode", 1)), "strength": float(STYLE.get("ring_strength", 0.51))})
	ring.position.y = 0.015
	ring.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(ring)
	fx["ring"] = ring
	_build_status()
	face(u.facing, true)
	refresh_fx()

func part(p: String) -> Node3D:
	return Models.part(model, p)

## 客厅的电器：电视屏幕画雪花（night/static.gdshader）并朝前打一盏冷光；鼠标肚皮下一点红光
func _device_glow() -> void:
	if kind in ["tv", "crt"]:
		var scr := part("Screen")
		if scr == null: return
		screen_mat = ShaderMaterial.new()
		screen_mat.shader = preload("res://night/static.gdshader")
		screen_mat.set_shader_parameter("size", Vector2(0.38, 0.3) if kind == "tv" else Vector2(0.56, 0.4))
		screen_mat.set_shader_parameter("eyes", 0.22 if kind == "tv" else 1.0)
		screen_mat.set_shader_parameter("energy", 4.0)
		if scr is MeshInstance3D: (scr as MeshInstance3D).material_override = screen_mat
		glow = OmniLight3D.new()
		glow.light_color = Color(0.68, 0.8, 1.0)
		glow.light_energy = 1.2 if kind == "tv" else 1.6
		glow.omni_range = 2.0 if kind == "tv" else 2.8
		glow.position = Vector3(0, 0, 0.3)
		scr.add_child(glow)
	elif kind == "mouse":
		glow = OmniLight3D.new()
		glow.light_color = Color(1.0, 0.18, 0.15)
		glow.light_energy = 0.35
		glow.omni_range = 0.45
		glow.position = Vector3(0, 0.03, 0.02)
		model.add_child(glow)

## 屏幕闪：雪花亮度一跳一跳，偶尔整屏暗一下
func _screen_flicker() -> void:
	var f := 0.82 + 0.18 * sin(t * 37.0) * sin(t * 13.3)
	if fmod(t, 4.3) < 0.07: f = 0.35
	if screen_mat: screen_mat.set_shader_parameter("flicker", f)
	if glow: glow.light_energy = (1.2 if kind == "tv" else 1.6) * f
## 故障配色：模型的材质全换成故障白模；再藏几个别的敌人的模型，待机时偶尔闪一下
func _glitchify() -> void:
	glitch_mat = FX.smat("glitch", {"seed": randf() * 100.0, "strength": 1.0})
	_glitch_paint(model)
	var pool := GHOST_POOL.filter(func(k): return k != kind)
	pool.shuffle()
	for k in pool.slice(0, 3):
		var g := Models.make(k)
		g.scale = model.scale
		g.visible = false
		_glitch_paint(g)
		add_child(g)
		ghosts.append(g)
	ghost_t = randf_range(0.6, 2.5)

func _glitch_paint(n: Node3D) -> void:
	for mi in n.find_children("*", "MeshInstance3D", true, false):
		mi.material_override = glitch_mat
		mi.material_overlay = flash_mat

func _glitch_idle(delta: float) -> void:
	if token and token.visible: return     # 战术视图里不闪
	if ghost_on:
		ghost_left -= delta
		if ghost_left <= 0.0:
			ghost_on.visible = false
			ghost_on = null
			model.visible = true
			ghost_t = randf_range(0.6, 2.5)
		return
	ghost_t -= delta
	if ghost_t <= 0.0 and ghosts.size():
		ghost_on = ghosts.pick_random()
		ghost_on.rotation.y = model.rotation.y
		ghost_on.visible = true
		model.visible = false
		ghost_left = randf_range(0.08, 0.15)

func top() -> Vector3:
	return global_position + Vector3(0, HEIGHT.get(kind, 1.0), 0)

func chest() -> Vector3:
	return global_position + Vector3(0, HEIGHT.get(kind, 1.0) * 0.6, 0)

func face(d: Vector2i, instant := false) -> void:
	if d == Vector2i.ZERO: return
	var ang := atan2(float(d.x), float(d.y))
	if instant:
		model.rotation.y = ang
	else:
		var tw := create_tween()
		var cur := model.rotation.y
		var diff := wrapf(ang - cur, -PI, PI)
		tw.tween_property(model, "rotation:y", cur + diff, 0.15)

func face_point(p: Vector3) -> void:
	var v := p - global_position
	if Vector2(v.x, v.z).length() < 0.01: return
	var ang := atan2(v.x, v.z)
	var tw := create_tween()
	var diff := wrapf(ang - model.rotation.y, -PI, PI)
	tw.tween_property(model, "rotation:y", model.rotation.y + diff, 0.12)

# ---------------------------------------------------------------- 待机
func _process(delta: float) -> void:
	t += delta
	if dead: return
	if status_root and cam:
		status_root.global_basis = cam.global_basis
	if glitch != "": _glitch_idle(delta)
	if busy: return
	var b := Models.part(model, "Body")
	match kind:
		"fire01":
			_sway("Lantern", Vector3(0, 0, sin(t * 2.1) * 0.12 + sin(t * 3.7) * 0.04))
			_sway("Cloak", Vector3(sin(t * 1.3) * 0.05, 0, 0))
			_breathe(b, 0.015)
		"poison01":
			_breathe(Models.part(model, "Skirt"), 0.03)
			for i in 5:
				var m := Models.part(model, "Mouth_%d" % (i + 1))
				if m: m.scale = Vector3.ONE * (1.0 + 0.12 * sin(t * 2.0 + i * 1.3))
		"water01":
			model.position.y = 0.06 + sin(t * 1.6) * 0.05
			_sway("Tentacles", Vector3(sin(t * 2.2) * 0.18, 0, sin(t * 1.7) * 0.1))
			_sway("ArmL", Vector3(0, 0, sin(t * 1.6) * 0.1))
			_sway("ArmR", Vector3(0, 0, -sin(t * 1.6) * 0.1))
		"elec01":
			var k := Models.part(model, "Key")
			if k and rest.has("Key"): k.transform = rest["Key"].rotated_local(Vector3.FORWARD, t * 3.0)
			_sway("EarL", Vector3(0, 0, sin(t * 5.0) * 0.08))
			_sway("EarR", Vector3(0, 0, -sin(t * 4.3) * 0.08))
			_breathe(b, 0.02)
		"frost01":
			# 冰柜雪人：桶帽歪一歪，围巾尾巴晃，树枝手抖
			_breathe(b, 0.012)
			_sway("Hat", Vector3(sin(t * 1.3) * 0.06, 0, sin(t * 0.9) * 0.08))
			_sway("Scarf", Vector3(sin(t * 1.7) * 0.05, 0, 0))
			_sway("ArmL", Vector3(0, 0, sin(t * 2.3) * 0.05))
			_sway("ArmR", Vector3(0, 0, -sin(t * 2.1) * 0.05))
		"wax01":
			# 烛泪：慢慢地呼吸，头微微低下又抬起，烛芯颤
			_breathe(b, 0.018)
			_sway("Head", Vector3(0.05 + sin(t * 0.8) * 0.05, sin(t * 0.5) * 0.08, 0))
			_sway("Wick", Vector3(sin(t * 4.0) * 0.12, 0, sin(t * 3.1) * 0.1))
		"grass01":
			# 种子娃娃：头顶的嫩芽一直晃，小根手摆一摆
			_breathe(b, 0.02)
			_sway("Sprout", Vector3(sin(t * 2.1) * 0.18, 0, sin(t * 1.6) * 0.14))
			_sway("ArmL", Vector3(0, 0, sin(t * 1.8) * 0.08))
			_sway("ArmR", Vector3(0, 0, -sin(t * 1.9) * 0.08))
		"wind01":
			# 纸风车：飘着上下浮，叶轮一直转，纸带飘
			model.position.y = 0.12 + sin(t * 1.4) * 0.06
			var wh := Models.part(model, "Wheel")
			if wh and rest.has("Wheel"): wh.transform = rest["Wheel"].rotated_local(Vector3.FORWARD, t * 4.0)
			_sway("Tail", Vector3(sin(t * 2.6) * 0.2, sin(t * 1.9) * 0.15, 0))
			_sway("ArmL", Vector3(0, 0, sin(t * 2.0) * 0.12))
			_sway("ArmR", Vector3(0, 0, -sin(t * 2.2) * 0.12))
		"train01":
			# 铁皮小火车：发条钥匙转，烟囱一鼓一鼓，锡兵探头，车轮慢慢滚
			var ky := Models.part(model, "Key")
			if ky and rest.has("Key"): ky.transform = rest["Key"].rotated_local(Vector3.BACK, t * 2.5)
			var ch := Models.part(model, "Chimney")
			if ch: ch.scale = Vector3(1.0, 1.0 + 0.08 * abs(sin(t * 3.0)), 1.0)
			_sway("Soldier", Vector3(0, sin(t * 0.8) * 0.4, sin(t * 1.3) * 0.05))
			for i in 4:
				var wl := Models.part(model, "Wheel_%d" % (i + 1))
				if wl and rest.has("Wheel_%d" % (i + 1)): wl.transform = rest["Wheel_%d" % (i + 1)].rotated_local(Vector3.RIGHT, sin(t * 1.2) * 0.6)
		"bubble01":
			# 泡泡：飘着，一鼓一缩，泡泡棒晃，小泡泡绕着转
			model.position.y = 0.1 + sin(t * 1.3) * 0.07
			if b: b.scale = Vector3(1.0 + 0.03 * sin(t * 2.1), 1.0 - 0.03 * sin(t * 2.1), 1.0 + 0.03 * sin(t * 2.1))
			_sway("Wand", Vector3(sin(t * 1.5) * 0.12, 0, sin(t * 1.1) * 0.1))
			_sway("Orbit", Vector3(0, t * 0.9, 0))
		"tooth01":
			# 牙仙：飘着上下浮，翅膀扑扇，星星棒一挥一挥
			model.position.y = 0.08 + sin(t * 1.8) * 0.06
			_sway("WingL", Vector3(0, sin(t * 11.0) * 0.35, 0))
			_sway("WingR", Vector3(0, -sin(t * 11.0) * 0.35, 0))
			_sway("ArmR", Vector3(sin(t * 1.7) * 0.15, 0, sin(t * 1.2) * 0.08))
			_sway("ArmL", Vector3(0, 0, sin(t * 2.0) * 0.06))
		"doll01":
			# 缝线布偶：头歪向一边又歪回来，软手软脚晃，拿针的手一戳一戳
			_breathe(b, 0.015)
			_sway("Head", Vector3(sin(t * 0.7) * 0.05, sin(t * 0.4) * 0.12, 0.12 + sin(t * 0.9) * 0.08))
			_sway("ArmL", Vector3(sin(t * 1.3) * 0.1, 0, sin(t * 1.1) * 0.06))
			_sway("ArmR", Vector3(-abs(sin(t * 2.2)) * 0.2, 0, 0))
		"decoy":
			# 替身布偶：软塌塌地晃
			_sway("Head", Vector3(sin(t * 0.8) * 0.06, 0, 0.1 + sin(t * 0.6) * 0.1))
		"crawler":
			for i in 6:
				_sway("Leg_%d" % (i + 1), Vector3(0, sin(t * 6.0 + i * 1.7) * 0.15, 0))
			_sway("Jaw", Vector3(abs(sin(t * 3.0)) * 0.2, 0, 0))
		"spitter":
			_breathe(Models.part(model, "Abdomen"), 0.05)
			for i in 8:
				_sway("Leg_%d" % (i + 1), Vector3(0, 0, sin(t * 3.0 + i) * 0.05))
		"roller":
			_breathe(b, 0.02)
		"lamplighter":
			_sway("Lantern", Vector3(sin(t * 1.8) * 0.18, 0, 0))
			_breathe(b, 0.02)
		"puffball":
			_sway("Seeds", Vector3(sin(t * 1.7) * 0.12, t * 0.4, sin(t * 1.3) * 0.08))
			_sway("Stem", Vector3(sin(t * 1.1) * 0.06, 0, sin(t * 1.4) * 0.05))
		"windup":
			var k := Models.part(model, "Key")
			if k and rest.has("Key"): k.transform = rest["Key"].rotated_local(Vector3.FORWARD, t * 2.2)
			_sway("ArmL", Vector3(sin(t * 4.4) * 0.06, 0, 0))
			_sway("ArmR", Vector3(-sin(t * 4.4) * 0.06, 0, 0))
			_sway("Head", Vector3(0, sin(t * 0.9) * 0.25, 0))
		"moldbear":
			_breathe(b, 0.03)
			_sway("Head", Vector3(0.12 + sin(t * 0.7) * 0.05, 0, sin(t * 0.5) * 0.1))
			_sway("ArmL", Vector3(0, 0, sin(t * 0.8) * 0.05))
		"bubbler":
			model.position.y = 0.12 + sin(t * 1.5) * 0.06
			_breathe(b, 0.04)
			_sway("Orbit", Vector3(0, t * 1.2, 0))
		"sparker":
			for i in 6:
				_sway("Leg_%d" % (i + 1), Vector3(0, sin(t * 9.0 + i * 1.9) * 0.08, 0))
			var sp := Models.part(model, "Spark")
			if sp: sp.scale = Vector3.ONE * (0.8 + 0.4 * abs(sin(t * 13.0)) * (1.0 if fmod(t, 1.7) < 0.6 else 0.3))
		"soapbug":
			_breathe(b, 0.035)
			_sway("EyeL", Vector3(sin(t * 1.9) * 0.2, 0, sin(t * 1.3) * 0.15))
			_sway("EyeR", Vector3(sin(t * 1.6 + 1.0) * 0.2, 0, -sin(t * 1.2) * 0.15))
		"bedbeast":
			_breathe(b, 0.04)
			_sway("ArmL", Vector3(0, sin(t * 0.6) * 0.06, sin(t * 2.3) * 0.02))
			_sway("ArmR", Vector3(0, -sin(t * 0.7 + 1.0) * 0.06, sin(t * 2.1) * 0.02))
			_sway("Head", Vector3(0, sin(t * 0.4) * 0.15, 0))
		"drainer":
			var hr := Models.part(model, "Tentacles")
			if hr and rest.has("Tentacles"):
				hr.transform = rest["Tentacles"] * Transform3D(Basis.from_euler(Vector3(sin(t * 0.9) * 0.05, t * 0.15, sin(t * 0.7) * 0.05)), Vector3.ZERO)
				hr.scale = Vector3(1.0, 1.0 + 0.06 * sin(t * 1.3), 1.0)
			_sway("Head", Vector3(0, sin(t * 0.5) * 0.4, 0))
		"oilcan":
			_breathe(b, 0.025)
			_sway("Spout", Vector3(0.08 + sin(t * 2.6) * 0.1, sin(t * 0.7) * 0.35, sin(t * 1.3) * 0.05))
			var dr := Models.part(model, "Drip")
			if dr: dr.scale = Vector3.ONE * (0.4 + 0.8 * fmod(t, 1.9) / 1.9)
		"kettle":
			var rat := 1.0 if fmod(t, 2.6) < 0.8 else 0.0   # 一阵一阵地顶盖子
			var lid := Models.part(model, "Lid")
			if lid and rest.has("Lid"):
				lid.transform = rest["Lid"] * Transform3D(Basis.from_euler(Vector3(sin(t * 31.0) * 0.07, 0.0, cos(t * 27.0) * 0.07) * rat), Vector3(0.0, abs(sin(t * 29.0)) * 0.014 * rat, 0.0))
			var st := Models.part(model, "Steam")
			if st: st.scale = Vector3.ONE * (0.75 + 0.15 * sin(t * 3.0) + 0.35 * rat)
			_breathe(b, 0.015)
		"bellows":
			var sq := 0.5 + 0.5 * sin(t * 1.8)   # 0 = 张开，1 = 压扁
			if b: b.scale = Vector3(1.0 - 0.18 * sq, 1.0 + 0.02 * sq, 1.0)
			_sway("LegL", Vector3(0, 0, -0.08 * sq))
			_sway("LegR", Vector3(0, 0, 0.08 * sq))
			var nz := Models.part(model, "Nozzle")
			if nz and rest.has("Nozzle"): nz.transform = rest["Nozzle"].scaled_local(Vector3.ONE * (1.0 + 0.12 * sq))
		"cook":
			if b and rest.has("Body"):
				b.transform = rest["Body"] * Transform3D(Basis.from_euler(Vector3(sin(t * 0.6) * 0.03, sin(t * 0.35) * 0.06, sin(t * 0.8) * 0.035)), Vector3.ZERO)
			_sway("Head", Vector3(sin(t * 0.5) * 0.08, sin(t * 0.3) * 0.3, sin(t * 0.7) * 0.07))
			_sway("ArmL", Vector3(sin(t * 0.8) * 0.06, 0, sin(t * 0.6) * 0.03))
			_sway("ArmR", Vector3(sin(t * 0.8 + 1.5) * 0.06, 0, -sin(t * 0.6) * 0.03))
			_sway("Ladle", Vector3(sin(t * 1.1) * 0.1, 0, 0))
			_sway("Pot", Vector3(sin(t * 0.9 + 0.5) * 0.12, 0, sin(t * 0.7) * 0.05))
			_sway("Apron", Vector3(sin(t * 0.9) * 0.02, 0, 0))
		"vine":
			_breathe(b, 0.03)
			_sway("Whip", Vector3(sin(t * 1.3) * 0.14 + sin(t * 3.1) * 0.03, sin(t * 0.9) * 0.22, sin(t * 1.7) * 0.12))
			_sway("Head", Vector3(sin(t * 0.8) * 0.08, sin(t * 0.5) * 0.25, sin(t * 1.1) * 0.05))
		"flytrap":
			# 慢慢张开，啪地合上
			var cyc := fmod(t, 3.4)
			var o := smoothstep(0.0, 2.6, cyc) if cyc < 2.9 else 1.0 - (cyc - 2.9) / 0.5
			var shut := 1.0 - o
			_sway("JawU", Vector3(shut * 0.38 - 0.12 * o, 0, 0))
			_sway("JawL", Vector3(-shut * 0.3 + 0.08 * o, 0, 0))
			_sway("Stem", Vector3(sin(t * 0.9) * 0.05, sin(t * 0.6) * 0.12, sin(t * 1.2) * 0.04))
			_sway("Head", Vector3(-0.08 * o + 0.1 * shut, sin(t * 0.7) * 0.15, 0))
		"sunflower":
			_sway("Head", Vector3(sin(t * 0.7) * 0.05, sin(t * 0.35) * 0.45, sin(t * 0.5) * 0.04))
			_sway("Stem", Vector3(sin(t * 0.6) * 0.03, 0, sin(t * 0.45) * 0.04))
			var pe := Models.part(model, "Petals")
			if pe and rest.has("Petals"): pe.transform = rest["Petals"].scaled_local(Vector3.ONE * (1.0 + 0.04 * sin(t * 1.6)))
			_sway("LeafL", Vector3(sin(t * 1.1) * 0.1, 0, sin(t * 0.8) * 0.12))
			_sway("LeafR", Vector3(sin(t * 1.1 + 1.2) * 0.1, 0, -sin(t * 0.8 + 0.7) * 0.12))
		"oak", "oak2", "oak3":
			var ph := 1.0 if kind == "oak" else (1.4 if kind == "oak2" else 1.9)
			_sway("Crown", Vector3(sin(t * 0.55) * 0.035 * ph, sin(t * 0.3) * 0.03, sin(t * 0.75) * 0.045 * ph))
			# 树枝胳膊吱呀作响：慢摆 + 偶尔一顿
			var creak := 0.025 * sin(t * 7.0) * (1.0 if fmod(t, 3.1) < 0.35 else 0.0)
			_sway("ArmL", Vector3(sin(t * 0.7) * 0.07 + creak, 0, sin(t * 0.5) * 0.05))
			if kind == "oak":   # 敲窗：右手一下一下地敲
				var kn := fmod(t, 2.4)
				_sway("ArmR", Vector3(-0.12 * (sin(kn * 9.0) if kn < 0.7 else 0.0), 0, sin(t * 0.5) * 0.03))
			else:
				_sway("ArmR", Vector3(sin(t * 0.7 + 1.3) * 0.07 - creak, 0, -sin(t * 0.5) * 0.05))
			_sway("Head", Vector3(sin(t * 0.4) * 0.04, sin(t * 0.25) * 0.08, 0))
			if b and rest.has("Body"):
				b.transform = rest["Body"] * Transform3D(Basis.from_euler(Vector3(sin(t * 0.5) * 0.012 * ph, 0, sin(t * 0.37) * 0.015 * ph)), Vector3.ZERO)
		"pigeon":
			# 悬在半空：一上一下；脑袋一点一啄，翅膀时不时抖一下
			model.position.y = 0.03 + sin(t * 2.4) * 0.03
			var pk := fmod(t, 2.2)
			var peck := sin(pk / 0.45 * PI) * 0.5 if pk < 0.45 else 0.0
			_sway("Head", Vector3(sin(t * 5.0) * 0.06 + peck, sin(t * 0.8) * 0.3, 0))
			var fl := sin(t * 22.0) * 0.35 if fmod(t, 1.7) < 0.3 else 0.0
			_sway("WingL", Vector3(0, 0, sin(t * 2.4) * 0.12 + fl))
			_sway("WingR", Vector3(0, 0, -sin(t * 2.4) * 0.12 - fl))
			_sway("Tail", Vector3(sin(t * 2.4 + 0.8) * 0.08, 0, sin(t * 1.3) * 0.06))
		"icicle":
			# 冻得发抖、吱吱响：身子一阵一阵地打颤
			var sh := (0.035 if fmod(t, 2.3) < 0.5 else 0.008) * sin(t * 47.0)
			_sway("Body", Vector3(sh, sh * 0.5, sh * 0.8))
			for i in 4:
				_sway("Leg_%d" % (i + 1), Vector3(0, sin(t * 2.0 + i * 1.6) * 0.06, 0))
			_sway("Lance", Vector3(sin(t * 0.9) * 0.08, sin(t * 0.6) * 0.1, 0))
			_sway("Head", Vector3(sin(t * 0.7) * 0.05, sin(t * 0.5) * 0.2, 0))
		"snowman":
			# 脑袋慢慢转过来看着你
			_sway("Head", Vector3(0, sin(t * 0.3) * 0.7, sin(t * 0.45) * 0.05))
			_sway("ArmL", Vector3(sin(t * 0.8) * 0.05, 0, sin(t * 0.6) * 0.06))
			_sway("ArmR", Vector3(sin(t * 0.7 + 1.0) * 0.06, 0, -sin(t * 0.5) * 0.08))
			_breathe(b, 0.01)
		"snowball":
			_sway("Body", Vector3(sin(t * 1.1) * 0.06, sin(t * 0.4) * 0.15, sin(t * 0.9) * 0.05))
			_sway("Head", Vector3(0, sin(t * 0.6) * 0.12, 0))
		"vane":
			# 风向鸡：被风慢慢推过去，咔哒一声弹回来
			var cy := fmod(t, 5.5)
			var ang := smoothstep(0.0, 4.6, cy) * 1.5 if cy < 4.6 else 1.5 * (1.0 - (cy - 4.6) / 0.9)
			if cy >= 4.6: ang += sin((cy - 4.6) * 30.0) * 0.06 * (1.0 - (cy - 4.6) / 0.9)
			_sway("Head", Vector3(0, ang + sin(t * 3.1) * 0.02, 0))
			_sway("Tail", Vector3(sin(t * 4.0) * 0.03, 0, sin(t * 2.7) * 0.03))
		"vane2":
			# 冻得打颤，脑袋一抽一抽
			var sh2 := sin(t * 41.0) * 0.012
			if b and rest.has("Body"):
				b.transform = rest["Body"] * Transform3D(Basis.from_euler(Vector3(sin(t * 0.9) * 0.04 + sh2, 0, sin(t * 0.7) * 0.04 + sh2)), Vector3.ZERO)
			var jk := fmod(t, 1.9)
			_sway("Head", Vector3(sin(t * 1.3) * 0.08, (0.4 if jk < 0.25 else 0.0) + sin(t * 0.5) * 0.15, sh2 * 2.0))
			_sway("Tail", Vector3(sin(t * 2.2) * 0.06 + sh2, 0, sin(t * 1.6) * 0.05))
			_sway("LegR", Vector3(sin(t * 1.1) * 0.04, 0, 0))
		"snowking":
			# 慢慢地塌下去又鼓起来；树枝胳膊吱呀作响
			if b: b.scale = Vector3(1.0 + 0.015 * sin(t * 0.8), 1.0 - 0.025 * sin(t * 0.8), 1.0 + 0.015 * sin(t * 0.8))
			var cr := 0.03 * sin(t * 8.0) * (1.0 if fmod(t, 3.7) < 0.3 else 0.0)
			_sway("ArmL", Vector3(sin(t * 0.6) * 0.06 + cr, 0, sin(t * 0.45) * 0.08))
			_sway("ArmR", Vector3(sin(t * 0.55 + 1.2) * 0.06 - cr, 0, -sin(t * 0.5) * 0.08))
			_sway("Head", Vector3(sin(t * 0.4) * 0.05, sin(t * 0.25) * 0.25, sin(t * 0.35) * 0.06))
			_sway("Crown", Vector3(sin(t * 0.7) * 0.03, 0, sin(t * 0.5) * 0.04))
		"blackcat":
			# 尾巴慢慢甩，耳朵（头）时不时一抖
			_breathe(b, 0.02)
			_sway("Tail", Vector3(sin(t * 0.9) * 0.1, sin(t * 0.6) * 0.3, sin(t * 1.1) * 0.12))
			var tw := sin(t * 40.0) * 0.06 if fmod(t, 2.9) < 0.15 else 0.0
			_sway("Head", Vector3(sin(t * 0.5) * 0.06, sin(t * 0.3) * 0.35, tw))
		"tv":
			# 雪花电视：屏幕一闪一闪，天线偶尔抖一下
			_screen_flicker()
			var jt := sin(t * 33.0) * 0.05 if fmod(t, 3.3) < 0.2 else 0.0
			_sway("Antenna", Vector3(sin(t * 0.7) * 0.03 + jt, sin(t * 0.4) * 0.08, jt))
		"floorfan":
			# 落地扇：扇叶一直转，扇头慢慢左右摇
			var bl := Models.part(model, "Blades")
			if bl and rest.has("Blades"): bl.transform = rest["Blades"].rotated_local(Vector3.FORWARD, t * 16.0)
			_sway("Head", Vector3(sin(t * 0.9) * 0.03, sin(t * 0.45) * 0.55, 0))
		"remote":
			# 遥控器：腿一抽一抽，鼻子（红外灯）抬起来嗅
			for i in 4:
				_sway("Leg_%d" % (i + 1), Vector3(0, sin(t * 5.0 + i * 1.7) * 0.12, 0))
			_sway("Body", Vector3(-0.06 + sin(t * 1.3) * 0.05, sin(t * 0.7) * 0.1, 0))
		"mouse":
			# 有线鼠标：滚轮一下一下地滚，线尾巴甩，肚皮红光呼吸
			var wh2 := Models.part(model, "Wheel")
			if wh2 and rest.has("Wheel"): wh2.transform = rest["Wheel"].rotated_local(Vector3.RIGHT, -t * 3.0 if fmod(t, 2.0) < 0.6 else 0.0)
			_sway("Tail", Vector3(0, sin(t * 1.2) * 0.12, sin(t * 2.1) * 0.03))
			_breathe(b, 0.02)
			if glow: glow.light_energy = 0.28 + 0.1 * sin(t * 2.0)
		"roomba":
			# 扫地机器人：状态灯一闪一闪，边刷慢慢转，原地挪一挪
			var lt := Models.part(model, "Light")
			if lt and rest.has("Light"): lt.transform = rest["Light"].scaled_local(Vector3.ONE * (1.0 if fmod(t, 1.6) < 0.9 else 0.25))
			for i in 2:
				var br := Models.part(model, "Brush_%d" % (i + 1))
				if br and rest.has("Brush_%d" % (i + 1)): br.transform = rest["Brush_%d" % (i + 1)].rotated_local(Vector3.UP, t * (2.0 if i == 0 else -2.0))
			_sway("Body", Vector3(0, sin(t * 0.5) * 0.06, 0))
		"crt":
			# 深夜没关的电视：雪花闪，天线角晃，电线胳膊慢慢动
			_screen_flicker()
			_sway("Crown", Vector3(sin(t * 0.6) * 0.04, sin(t * 0.35) * 0.06, sin(t * 0.8) * 0.04))
			_sway("ArmL", Vector3(sin(t * 0.8) * 0.06, sin(t * 0.5) * 0.08, 0))
			_sway("ArmR", Vector3(sin(t * 0.7 + 1.3) * 0.06, -sin(t * 0.55) * 0.08, 0))
			if b and rest.has("Body"):
				b.transform = rest["Body"] * Transform3D(Basis.from_euler(Vector3(sin(t * 0.5) * 0.015, 0, sin(t * 0.4) * 0.02)), Vector3.ZERO)
		"octoplug":
			# 插线板章鱼：电线触手一波一波地扭
			for i in 8:
				_sway("Leg_%d" % (i + 1), Vector3(sin(t * 1.4 + i * 0.8) * 0.12, sin(t * 0.9 + i * 1.1) * 0.1, 0))
			_breathe(b, 0.02)
		"plug":
			# 插头：插脚缝里噼啪冒火花，电线轻轻晃
			var sp2 := Models.part(model, "Spark")
			if sp2: sp2.scale = Vector3.ONE * ((0.6 + 0.6 * abs(sin(t * 17.0))) if fmod(t, 1.3) < 0.45 else 0.05)
			_sway("Cord", Vector3(sin(t * 0.8) * 0.02, 0, sin(t * 0.6) * 0.02))
		"sofa":
			# 沙发里的大家伙：坐垫嘴慢慢张合，爪子扒一扒
			var bite := fmod(t, 4.2)
			var o := 0.12 * sin(t * 0.9) + (0.25 * sin(bite / 0.5 * PI) if bite < 0.5 else 0.0)
			_sway("JawU", Vector3(-o, 0, 0))
			_sway("ArmL", Vector3(sin(t * 0.7) * 0.04, 0, 0))
			_sway("ArmR", Vector3(sin(t * 0.7 + 2.0) * 0.04, 0, 0))
			_breathe(b, 0.015)
		"fan":
			# 扇叶一直转，脑袋慢慢摇头；电线尾巴偶尔抽一下
			_sway("Blades", Vector3(0, 0, t * 9.0))
			_sway("Head", Vector3(sin(t * 3.0) * 0.015, sin(t * 0.7) * 0.6, 0))
			_sway("Tail", Vector3(0, sin(t * 1.3) * 0.08 + (sin(t * 30.0) * 0.06 if fmod(t, 3.3) < 0.2 else 0.0), 0))
		"lights":
			# 灯泡两组轮流闪，整团轻轻晃
			var g1 := Models.part(model, "Glow")
			var g2 := Models.part(model, "Glow2")
			if g1: g1.visible = fmod(t, 1.6) < 1.1
			if g2: g2.visible = fmod(t + 0.8, 1.6) < 1.1
			_sway("Body", Vector3(sin(t * 1.4) * 0.04, sin(t * 0.6) * 0.1, sin(t * 1.1) * 0.05))
			_sway("Head", Vector3(sin(t * 1.9) * 0.1, sin(t * 0.8) * 0.3, 0))
			_sway("ArmL", Vector3(sin(t * 1.7) * 0.15, 0, sin(t * 1.2) * 0.1))
			_sway("ArmR", Vector3(sin(t * 1.5 + 1.0) * 0.15, 0, -sin(t * 1.3) * 0.1))
		"radio":
			# 嗡嗡地抖，天线晃，旋钮眼睛时不时拧一下
			var bz := sin(t * 53.0) * (0.02 if fmod(t, 2.1) < 0.6 else 0.006)
			_sway("Body", Vector3(bz * 0.5, 0, bz))
			_sway("Antenna", Vector3(sin(t * 2.3) * 0.12, 0, sin(t * 3.1) * 0.15))
			_sway("EyeL", Vector3(0, 0, sin(t * 0.9) * 0.5))
			_sway("EyeR", Vector3(0, 0, -sin(t * 0.7 + 1.0) * 0.5))
		"perfume":
			# 气囊一捏一捏，喷口冒出一团雾
			var sq := maxf(0.0, sin(t * 1.7))
			var bu := Models.part(model, "Bulb")
			if bu and rest.has("Bulb"): bu.transform = rest["Bulb"].scaled_local(Vector3(1.0 - 0.25 * sq, 1.0 - 0.25 * sq, 1.0 + 0.1 * sq))
			var mi := Models.part(model, "Mist")
			if mi and rest.has("Mist"): mi.transform = rest["Mist"].scaled_local(Vector3.ONE * (0.5 + 0.6 * sq))
			_breathe(b, 0.01)
		"sheep":
			# 慢慢地喘气，脑袋往下一点一点（打瞌睡）
			if b: b.scale = Vector3(1.0 + 0.02 * sin(t * 0.9), 1.0 + 0.04 * sin(t * 0.9), 1.0 + 0.02 * sin(t * 0.9))
			_sway("Head", Vector3(0.12 + sin(t * 0.45) * 0.1, sin(t * 0.3) * 0.15, 0))
			_sway("Tail", Vector3(0, sin(t * 2.0) * 0.3, 0))
		"slipper":
			# 两只拖鞋轮流小跳
			var hp := absf(sin(t * 3.2))
			var lf := 1.0 if sin(t * 1.6) > 0.0 else 0.0
			_sway("LegL", Vector3(-0.25 * hp * lf, 0, 0))
			_sway("LegR", Vector3(-0.25 * hp * (1.0 - lf), 0, 0))
			model.position.y = 0.02 * hp
		"sleeper":
			# 大口大口慢慢喘气，打呼
			var br := 0.5 + 0.5 * sin(t * 0.8)
			var bl := Models.part(model, "Blanket")
			if bl and rest.has("Blanket"): bl.transform = rest["Blanket"].scaled_local(Vector3(1.0 + 0.03 * br, 1.0 + 0.05 * br, 1.0 + 0.03 * br))
			var bh := Models.part(model, "Breath")
			if bh and rest.has("Breath"): bh.transform = rest["Breath"].scaled_local(Vector3.ONE * (0.3 + 0.9 * (1.0 - br)))
			_sway("ArmR", Vector3(sin(t * 0.6) * 0.05, 0, sin(t * 0.4) * 0.04))
			_sway("Hat", Vector3(sin(t * 0.8) * 0.1, 0, 0))
		"mirror", "mirror2":
			# 镜子里的人影慢慢摇晃；镜子自己不动
			var dir := 1.0 if kind == "mirror" else -1.0
			_sway("Ghost", Vector3(0, 0, sin(t * 0.5) * 0.06 * dir + sin(t * 1.3) * 0.015))
		"hatstand":
			# 大衣慢慢晃，袖子跟着荡，脚下的雾转
			_sway("Coat", Vector3(sin(t * 0.6) * 0.03, sin(t * 0.35) * 0.08, sin(t * 0.8) * 0.025))
			_sway("ArmL", Vector3(sin(t * 0.9) * 0.08, 0, sin(t * 0.7) * 0.04))
			_sway("ArmR", Vector3(sin(t * 0.9 + 1.4) * 0.08, 0, -sin(t * 0.7) * 0.04))
			_sway("Hat", Vector3(0, sin(t * 0.3) * 0.1, 0))
			var fg := Models.part(model, "Fog")
			if fg and rest.has("Fog"): fg.transform = rest["Fog"].rotated_local(Vector3.UP, t * 0.15).scaled_local(Vector3(1.0 + 0.08 * sin(t * 0.7), 1.0, 1.0 + 0.08 * sin(t * 0.7)))
		"slug":
			# 一伸一缩地往前蠕；两根眼柄各转各的
			var cw := 0.5 + 0.5 * sin(t * 1.4)
			if b: b.scale = Vector3(1.0 - 0.04 * cw, 1.0 - 0.05 * cw, 1.0 + 0.07 * cw)
			_sway("EyeL", Vector3(sin(t * 1.7) * 0.2, 0, sin(t * 1.1) * 0.18))
			_sway("EyeR", Vector3(sin(t * 1.3 + 1.0) * 0.2, 0, -sin(t * 0.9) * 0.18))
			_sway("Tail", Vector3(0, sin(t * 1.4) * 0.08, 0))
		"leakpipe":
			# 裂口一股一股地喷水；阀门轮慢慢晃
			_breathe(b, 0.015)
			var spr := Models.part(model, "Spray")
			if spr and rest.has("Spray"): spr.transform = rest["Spray"].scaled_local(Vector3.ONE * (0.85 + 0.12 * sin(t * 9.0) + 0.08 * sin(t * 23.0)))
			_sway("Valve", Vector3(sin(t * 0.9) * 0.06, sin(t * 0.5) * 0.25, sin(t * 0.7) * 0.05))
			_sway("LegL", Vector3(sin(t * 1.2) * 0.04, 0, 0))
			_sway("LegR", Vector3(-sin(t * 1.2) * 0.04, 0, 0))
		"freezer":
			# 盖子一张一合地喘冷气，偶尔咯咯一抖
			var gp := 0.5 + 0.5 * sin(t * 1.3)
			var chat := sin(t * 37.0) * 0.03 if fmod(t, 3.3) < 0.3 else 0.0
			_sway("Lid", Vector3(-0.12 * gp + chat, 0, 0))
			_breathe(b, 0.008)
		"furnace":
			# 炉膛里的火一窜一窜；压力表时不时打一下颤
			_breathe(b, 0.012)
			var fire := Models.part(model, "Fire")
			if fire and rest.has("Fire"): fire.transform = rest["Fire"].scaled_local(Vector3(1.0 + 0.08 * sin(t * 17.0), 0.75 + 0.3 * abs(sin(t * 7.3)) + 0.1 * sin(t * 23.0), 1.0))
			var jolt := sin(t * 45.0) * 0.03 if fmod(t, 3.1) < 0.35 else 0.0
			_sway("Head", Vector3(jolt, sin(t * 0.4) * 0.15, sin(t * 0.6) * 0.04 + jolt))
			_sway("ArmL", Vector3(sin(t * 0.7) * 0.05, 0, sin(t * 0.9) * 0.04))
			_sway("ArmR", Vector3(sin(t * 0.7 + 1.4) * 0.05, 0, -sin(t * 0.9 + 0.6) * 0.04))
		"icebox":
			# 从冰柜里慢慢探身；一只手抠着边沿，一只手往前够
			_sway("Head", Vector3(0.05 + sin(t * 0.5) * 0.05, sin(t * 0.3) * 0.3, sin(t * 0.45) * 0.06))
			_sway("ArmL", Vector3(sin(t * 3.0) * 0.02, 0, 0))
			_sway("ArmR", Vector3(sin(t * 0.7) * 0.1, sin(t * 0.5) * 0.12, sin(t * 0.9) * 0.05))
			_sway("Lid", Vector3(sin(t * 0.8) * 0.02, 0, 0))
		"washer", "washer2":
			var drum := Models.part(model, "Drum")
			if kind == "washer2":
				# 甩干：滚筒飞转，整台机器嗡嗡地震、一蹦一蹦
				if drum and rest.has("Drum"): drum.transform = rest["Drum"].rotated_local(Vector3.BACK, t * 14.0)
				var vib := sin(t * 38.0) * 0.012
				if b and rest.has("Body"):
					b.transform = rest["Body"] * Transform3D(Basis.from_euler(Vector3(vib, 0, vib * 1.5)), Vector3(0, abs(sin(t * 19.0)) * 0.01, 0))
				_sway("LegL", Vector3(sin(t * 12.0) * 0.1, 0, 0))
				_sway("LegR", Vector3(-sin(t * 12.0) * 0.06, 0, 0))
			else:
				# 洗涤：滚筒来回翻，水在里面晃
				if drum and rest.has("Drum"): drum.transform = rest["Drum"].rotated_local(Vector3.BACK, sin(t * 0.9) * 1.4)
				_breathe(b, 0.012)
				_sway("LegL", Vector3(sin(t * 1.1) * 0.04, 0, 0))
				_sway("LegR", Vector3(-sin(t * 1.1) * 0.04, 0, 0))
				_sway("Door", Vector3(0, 0, sin(t * 0.9) * 0.015))
		"stray":
			# 野狗：张着嘴喘，低头东闻西嗅，夹着的尾巴轻轻摆
			var pant := sin(t * 9.0)
			if b: b.scale = Vector3(1.0 + 0.015 * pant, 1.0 + 0.02 * pant, 1.0)
			var sn := fmod(t, 3.4)
			var sniff := sin(t * 14.0) * 0.05 + 0.3 if sn < 0.9 else 0.0
			_sway("Head", Vector3(sniff + pant * 0.02, sin(t * 0.5) * 0.35, 0))
			_sway("Tail", Vector3(0, sin(t * 3.0) * 0.25, 0))
		"lamppost":
			# 歪脖子吱呀地晃；灯泡嗞嗞闪，断线一阵一阵冒火花
			if b and rest.has("Body"):
				b.transform = rest["Body"] * Transform3D(Basis.from_euler(Vector3(sin(t * 0.5) * 0.015, 0, sin(t * 0.37) * 0.02)), Vector3.ZERO)
			_sway("Head", Vector3(sin(t * 0.7) * 0.06, sin(t * 0.45) * 0.08, sin(t * 0.9) * 0.04))
			var bulb := part("LanternCore")
			if bulb:
				var fl := fmod(t, 4.3)
				bulb.visible = not ((fl > 3.6 and fl < 3.68) or (fl > 3.78 and fl < 3.9) or (fl > 4.0 and fl < 4.04))
			var sp := part("Spark")
			if sp:
				sp.visible = fmod(t, 1.9) < 1.1 and fmod(t * 7.0, 1.0) < 0.6
				if rest.has("Spark"): sp.transform = rest["Spark"] * Transform3D(Basis.from_euler(Vector3(0, floor(t * 12.0) * 2.1, 0)), Vector3.ZERO)
		"umbrella":
			# 飘在半空一上一下，伞面慢慢转，伞柄像尾巴一样荡
			model.position.y = 0.05 + sin(t * 1.8) * 0.05
			if b and rest.has("Body"):
				b.transform = rest["Body"] * Transform3D(Basis.from_euler(Vector3(sin(t * 1.8 + 0.6) * 0.06, sin(t * 0.4) * 0.25, sin(t * 1.3) * 0.05)), Vector3.ZERO)
			_sway("Tail", Vector3(sin(t * 1.8 + 1.5) * 0.25, 0, sin(t * 1.2) * 0.18))
		"car", "car2":
			# 发动机空转：车身嗡嗡地抖，时不时轰一脚油门，车头一抬
			var rev := fmod(t, 4.7)
			var lift := sin(rev / 0.6 * PI) * 0.05 if rev < 0.6 else 0.0
			var hum := sin(t * 38.0) * 0.004
			if b and rest.has("Body"):
				b.transform = rest["Body"] * Transform3D(Basis.from_euler(Vector3(-lift + hum, 0, hum * 0.7)), Vector3(0, absf(hum) * 2.0, 0))
			if kind == "car2":
				_sway("Door", Vector3(0, sin(t * 0.8) * 0.12 + sin(t * 5.0) * 0.01, 0))
				var stm := part("Steam")
				if stm: stm.scale = Vector3.ONE * (1.0 + 0.18 * sin(t * 3.1))
		"light_green", "light_red":
			# 灯箱在风里轻轻晃；绿灯里的小人一闪一闪（快换灯了），红灯稳稳亮着、偶尔接触不良闪一下
			_sway("Head", Vector3(sin(t * 0.6) * 0.03, sin(t * 0.4) * 0.05, sin(t * 0.8) * 0.02))
			var g := part("Glow")
			if g:
				if kind == "light_green":
					var cy := fmod(t, 3.0)
					g.visible = cy < 1.6 or fmod(cy, 0.35) < 0.2
				else:
					var cy := fmod(t, 5.2)
					g.visible = not (cy > 4.9 and cy < 4.97)
		"streetman":
			# 一动不动地等车：头慢慢转过去望着路的尽头，抬起左手看表，大衣下摆被风吹
			var lk := fmod(t, 9.0)
			var turn := smoothstep(0.0, 1.5, lk) * (1.0 - smoothstep(4.5, 6.0, lk)) * 0.9
			var wt := fmod(t + 4.0, 11.0)
			var watch := smoothstep(0.0, 0.6, wt) * (1.0 - smoothstep(2.4, 3.0, wt))
			_sway("Head", Vector3(sin(t * 0.3) * 0.03 + watch * 0.35, turn * (1.0 - watch), 0))
			_sway("ArmL", Vector3(-watch * 0.5, 0, -watch * 0.25))
			_sway("ArmR", Vector3(sin(t * 0.9) * 0.03, 0, 0))
			_sway("Cloak", Vector3(sin(t * 0.7) * 0.03, 0, sin(t * 1.1) * 0.025))
			_breathe(b, 0.006)
		"glitch", "glitch_echo":
			# 白模方块：上下浮，问号转
			if b and rest.has("Body"): b.position.y = rest["Body"].origin.y + sin(t * 2.2) * 0.04
			var q := Models.part(model, "Mark")
			if q: q.rotation.y = t * 1.7
		"glitch_boss", "glitch_boss2":
			# T 字姿势一动不动，只有偶尔整个人抽一下
			if b and rest.has("Body"):
				var jt := 0.04 * sin(t * 61.0) if fmod(t, 3.3) < 0.12 else 0.0
				b.transform = rest["Body"] * Transform3D(Basis.from_euler(Vector3(0, jt * 4.0, 0)), Vector3(jt, 0, 0))
		"cocoon":
			var sac := Models.part(model, "Sac")
			if sac: sac.rotation.z = sin(t * 2.3) * 0.06 + sin(t * 7.1) * 0.015
		"globe":
			var sl := Models.part(model, "Sleeper")
			if sl: sl.position.y = rest["Sleeper"].origin.y + sin(t * 1.2) * .007

func _sway(p: String, r: Vector3) -> void:
	var n := Models.part(model, p)
	if n and rest.has(p):
		n.transform = rest[p] * Transform3D(Basis.from_euler(r), Vector3.ZERO)

func _breathe(n: Node3D, amt: float) -> void:
	if n: n.scale = Vector3(1.0 - amt * 0.5 * sin(t * 2.0), 1.0 + amt * sin(t * 2.0), 1.0 - amt * 0.5 * sin(t * 2.0))

func reset_pose() -> void:
	for p in rest:
		var n := Models.part(model, p)
		if n: n.transform = rest[p]

## 摆一个部件（带补间），返回 tween
func pose(p: String, euler: Vector3, dur := 0.15, trans := Tween.TRANS_QUAD) -> Tween:
	var n := Models.part(model, p)
	if n == null or not rest.has(p): return null
	var to: Transform3D = rest[p] * Transform3D(Basis.from_euler(euler), Vector3.ZERO)
	var tw := create_tween()
	tw.tween_property(n, "transform", to, dur).set_trans(trans).set_ease(Tween.EASE_OUT)
	return tw

# ---------------------------------------------------------------- 动作
func walk(points: Array, step_time := 0.17) -> void:
	busy = true
	for i in range(1, points.size()):
		var a: Vector3 = points[i - 1]
		var b: Vector3 = points[i]
		face_point(b)
		var tw := create_tween()
		tw.tween_method(func(k: float):
			var p := a.lerp(b, k)
			var step := sin(k * PI)
			var stride := step * (-1. if i%2==0 else 1.)
			p.y = step * (.023 if kind in ["crawler","spitter","poison01","water01","sparker","soapbug","bubbler","cook","vine","oak2","oak3","icicle","snowman","blackcat","stray","remote","octoplug","sofa"] else (.16 if kind in ["flytrap","pigeon","umbrella"] else (0.0 if kind in ["snowking","snowball","car","light_green","light_red","roomba","mouse"] else (.09 if kind in ["vane2","lamppost"] else (.02 if kind == "car2" else .046)))))
			p.y = step * (.023 if kind in ["crawler","spitter","poison01","water01","sparker","soapbug","bubbler","cook","vine","oak2","oak3","icicle","snowman","blackcat","stray","fan","radio","sheep","perfume"] else (.16 if kind in ["flytrap","pigeon","umbrella","slipper"] else (0.0 if kind in ["snowking","snowball","car","light_green","light_red","sleeper","hatstand"] else (.09 if kind in ["vane2","lamppost"] else (.02 if kind == "car2" else .046)))))
			match kind:
				"remote":
					for leg in 4:
						var gait := stride * (-1. if leg%2==0 else 1.)
						_sway("Leg_%d"%(leg+1),Vector3(0,gait*.35,gait*.2))
				"mouse":
					_sway("Tail",Vector3(0.,stride*.35,0.))
					_sway("Body",Vector3(step*.06,0.,0.))
				"roomba":
					for br in 2:
						var bn := "Brush_%d"%(br+1)
						var bp := Models.part(model, bn)
						if bp and rest.has(bn): bp.transform = rest[bn].rotated_local(Vector3.UP, (i - 1 + k) * (9.0 if br == 0 else -9.0))
				"tv","floorfan":
					_sway("Body",Vector3(step*.08,0.,stride*.05))
				"crt":
					_sway("Body",Vector3(step*.06,0.,stride*.05))
					_sway("ArmL",Vector3(-stride*.25,0.,0.))
					_sway("ArmR",Vector3(stride*.25,0.,0.))
					_sway("Crown",Vector3(step*.1,0.,stride*.06))
				"octoplug":
					for leg in 8:
						_sway("Leg_%d"%(leg+1),Vector3(stride*(.2 if leg%2==0 else -.2),0.,step*.1))
				"sofa":
					_sway("Body",Vector3(step*.04,0.,stride*.04))
					_sway("ArmL",Vector3(stride*.3,0.,0.))
					_sway("ArmR",Vector3(-stride*.3,0.,0.))
					_sway("JawU",Vector3(-step*.15,0.,0.))
				"stray":
					_sway("LegFL",Vector3(stride*.55,0.,0.))
					_sway("LegBR",Vector3(stride*.5,0.,0.))
					_sway("LegFR",Vector3(-stride*.55,0.,0.))
					_sway("LegBL",Vector3(-stride*.5,0.,0.))
					_sway("Body",Vector3(0.,stride*.05,stride*.03))
					_sway("Head",Vector3(step*.1,-stride*.08,0.))
					_sway("Tail",Vector3(-step*.15,stride*.3,0.))
				"lamppost":
					_sway("Body",Vector3(step*.12,0.,stride*.06))
					_sway("Head",Vector3(-step*.18,0.,stride*.05))
				"umbrella":
					_sway("Body",Vector3(step*.25,0.,0.))
					_sway("Tail",Vector3(-step*.4,0.,stride*.1))
				"car","car2":
					# 车没有腿：轮子按走过的路滚，车身往后一坐（爆胎的那辆一歪一歪地拖着）
					var roll := (i - 1 + k) / (0.1 * model.scale.x)
					for wn in ["WheelFL", "WheelBL", "WheelBR"] + ([] if kind == "car2" else ["WheelFR"]):
						_sway(wn, Vector3(roll, 0., 0.))
					if kind == "car2":
						_sway("Body",Vector3(step*.04,0.,step*.05))
						_sway("Door",Vector3(0.,stride*.2,0.))
					else:
						_sway("Body",Vector3(-step*.03,0.,0.))
				"streetman":
					_sway("LegL",Vector3(stride*.38,0.,0.))
					_sway("LegR",Vector3(-stride*.38,0.,0.))
					_sway("Cloak",Vector3(step*.08,0.,stride*.05))
					_sway("ArmL",Vector3(stride*.1,0.,0.))
					_sway("ArmR",Vector3(-stride*.12,0.,0.))
					_sway("Body",Vector3(0.,stride*.03,0.))
				"fan":
					_sway("Head",Vector3(step*.1,0.,stride*.05))
					_sway("Tail",Vector3(0.,stride*.3,0.))
					_sway("Blades",Vector3(0.,0.,(i - 1 + k) * TAU))
				"lights":
					_sway("LegL",Vector3(stride*.45,0.,0.))
					_sway("LegR",Vector3(-stride*.45,0.,0.))
					_sway("ArmL",Vector3(-stride*.3,0.,0.))
					_sway("ArmR",Vector3(stride*.3,0.,0.))
					_sway("Head",Vector3(step*.12,stride*.1,0.))
				"radio","perfume","mirror","mirror2":
					_sway("LegL",Vector3(stride*.35,0.,0.))
					_sway("LegR",Vector3(-stride*.35,0.,0.))
					_sway("Antenna",Vector3(-step*.2,0.,stride*.1))
					_sway("Bulb",Vector3(-step*.2,0.,0.))
					_sway("Ghost",Vector3(0.,0.,stride*.08))
					if kind in ["mirror","mirror2"]: _sway("Body",Vector3(0.,0.,stride*.04))
				"sheep":
					_sway("LegFL",Vector3(stride*.4,0.,0.))
					_sway("LegBR",Vector3(stride*.35,0.,0.))
					_sway("LegFR",Vector3(-stride*.4,0.,0.))
					_sway("LegBL",Vector3(-stride*.35,0.,0.))
					_sway("Head",Vector3(step*.08,0.,0.))
				"slipper":
					_sway("LegL",Vector3(-step*.3,0.,0.))
					_sway("LegR",Vector3(-step*.3,0.,0.))
				"sleeper":
					var bk := Models.part(model, "Blanket")
					if bk: bk.scale = Vector3(1.0 + step * .04, 1.0 - step * .06, 1.0 + step * .04)
					_sway("ArmR",Vector3(-stride*.15,0.,0.))
					_sway("Body",Vector3(0.,0.,stride*.03))
				"hatstand":
					_sway("Coat",Vector3(-step*.08,0.,stride*.04))
					_sway("ArmL",Vector3(step*.2,0.,0.))
					_sway("ArmR",Vector3(step*.2,0.,0.))
				"icicle":
					for leg in 4:
						var gait := stride * (-1. if leg%2==0 else 1.)
						_sway("Leg_%d"%(leg+1),Vector3(0,gait*.28,gait*.16))
					_sway("Lance",Vector3(step*.1,0.,0.))
				"pigeon":
					_sway("WingL",Vector3(0.,0.,step*.7 - .2))
					_sway("WingR",Vector3(0.,0.,-step*.7 + .2))
					_sway("Head",Vector3(-step*.15,0.,0.))
					_sway("Tail",Vector3(-step*.2,0.,0.))
				"snowman":
					_sway("Body",Vector3(step*.06,0.,stride*.08))
					_sway("ArmL",Vector3(stride*.15,0.,0.))
					_sway("ArmR",Vector3(-stride*.15,0.,0.))
				"snowball":
					_sway("Body",Vector3((i - 1 + k) * TAU,0.,0.))
				"snowking":
					_sway("Body",Vector3(step*.05,0.,stride*.03))
					_sway("ArmL",Vector3(-step*.15,0.,step*.1))
					_sway("ArmR",Vector3(-step*.15,0.,-step*.1))
					_sway("Crown",Vector3(step*.06,0.,0.))
				"vane2":
					_sway("Body",Vector3(step*.12,0.,stride*.1))
					_sway("LegL",Vector3(stride*.45,0.,0.))
					_sway("LegR",Vector3(-stride*.45,0.,0.))
					_sway("Head",Vector3(-step*.2,0.,0.))
					_sway("Tail",Vector3(step*.15,0.,0.))
				"blackcat":
					_sway("LegFL",Vector3(stride*.45,0.,0.))
					_sway("LegBR",Vector3(stride*.4,0.,0.))
					_sway("LegFR",Vector3(-stride*.45,0.,0.))
					_sway("LegBL",Vector3(-stride*.4,0.,0.))
					_sway("Body",Vector3(0.,stride*.05,stride*.03))
					_sway("Tail",Vector3(step*.1,stride*.25,0.))
					_sway("Head",Vector3(0.,-stride*.08,0.))
				"crawler","spitter","sparker":
					for leg in (8 if kind=="spitter" else 6):
						var gait := stride * (-1. if leg%2==0 else 1.)
						_sway("Leg_%d"%(leg+1),Vector3(0,gait*.21,gait*.14))
				"fire01","lamplighter","elec01","windup","moldbear","oilcan","kettle","frost01","wax01","grass01":
					_sway("LegL",Vector3(stride*.41,0.,0.))
					_sway("LegR",Vector3(-stride*.41,0.,0.))
					_sway("Cloak",Vector3(step*.13,stride*.09,0.))
					_sway("Lantern",Vector3(stride*.23,0.,step*.11))
				"water01":
					_sway("Tentacles",Vector3(step*.25,0.,stride*.08))
				"soapbug":
					var bb := Models.part(model, "Body")
					if bb: bb.scale = Vector3(1.0 - step * .08, 1.0 - step * .1, 1.0 + step * .16)
				"puffball":
					_sway("Stem",Vector3(stride*.18,0.,0.))
				"poison01":
					_sway("Head",Vector3(step*.042,stride*.085,0.))
				"bellows":
					_sway("LegL",Vector3(stride*.22,0.,-step*.06))
					_sway("LegR",Vector3(-stride*.22,0.,step*.06))
					var bb := Models.part(model, "Body")
					if bb: bb.scale = Vector3(1.0 - step * .15, 1.0, 1.0)
				"vine":
					var bb := Models.part(model, "Body")
					if bb: bb.scale = Vector3(1.0 + step * .08, 1.0 - step * .12, 1.0 + step * .1)
					_sway("Whip",Vector3(-step*.15,stride*.2,stride*.1))
					_sway("Head",Vector3(0.,stride*.15,0.))
				"flytrap":
					var bb := Models.part(model, "Body")
					if bb: bb.scale = Vector3(1.0 + (1.0 - step) * .1, 1.0 - (1.0 - step) * .12, 1.0 + (1.0 - step) * .1)
					_sway("Stem",Vector3(-step*.12,0.,0.))
					_sway("JawU",Vector3(-step*.15,0.,0.))
					_sway("JawL",Vector3(step*.12,0.,0.))
				"sunflower":
					_sway("Stem",Vector3(stride*.1,0.,stride*.06))
					_sway("LeafL",Vector3(0.,0.,step*.2))
					_sway("LeafR",Vector3(0.,0.,-step*.2))
				"oak2","oak3":
					_sway("Body",Vector3(step*.03,0.,stride*.04))
					_sway("LegL",Vector3(stride*.3,0.,0.))
					_sway("Root_2",Vector3(stride*.3,0.,0.))
					_sway("LegR",Vector3(-stride*.3,0.,0.))
					_sway("Root_1",Vector3(-stride*.3,0.,0.))
					_sway("ArmL",Vector3(-stride*.12,0.,0.))
					_sway("ArmR",Vector3(stride*.12,0.,0.))
					_sway("Crown",Vector3(step*.05,0.,stride*.04))
				"cook":
					_sway("Body",Vector3(step*.05,0.,stride*.05))
					_sway("ArmL",Vector3(-stride*.18,0.,0.))
					_sway("ArmR",Vector3(stride*.18,0.,0.))
					_sway("Pot",Vector3(stride*.2,0.,0.))
					_sway("Apron",Vector3(step*.08,0.,0.))
			global_position = p, 0.0, 1.0, step_time)
		Audio.sfx("step_heavy" if kind in ["poison01", "roller", "cook", "oak", "oak2", "oak3", "vane2", "snowking", "lamppost", "car", "car2", "crt", "sofa", "octoplug"] else "step_light", -10.0, 0.15)
		Audio.sfx("step_heavy" if kind in ["poison01", "roller", "cook", "oak", "oak2", "oak3", "vane2", "snowking", "lamppost", "car", "car2", "sleeper", "mirror", "mirror2", "hatstand"] else "step_light", -10.0, 0.15)
		await tw.finished
	busy = false

func slide(to: Vector3, dur := 0.22) -> void:
	var tw := create_tween()
	tw.tween_property(self, "global_position", to, dur).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)
	await tw.finished

func hop(to: Vector3, dur := 0.5, height := 1.2) -> void:
	var a := global_position
	var tw := create_tween()
	tw.tween_method(func(k: float):
		var p := a.lerp(to, k)
		p.y += height * 4.0 * k * (1.0 - k)
		global_position = p, 0.0, 1.0, dur).set_trans(Tween.TRANS_SINE)
	await tw.finished

func lunge(target: Vector3, dist := 0.45) -> void:
	busy = true
	face_point(target)
	var home := global_position
	var dir := (target - home); dir.y = 0
	dir = dir.normalized()
	var tw := create_tween()
	tw.tween_property(self, "global_position", home - dir * 0.12, 0.1)
	tw.tween_property(self, "global_position", home + dir * dist, 0.07).set_trans(Tween.TRANS_EXPO)
	await tw.finished
	var back := create_tween()
	back.tween_interval(0.06)
	back.tween_property(self, "global_position", home, 0.2).set_trans(Tween.TRANS_CUBIC)
	back.tween_callback(func(): busy = false)

func cast_pose(dur := 0.25) -> void:
	busy = true
	pose("ArmL", Vector3(-1.6, 0, -0.3), dur)
	pose("ArmR", Vector3(-1.6, 0, 0.3), dur)
	await get_tree().create_timer(dur, false).timeout

func throw_pose() -> void:
	busy = true
	pose("ArmR", Vector3(1.2, 0, 0.2), 0.12)
	await get_tree().create_timer(0.12, false).timeout
	pose("ArmR", Vector3(-2.2, 0, 0.2), 0.08, Tween.TRANS_EXPO)
	await get_tree().create_timer(0.08, false).timeout

func relax(dur := 0.3) -> void:
	for p in rest:
		var n := Models.part(model, p)
		if n:
			var tw := create_tween()
			tw.tween_property(n, "transform", rest[p], dur)
	await get_tree().create_timer(dur, false).timeout
	busy = false

func flash(col := Color(1, 1, 1), dur := 0.18, strength := 0.9) -> void:
	flash_mat.albedo_color = Color(col.r, col.g, col.b, strength)
	var tw := create_tween()
	tw.tween_property(flash_mat, "albedo_color:a", 0.0, dur)

func hurt(dir := Vector3.ZERO) -> void:
	flash(Color(1, 1, 1), 0.2)
	var home := model.position
	var tw := create_tween()
	var kick := dir.normalized() * 0.12 if dir != Vector3.ZERO else Vector3(0.06, 0, 0)
	tw.tween_property(model, "position", home + kick, 0.05)
	tw.tween_property(model, "position", home - kick * 0.4, 0.06)
	tw.tween_property(model, "position", home, 0.1)

func bump(dir: Vector3) -> void:
	var home := global_position
	var tw := create_tween()
	tw.tween_property(self, "global_position", home + dir * 0.28, 0.08).set_trans(Tween.TRANS_EXPO)
	tw.tween_property(self, "global_position", home, 0.18).set_trans(Tween.TRANS_BOUNCE).set_ease(Tween.EASE_OUT)
	await tw.finished

func die() -> void:
	dead = true
	if token: token.visible = false
	if glow: glow.visible = false
	for g in ghosts: g.visible = false
	if model: model.visible = true
	status_root.visible = false
	fx["ring"].visible = false
	_clear_status_fx()
	var mats := []
	for mi in model.find_children("*", "MeshInstance3D", true, false):
		var src = mi.material_override if mi.material_override else (mi.mesh.surface_get_material(0) if mi.mesh and mi.mesh.get_surface_count() > 0 else null)
		var col := Color(0.6, 0.6, 0.6)
		if src is StandardMaterial3D: col = src.albedo_color
		var edge := Color(1.0, 0.35, 0.1) if side == "enemy" else Color(0.6, 0.8, 1.0)
		if glitch != "": edge = Color(1.0, 0.0, 1.0)
		var dm := FX.smat("dissolve", {"albedo": col, "edge_col": edge})
		mi.material_override = dm
		mi.material_overlay = null
		mats.append(dm)
	var ash := FX.particles({"amount": 60, "life": 1.6, "one_shot": true, "explode": 0.6, "box": Vector3(0.25, HEIGHT.get(kind, 1.0) * 0.5, 0.25),
		"dir": Vector3.UP, "spread": 40.0, "v0": 0.3, "v1": 1.0, "s0": 0.02, "s1": 0.05, "turb": 1.0,
		"colors": [Color(1, 1, 1, 1), Color(1, 0.4, 0.1, 0)], "mat": FX.glow_mat(Color(1, 0.5, 0.2), 4.0)})
	FX.one_shot(get_parent(), ash, global_position + Vector3(0, HEIGHT.get(kind, 1.0) * 0.5, 0), 2.0)
	var tw := create_tween()
	tw.tween_method(func(v): for m in mats: m.set_shader_parameter("amount", v), 0.0, 1.0, 1.1)
	await tw.finished
	visible = false

# ---------------------------------------------------------------- 头顶状态
func _build_status() -> void:
	status_root = Node3D.new()
	add_child(status_root)
	status_root.position = Vector3(0, HEIGHT.get(kind, 1.0) * (1.4 if rank == "boss" else (1.12 if rank == "elite" else 1.0)) + 0.32, 0)
	refresh_status()

func _sprite(icon: String, col: Color, px := 0.0045) -> Sprite3D:
	var sp := Sprite3D.new()
	sp.texture = Icons.tex(icon)
	sp.modulate = col
	sp.pixel_size = px
	sp.no_depth_test = true
	sp.render_priority = 20
	sp.shaded = false
	sp.double_sided = true
	sp.alpha_cut = SpriteBase3D.ALPHA_CUT_DISABLED
	return sp

func _label(txt: String, col: Color, size := 46) -> Label3D:
	var l := Label3D.new()
	l.text = txt
	l.modulate = col
	l.outline_modulate = Color(0, 0, 0, 0.9)
	l.outline_size = 14
	l.font_size = size
	l.pixel_size = 0.0045
	l.no_depth_test = true
	l.render_priority = 21
	l.outline_render_priority = 20
	l.fixed_size = false
	return l

const HP_ROW := 12        # 血条一排最多几格
const HP_ROW_H := 0.085   # 排和排之间的高度

func refresh_status() -> void:
	for c in status_root.get_children(): c.queue_free()
	if dead: return
	# 血条：一格一个方块，护盾接在后面（金色）；超过 HP_ROW 格往上叠一排（敌人血量翻倍以后首领有几十格）
	var n := max_hp + shield
	var w := 0.093
	var rows := ceili(n / float(HP_ROW))
	var x0 := -(mini(n, HP_ROW) - 1) * w * 0.5
	for i in n:
		var col: Color
		if i < max_hp:
			col = Color("d74649") if i < hp else Color(0.22, 0.1, 0.1)
			if side == "hero" and i < hp: col = Color("24bba8")
			if side == "target" and i < hp: col = Color(0.7, 0.9, 1.0)
		else:
			col = Color(1.0, 0.7, 0.25)
		var sp := _sprite("shield" if i >= max_hp else "hp", col, 0.00081 if i < max_hp else 0.0011)
		sp.position = Vector3(x0 + (i % HP_ROW) * w, floori(i / float(HP_ROW)) * HP_ROW_H, 0)
		status_root.add_child(sp)
	var lift := maxi(0, rows - 1) * HP_ROW_H
	if rank != "":
		var badge := _sprite({"boss": "crown", "flee": "move"}.get(rank, "star"), {"boss": Color(1.0, 0.8, 0.35), "flee": Color(1.0, 0.75, 0.3)}.get(rank, Color(0.85, 0.55, 1.0)), 0.0034 if rank == "boss" else 0.0026)
		badge.position = Vector3(x0 - w - 0.06, 0.01, 0)
		status_root.add_child(badge)
	if affix != "":
		var ad: Dictionary = Rules.AFFIX.get(affix, {})
		var ab := _sprite(str(ad.get("icon", "star")), Color(0.85, 0.55, 1.0), 0.0026)
		ab.position = Vector3(x0 - w - 0.06 - 0.16, 0.01, 0)
		status_root.add_child(ab)
	if order > 0:
		# 行动顺序（38 §3）：排在词缀、星标左边
		var ox := x0 - w - 0.06 - (0.16 if rank != "" else 0.0) - (0.16 if affix != "" else 0.0) - (0.04 if rank != "" or affix != "" else 0.0)
		var ob := _sprite("order", Color(0.92, 0.22, 0.18), 0.0034)
		ob.position = Vector3(ox, 0.01, 0)
		status_root.add_child(ob)
		var ol := _label(str(order), Color(1, 1, 1), 40)
		ol.outline_size = 10
		ol.position = ob.position + Vector3(0, -0.005, 0.01)
		status_root.add_child(ol)
	if clock > 0:
		# 时钟：沙漏 + 还有几轮；到 1 变红（蓄力：这个敌方回合就放大招，40 §6）
		var cc := Color(1.0, 0.3, 0.25) if clock == 1 else Color(1.0, 0.85, 0.5)
		var hg := _sprite("hourglass", cc, 0.0028)
		hg.position = Vector3(-x0 + w + 0.07, 0.01, 0)
		status_root.add_child(hg)
		var cl := _label(str(clock), cc, 44)
		cl.position = hg.position + Vector3(0.13, -0.02, 0.01)
		status_root.add_child(cl)
	# 状态图标
	var icons := []
	if burn > 0: icons.append(["burn", Color(1, 0.5, 0.15), burn])
	if poison > 0: icons.append(["poison", Color(0.6, 0.95, 0.2), poison])
	if wet: icons.append(["wet", Color(0.4, 0.75, 1.0), 0])
	if rage > 0: icons.append(["rage", Color(1, 0.4, 0.1), rage])
	if frozen > 0: icons.append(["bubble" if bubbled else "ice", Color(0.6, 0.85, 1.0), frozen])
	elif chill > 0: icons.append(["slide", Color(0.7, 0.9, 1.0), 0])
	if rooted > 0: icons.append(["wax", Color(1.0, 0.88, 0.62), 0])
	if scared > 0: icons.append(["fear", Color(0.8, 0.7, 1.0), 0])
	if charmed > 0: icons.append(["thread", Color(1.0, 0.6, 0.85), 0])
	var ix0 := -(icons.size() - 1) * 0.2 * 0.5
	for i in icons.size():
		var e: Array = icons[i]
		var sp := _sprite(e[0], e[1], 0.0036)
		sp.position = Vector3(ix0 + i * 0.2, 0.2 + lift, 0)
		status_root.add_child(sp)
		if e[2] > 0:
			var l := _label(str(e[2]), Color.WHITE, 38)
			l.position = sp.position + Vector3(0.07, -0.05, 0.01)
			status_root.add_child(l)

func apply(ev: Dictionary) -> void:
	if ev.has("hp"): hp = ev["hp"]
	if ev.has("max_hp"): max_hp = ev["max_hp"]
	if ev.has("shield"): shield = ev["shield"]
	if ev.has("burn"): burn = ev["burn"]
	if ev.has("poison"): poison = ev["poison"]
	if ev.has("wet"): wet = ev["wet"]
	if ev.has("rage"): rage = ev["rage"]
	if ev.get("t", "") == "status":
		# 状态事件只在有霜、蜡状态时才带这三个键；没带 = 都是 0
		chill = int(ev.get("chill", 0)); frozen = int(ev.get("frozen", 0)); rooted = int(ev.get("rooted", 0))
		bubbled = bool(ev.get("bubbled", false))
	refresh_status()
	refresh_fx()

func sync(u) -> void:
	hp = u.hp; max_hp = u.max_hp; shield = u.shield; burn = u.burn; poison = u.poison; wet = u.wet; rage = u.rage; chill = u.chill; frozen = u.frozen; bubbled = u.bubbled; rooted = u.rooted; clock = u.clock
	scared = u.scared; charmed = u.charmed
	refresh_status(); refresh_fx()

## Boss 时钟变了就重画（每轮宣告后由 main 调）
func set_clock(n: int) -> void:
	if n == clock: return
	clock = n
	refresh_status()

## 行动顺序（38 §3）：血条左边一个红色圆牌写着第几个行动；0 = 不显示
func set_order(n: int) -> void:
	if n == order: return
	order = n
	refresh_status()

## Ctrl 战术视图（40 §2，喵喵的结合的「简化视图」）：模型藏起来，换成一枚扁平的棋子——
## 我方是元素色圆片 + 元素图标，敌人是红色圆片 + 骷髅（首领王冠），目标物 / 电器是灰蓝圆片。血条、状态照常
func set_token(on: bool) -> void:
	if dead: on = false
	if on and token == null:
		token = Node3D.new()
		var disc := MeshInstance3D.new()
		var cm := CylinderMesh.new()
		cm.top_radius = 0.34; cm.bottom_radius = 0.37; cm.height = 0.09; cm.radial_segments = 28
		disc.mesh = cm
		var col := ELEM_COL.get(kind, Color(0.7, 0.8, 0.9)) as Color
		if side == "enemy": col = Color(0.86, 0.36, 0.34) if rank != "boss" else Color(0.95, 0.6, 0.25)
		elif side == "target": col = Color(0.62, 0.72, 0.82)
		var mt := StandardMaterial3D.new()
		mt.albedo_color = col.lerp(Color(1, 0.96, 0.9), 0.35)
		mt.roughness = 0.8
		disc.material_override = mt
		disc.position.y = 0.05
		disc.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		token.add_child(disc)
		var icon := "skull"
		if side == "hero": icon = HUD.HERO_ICON.get(kind, "cat")
		elif side == "target": icon = "chrysalis" if kind == "cocoon" else ("tv" if kind == "tv" else "globe")
		elif rank == "boss": icon = "crown"
		elif rank == "flee": icon = "move"
		var sp := Sprite3D.new()
		sp.texture = Icons.tex(icon, 4.0)
		sp.modulate = Color(0.16, 0.1, 0.12) if side == "enemy" else Color(0.1, 0.12, 0.16)
		sp.pixel_size = 0.0034
		sp.axis = Vector3.AXIS_Y
		sp.shaded = false
		sp.render_priority = 5
		sp.position.y = 0.1
		token.add_child(sp)
		add_child(token)
	if token: token.visible = on
	if model: model.visible = not on
	if status_root:
		# 血条、状态跟着压低到棋子上方
		if not has_meta("status_y"): set_meta("status_y", status_root.position.y)
		status_root.position.y = 0.5 if on else float(get_meta("status_y"))

# ---------------------------------------------------------------- 状态特效
func _clear_status_fx() -> void:
	for k in ["burn", "wet", "poison", "shield", "frozen", "bubble", "rooted"]:
		if fx.has(k) and is_instance_valid(fx[k]): fx[k].queue_free()
		fx.erase(k)

func refresh_fx() -> void:
	if dead: return
	var h: float = HEIGHT.get(kind, 1.0)
	_toggle("burn", burn > 0, func():
		var n := Node3D.new()
		var f := FX.flames(10, Vector3(0.15, h * 0.25, 0.15), 0.8, 0.32)
		f.position.y = h * 0.45
		n.add_child(f)
		var l := OmniLight3D.new(); l.light_color = Color(1, 0.5, 0.2); l.light_energy = 1.2; l.omni_range = 1.6
		l.position.y = h * 0.6
		n.add_child(l)
		return n)
	_toggle("wet", wet, func():
		var d := FX.particles({"amount": 8, "life": 0.7, "box": Vector3(0.18, h * 0.3, 0.18), "dir": Vector3.DOWN, "spread": 5.0,
			"v0": 0.2, "v1": 0.5, "gravity": Vector3(0, -6, 0), "s0": 0.02, "s1": 0.035,
			"colors": [Color(1, 1, 1, 0.9), Color(1, 1, 1, 0)], "mat": FX.glow_mat(Color(0.45, 0.75, 1.0), 1.6)})
		d.position.y = h * 0.5
		return d)
	_toggle("poison", poison > 0, func():
		var b := FX.particles({"amount": 6 + poison * 2, "life": 1.3, "box": Vector3(0.2, h * 0.3, 0.2), "dir": Vector3.UP, "spread": 20.0,
			"v0": 0.15, "v1": 0.35, "s0": 0.025, "s1": 0.06, "scale_curve": [[0, 0.3], [0.7, 1.0], [1, 1.5]],
			"colors": [Color(1, 1, 1, 0.9), Color(1, 1, 1, 0)], "mat": FX.glow_mat(Color(0.55, 0.95, 0.2), 2.0)})
		b.position.y = h * 0.45
		return b)
	_toggle("bubble", frozen > 0 and bubbled, func():
		# 困泡：一个半透明的大泡泡把它包起来
		var mi := MeshInstance3D.new()
		var sm := SphereMesh.new(); sm.radius = 0.48; sm.height = maxf(0.96, h * 1.1); sm.radial_segments = 24; sm.rings = 12
		mi.mesh = sm
		var m := StandardMaterial3D.new()
		m.albedo_color = Color(0.85, 0.93, 1.0, 0.28); m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
		m.roughness = 0.02; m.metallic = 0.3; m.rim_enabled = true; m.rim = 1.0
		m.emission_enabled = true; m.emission = Color(0.95, 0.6, 0.9); m.emission_energy_multiplier = 0.15
		mi.material_override = m
		mi.position.y = h * 0.5
		mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		return mi)
	_toggle("frozen", frozen > 0 and not bubbled, func():
		# 冻结：一层半透明的冰壳
		var mi := MeshInstance3D.new()
		var bm := BoxMesh.new(); bm.size = Vector3(0.7, h * 1.05, 0.7)
		mi.mesh = bm
		var m := StandardMaterial3D.new()
		m.albedo_color = Color(0.7, 0.88, 1.0, 0.35); m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
		m.roughness = 0.05; m.metallic = 0.2
		m.emission_enabled = true; m.emission = Color(0.3, 0.5, 0.7); m.emission_energy_multiplier = 0.3
		mi.material_override = m
		mi.position.y = h * 0.5
		mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		return mi)
	_toggle("rooted", rooted > 0, func():
		# 定身：脚下一圈凝固的蜡
		var mi := MeshInstance3D.new()
		var cm := CylinderMesh.new(); cm.top_radius = 0.34; cm.bottom_radius = 0.42; cm.height = h * 0.25
		mi.mesh = cm
		var m := StandardMaterial3D.new()
		m.albedo_color = Color(0.96, 0.88, 0.68); m.roughness = 0.35
		mi.material_override = m
		mi.position.y = h * 0.12
		return mi)
	_toggle("shield", shield > 0, func():
		var mi := MeshInstance3D.new()
		var sm := SphereMesh.new(); sm.radius = 0.62; sm.height = h * 1.35; sm.radial_segments = 24; sm.rings = 12
		mi.mesh = sm
		mi.material_override = FX.smat("shield", {"col": Color(1.0, 0.5, 0.15), "strength": 0.7})
		mi.position.y = h * 0.5
		mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		return mi)

func _toggle(key: String, on: bool, maker: Callable) -> void:
	if on and not fx.has(key):
		var n: Node3D = maker.call()
		add_child(n)
		fx[key] = n
	elif not on and fx.has(key):
		var n: Node3D = fx[key]
		fx.erase(key)
		for p in n.find_children("*", "GPUParticles3D", true, false): p.emitting = false
		if n is GPUParticles3D: n.emitting = false
		get_tree().create_timer(1.2, false).timeout.connect(n.queue_free)

func shield_hit() -> void:
	if fx.has("shield"):
		var m: ShaderMaterial = fx["shield"].material_override
		var tw := create_tween()
		tw.tween_method(func(v): m.set_shader_parameter("hit", v), 1.0, 0.0, 0.4)

# ---------------------------------------------------------------- 火焰翅膀（狂怒形态）
func make_wings() -> Node3D:
	var root := Node3D.new()
	root.name = "FireWings"
	var h: float = HEIGHT.get(kind, 1.4)
	root.position = Vector3(0, h * 0.6, -0.14)
	for side_sign in [-1.0, 1.0]:
		var mi := MeshInstance3D.new()
		mi.mesh = _wing_mesh(side_sign)
		mi.material_override = FX.smat("wing", {"open": 0.0})
		mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		mi.name = "WingL" if side_sign < 0 else "WingR"
		root.add_child(mi)
		var e := FX.embers(30, Vector3(0.9, 0.7, 0.15))
		e.position = Vector3(1.1 * side_sign, 0.6, -0.35)
		root.add_child(e)
	var l := OmniLight3D.new()
	l.light_color = Color(1, 0.45, 0.15); l.light_energy = 3.0; l.omni_range = 4.5; l.shadow_enabled = true
	l.position = Vector3(0, 0.3, -0.4)
	root.add_child(l)
	return root

func _wing_mesh(sg: float) -> ArrayMesh:
	# 一侧 9 根主羽，从肩后向外上方扇形展开；外侧的羽毛更长
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var K := 9
	var L := 10
	for k in K:
		var f := float(k) / (K - 1)
		var ang := deg_to_rad(lerp(-35.0, 72.0, f))     # 与水平线夹角：下垂的覆羽 → 上扬的飞羽
		var length: float = lerp(1.15, 2.35, sin(f * PI * 0.5 + 0.35))
		var width: float = lerp(0.34, 0.26, f)
		var dir := Vector3(cos(ang), sin(ang), 0.0)
		var side := Vector3(-sin(ang), cos(ang), 0.0)
		var base := Vector3(0.12, 0.05 * f, -0.04 * k)
		var rows := []
		for i in L + 1:
			var u := float(i) / L
			var c := base + dir * length * u
			c.z -= 0.35 * u * u + 0.05 * k * u          # 羽尖向后卷
			c.y -= 0.12 * u * u * (1.0 - f)             # 下方羽毛略垂
			var w: float = width * (0.35 + sin(min(u * 1.3, 1.0) * PI * 0.5) * 0.65) * (1.0 - 0.75 * pow(u, 3.0))
			var a := c - side * w * 0.5
			var b := c + side * w * 0.5
			a.x *= sg; b.x *= sg
			rows.append([a, b])
		for i in L:
			var u0 := float(i) / L
			var u1 := float(i + 1) / L
			var q := [[rows[i][0], Vector2(u0, 0)], [rows[i + 1][0], Vector2(u1, 0)], [rows[i + 1][1], Vector2(u1, 1)], [rows[i][1], Vector2(u0, 1)]]
			for tri in [[0, 1, 2], [0, 2, 3]]:
				for t in tri:
					st.set_color(Color(f, 0, 0))
					st.set_uv(q[t][1])
					st.add_vertex(q[t][0])
	st.generate_normals()
	return st.commit()

func set_wings_open(v: float) -> void:
	if wings == null: return
	for w in ["WingL", "WingR"]:
		var mi: MeshInstance3D = wings.get_node(w)
		(mi.material_override as ShaderMaterial).set_shader_parameter("open", v)

func drop_wings() -> void:
	if wings == null: return
	var w := wings
	wings = null
	for p in w.find_children("*", "GPUParticles3D", true, false): p.emitting = false
	var tw := w.create_tween()
	tw.tween_method(func(v):
		for nm in ["WingL", "WingR"]:
			var mi = w.get_node_or_null(nm)
			if mi: mi.material_override.set_shader_parameter("open", v), 1.0, 0.0, 0.8)
	tw.tween_callback(w.queue_free)
