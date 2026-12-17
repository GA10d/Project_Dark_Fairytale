extends RefCounted
# Visuals only. No change to s.props or movement.
const LAYOUTS := {
	8:{
		0:"prop_bed",1:"atlas",6:"castle",7:"prop_wardrobe",
		10:"prop_rocking_horse",17:"prop_toybox",
		34:"prop_desk",44:"prop_blocks",60:"prop_toybox",67:"prop_desk",
		70:"castle",71:"prop_blocks",76:"prop_rocking_horse",77:"atlas"},
	9:{
		0:"laundry",8:"towels",26:"duck",34:"bottles",50:"stool",58:"laundry",
		66:"towels",80:"bottles",81:"duck",87:"stool",88:"bottles"},
	10:{
		0:"prop_wardrobe",1:"atlas",8:"prop_bed",9:"prop_toybox",
		10:"telescope",19:"prop_rocking_horse",34:"orrery",44:"chess",
		70:"prop_desk",79:"orrery",80:"atlas",89:"telescope",
		90:"castle",91:"prop_toybox",92:"chess",97:"atlas",98:"castle",99:"prop_blocks"}
}

## 固定摆设（LAYOUTS）只在宽度和场景都对得上时用：8 宽 = 儿童房，9 宽 = 浴室，10 宽 = 阁楼
const LAYOUT_ROOM := {8: "nursery", 9: "bathroom", 10: "attic"}

static func place(w:int,c:Vector2i,model:String,pos:Vector3,room_type:="") -> Node3D:
	if room_type == "" or LAYOUT_ROOM.get(w, "") == room_type:
		model = LAYOUTS.get(w,{}).get(c.y*10+c.x,model)
	var n:Node3D
	if model.begins_with("prop_") or not ResourceLoader.exists("res://night/"+model+".glb"):
		n=Models.make(model)
	else:
		n=(load("res://night/"+model+".glb") as PackedScene).instantiate()
	n.position=pos
	if model=="prop_bed" and c==Vector2i.ZERO:
		n.scale = Vector3(1.8,1.43,1.89)
		n.position += Vector3(-.285,0,-.397)
	if model=="prop_wardrobe":
		n.scale = Vector3(1.41,1.39,1.37)
		n.position += Vector3(.23 if c.x>0 else -.27,0,-.32)
	if model=="prop_blocks" and c.y>0: n.scale=Vector3(.89,.75,.89)
	if model=="castle" or model=="atlas": n.scale*=1.18
	var angle := 0.0 if c.y==0 else (PI*.5 if c.x<w*.5 else -PI*.5)
	if model=="duck" or model=="stool": angle = -1.15 if c.x<w*.5 else -2.2
	if model=="towels": angle = .41
	if model=="prop_toybox" and c.y<2: angle=-.16
	n.rotation.y=angle+.134*sin(c.x*7+c.y*3)
	return n

