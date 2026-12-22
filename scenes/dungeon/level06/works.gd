extends RefCounted
## 投料轨、检修桥和炉膛。承重件与镂空栏共用简化碰撞，导光另行判断。
const Art = preload("res://addons/ziyuan_level05/art.gd")
const STEEL := Color("#373448")
const SOOT := Color("#282939")
const COPPER := Color("#a36440")
var w: Node3D

func build(world: Node3D) -> void:
	w = world
	for key: String in w.zones:
		var r: Rect2 = w.zones[key]
		w.slab(r.get_center(),r.size,0.48,STEEL,-0.48)
		for x in range(int(r.position.x)+1,int(r.end.x),2):
			w.strip(Vector2(x,r.position.y),Vector2(x,r.end.y),0.035,SOOT,0.003,false)
		for z in range(int(r.position.y)+1,int(r.end.y),2):
			w.strip(Vector2(r.position.x,z),Vector2(r.end.x,z),0.04,SOOT,0.005,false)
	wall(-22,0,0.6,14)
	# 支厅与主路共用同一条门槛，避免细缝和双层碰撞。
	for slot in ["H","G","F","I","J"]:
		var r:Rect2 = w.zones[slot]
		var north:bool = slot in ["G","H","I"]
		var edge := r.end.y if north else r.position.y
		var x := r.get_center().x
		var gap := 4.4
		var flank := (r.size.x-gap)/2
		wall(x,r.position.y if north else r.end.y,r.size.x,.55)
		for side in [-1,1]:
			wall(x+side*r.size.x/2,r.get_center().y,.55,r.size.y)
			wall(x+side*(flank+gap)/2,edge,flank,.55)
			w.strip(Vector2(x+side*1.9,edge-1.2),Vector2(x+side*1.9,edge+1.2),.09,w.GOLD)
		w.sign_at(w.names[slot],Vector2(x,edge+(-.9 if north else .9)),1.62)
		w.light(w.hall,Vector3(x,3.65,r.get_center().y),Color("edc18a"),9,2)
	for side in [-1,1]:
		wall(-17+side*4,11,0.5,8.5)
		wall(-17+side*3.5,7,3,0.55)
		wall(-12,side*5.85,0.48,2.6)
		for dx in [-10,10]: wall(dx,side*4.8,4.0,.6)
		wall(12,side*7.5,0.55,6.1)

		wall(30,side*7.3,0.8,9.6)
		wall(44,side*12,28,0.6)
		wall(58,side*6,0.55,12.4)
		for z in [side*0.54,side*1.08]:
			w.strip(Vector2(-16,z),Vector2(13,z),0.105,COPPER,0.085,false)
		for dir in [-1,1]:
			var edge: float = side*1.39
			var center: float = dir*6.75
			w.shape_at(Vector2(center,edge),Vector3(10.5,1.52,0.2),0.76)
			for y in [0.16,1.16]:
				Art.box(w.hall,Vector3(center,y,edge),Vector3(10.5,0.11,0.13),w.mat(COPPER))
			for i in 16:
				var x: float = dir*(1.53+i*0.69)
				Art.box(w.hall,Vector3(x,0.63,edge),Vector3(0.08,1.22,0.1),w.mat(SOOT))
			if dir != side: hopper(center*0.889,side)
		for x in [-11,11,35,43,51]:
			var z: float = side*(5.39 if x < 12 else (11.12 if x < 30 else 12.66))
			stack(Vector2(x,z),2.1+absf(sin(x))*2.5)
			Art.rod(w.hall,Vector3(x-3,1.0,z),Vector3(x+3,1.0,z),0.34,w.mat(COPPER))
	wall(-17,15,8,0.5)
	for i in 29:
		var point := Vector2(-23.0+i*2.82,-26-1.55*cos(i*4.1))
		stack(point,3.1+1.3*sin(i))
		for j in 4:
			var hook := Vector3(point.x+sin(i*j),-0.11*j,point.y+3.5)
			Art.ring(w.hall,hook,0.16,0.025,w.mat(COPPER)).rotation.x = PI/2
	for side in [-1,1]:
		for x in range(-9,11,2):
			w.strip(Vector2(x-0.23,side*4.03),Vector2(x+0.23,side*4.43),0.18,COPPER,0.038,false)
	for x in [-12.0,12.0]:
		w.shape_at(Vector2(x,0),Vector3(0.18,1.1,2.84),0.55)
		for z in 6:
			Art.box(w.hall,Vector3(x,0.54,-1.27+z*0.51),Vector3(0.11,1.06,0.08),w.mat(COPPER))
	for i in range(-11,12):
		Art.box(w.hall,Vector3(i,0.022,0),Vector3(0.32,0.045,2.55),w.mat(SOOT))
		var chevron: Node3D = w.group_at(Vector2(i,0),0.115)
		for d in [-1,1]:
			Art.box(chevron,Vector3(0,0,d*0.165),Vector3(0.49,0.035,0.072),w.mat(w.FIRE,true)).rotation.y = d*0.73
		w.arrows.append(chevron)
	for i in range(-5,6):
		Art.box(w.hall,Vector3(i*0.27,0.102,0),Vector3(0.21,0.05,3.35),w.mat(STEEL.lightened(0.17)))
	for x in [-1.45,1.45]:
		w.strip(Vector2(x,-1.7),Vector2(x,1.7),0.12,w.GOLD,0.14)
	w.sign_at("检 修 桥",Vector2(0,-4.3),1.54)
	w.sign_at("投料台  →",Vector2(14,-5.2),1.6)
	w.sign_at("下 行 井",Vector2(-17,13),1.4)
	for r in [1.4,2.2,2.42]:
		Art.ring(w.hall,Vector3(-17,0.06,11),r,0.075,w.mat(COPPER))
	Art.rod(w.hall,Vector3(-17,0,11),Vector3(-17,0.041,11),2.15,w.mat(SOOT))
	for i in 8:
		var tag := Art.box(w.hall,Vector3(-20.45+i*0.8,0.08,-4+0.53*sin(i)),Vector3(0.4,0.04,0.66),w.mat(w.GOLD))
		tag.rotation.y = i*0.7
		Art.ring(w.hall,tag.position+Vector3.UP*0.03,0.095,0.027,w.mat(SOOT))
	cart(Vector2(24.8,4))
	w.press = w.slab(Vector2(30,0),Vector2(1.25,5.25),2.85,SOOT)
	for i in 8:
		Art.box(w.press,Vector3(-0.65,0.0,-2.2+0.63*i),Vector3(0.07,2.4,0.27),w.mat(COPPER))
	for side in [-1,1]:
		var z: float = side*3.05
		Art.rod(w.hall,Vector3(30,0,z),Vector3(30,3.35,z),0.47,w.mat(COPPER))
		for i in 4:
			Art.ring(w.hall,Vector3(30,0.4+i*0.79,z),0.5,0.09,w.mat(SOOT))
		Art.rod(w.hall,Vector3(47,0.5,side*1.65),Vector3(58,1.4,side*7),0.6,w.mat(COPPER))
	for r in [2.1,2.4,5.3,5.52]:
		Art.ring(w.hall,Vector3(47,0.05,0),r,0.048,w.mat(COPPER))
	for i in 18:
		var v := Vector3.RIGHT.rotated(Vector3.UP,i*TAU/18)
		Art.rod(w.hall,Vector3(47,0.035,0)+v*2.35,Vector3(47,0.035,0)+v*5.3,0.04,w.mat(SOOT))

