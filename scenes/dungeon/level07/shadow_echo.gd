extends Node3D
## 一次借影共用同一份招式、起点与落点。玩家后续出招只影响下一次借影。
const Art = preload("res://addons/ziyuan_level05/art.gd")
const Warning = preload("res://scenes/enemies/attack_warning.gd")
const SLASH := "斩"
const BOLT := "弹"
const GRAVITY := "gravity"
const COUNTER := "counter"
const SLASH_RADIUS := 1.38
const SKILL_RADIUS := 2.5
const HALF_ARC := PI/3.

var kind := ""
var source := Vector2.ZERO
var target := Vector2.ZERO
var circle: Node3D
var field: Node3D
var ripple: Node3D
var fan: Node3D
var shield: Node3D

func _ready() -> void:
	circle = Art.ring(self,Vector3.UP*.15,SLASH_RADIUS,.045,Art.material(Color("ed739f"),false,true))
	Warning.soften(circle)
	clear()

func clear() -> void:
	kind = ""
	hide()
	circle.hide()
	if field: field.hide()
	if fan: fan.hide()

func begin(strike: String, origin: Vector2, point: Vector2) -> String:
	clear()
	kind = strike
	source = origin
	target = point
	show()
	match kind:
		GRAVITY:
			if not field: _build_field()
			field.position = Vector3(target.x,.12,target.y)
			field.show()
			animate(0.)
			return "借影还印　·　紫环正在蓄力，快离开"
		COUNTER:
			if not fan: _build_counter()
			fan.position = Vector3(source.x,.12,source.y)
			fan.rotation.y = -(target-source).angle()
			fan.show()
			animate(0.)
			return "借影反击　·　绕到盾后躲避横扫"
		BOLT:
			var center := source.lerp(target,.5)
			circle.position = Vector3(center.x,.15,center.y)
			circle.rotation.y = -(target-source).angle()
			circle.scale = Vector3(maxf(.65,target.distance_to(source)/(2.*SLASH_RADIUS)),1.,.38)
			circle.show()
			return "借影还弹　·　横向躲避弹道"
		_:
			circle.position = Vector3(target.x,.15,target.y)
			circle.scale = Vector3.ONE
			circle.show()
			return "借影还斩　·　影子蓄力，快离开"

func hits(p: Vector2) -> bool:
	match kind:
		SLASH:
			return target.distance_to(p) <= SLASH_RADIUS
		BOLT:
			var near := Geometry2D.get_closest_point_to_segment(p,source,target)
			return near.distance_to(p) <= .63 and _visible_from(source,p)
		GRAVITY:
			return target.distance_to(p) <= SKILL_RADIUS and _visible_from(source,target) and _visible_from(target,p)
		COUNTER:
			var delta := p-source
			return delta.length() <= SKILL_RADIUS and delta.normalized().dot(source.direction_to(target)) >= cos(HALF_ARC) and _visible_from(source,p)
	return false

func _visible_from(a: Vector2,b: Vector2) -> bool:
	if a.is_equal_approx(b): return true
	var ray := PhysicsRayQueryParameters3D.create(to_global(Vector3(a.x,.9,a.y)),to_global(Vector3(b.x,.9,b.y)),1)
	return get_world_3d().direct_space_state.intersect_ray(ray).is_empty()

func animate(t: float) -> void:
	# 外圈固定标出判定边缘，移动的内圈和盾面提示落击时刻。
	if kind == GRAVITY:
		ripple.scale = Vector3.ONE*lerpf(1.,.08,t*t)
		ripple.rotation.y = t*PI
	elif kind == COUNTER:
		shield.position.x = .78+.62*pow(t,5.)

func _build_field() -> void:
	field = Node3D.new()
	add_child(field)
	var violet := Art.material(Color("8941db"),false,true)
	var pool := CylinderMesh.new()
	pool.top_radius = SKILL_RADIUS
	pool.bottom_radius = SKILL_RADIUS
	pool.height = .025
	Art.mesh(field,pool,Vector3.ZERO,Art.material(Color("411075aa")))
	Art.ring(field,Vector3.UP*.04,SKILL_RADIUS,.05,violet)
	ripple = Node3D.new()
	field.add_child(ripple)
	Art.ring(ripple,Vector3.UP*.08,2.12,.03,violet)
	for i in 6:
		var arm := Vector3.RIGHT.rotated(Vector3.UP,i*TAU/6.)
		var side := arm.cross(Vector3.UP)
		for signum in [-1,1]:
			Art.rod(ripple,arm*1.65+Vector3.UP*.1,arm*2.1+side*.23*signum+Vector3.UP*.1,.045,violet)
	Warning.soften(field)

func _build_counter() -> void:
	fan = Node3D.new()
	add_child(fan)
	var rim := Art.material(Color("f17329"),false,true)
	var sector := ImmediateMesh.new()
	sector.surface_begin(Mesh.PRIMITIVE_TRIANGLES)
	var previous := Vector3.ZERO
	for i in 17:
		var edge := Vector3.RIGHT.rotated(Vector3.UP,lerpf(-HALF_ARC,HALF_ARC,i/16.))*SKILL_RADIUS
		if i == 0 or i == 16: Art.rod(fan,Vector3.ZERO,edge,.035,rim)
		if i > 0:
			sector.surface_add_vertex(Vector3.ZERO)
			sector.surface_add_vertex(previous)
			sector.surface_add_vertex(edge)
			Art.rod(fan,previous,edge,.045,rim)
		previous = edge
	sector.surface_end()
	Art.mesh(fan,sector,Vector3.ZERO,Art.material(Color("b5453b88")))
	shield = Node3D.new()
	fan.add_child(shield)
	shield.scale = Vector3(1.,1.12,1.42)
	var plate := Art.material(Color("2a183e"))
	for i in range(-3,4):
		var h := 1.35-absf(i)*.15
		Art.box(shield,Vector3(0,1.55-h*.5,i*.18),Vector3(.1,h,.185),plate)
		Art.box(shield,Vector3(.055,1.55-h,i*.18),Vector3(.06,.07,.18),rim)
	Art.box(shield,Vector3(.06,.79,0),Vector3(.06,1.35,.065),rim)
	Art.box(shield,Vector3(.06,1.55,0),Vector3(.06,.08,1.28),rim)
	Art.ring(shield,Vector3(.07,1.,0),.28,.035,rim).rotation.z = PI*.5
	Warning.soften(fan)
