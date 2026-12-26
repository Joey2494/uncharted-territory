extends RefCounted
const Keys = preload("res://scripts/integration/game_controls.gd")
## 以投影的落点为准。人站在岸上横移，透过手提灯将影子送至桥心。
const Art = preload("res://addons/ziyuan_level05/art.gd")
const Path = preload("res://scenes/dungeon/level07/night_walkways.gd")
const X := Path.BRIDGE
enum Stage { APPROACH, PROJECT, CROSSING, MATCH, PAIR, DONE }
var w: Node3D
var stage := Stage.APPROACH
var plate: Label3D
var projection: MeshInstance3D
var spot: Node3D
var crescent: Node3D
var keeper: Node3D
var figures: Array[Node3D] = []
var shadow: Array[Node3D] = []
var drift := 0.
var walk_time := 0.
var gait := 0.
var speed := Vector2.ZERO
var carried := false
var natural_shadows := {}
var homes: Array[Transform3D] = []
var paths: Array[Array] = [[],[]]
var returning:=false

static func bank(y: float,x:=X) -> Vector2:
	return Path.point("E",x,y)

func setup(world: Node3D) -> void:
	w=world
	w.station("handlamp",bank(-6.2),"举灯照向桥面",2.95)
	plate=w.sign_at("",bank(-3.52),1.66,w.GOLD)
	plate.no_depth_test=true
	projection=Art.box(w,Vector3.ZERO,Vector3.ONE,w.route.amber)
	projection.hide()
	crescent=Art.ring(w,w.pos(bank(.2),.11),.7,.065,w.route.moon)
	crescent.hide()
	spot=Art.ring(w,Vector3.ZERO,.48,.055,w.route.amber)
	spot.hide()
	keeper=Node3D.new()
	w.add_child(keeper)
	Art.rod(keeper,Vector3.UP*.8,Vector3.UP*1.64,.031,w.route.gold)
	Art.rod(keeper,Vector3.UP*.83,Vector3.UP*1.12,.16,w.route.amber)
	Art.ring(keeper,Vector3.UP*1.22,.28,.023,w.route.gold).rotation.x=PI/2.
	w.light(keeper,Vector3.UP,Color("ffbe6c"),3.,1.)
	keeper.hide()
	for i in 2:
		var silhouette:=Node3D.new()
		w.add_child(silhouette)
		Art.ellipsoid(silhouette,Vector3(0,0,.96),Vector3(.56,.032,2.),w.route.obsidian)
		Art.ellipsoid(silhouette,Vector3(0,0,2.02),Vector3(.41,.044,.59),w.route.obsidian)
		silhouette.rotation.y=PI/6
		silhouette.hide()
		shadow.append(silhouette)

func can_use() -> bool:
	return stage in [Stage.PROJECT,Stage.MATCH] and w.step==w.Step.BRIDGE

func operate() -> void:
	if not can_use(): return
	_aim(Path.local("E",w.here()))
	if absf(drift)>.62:
		w.hint("往右挪一点。金圈要落进桥心的蓝环。" if drift>0 else "往左挪一点。金圈要落进桥心的蓝环。")
		return
	w.route.show_seams(false)
	projection.hide()
	spot.hide()
	crescent.hide()
	if stage==Stage.PROJECT:
		w.route.reveal_bridge()
		stage=Stage.CROSSING
		plate.text="桥上只留一道影子"
		w.hint("桥心显形了。留在岸边陪甲，让乙先走。")
		return
	plate.hide()
	w.route.toggle("mid",true)
	stage=Stage.PAIR
	shadow[1].hide()
	speed=Vector2(w.player.move_speed,w.player.walk_speed)
	carried=w.rings.wounded
	if carried:
		w.player.move_speed*=.77
		w.player.walk_speed*=.77
		w.hint("甲　肩上的伤不碍事……慢点，别把你也摔了。")
	else:
		w.hint("甲　看，两个人，一道影子。咱们并肩走。")
	w.fixtures.handlamp.title="叠影已合"

