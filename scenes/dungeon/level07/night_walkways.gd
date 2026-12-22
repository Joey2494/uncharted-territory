extends RefCounted
## 夜心的三条灯路在终战前由裂隙分隔。外围房间、地图和边沿使用同一套局部坐标。
const Art = preload("res://addons/ziyuan_level05/art.gd")
const Dress = preload("res://scenes/dungeon/level07/sanctum_art.gd")
const RAD := {"F": -150.0, "E": -30.0, "G": 50.0}
const LINKS := {"AF":["F",-5.6], "FB":["F",5.6], "BE":["E",-5.6], "EC":["E",5.6], "CG":["G",0.0]}
const SIZE := {
	"F":Rect2(19,-10,11,20),
	"E":Rect2(19,-9,7,18),
	"G":Rect2(19,-8,10,16),
}
const CHAN := 3.45
const CORE := 3.3
const BRIDGE := 22.5
const SHORE := 4.0
var w: Node3D
var guards := {}
var barriers: Array[StaticBody3D] = []
var heart_gates: Array[StaticBody3D] = []
var entries := {}
var lamps: Array[Node3D] = []
var bridge_ice: Array[Node3D] = []
var seams: Array[Node3D] = []
var stripes: Array[Node3D] = []
var arrows: Array[Node3D] = []
var summit := false
var shortcuts := false
var muted := false
var stone := Dress.surface("506977",0.,1.)
var pale := Dress.surface("879390")
var obsidian := Dress.surface("2a364b")
var gold := Dress.surface("b59261",1.)
var moon := Dress.emission("85e3ef",.9)
var amber := Dress.emission("ffcf80",.8)
var wound := Dress.emission("ed739f",.7)

static func point(id: String, x: float, y: float) -> Vector2:
	return Vector2(x,y).rotated(deg_to_rad(RAD[id]))

static func local(id: String, p: Vector2) -> Vector2:
	return p.rotated(-deg_to_rad(RAD[id]))

static func link(id: String, x:=16.1) -> Vector2:
	return point(LINKS[id][0], x if id != "CG" else x+1., LINKS[id][1])

static func is_throat(p: Vector2) -> bool:
	for id: String in LINKS:
		var loc := local(LINKS[id][0],p)
		if loc.x > 12 and absf(loc.y-LINKS[id][1])<3.6: return true
	return false

static func zone(p: Vector2) -> String:
	if p.length() < CORE: return "D"
	if p.length() >= 16.1:
		for key: String in RAD:
			var loc := local(key,p)
			if loc.x > 14 and absf(loc.y)<11:
				return key
	if p.y < -absf(p.x)*tan(PI/6): return "B"
	return "A" if p.x < 0 else "C"

static func _rect(id: String, r: Rect2) -> PackedVector2Array:
	return PackedVector2Array([point(id,r.position.x,r.position.y),point(id,r.end.x,r.position.y),
		point(id,r.end.x,r.end.y),point(id,r.position.x,r.end.y)])

