extends Node3D
## 走廊门画：在每栋房子自己的场景里对着它的门拍一张，存成 assets/doors/<房子>.png（选门卡片上用）。
## 美术改了房间以后重拍：xvfb-run -a -s "-screen 0 1600x900x24" godot --path Game/godot --rendering-driver opengl3 res://tests/door_art.tscn [-- 房子...]

var env: Environment          # stage.gd 从祖父节点上拿环境
var holder := Node3D.new()
var cam := Camera3D.new()

## 门在哪（场景坐标，8 宽棋盘）、镜头从哪边看
const DOORS := {
	"nursery": [Vector3(2.4, 1.3, -5.22), Vector3(-1.4, 0.5, 4.6)],
	"bathroom": [Vector3(2.4, 1.3, -5.22), Vector3(-1.4, 0.5, 4.6)],
	"kitchen": [Vector3(-2.75, 1.3, -5.22), Vector3(1.4, 0.5, 4.6)],
	"attic": [Vector3(2.4, 1.2, -5.22), Vector3(1.2, 0.5, 4.6)],
	"basement": [Vector3(1.4, 2.2, -5.22), Vector3(-1.6, -0.3, 4.8)],
	"master": [Vector3(2.4, 1.3, -5.22), Vector3(1.4, 0.5, 4.6)],
	"backyard": [Vector3(1.8, 1.4, -5.22), Vector3(1.0, 0.9, 5.6)],
	"garden": [Vector3(1.8, 1.2, -5.22), Vector3(2.2, 0.3, 4.2)],
	"roof": [Vector3(-0.2, 0.8, -5.7), Vector3(0.8, 1.25, 4.3)],      # 门 = 屋顶上撑开的天窗（回家的路），右边是阁楼的老虎窗
	"street": [Vector3(0.5, 2.3, 7.87), Vector3(-1.5, -0.8, -8.87)],   # 门 = 孩子家敞开的院门（从路上看），门边一盏路灯，后面是亮着的窗
	"living": [Vector3(1.05, 1.3, -5.22), Vector3(0.5, 0.35, 4.9)],    # 门在北墙右边，左边是没关的电视（雪花光）
}

func _ready() -> void:
	var rooms := OS.get_cmdline_user_args()
	if rooms.is_empty(): rooms = PackedStringArray(DOORS.keys())
	get_viewport().size = Vector2i(576, 400)
	get_window().size = Vector2i(576, 400)
	var we := WorldEnvironment.new()
	env = Environment.new()
	env.background_mode = Environment.BG_COLOR
	env.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	env.tonemap_mode = Environment.TONE_MAPPER_ACES
	env.glow_enabled = true
	we.environment = env
	add_child(we)
	var key := DirectionalLight3D.new()
	key.shadow_enabled = true
	add_child(key)
	add_child(holder)
	add_child(cam)
	cam.fov = 38
	cam.current = true
	var out := ProjectSettings.globalize_path("res://assets/doors")
	DirAccess.make_dir_recursive_absolute(out)
	for room in rooms:
		for c in holder.get_children(): c.free()
		var stage := preload("res://night/stage.gd").new()
		stage.readable = false
		holder.add_child(stage)
		var d: Array = DOORS[room]
		cam.position = d[0] + d[1]
		cam.look_at(d[0] + Vector3(0, -0.15, 0))
		stage.build(8, room)
		await get_tree().create_timer(0.6).timeout
		var img := get_viewport().get_texture().get_image()
		img.save_png(out.path_join(room + ".png"))
		print("DOOR ", room)
	get_tree().quit()
