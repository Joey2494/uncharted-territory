extends RefCounted
## 固定建筑与掩体；所有会改变战斗或谜题状态的物件由相应房间模块摆放。
const STONE := Color("#586873")
const BRONZE := Color("#ad8558")
const COPPER := Color("#c5945b")
const NIGHT := Color("#24353e")
const CYAN := Color("#83cec8")

static func dress(layout) -> void:
	var a: Node3D = layout.get_node("A")
	layout.solid(a, Vector3(-3.9,0.57,1.6), Vector3(1.35,1.14,1.35), STONE)
	layout.block(a, Vector3(-3.9,1.16,1.6), Vector3(1.49,0.13,1.49), BRONZE)
	var b: Node3D = layout.get_node("B")
	var tower = layout.solid(b, Vector3(4,0.88,1), Vector3(1.85,1.76,2.25), STONE)
	layout.block(tower, Vector3(0,1.36,0), Vector3(0.48,1.32,0.48), BRONZE)
	layout.block(tower, Vector3(-0.7,2.1,0), Vector3(2.2,0.24,0.44), COPPER)
	layout.block(tower, Vector3(-1.55,1.58,0), Vector3(0.1,0.92,0.1), NIGHT)

	var c: Node3D = layout.get_node("C")
	for radius: float in [1.8, 2.1, 3.35]:
		_ring(layout,c,Vector3(0,0.017,0),radius,0.036,COPPER)
	# 东西导向牌设在岔口内侧；三片曝光片与西侧齿轮从大厅中央即可分辨。
	for east in [false,true]:
		var x := 5.75 if east else -5.75
		var ink := CYAN if east else COPPER
		var post = layout.solid(c,Vector3(x,1.12,-4.85),Vector3(4.05,0.72,0.17),NIGHT)
		var title = layout.caption(post,"东 · 校准曝光柜 →" if east else "← 西 · 清除栈道守卫",Vector3(0,0.26,0.51))
		title.modulate = ink.lightened(0.2)
		title.pixel_size = 0.011
		layout.solid(c,Vector3(x,0.45,-4.85),Vector3(0.16,0.9,0.16),BRONZE)
		if east:
			for k in 3:
				layout.block(post,Vector3((k-1)*0.36,0.50,0),Vector3(0.23,0.44,0.09),ink,true)
		else:
			_ring(layout,post,Vector3(0,0.65,0),0.35,0.085,ink).rotation.x = PI/2
	# 中庭井底的刻度环位于横桥下方，无碰撞，不形成 C 到 H 的捷径。
	var dial := Vector3(0,-2.7,-74)
	_disc(layout,layout,dial,8.5,0.38,NIGHT,false)
	for radius: float in [4.3,7.9]:
		_ring(layout,layout,dial+Vector3.UP*0.23,radius,0.10,BRONZE)
	for k in 12:
		var theta := k * TAU/12
		var at := dial + Vector3(sin(theta)*6.9,0.26,cos(theta)*6.9)
		layout.block(layout,at,Vector3(0.18,0.07,1.05),COPPER).rotation.y = theta
	for n in 2:
		var x := (n-0.5)*1.75
		var pedestal = layout.solid(c,Vector3(x,0.65,-6.05),Vector3(1.32,1.24,0.43),STONE)
		var lamp: MeshInstance3D = layout.block(pedestal,Vector3(0,0.7,0),Vector3(0.95,0.28,0.35),NIGHT)
		layout._wing_beacons.append(lamp)
		layout.caption(pedestal,"校准" if n == 0 else "供能",Vector3(0,0.23,0.56))
	layout.caption(c,"中庭对侧 · 试车场",Vector3(0,2.05,-6.05))

	var d: Node3D = layout.get_node("D")
	# 深井的暗色井口低于护栏，弯曲的实体护栏把近路与外侧绕行路分开。
	var well := Vector3(-1,0,0)
	_disc(layout,d,well + Vector3.UP*0.026,2.15,0.05,NIGHT,false)
	_ring(layout,d,well + Vector3.UP*0.10,2.17,0.10,BRONZE)
	for i in 14:
		var theta := i * TAU / 14
		var p := well + Vector3(cos(theta),0.52,sin(theta))*2.17
		p.y = 0.47
		var guard = layout.solid(d,p,Vector3(0.22,0.94,1.03),STONE)
		guard.rotation.y = -theta
	for p: Vector2 in [Vector2(-5.4,1.6),Vector2(-3.6,-4.9)]:
		layout.solid(d,Vector3(p.x,0.74,p.y),Vector3(1.25,1.48,1.02),STONE)
	_threshold(layout,d,Vector2(3.5,0),Vector2(0,1),"跨线迎战",true)

	var f: Node3D = layout.get_node("F")
	_threshold(layout,f,Vector2(-7,4.1),Vector2.RIGHT,"检修口",true)
	_threshold(layout,f,Vector2(8.1,-1),Vector2.DOWN,"观察窗",true)
	_threshold(layout,f,Vector2(-8.1,0),Vector2.DOWN,"吊笼检修",true)
	# 横向开口在中段，两侧腐尸分别有视线；外侧永久石挡与可移动吊笼分开。
	for z: float in [-4.45,4.45]:
		var wall = layout.solid(f,Vector3(0.8,0.86,z),Vector3(0.51,1.72,3.75),STONE)
		layout.block(wall,Vector3(0,0.89,0),Vector3(0.57,0.09,3.8),BRONZE)
	layout.solid(f,Vector3(-6.5,0.82,0.25),Vector3(1.35,1.64,1.3),STONE)
	layout.solid(f,Vector3(6.6,0.82,0.10),Vector3(1.35,1.64,1.3),STONE)
	for x: float in [-4,4]:
		_ring(layout,f,Vector3(x,0.019,2),1.32,0.045,CYAN)
	var h: Node3D = layout.get_node("H")
	_threshold(layout,h,Vector2(0,3),Vector2.RIGHT,"试车线",false)
	for x: float in [-6,6]:
		_threshold(layout,h,Vector2(x,0),Vector2.DOWN,"试车线",false)
	for p: Vector2 in [Vector2(-6.6,1.6),Vector2(6.6,-0.8)]:
		_disc(layout,h,Vector3(p.x,0.64,p.y),0.77,1.28,STONE,true)

	var dome: Node3D = layout.get_node("I")
	_threshold(layout,dome,Vector2(0,5.5),Vector2(1,0),"前方封场 · 可先返回",false)
	# 相机以射线命中的实体为单位淡化其子网格。日轮与双环随仪器座一起淡出；
	# 仪器座仍保留完整碰撞，能阻挡投射物和角色。
	var island := _disc(layout,dome,Vector3(0,0.87,0),2.30,1.74,STONE,true)
	island.name = "InstrumentIsland"
	_disc(layout,island,Vector3(0,0.91,0),2.34,0.12,BRONZE,false)
	_ring(layout,island,Vector3(0,1.45,0),1.43,0.095,COPPER).rotation.x = 1.02
	_ring(layout,island,Vector3(0,1.45,0),1.42,0.075,CYAN).rotation.z = 1.20
	_disc(layout,island,Vector3(0,1.18,0),0.39,0.56,COPPER,false)
	for p: Vector2 in [Vector2(-7.4,1.55),Vector2(7.4,-2)]:
		layout.solid(dome,Vector3(p.x,0.82,p.y),Vector3(1.4,1.64,1.35),STONE)
	var j: Node3D = layout.get_node("J")
	_disc(layout,j,Vector3(0,0.035,-1),2.65,0.06,BRONZE,false)
	_disc(layout,j,Vector3(0,0.07,-1),2.4,0.025,STONE,false)
	_ring(layout,j,Vector3(0,0.10,-1),1.85,0.055,COPPER)