func map_layout(map: Dictionary) -> void:
	var a0 := {"A":90.0,"B":210.0,"C":-30.0,"D":0.0}
	for room: Dictionary in map.rooms:
		var id: String = room.id
		var pts := PackedVector2Array()
		if id in RAD:
			var r: Rect2=SIZE[id]
			if id == "E":
				for v in [Vector2(19,-9),Vector2(26,-9),Vector2(26,-4),Vector2(24.65,-4),
					Vector2(24.65,4),Vector2(26,4),Vector2(26,9),Vector2(19,9),Vector2(19,4),
					Vector2(20.35,4),Vector2(20.35,-4),Vector2(19,-4)]:
					pts.append(point(id,v.x,v.y))
			else:
				pts=_rect(id,r)
			room.bounds=Rect2(point(id,r.get_center().x,0)-Vector2(3,3),Vector2(6,6))
		else:
			for i in (36 if id=="D" else 13):
				pts.append(Vector2.RIGHT.rotated(deg_to_rad(a0[id]+i*10))*(CORE if id=="D" else 16.0))
			if id!="D":
				for i in range(12,-1,-1):
					pts.append(Vector2.RIGHT.rotated(deg_to_rad(a0[id]+i*10))*CORE)
			var at := Vector2.ZERO if id=="D" else Vector2(w.LAMPS["ABC".find(id)])
			room.bounds = Rect2(at-Vector2(3,3),Vector2(6,6))
		room.polygon=pts
		room.done=w.resolved(id)
		for p: Vector2 in pts: map.bounds=map.bounds.expand(p)
	map.bounds=map.bounds.grow(1.2)
	for edge: String in LINKS:
		var x0 := 15.75 if edge=="CG" else 14.95
		var strip := Rect2(x0,LINKS[edge][1]-1.7,19-x0,3.4)
		map.paths.append({"optional":false,"open":opened(edge),"polygon":_rect(LINKS[edge][0],strip)})
		map.locks.append({"point":link(edge),"open":opened(edge),"name":"灯路","reason":entries[edge]})
	if not opened("mid"):
		map.locks.append({"point":point("E",BRIDGE,-4),"open":false,"name":"骨川断桥","reason":"两人同行，只留一道影子"})
	if not summit:
		map.locks.append({"point":Vector2(3,1.5),"open":false,"name":"夜心","reason":"安置四团月牙并配平三灯"})
	if shortcuts:
		for lamp: Vector2 in w.LAMPS:
			var side:=lamp.normalized().orthogonal()*.48
			var start:=lamp.normalized()*1.3
			var end:=lamp-start
			map.paths.append({"open":true,"optional":false,"overlay":true,
				"polygon":PackedVector2Array([start+side,end+side,end-side,start-side])})

func build(world: Node3D) -> void:
	w=world
	# 墙、桥和冷光路标直接挂在地牢根下，不参与旧岛的静态材质替换。
	for id: String in RAD:
		var r: Rect2=SIZE[id]
		var h := r.end.y
		if id!="E":
			_floor(id,r)
			_rail(id,r.end.x,-h,r.end.x,h)
		else:
			for s in [-1,1]:
				_floor(id,Rect2(19,-h if s<0 else 4.,7.,h-4))
				_rail(id,26,4*s,26,h*s)
				_rail(id,19,4*s,20.35,4*s)
				_rail(id,26,4*s,24.65,4*s)
		for s in [-1,1]:
			_rail(id,19,s*h,r.end.x,s*h)
			if id=="G":
				_rail(id,19,s*CHAN/2.,19,s*h)
			else:
				_rail(id,19,s*7.325,19,s*h)
		if id=="F": _rail(id,19,-3.875,19,3.875)
	for edge: String in LINKS:
		var id: String=LINKS[edge][0]
		var side: float=LINKS[edge][1]
		var x := 15.2 if id=="G" else 14.0
		_floor(id,Rect2(x,side-CHAN/2.,19.-x,CHAN),true)
		for s in [-1,1]:
			var y: float = side+s*CHAN/2.
			_rail(id,x+.15,y,19,y)
		guards[edge]=_bar(edge,link(edge),point(id,0,CHAN),true)
		entries[edge]={"AF":"拆开五个卡榫","FB":"夺回影子","BE":"在第二灯投出「约」","EC":"与守灯者叠影过桥","CG":"在静夜中休养碎火"}[edge]
		var way := point(id,1,0)
		for j in 3:
			var base := link(edge,(13.15 if edge=="CG" else 11.2)+j*1.05)
			var arrow: Node3D=Art.rod(w, w.pos(base,.085),w.pos(base+way*(.65 if edge in ["AF","BE","CG"] else -.65),.085),.15,amber,0.)
			arrows.append(arrow)
	# 裂隙辐条。半径内圈留三道闸口；确认配平后先只开一处，踏入夜心才撤下全部屏障。
	for a: float in [-150.,-30.,90.]:
		var v := Vector2.RIGHT.rotated(deg_to_rad(a))
		barriers.append(_bar("Crack",v*9.82,v*13.25,false))
	for i in 18:
		var dir := Vector2.RIGHT.rotated(deg_to_rad(i*20.))
		var unit := _bar("Heart",dir*CORE,dir.orthogonal()*1.22,false)
		if i in [0,1,2,3]: heart_gates.append(unit)
		barriers.append(unit)
	_build_bridge()
	_fixtures()
	for i in 3:
		var end: Vector2=w.LAMPS[i]
		var strip: Node3D=w.strip(Vector2.ZERO,end,.055,Color("78dcca"),.079)
		strip.hide()
		stripes.append(strip)