func wall(x: float,z: float,sx: float,sz: float) -> void:
	var b: StaticBody3D = w.slab(Vector2(x,z),Vector2(sx,sz),1.15,SOOT)
	Art.box(b,Vector3.UP*0.58,Vector3(sx,0.1,sz),w.mat(COPPER))
	Art.box(b,Vector3.UP*0.48,Vector3(sx+0.05,0.035,sz+0.05),w.mat(w.FIRE,true))

func hopper(x: float,side: int) -> void:
	var body: StaticBody3D = w.slab(Vector2(x,side*1.42),Vector2(4,0.85),1.58,Color("#824533"))
	for i in 5:
		Art.box(body,Vector3(-1.91+i*0.955,0,0),Vector3(0.09,1.69,0.94),w.mat(SOOT))
	Art.box(body,Vector3.UP*0.79,Vector3(4.14,0.16,1.05),w.mat(COPPER))
	for i in 9:
		Art.ellipsoid(body,Vector3(-1.72+i*0.43,0.85,0),Vector3(0.59,0.44+0.23*sin(i),0.7),w.mat(SOOT))

func stack(p: Vector2,h: float) -> void:
	var n: Node3D = w.group_at(p)
	Art.rod(n,Vector3.DOWN*2,Vector3.UP*h,0.74,w.mat(SOOT),0.57)
	for y in [0.4,h-0.42,h]: Art.ring(n,Vector3.UP*y,0.58 if y < 1 else 0.45,0.064,w.mat(COPPER))
	Art.rod(n,Vector3.UP*h,Vector3.UP*(h+0.035),0.36,w.mat(w.FIRE,true))

func cart(p: Vector2) -> void:
	var n: StaticBody3D = w.shape_at(p,Vector3(3.35,1.47,1.6),0.74)
	for side in [-1,1]:
		w.strip(p+Vector2(0,side*0.57-5),p+Vector2(0,side*0.57+4),0.07,COPPER,0.039,false).position.x += side*1.08
		for z in [-0.68,0.68]:
			Art.rod(n,Vector3(side*1.02,-0.4,z-0.15),Vector3(side*1.02,-0.4,z+0.15),0.34,w.mat(SOOT))
		Art.box(n,Vector3(0,0.23,side*0.78),Vector3(3.38,0.99,0.12),w.mat(COPPER))
		Art.box(n,Vector3(side*1.64,0.23,0),Vector3(0.16,0.99,1.56),w.mat(COPPER))
	for i in 10:
		Art.ellipsoid(n,Vector3(i%5*0.63-1.25,0.63,i/5*0.56-0.28),Vector3(0.91,0.9+sin(i)*0.22,0.9),w.mat(SOOT))