func _start() -> void:
	var art: Node3D=w.get_node("SanctumArt")
	if art.residents.size()<2: return
	for i in 2:
		var person: Node3D=art.residents[i].get_parent()
		figures.append(person)
		homes.append(person.transform)
		person.rotation.y=PI/6
		person.position=w.pos(bank(-6.3 if i==0 else -5.05,X+1.68 if i==0 else X))
	# 桥面承重用手提灯投影表示，避免日光再投出第二重影子。
	for actor: Node3D in [w.player.get_node("Visuals"),figures[0],figures[1],keeper]:
		for mesh: GeometryInstance3D in actor.find_children("*","GeometryInstance3D",true,false):
			natural_shadows[mesh]=mesh.cast_shadow
			mesh.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	stage=Stage.PROJECT
	w.route.toggle("BE",false)
	keeper.show()
	spot.show()
	crescent.show()
	w.field("one_shadow","骨川 · 一道影子","乙　冰下有几节空了。借你的影子补上路，我先过去。你陪着甲，在岸上横移手提灯，等金圈落进桥心的蓝环再按 " + Keys.key("interact") + "。\n\n甲　桥一次只压得住一道影子。等他站稳，咱俩也得把影子合成一道。")

func _aim(loc: Vector2) -> void:
	var x:=clampf(loc.x,X-2.25,X+2.25)
	# 横移改变投光角。两次分别瞄准乙的路基与甲的投影。
	drift=clampf((X-x)*1.6+(1.6 if stage==Stage.PROJECT else -1.6),-3.,3.)
	var paired:=stage==Stage.MATCH
	var foot:=bank(-6.13,x)
	var end:=bank(-4.45 if paired else .2,X+drift)
	keeper.position=w.pos(foot)
	spot.position=w.pos(end,.14)
	crescent.position=w.pos(bank(-4.45 if paired else .2),.11)
	w.trace(projection,keeper.position+Vector3.UP,w.pos(end,.14),.07)
	var aligned:=absf(drift)<=.62
	var action: String="与甲叠影" if paired else "照亮路基"
	plate.text="已对正　·　"+action if aligned else ("向右移动　→" if drift>0 else "←　向左移动")
	w.fixtures.handlamp.title=action if aligned else "校对灯影"
	w.route.show_seams(paired and not aligned and sin(w.elapsed*6.)>-.6)
	if paired:
		shadow[0].show()
		shadow[1].show()
		shadow[0].position=w.pos(bank(-6.3),.09)
		shadow[1].position=w.pos(bank(-6.3,X+drift),.09)
		figures[0].position=w.pos(bank(-6.23,x+.8 if x<X+1.3 else x-.8))

func _stride(i: int,amount: float) -> void:
	var person: Node3D=w.get_node("SanctumArt").residents[i]
	person.get_node("LegL").rotation.x=amount
	person.get_node("LegR").rotation.x=-amount
	person.get_node("Offering").rotation.x=-amount*.35

