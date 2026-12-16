class_name ScreenFX
extends CanvasLayer
## 全屏后期：黑白闪、反相、色差、径向模糊、电影黑边、着色

var rect: ColorRect
var mat: ShaderMaterial
var base_vignette := 0.38

func _ready() -> void:
	layer = 1
	rect = ColorRect.new()
	rect.set_anchors_preset(Control.PRESET_FULL_RECT)
	rect.mouse_filter = Control.MOUSE_FILTER_IGNORE
	mat = ShaderMaterial.new()
	mat.shader = load("res://shaders/screen_fx.gdshader")
	rect.material = mat
	add_child(rect)

func p(k: String, v) -> void:
	mat.set_shader_parameter(k, v)

func tw_param(k: String, from, to, dur: float) -> Tween:
	var tw := create_tween()
	tw.tween_method(func(v): mat.set_shader_parameter(k, v), from, to, dur)
	return tw

## 打击帧：黑白高反差交替闪 n 次（夸张打击）
func impact_frames(n := 3, frame := 0.045, center := Vector2(0.5, 0.5)) -> void:
	p("center", center)
	for i in n:
		p("bw", 1.0); p("invert", 1.0 if i % 2 == 0 else 0.0); p("aberration", 0.02)
		await get_tree().create_timer(frame, false, false, true).timeout
		p("bw", 1.0 if i % 2 == 0 else 0.0); p("invert", 0.0 if i % 2 == 0 else 1.0)
		await get_tree().create_timer(frame, false, false, true).timeout
	p("bw", 0.0); p("invert", 0.0)
	tw_param("aberration", 0.02, 0.0, 0.25)

func punch(strength := 0.012, dur := 0.3, center := Vector2(0.5, 0.5)) -> void:
	p("center", center)
	tw_param("aberration", strength, 0.0, dur)
	tw_param("radial", strength * 6.0, 0.0, dur)

func letterbox(on: bool, dur := 0.4) -> void:
	var cur: float = mat.get_shader_parameter("letterbox") if mat.get_shader_parameter("letterbox") != null else 0.0
	tw_param("letterbox", cur, 0.11 if on else 0.0, dur).set_trans(Tween.TRANS_CUBIC)

func tint(col: Color, dur := 0.5) -> void:
	var cur = mat.get_shader_parameter("tint")
	if cur == null: cur = Color(1, 1, 1, 0)
	tw_param("tint", cur, col, dur)

func desat(v: float, dur := 0.4) -> void:
	var cur = mat.get_shader_parameter("desat")
	if cur == null: cur = 0.0
	tw_param("desat", cur, v, dur)

func vignette(v: float, dur := 0.4) -> void:
	var cur = mat.get_shader_parameter("vignette")
	if cur == null: cur = base_vignette
	tw_param("vignette", cur, v, dur)

func flash(col: Color, dur := 0.25) -> void:
	tw_param("tint", Color(col.r, col.g, col.b, 0.85), Color(col.r, col.g, col.b, 0.0), dur)
