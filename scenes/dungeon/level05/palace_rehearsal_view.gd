extends Node3D
## 铜纹、地印和留影随真实步序更新，玩家在厅内就能看清局面。

const Art = preload("res://addons/ziyuan_level05/art.gd")
const LABEL_FONT = preload("res://scenes/ui/dungeon_font.tres")
const BRONZE := Color("#8f734e")
const READY := Color("#edc783")
const SHADE := Color("#88e3df")

var board: RefCounted
var plates: Array[Node3D] = []
var echo: Node3D
var beats: Array[MeshInstance3D] = []
var carried_flame: Node3D
var crown: Node3D
var bowls := {}
var preview: Label3D
var rail_material: StandardMaterial3D

func build(model: RefCounted, stations: Dictionary) -> void:
	board = model
	var plan: Dictionary = board.plan
	rail_material = Art.material(BRONZE)
	for i in plan.points.size():
		plates.append(stations[board.station_id(i)])
		for neighbor: int in plan.links[i]:
			if neighbor <= i: continue
			var bends: Array = [plan.points[i]]
			bends.append_array(plan.corners.get(Vector2i(i, neighbor), []))
			bends.append(plan.points[neighbor])
			for step in range(1, bends.size()):
				_lay_inlay(bends[step - 1], bends[step])
		make_label(self, plan.names[i], _at(plan.points[i], 0.29), Color("#fff0cc"))
	var first: Vector2 = plan.points[0]
	if board.is_palace():
		var gold := Art.material(READY,false,true)
		carried_flame = Node3D.new()
		stations[board.station_id(0)].world.player.add_child(carried_flame)
		carried_flame.position = Vector3(0.68,1.21,0)
		Art.ellipsoid(carried_flame,Vector3.ZERO,Vector3(0.28,0.58,0.28),gold)
		Art.ring(carried_flame,Vector3.ZERO,0.25,0.024,gold)
		carried_flame.hide()
		crown = Art.crown(self,_at(plan.points[3],0.1),1.4,gold,Art.material(SHADE,false,true))
		for mark in [2,4]:
			var at := _at(plan.points[mark],0.0)+Vector3(1.28 if mark==4 else -1.28,0,0)
			Art.rod(self,at,at+Vector3.UP*0.65,0.26,rail_material,0.54)
			Art.rod(self,at+Vector3.UP*0.65,at+Vector3.UP*0.92,0.17,rail_material,2.5)
			bowls[mark] = Art.ellipsoid(self,at+Vector3.UP*1.17,Vector3(0.36,0.7,0.36),gold)
			make_label(self,("东" if mark==4 else "西")+"祭案",at+Vector3.UP*1.92,READY)
		preview = make_label(self,"",Vector3(0,0.35,-35.5),SHADE)
	var pair_count: int = plan.limit
	for i in pair_count:
		var x := (i - (pair_count - 1) / 2.0) * 0.28
		var bead := Art.ellipsoid(self, _at(first + Vector2(x, 1.16), 0.09),
			Vector3(0.14, 0.09, 0.14), Art.material(READY, true, true))
		beats.append(bead)
	echo = Node3D.new()
	echo.name = "CeremonyEcho"
	add_child(echo)
	var mist := Art.material(Color(0.39, 0.77, 0.78, 0.46), false, true)
	var edge := Art.material(Color(0.37, 0.62, 0.69, 0.74), false, true)
	Art.cloth(echo, Vector3(0, 1.29, 0), 0.39, 0.53, 1.13, mist)
	Art.ellipsoid(echo, Vector3(0, 1.54, 0), Vector3(0.46, 0.53, 0.43), mist)
	Art.ring(echo, Vector3(0, 0.048, 0), 0.89, 0.028, edge)
	make_label(echo, "残影", Vector3(0, 1.96, 0), SHADE)
	refresh()

func refresh() -> void:
	var shade: int = board.shadow()
	var available: Array = board.available()
	var active: bool = not board.attempt_complete() and board.remaining() != 0
	for i in plates.size():
		var color := SHADE if i == shade else (READY if active and i in available else BRONZE)
		plates[i].set_imprint_color(color, i == shade or (active and i in available))
	for i in beats.size():
		beats[i].visible = i < board.remaining()
	echo.visible = shade >= 0
	if shade >= 0: echo.position = _at(board.plan.points[shade], 0.055)
	if not board.is_palace(): return
	carried_flame.visible = board.carrying >= 0
	crown.visible = shade == 3 or (not board.history.is_empty() and board.history.back()==3)
	for mark: int in bowls:
		bowls[mark].visible = board.stage==1 and board.carrying != mark
		if board.attempt_complete(): bowls[mark].visible = board.first_side==mark
	preview.text = ""
	if board.next_shadow() >= 0:
		preview.text = "下一拍影在" + board.plan.names[board.next_shadow()]
	if board.failed_transfer:
		preview.text = "王阶空了 · 火已收回"
		var lost := Art.ellipsoid(self,_at(board.plan.points[board.history.back()],0.9),Vector3.ONE*0.53,Art.material(READY,false,true))
		var back := lost.create_tween()
		back.tween_property(lost,"position",_at(board.plan.points[3],0.2),0.9)
		back.tween_callback(lost.queue_free)
	if board.attempt_complete(): preview.text = board.lit_side()+"侧祭案已点亮"

static func build_hint(parent: Node3D, at: Vector3) -> void:
	var base := Node3D.new()
	parent.add_child(base)
	base.position = at
	var mist := Art.material(Color(0.39,0.77,0.78,0.53),false,true)
	Art.rod(base,Vector3.ZERO,Vector3.UP*0.05,1.03,Art.material(Color("#334953")))
	var shade := Node3D.new()
	base.add_child(shade)
	Art.cloth(shade,Vector3.UP*1.26,0.31,0.55,1.2,mist)
	Art.ellipsoid(shade,Vector3.UP*1.52,Vector3.ONE*0.45,mist)
	var seal := Art.crown(base,Vector3.UP*0.13,1.22,Art.material(READY,false,true),mist)
	var tween := base.create_tween().set_loops()
	tween.tween_interval(1.8)
	tween.tween_property(shade,"position:x",1.32,0.72)
	tween.tween_callback(seal.hide)
	tween.tween_interval(1.0)
	tween.tween_property(shade,"position:x",0.0,0.72)
	tween.tween_callback(seal.show)

func _lay_inlay(first: Vector2, second: Vector2) -> void:
	var delta := second - first
	var line := Art.box(self, _at((first + second) * 0.5, 0.037),
		Vector3(delta.length(), 0.026, 0.105), rail_material)
	line.rotation.y = -atan2(delta.y, delta.x)

static func _at(point: Vector2, height: float) -> Vector3:
	return Vector3(point.x, height, point.y)

static func make_label(parent: Node3D, caption: String, at: Vector3, color: Color) -> Label3D:
	var label := Label3D.new()
	label.text = caption
	label.position = at
	label.font = LABEL_FONT
	label.font_size = 39
	label.outline_size = 9
	label.pixel_size = 0.008
	label.modulate = color
	label.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	parent.add_child(label)
	return label
