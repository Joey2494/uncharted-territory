extends RefCounted
## Recessed galleries beyond the playable boundary. Each bay is batched by finish.
const Art = preload("res://addons/ziyuan_level05/art.gd")
var stone: Material
var bone: Material
var gold: Material
var basalt := Art.material(Color("23242c"))
var velvet := Art.material(Color("482733"))

func build(atmosphere: Node3D) -> void:
	stone = atmosphere.stone
	bone = atmosphere.bone
	gold = atmosphere.gold
	basalt.roughness = 0.94
	velvet.roughness = 0.99
	# Northern facades stop at the actual jambs. No crossbar over travel lanes.
	_gallery(atmosphere,Vector3(0,0,3.18),15.7,3,4.9,1)
	_gallery(atmosphere,Vector3(-16,0,-1.81),5.5,1,3.75,0)
	_gallery(atmosphere,Vector3(-25,0,-1.84),3.66,1,3.22,-1)
	_gallery(atmosphere,Vector3(-18.5,0,-15.87),12.3,3,3.7,-1)
	_gallery(atmosphere,Vector3(17.5,0,-18.87),10.3,2,3.98,-1)
	for side: float in [-1,1]:
		_gallery(atmosphere,Vector3(side*8.72,0,-101.93),8.28,2,5.24,0 if side>0 else 1)
		_gallery(atmosphere,Vector3(side*6.73,0,-40.78),4.68,1,3.35,-1)
		_gallery(atmosphere,Vector3(side*5.93,0,-24.78),5.01,1,3.42,-1)
		_gallery(atmosphere,Vector3(side*6.85,0,-60.87),3.21,1,3.86,-1)
		_gallery(atmosphere,Vector3(side*6.84,-2.1,24.42),8.7,2,4.40,-1,-side*PI/2)
	_throne(atmosphere.get_node("RuinedRoyalThrone"))
	for key in [&"GH",&"MK",&"DM",&"KN",&"NG",&"BC",&"BE",&"CI"]:
		var visual: Node3D = atmosphere.world.gates[key].get_node("Visuals")
		var seal := Node3D.new()
		visual.add_child(seal)
		seal.name = "EclipseSeal"
		seal.scale.x = 1.0/visual.scale.x
		_emblem(seal,Vector3(0,1.7,0.369),0.81 if key==&"GH" else 0.59)
		_batch(seal)

func _gallery(parent: Node3D,at: Vector3,width: float,count: int,h: float,banner: int,yaw:=0.0) -> void:
	var root := Node3D.new()
	root.name = "BuriedArcade"
	parent.add_child(root,true)
	root.position = at
	root.rotation.y = yaw
	var bay := width/count
	var rise := minf(bay*0.39,h*0.34)
	var spring := h-rise
	Art.box(root,Vector3(0,-1.48,-0.3),Vector3(width,3.16,1.15),stone)
	Art.box(root,Vector3(0,h*0.47,-0.72),Vector3(width,h*1.12,0.36),stone)
	Art.box(root,Vector3(0,h+0.32,-0.28),Vector3(width+0.14,0.27,0.87),stone)
	Art.box(root,Vector3(0,h+0.19,0.14),Vector3(width,0.086,0.18),bone)
	for i in range(count+1):
		var x := (i-count*0.5)*bay
		Art.rod(root,Vector3(x,0,0),Vector3(x,spring,0),0.35,stone,0.81)
		for y: float in [0.22,spring-0.11]:
			Art.box(root,Vector3(x,y,0),Vector3(0.83,0.23,0.8),bone)
			Art.box(root,Vector3(x,y+0.16,0),Vector3(0.73,0.09,0.74),gold)
		for dx: float in [-0.17,0.17]:
			Art.rod(root,Vector3(x+dx,0.39,0.25),Vector3(x+dx,spring-0.24,0.23),0.048,bone)
		if i==count: continue
		var mid := x+bay*0.5
		var center := Vector3(mid,spring,0)
		_arch(root,center,bay*0.5-0.22,rise)
		if i==banner:
			Art.box(root,Vector3(mid,spring*0.68,-0.35),Vector3(bay*0.47,spring*1.07,0.06),velvet)
			for s: float in [-1,1]:
				Art.box(root,Vector3(mid+s*bay*0.205,spring*0.68,-0.30),Vector3(0.044,spring*1.07,0.05),gold)
			_emblem(root,Vector3(mid,spring*0.81,-0.26),bay*0.143)
		else:
			for dx: float in [-0.24,0,0.24]:
				var slot := Vector3(mid+dx*bay,spring*0.71,-0.45)
				Art.box(root,slot,Vector3(0.135,spring*0.87,0.18),basalt)
	_batch(root)

func _arch(root: Node3D,c: Vector3,r: float,h: float) -> void:
	for i in 15:
		var a := PI*(i+0.023)/15
		var b := PI*(i+0.977)/15
		var p := c+Vector3(cos(a)*r,sin(a)*h,0)
		var q := c+Vector3(cos(b)*r,sin(b)*h,0)
		var key := i==7
		var block := Art.box(root,(p+q)*0.5,Vector3(p.distance_to(q)*1.07,0.51 if key else 0.32,0.56 if key else 0.43),gold if key else bone)
		block.rotation.z = atan2(q.y-p.y,q.x-p.x)
		var inset := Vector3(0,0,0.18)
		Art.rod(root,c+(p-c)*0.86+inset,c+(q-c)*0.86+inset,0.042,gold)

func _emblem(root: Node3D,c: Vector3,r: float) -> void:
	Art.ring(root,c,r,0.045,gold).rotation.x=PI/2
	Art.ring(root,c+Vector3(0,r*0.11,0.02),r*0.79,0.037,bone).rotation.x=PI/2
	for i in range(-2,3):
		var a := i*0.48
		var dir := Vector3(sin(a),cos(a),0)
		Art.rod(root,c+dir*r,c+dir*r*(1.46 if i==0 else 1.23),0.075,gold,0.06)

func _throne(root: Node3D) -> void:
	var detail := Node3D.new()
	root.add_child(detail)
	Art.box(detail,Vector3(0,2.62,-0.344),Vector3(1.29,2.36,0.085),velvet)
	Art.box(detail,Vector3(0,1.73,0.04),Vector3(1.43,0.14,1.24),velvet)
	_emblem(detail,Vector3(0,2.88,-0.256),0.47)
	for s: float in [-1,1]:
		for i in 3:
			var x := s*(0.86+i*0.21)
			var y := 4.68-i*0.53
			Art.rod(detail,Vector3(x,1.09,-0.66),Vector3(x,y,-0.66),0.128,bone,0.63)
			Art.rod(detail,Vector3(x,y,-0.66),Vector3(x,y+0.39,-0.66),0.11,gold,0.04)
		Art.box(detail,Vector3(s*0.84,1.1,0.65),Vector3(0.23,1.34,0.24),stone)
		Art.ellipsoid(detail,Vector3(s*0.84,1.98,0.69),Vector3(0.28,0.32,0.28),gold)
	_batch(detail)

func _batch(root: Node3D) -> void:
	var groups := {}
	for child: MeshInstance3D in root.get_children():
		var mat := child.material_override
		if not groups.has(mat):
			groups[mat]=SurfaceTool.new()
			groups[mat].begin(Mesh.PRIMITIVE_TRIANGLES)
		groups[mat].append_from(child.mesh,0,child.transform)
		child.free()
	for mat in groups:
		Art.mesh(root,groups[mat].commit(),Vector3.ZERO,mat)
