class_name HitchLog
extends Node
## 卡顿记录（开发用）：启动参数带 --hitch 时挂到战斗场景上。
## 每帧量真实帧时长；超过阈值的帧打印一行：多长、这一帧编译了几条渲染管线、当时在播什么。
## 渲染管线编译（第一次用到某种材质/粒子组合时现编）是"偶尔卡一下"最常见的来源。

static var tag := ""          # 正在播的东西（Show 播事件时写）
static var on := false
var limit_ms := 40.0
var last := 0
var pipes := {}
var total := {}
var frames := 0
var added: Array = []     # 这一帧新出现的模型 / 粒子（编译管线时打印出来，方便找是谁）

const MON := {
	"canvas": Performance.PIPELINE_COMPILATIONS_CANVAS,
	"mesh": Performance.PIPELINE_COMPILATIONS_MESH,
	"surface": Performance.PIPELINE_COMPILATIONS_SURFACE,
	"draw": Performance.PIPELINE_COMPILATIONS_DRAW,
	"spec": Performance.PIPELINE_COMPILATIONS_SPECIALIZATION,
}

static func install(parent: Node) -> void:
	if not Array(OS.get_cmdline_user_args()).any(func(a): return a.begins_with("--hitch")): return
	var h := HitchLog.new()
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--hitch="): h.limit_ms = float(a.substr(8))
	parent.add_child(h)

func _ready() -> void:
	on = true
	process_mode = Node.PROCESS_MODE_ALWAYS
	process_priority = -1000
	last = Time.get_ticks_usec()
	for k in MON: pipes[k] = Performance.get_monitor(MON[k]); total[k] = 0
	get_tree().node_added.connect(func(n: Node):
		if n is GeometryInstance3D and added.size() < 40: added.append(_desc(n)))

func _desc(n: Node) -> String:
	var m: Material = n.material_override
	if m == null and n is GPUParticles3D: m = n.process_material
	if m == null and n is MeshInstance3D and n.mesh and n.mesh.get_surface_count(): m = n.mesh.surface_get_material(0)
	var ms: String = "-" if m == null else (m.get_class() + ((":" + m.shader.resource_path.get_file()) if m is ShaderMaterial and m.shader else ""))
	return "%s(%s)<%s>" % [n.get_class(), ms, n.get_parent().name if n.get_parent() else "?"]

func _process(_d: float) -> void:
	var now := Time.get_ticks_usec()
	var ms := (now - last) / 1000.0
	last = now
	frames += 1
	var diff := {}
	for k in MON:
		var v: float = Performance.get_monitor(MON[k])
		if v > pipes[k]: diff[k] = int(v - pipes[k]); total[k] += diff[k]
		pipes[k] = v
	if ms > limit_ms or diff.size():
		print("HITCH %6.1f ms  pipes=%s  [%s]" % [ms, str(diff) if diff.size() else "-", tag])
		if diff.has("surface") and frames > 1: print("   new: ", ", ".join(added))
	added.clear()

func _exit_tree() -> void:
	print("HITCH_TOTAL frames=%d pipelines=%s kept=%d" % [frames, str(total), FX.kept()])
