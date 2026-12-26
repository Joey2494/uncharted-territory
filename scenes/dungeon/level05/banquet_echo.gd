extends Node3D
const Keys = preload("res://scripts/integration/game_controls.gd")
## 每人双手捧杯，先向空席举杯再落座。判定和动画共用同一拍。
const Art = preload("res://addons/ziyuan_level05/art.gd")
const Labels = preload("res://scenes/dungeon/level05/palace_rehearsal_view.gd")
const SEAT := Vector3(-18,0,6.8)
const CYCLE := 5.
var aqua := Art.material(Color("6de5d9"))
var gold := Art.material(Color("ffbe47"))
var silk := Art.material(Color(.16,.41,.46,.51))
var jade := Art.material(Color(.33,.68,.63,.71))
var brass := Art.material(Color("b58749"),true)
var guests: Array[Node3D] = []
var arms: Array[Node3D] = []
var cups: Array[Node3D] = []
var rays: Array[Node3D] = []
var station: Node3D
var caption: Label3D
var ring: MeshInstance3D
var beat := 0.
var ready_to_sit := false
var lamp: Node3D
var company := Node3D.new()

func _joint(parent:Node3D,at:Vector3) -> Node3D:
	var pivot := Node3D.new()
	parent.add_child(pivot)
	pivot.position = at
	return pivot

func _cup(parent:Node3D,at:Vector3) -> Node3D:
	var cup := _joint(parent,at)
	Art.rod(cup,Vector3.ZERO,Vector3.UP*.12,.036,brass)
	Art.rod(cup,Vector3.UP*.12,Vector3.UP*.3,.078,brass,1.84)
	Art.ring(cup,Vector3.UP*.30,.14,.024,gold)
	return cup

func build(mark:Node3D) -> void:
	station = mark
	for material in [aqua,gold,silk,jade]: material.shading_mode=BaseMaterial3D.SHADING_MODE_UNSHADED
	add_child(company)
	for i in 12:
		var spot := Vector3(-21.9,0,9.25)+Vector3.RIGHT.rotated(Vector3.UP,1.08+i*.457)*3.2
		var bearing := (SEAT-spot).normalized()
		var base := _joint(company,spot)
		base.rotation.y = atan2(bearing.x,bearing.z)
		Art.rod(base,Vector3.UP*.06,Vector3.UP*.44,.32,silk,1.24)
		var guest := _joint(base,Vector3.ZERO)
		guests.append(guest)
		Art.cloth(guest,Vector3.UP*1.28,.27,.45,1.15,silk)
		Art.ellipsoid(guest,Vector3.UP*1.53,Vector3(.42,.51,.4),jade)
		Art.rod(guest,Vector3.UP*1.69,Vector3.UP*(1.83+.045*(i%3)),.26,silk,.69)
		Art.ring(guest,Vector3.UP*1.7,.27,.018,aqua)
		Art.ring(guest,Vector3.UP*.92,.338,.024,aqua)
		var arm := _joint(guest,Vector3.UP*1.22)
		arms.append(arm)
		for side in [-1,1]:
			Art.rod(arm,Vector3(.24*side,0,0),Vector3(.09*side,0,.52),.10,jade,1.16)
		cups.append(_cup(arm,Vector3(0,0,.54)))
		var from := spot+bearing*.68+Vector3.UP*.32
		rays.append(Art.rod(company,from,from.lerp(SEAT+Vector3.UP*.15,.76),.014,aqua))
	_cup(self,SEAT+Vector3(.48,.38,0))
	Art.rod(self,SEAT+Vector3(.48,0,0),SEAT+Vector3(.48,.38,0),.27,brass,.85)
	ring = Art.ring(self,SEAT+Vector3.UP*.11,.96,.076,aqua)
	caption = Labels.make_label(self,"第十三席",SEAT+Vector3(1.3,2.58,0),Color("ffdf9f"))
	lamp = _joint(self,SEAT+Vector3(-.44,0,0))
	Art.rod(lamp,Vector3.ZERO,Vector3.UP*.52,.14,brass,1.53)
	Art.ellipsoid(lamp,Vector3.UP*.75,Vector3(.3,.63,.3),gold)
	Art.ring(lamp,Vector3.UP*.8,.43,.04,brass).rotation.x=PI/2
	lamp.hide()
	hide()

func place() -> void:
	lamp.show()
	caption.hide()
	company.hide()
	ring.hide()

func tick(dt:float,inside:bool) -> void:
	visible = inside
	if not inside: return
	beat = fmod(beat+dt,CYCLE)
	var lift := smoothstep(.48,1.45,beat)-smoothstep(2.45,3.18,beat)
	var sit := smoothstep(2.66,3.12,beat)-smoothstep(4.57,5.,beat)
	ready_to_sit = sit >= .97
	for i in 12:
		arms[i].rotation.x = .42-lift*1.13
		cups[i].rotation.x = -arms[i].rotation.x
		guests[i].position.y = -.35*sit
		rays[i].visible = lift>.52 or ready_to_sit
		rays[i].position.y = .23+lift*.94
	ring.material_override = gold if ready_to_sit else aqua
	ring.scale = Vector3.ONE*(1.23 if ready_to_sit else 1.+lift*.13)
	caption.text = "落座 · " + Keys.key("interact") + " 放灯" if ready_to_sit else ("举杯" if lift>.3 else "第十三席")
	station.title = "放下宫灯" if ready_to_sit else "等待群臣落座"