func advance(p: Vector2,dt: float) -> void:
	if stage==Stage.DONE:
		_follow_path(dt)
		return
	var loc:=Path.local("E",p)
	if stage==Stage.APPROACH:
		if loc.x>18.9 and loc.y<0 and absf(loc.y)<8.8: _start()
		return
	keeper.visible=loc.x>=18.0
	match stage:
		Stage.PROJECT,Stage.MATCH:
			_aim(loc)
		Stage.CROSSING:
			walk_time+=dt
			var t:=smoothstep(.56,4.75,walk_time)
			var at:=bank(lerpf(-5.05,6.05,t),X+1.18*smoothstep(.82,1.,t))
			figures[1].position=w.pos(at,.047*absf(sin(walk_time*11.)))
			_stride(1,sin(walk_time*11.)*.42)
			shadow[0].show()
			shadow[0].position=w.pos(at,.09)
			if t>=1.:
				_stride(1,0.)
				stage=Stage.MATCH
				crescent.show()
				spot.show()
				w.hint("乙已经到岸。再横移手提灯，将你和甲的影子叠起来。")
		Stage.PAIR:
			var velocity: Vector3=w.player.velocity
			gait+=velocity.length()*dt
			var dx:=.82 if loc.x<X+.7 else -.82
			var seat:=bank(loc.y-.25 if carried else loc.y,loc.x if carried else loc.x+dx)
			figures[0].position=w.pos(seat,.69 if carried else .05*absf(sin(gait*3.)))
			figures[0].rotation.x=.31 if carried else 0.
			_stride(0,.64 if carried else sin(gait*3.)*.39)
			keeper.position=w.pos(bank(loc.y,loc.x-.37))
			shadow[0].position=w.pos(p,.09)
			if loc.y>=4.75: _arrive()

func _arrive() -> void:
	w.player.move_speed=speed.x
	w.player.walk_speed=speed.y
	figures[0].position=w.pos(bank(6.26,X-1.3))
	figures[0].rotation.x=0.
	_stride(0,0.)
	keeper.hide()
	shadow[0].hide()
	for mesh: GeometryInstance3D in natural_shadows:
		if is_instance_valid(mesh): mesh.cast_shadow=natural_shadows[mesh]
	natural_shadows.clear()
	stage=Stage.DONE
	w.route.toggle("BE",true)
	w.route.toggle("EC",true)
	# 两位守灯者一起离开对岸，到第三灯旁等直道重新接通。
	for i in 2:
		var lane: float=5.6+(.53 if i==1 else -.53)
		paths[i]=[bank(lane,19.),bank(lane,13.),
			Vector2(10.75+i*1.4,2.48)]
	w.step=w.Step.MEET
	w.hint("两个人的影子落到对岸了。向西走，回到第三灯。")

func return_to_lamps() -> void:
	if figures.is_empty() or returning: return
	returning=true
	paths[0].append_array([Vector2(8.2,6.9),Vector2(.25,8.6),Vector2(-7.2,7.1),Vector2(-9.7,3.2)])
	paths[1].append_array([Vector2(10.2,1.2),Vector2(8.9,-3.7),Vector2(4.6,-5.45),Vector2(-1.6,-9.3)])

func _follow_path(dt: float) -> void:
	gait+=dt*9.
	for i in 2:
		if paths[i].is_empty(): continue
		var person:=figures[i]
		var next: Vector3=w.pos(paths[i][0])
		var delta:=next-person.position
		person.rotation.y=lerp_angle(person.rotation.y,atan2(delta.x,delta.z),minf(1.,dt*10.))
		person.position=person.position.move_toward(next,dt*(5.9 if returning else 3.4))
		_stride(i,sin(gait+i)*.39)
		if person.position.is_equal_approx(next):
			paths[i].pop_front()
			if paths[i].is_empty():
				_stride(i,0.)
				if returning: person.transform=homes[i]
				else: person.rotation.y=-1.08

func goal() -> Vector2:
	match stage:
		Stage.APPROACH: return Path.link("BE")
		Stage.PAIR: return bank(5.25)
		_: return bank(-6.2)

func prompt() -> String:
	match stage:
		Stage.APPROACH: return "走东北灯路到骨川北岸。"
		Stage.PROJECT: return "横移到金圈对准蓝环，按 " + Keys.key("interact") + " 让乙先过。"
		Stage.CROSSING: return "留在岸边陪着甲，等乙站稳。"
		Stage.MATCH: return "横移让两道影子重合，按 " + Keys.key("interact") + " 背起甲。" if w.rings.wounded else "横移让两道影子重合，按 " + Keys.key("interact") + " 与甲并肩。"
		_: return "沿显形的桥面，走到对岸。"