func _floor(id: String,r: Rect2,neck:=false) -> void:
	var p := point(id,r.get_center().x,r.get_center().y)
	var deck: Node3D=w.shape_at(p,w.pos(r.size,.44),-.22)
	deck.rotation.y=-deg_to_rad(RAD[id])
	var mesh: Node3D=Art.box(w,w.pos(p,-.51 if neck else -.48),w.pos(r.size,.948),stone)
	mesh.rotation.y=deck.rotation.y
	var count:=ceili(r.size.y)
	for i in count:
		var y := r.position.y+r.size.y*(i+.5)/count
		var start:=point(id,r.position.x,y)
		Art.rod(w,w.pos(start,.008),w.pos(point(id,r.end.x,y),.008),.014,gold)
	for side in [-1,1]:
		var y: float = r.get_center().y+side*(r.size.y*.5-.31)
		Art.rod(w,w.pos(point(id,r.position.x,y),.02),w.pos(point(id,r.end.x,y),.02),.037,moon if neck else gold)

func _wall(mid: Vector2,span: Vector2,h: float) -> StaticBody3D:
	var unit: StaticBody3D=w.shape_at(mid,Vector3(span.length()+.09,h,.20),h/2.)
	unit.rotation.y=-span.angle()
	return unit

func _rail(id: String,x: float,z: float,a: float,b: float) -> void:
	var start := point(id,x,z)
	var end := point(id,a,b)
	var wall := _wall((start+end)/2.,end-start,1.24)
	var span := start.distance_to(end)
	Art.box(wall,Vector3(0,-.52,0),Vector3(span+.08,.26,.27),obsidian)
	Art.box(wall,Vector3(0,-.25,0),Vector3(span+.08,.054,.082),gold)
	for j in range(ceili(span/2.4)+1):
		var pos:=start.lerp(end,float(j)/ceili(span/2.4))
		Art.rod(w,w.pos(pos,-1.0),w.pos(pos,.50),.129,pale,.55)
		Art.ring(w,w.pos(pos,.45),.112,.02,moon)

func _bar(id: String,p: Vector2,span: Vector2,high: bool) -> StaticBody3D:
	var wall:=_wall(p,span,2.4)
	wall.name=id
	var length:=span.length()
	var trace_mat:=wound if high else moon
	Art.box(wall,Vector3(0,-1.12,0),Vector3(length,.055,.12),trace_mat)
	for i in ceili(length*1.9):
		var t := (i+.5)/ceili(length*1.9)
		var foot := Vector3((t-.5)*length,-1.26,.016)
		var height := (.95 if high else .35)+.4*pow(sin(t*32.),2)
		Art.rod(wall,foot,foot+Vector3(.09,height,0),.16,obsidian,.1)
		Art.rod(wall,foot+Vector3(0,0,.12),foot+Vector3(.09,height,0),.021,trace_mat)
	return wall

func opened(edge: String) -> bool:
	return not guards[edge].visible

func toggle(edge: String,open: bool) -> void:
	if opened(edge)==open: return
	_switch(guards[edge],open)

func _switch(wall: StaticBody3D,open: bool) -> void:
	wall.visible=not open
	wall.get_child(0).set_deferred("disabled",open)

func unlock_heart() -> void:
	for gate in heart_gates: _switch(gate,true)
	summit=true

func link_lamps() -> void:
	shortcuts=true
	for wall in barriers: _switch(wall,true)
	for strip in stripes: strip.show()

