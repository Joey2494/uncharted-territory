extends Node3D
## 授权纹连到三件实物。手册讲点炉，机件当前状态决定玩家能做的逆操作。
const Art = preload("res://addons/ziyuan_level05/art.gd")
const PARTS := ["shutter","carriage","slot"]
const POINTS := [Vector2(27,-7.1),Vector2(27,-3.52),Vector2(27.88,4.23)]
var w: Node
var bars := Node3D.new()
var coal := Node3D.new()
var core := Node3D.new()
var rune := Node3D.new()
var anim: Tween

func build(world:Node) -> void:
	w=world
	for i in PARTS.size():
		w.station(PARTS[i],POINTS[i],["关闭夜层","撤出星煤","插入泄压阀芯"][i],1.61)
		w.sign_at(["夜 层 闸","星 煤 车","引 火 槽"][i],POINTS[i]+Vector2(.75,0),2.52)
		var p:Vector3=w.pos(POINTS[i])+Vector3.RIGHT*.78
		Art.rod(self,p,p+Vector3.UP*.54,.63,w.mat(w.INK),.83)
		Art.ring(self,p+Vector3.UP*.55,.59,.06,w.mat(w.BRASS))
		var part: Node3D=[bars,coal,core][i]
		add_child(part)
		part.position=p
	# 北侧竖井升栅，煤车沿实轨向西缩回。南槽内保留取芯时的空腔。
	var a:=bars.position
	bars.rotation.y=PI*.5
	for d in [-1,1]:
		Art.box(self,a+Vector3(.63*d,.96,.06),Vector3(.18,1.48,.14),w.mat(w.BRASS))
		Art.box(self,coal.position+Vector3(-.52,.65,d*.31),Vector3(2.42,.075,.075),w.mat(w.BRASS))
	for n in 5:
		Art.rod(bars,Vector3(0,0,(n-2)*.23),Vector3(0,1.19,(n-2)*.23),.079,w.mat(w.BRASS))
		var cinder := Vector3((n%2)*.48-.24,.93+.11*(n%3),(n%3-1)*.27)
		Art.ellipsoid(coal,cinder,Vector3(.51,.54,.56),w.mat(w.INK))
		Art.rod(coal,cinder+Vector3(-.12,.2,.025),cinder+Vector3(.1,.27,.07),.039,w.mat(w.FIRE,true))
	Art.box(bars,Vector3.UP*1.22,Vector3(.27,.14,1.43),w.mat(w.GOLD))
	Art.box(coal,Vector3.UP*.78,Vector3(1.04,.3,1.16),w.mat(w.EDGE))
	Art.ring(self,core.position+Vector3.UP*.67,.36,.093,w.mat(w.GOLD))
	Art.rod(core,Vector3.ZERO,Vector3.UP*.54,.22,w.mat(w.BLUE,true))
	Art.ring(core,Vector3.UP*.56,.32,.09,w.mat(w.BRASS))
	add_child(rune)
	rune.position=Vector3(27,.068,0)
	Art.ring(rune,Vector3.ZERO,1.18,.048,w.mat(w.BLUE,true))
	Art.crown(rune,Vector3.UP*1.4,.53,w.mat(w.BRASS),w.mat(w.BLUE,true))
	rune.hide()
	core.hide()
	bars.position.y=-.58

func unlock() -> void:
	rune.show()
	w.fixtures.valve.title="重读铸炉师手册"

func reset() -> void:
	if anim and anim.is_valid(): anim.kill()
	anim=create_tween().set_parallel()
	anim.tween_property(bars,"position:y",-.58,.32)
	anim.tween_property(coal,"position:x",POINTS[1].x+.78,.32)
	core.hide()

func operate(id:String) -> void:
	if anim and anim.is_valid(): anim.custom_step(1.)
	anim=create_tween()
	match id:
		"shutter": anim.tween_property(bars,"position:y",.53,.35)
		"carriage": anim.tween_property(coal,"position:x",POINTS[1].x-.48,.46)
		"slot":
			core.show()
			core.position.y=1.3
			anim.tween_property(core,"position:y",.64,.28)