static func _threshold(layout,parent: Node3D,at: Vector2,axis: Vector2,title: String,side: bool) -> void:
	var ink: Color = layout.SIDE if side else layout.MAIN
	for index in range(-5,6):
		var p := at + axis*index*0.55
		layout.block(parent,Vector3(p.x,0.025,p.y),Vector3(0.34,0.03,0.14),ink).rotation.y = -axis.angle()
	var text_at := at + (Vector2(1.2,1.75) if side else Vector2(0,0.68))
	layout.ground_label(parent,title,text_at,ink).pixel_size = 0.013

static func _disc(layout, parent: Node3D, pos: Vector3, radius: float, height: float, ink: Color, collidable: bool) -> Node3D:
	var base: Node3D = StaticBody3D.new() if collidable else Node3D.new()
	parent.add_child(base)
	base.position = pos
	if base is StaticBody3D:
		base.collision_mask = 0
		base.add_to_group("camera_occluders")
		var shape := CylinderShape3D.new()
		shape.radius = radius
		shape.height = height
		var collision := CollisionShape3D.new()
		collision.shape = shape
		base.add_child(collision)
	var disc := CylinderMesh.new()
	disc.top_radius = radius
	disc.bottom_radius = radius
	disc.height = height
	disc.radial_segments = 24
	disc.rings = 0
	var view := MeshInstance3D.new()
	view.mesh = disc
	view.material_override = layout.material(ink)
	base.add_child(view)
	return base

static func _ring(layout,parent: Node3D,pos: Vector3,radius: float,thickness: float,ink: Color) -> MeshInstance3D:
	var mesh := TorusMesh.new()
	mesh.inner_radius = radius - thickness
	mesh.outer_radius = radius + thickness
	mesh.rings = 36
	mesh.ring_segments = 8
	var view := MeshInstance3D.new()
	view.mesh = mesh
	view.material_override = layout.material(ink)
	view.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	parent.add_child(view)
	view.position = pos
	return view
