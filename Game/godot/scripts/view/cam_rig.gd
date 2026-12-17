class_name CamRig
extends Node3D
## 镜头：俯视的 2.5D 视角；滚轮缩放、Q/E 旋转；演出用的推近、震屏、慢动作

var cam: Camera3D
var yaw := 23.0
var pitch := -39.0
var dist := 13.0
var fov := 30.0
var target := Vector3.ZERO
var _shake := 0.0
var _shake_t := 0.0
var cine := false
var home := {}

func _ready() -> void:
	cam = Camera3D.new()
	cam.fov = fov
	cam.near = 0.1; cam.far = 200.0
	add_child(cam)
	cam.current = true
	_apply()

func frame_board(w: int, h: int) -> void:
	dist = 2.6 + max(w, h) * 1.765
	target = Vector3(0, 0.15, 0.88).rotated(Vector3.UP,deg_to_rad(yaw))
	home = {"yaw": yaw, "pitch": pitch, "dist": dist, "target": target, "fov": 30.0}
	_apply()

func _apply() -> void:
	var b := Basis.from_euler(Vector3(deg_to_rad(pitch), deg_to_rad(yaw), 0))
	var off := b * Vector3(0, 0, dist)
	if not cine and not home.is_empty():
		target = Vector3(0,.15,.88).rotated(Vector3.UP,deg_to_rad(yaw))
		home["target"] = target
	var sh := Vector3.ZERO
	if _shake > 0.0:
		sh = Vector3(randf_range(-1, 1), randf_range(-1, 1), randf_range(-1, 1)) * _shake * 0.18
	cam.global_position = target + off + sh
	cam.look_at(target + sh * 0.5, Vector3.UP)
	cam.fov = fov

func _process(delta: float) -> void:
	if _shake_t > 0.0:
		_shake_t -= delta
		if _shake_t <= 0.0: _shake = 0.0
		else: _shake *= pow(0.02, delta)
	_apply()

func shake(strength := 1.0, dur := 0.35) -> void:
	strength *= Settings.shake_scale()     # 设置里的镜头震动（23 §2）
	if strength <= 0.0: return
	_shake = maxf(_shake, strength)
	_shake_t = maxf(_shake_t, dur)

func _unhandled_input(e: InputEvent) -> void:
	if cine: return
	if e is InputEventMouseButton and e.pressed:
		if e.button_index == MOUSE_BUTTON_WHEEL_UP: _zoom(-0.8)
		elif e.button_index == MOUSE_BUTTON_WHEEL_DOWN: _zoom(0.8)
	if e is InputEventKey and e.pressed and not e.echo:
		if e.keycode == KEY_Q: _rot(-90.0)
		elif e.keycode == KEY_E: _rot(90.0)

func _zoom(d: float) -> void:
	var tw := create_tween()
	tw.tween_property(self, "dist", clampf(dist + d, 7.0, 26.0), 0.15)
	home["dist"] = clampf(home.get("dist", dist) + d, 7.0, 26.0)

func _rot(d: float) -> void:
	var tw := create_tween()
	tw.tween_property(self, "yaw", yaw + d, 0.35).set_trans(Tween.TRANS_CUBIC)
	home["yaw"] = home.get("yaw", yaw) + d

## 演出镜头：推到某处
func focus(p: Vector3, d := 6.0, dur := 0.6, pitch_to := -30.0, yaw_off := 0.0, fov_to := 30.0) -> void:
	cine = true
	var tw := create_tween().set_parallel(true).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_IN_OUT)
	tw.tween_property(self, "target", p, dur)
	tw.tween_property(self, "dist", d, dur)
	tw.tween_property(self, "pitch", pitch_to, dur)
	tw.tween_property(self, "yaw", home.get("yaw", yaw) + yaw_off, dur)
	tw.tween_property(self, "fov", fov_to, dur)
	await tw.finished

func restore(dur := 0.6) -> void:
	var tw := create_tween().set_parallel(true).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_IN_OUT)
	tw.tween_property(self, "target", home.get("target", Vector3.ZERO), dur)
	tw.tween_property(self, "dist", home.get("dist", 13.0), dur)
	tw.tween_property(self, "pitch", home.get("pitch", -52.0), dur)
	tw.tween_property(self, "yaw", home.get("yaw", 45.0), dur)
	tw.tween_property(self, "fov", home.get("fov", 30.0), dur)
	await tw.finished
	cine = false

## 屏幕坐标（0~1），给径向模糊、色差定中心
func screen_uv(p: Vector3) -> Vector2:
	var v := cam.unproject_position(p)
	var size := get_viewport().get_visible_rect().size
	return Vector2(v.x / size.x, v.y / size.y)