func _build_bridge() -> void:
	# 两侧的桥墩撑住碎冰，投影对准后才显露四块相隔的桥心。
	for side in [-1,1]:
		var x: float = BRIDGE+2.15*side
		_rail("E",x,-4,x,4)
		for y in [-3.9,-2.,0.,2.,3.9]:
			var foot := point("E",x,y)
			var tip := point("E",x+side*.47,y)
			Art.rod(w,w.pos(foot,-1.8),w.pos(tip,.74),.28,pale,.22)
			Art.ring(w,w.pos(tip,.72),.114,.03,amber)
	for i in 8:
		var p:=point("E",BRIDGE,-3.5+i)
		var tile: Node3D=Art.box(w,w.pos(p,-.175),Vector3(4.22,.337,.955),pale)
		tile.rotation.y=-deg_to_rad(RAD.E)
		if i in [1,3,4,6]:
			bridge_ice.append(tile)
			tile.hide()
		for side in [-1,1]:
			var seam := Art.rod(w,w.pos(point("E",BRIDGE+2*side,i-3.9),.06),w.pos(point("E",BRIDGE+.62*side,i-3.3),.06),.025,wound)
			seams.append(seam)
			seam.hide()
	var plane: StaticBody3D=w.shape_at(point("E",BRIDGE,0),Vector3(4.28,.48,8),-.24)
	plane.rotation.y=-deg_to_rad(RAD.E)
	guards.mid=_bar("Bridge",point("E",BRIDGE,-4),point("E",4.28,0),true)

func show_seams(active: bool) -> void:
	for line in seams: line.visible=active

func reveal_bridge() -> void:
	for i in bridge_ice.size():
		var ice := bridge_ice[i]
		ice.position.y=-1.35
		ice.show()
		var t:=ice.create_tween()
		t.tween_property(ice,"position:y",-.175,.51).set_delay(i*.14).set_trans(Tween.TRANS_SINE)

func _fixtures() -> void:
	# 回音洞沿墙挖出立碑，两侧留出大范围闪避与绕行空间。
	for i in 8:
		var p := point("F",29.51,-8.8+i*2.49)
		var h := 1.62+.38*sin(i*2.2)
		Art.rod(w,w.pos(p,-1.),w.pos(p,h),.52,obsidian,.61)
		for y in [.24,h]:
			Art.ring(w,w.pos(p,y),.38,.059,gold)
		Art.ellipsoid(w,w.pos(p,h+.04),Vector3(.21,.39,.21),moon)
	var center := point("F",24.,0.)
	for r in [2.9,3.1,4.4]:
		Art.ring(w,w.pos(center,.032),r,.03,gold)
	# 相向的两段月轮围成眼睛，呼应影主偷影与回放的动作。
	for side in [-1,1]:
		var before:=center+Vector2.LEFT*2.55
		for i in 16:
			var a: float=PI*(i+1)/16.
			var after:=center+Vector2(-2.55*cos(a),1.42*side*sin(a))
			Art.rod(w,w.pos(before,.05),w.pos(after,.05),.042,moon)
			before=after
	Art.ring(w,w.pos(center,.065),.88,.095,obsidian)
	Art.ellipsoid(w,w.pos(center,.077),Vector3(.33,.052,1.1),amber)
	for k in 3:
		var p:=point("F",24.,0.)+Vector2.RIGHT.rotated(k*TAU/3.)*3.45
		var ob: StaticBody3D=w.shape_at(p,Vector3(1.05,1.25,1.1),.63)
		Art.rod(ob,Vector3.DOWN*.69,Vector3.UP*.74,.71,pale,.67)
		Art.ring(ob,Vector3.UP*.68,.5,.055,moon)
		Art.rod(ob,Vector3.UP*.74,Vector3.UP*1.28,.19,obsidian,.02)
	# 低矮龛墙与灯台，避免遮住玩家。
	for y in [-7.38,7.38]:
		for i in 5:
			var p := point("G",20.8+i*1.8,y)
			Art.rod(w,w.pos(p,-1.),w.pos(p,.63),.35,pale,.71)
			Art.ring(w,w.pos(p,.62),.25,.029,gold)
			Art.ellipsoid(w,w.pos(p,.83),Vector3(.16,.37,.16),amber)
	for r in [1.3,1.45,3.7]:
		Art.ring(w,w.pos(point("G",24,0),.017),r,.021,gold)
	for id: String in ["AF","BE","CG"]:
		var marker:=link(id,15.3 if id=="CG" else 13.0)
		var caption: Label3D=w.sign_at({"AF":"回音洞","BE":"骨川断桥","CG":"庇护所"}[id],marker,1.66,Color("d8ceb2"))
		caption.font_size=32

func set_shortcuts_hidden(value: bool) -> void:
	if value==muted: return
	muted=value
	for strip in stripes: strip.visible=not value
	for arrow in arrows: arrow.visible=not value
