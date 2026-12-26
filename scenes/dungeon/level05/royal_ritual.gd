extends Node3D
const Keys = preload("res://scripts/integration/game_controls.gd")
## 寝殿与王座厅共用地印造型。传火、查书、举杯均复用移动和交互键。
signal completed
const Art = preload("res://addons/ziyuan_level05/art.gd")
const LabelMaker = preload("res://scenes/dungeon/level05/palace_rehearsal_view.gd")
const Score = preload("res://scenes/dungeon/level05/lamp_score.gd")
const Layout = preload("res://scenes/dungeon/level05/sunken_city_layout.gd")
const GOLD := Color("efbb67")
const AQUA := Color("80e2ce")
var board := Score.new()
var score := false
var banquet := false
var feast := preload("res://scenes/dungeon/level05/banquet_echo.gd").new()
var lid := Node3D.new()
var inscription: Label3D
var seal := false
var faults: Array[int] = []
var grace := 0.0
var pattern := 0
var world: Node
var marks := {}
var fires := {}
var warnings := {}
var books: Array[Node3D] = []
var volumes: Array[int] = []
var ghost: Node3D
var east: Label3D
var count: Label3D
var crown_status: Label3D
var brass := Art.material(Color("af854d"),true)
var wood := Art.material(Color("492f32"))
var gold := Art.material(GOLD,false,true)
var blue := Art.material(AQUA,false,true)
var ember := Art.material(Color("ff745b"),false,true)
var clock := 0.0
var next_hint := 0.0

func done() -> bool: return board.done()

func build(level: Node) -> void:
	world = level
	east = LabelMaker.make_label(self,"东侍从廊 → 救援龛 · 取谱",Vector3(5.1,1.1,-16.5),GOLD)
	_banquet()
	_shelf()
	world._sign("冠影巢 →",Vector3(5.7,0.8,-50))
	world._sign("← 储烬间",Vector3(-10.2,0.8,-50))
	for side in [-1,1]:
		for z in [-77.6,-65.1]:
			var at := Vector3(side*7.4,0,z)
			Art.rod(self,at,at+Vector3.UP*2.45,0.41,wood,0.86)
			for y in [0.2,1.95,2.4]: Art.ring(self,at+Vector3.UP*y,0.44,0.044,brass)
			Art.cloth(self,at+Vector3.UP*2.34,0.47,0.54,0.9,brass)
			Art.ellipsoid(self,at+Vector3.UP*2.63,Vector3(.25,.58,.25),blue)
		Art.box(self,Vector3(side*5.7,.025,-71.6),Vector3(.075,.036,15),brass)
		for i in 3:
			var p := Vector3(19+side*(5.4-i*.6),0,-55+i*4)
			Layout.solid(world.architecture,p+Vector3.UP*.46,Vector3(1.35,.92,1.3),Color("514349"),true)
			Art.crown(self,p+Vector3.UP*1.03,.72,brass,ember)
	for n in range(1,10):
		var col := (n-1)%3-1
		var row := floori((n-1)/3.0)-1
		_pad(n,Vector2(col*3.65,-71.6+row*3.8),false)
		_pad(n,Vector2(col*3.6,-93.5+row*2.86),true)
	count = LabelMaker.make_label(self,"按谱守住两侧 · " + Keys.key("interact") + " 刻印",Vector3(0,1.15,-78),GOLD)
	count.pixel_size=.0105
	crown_status = LabelMaker.make_label(self,"",Vector3(0,2.32,-97.8),GOLD)
	ghost = Node3D.new()
	add_child(ghost)
	var veil := Art.material(Color(.34,.88,.87,.54),false,true)
	Art.cloth(ghost,Vector3(0,1.29,0),.38,.54,1.15,veil)
	Art.ellipsoid(ghost,Vector3.UP*1.52,Vector3(.49,.57,.46),veil)
	Art.ring(ghost,Vector3.UP*.09,.82,.035,blue)
	LabelMaker.make_label(ghost,"残影",Vector3.UP*2.05,AQUA)
	ghost.hide()

func _banquet() -> void:
	world._add_station(&"toast",[Vector2(-18,6.8),"等待群臣落座",&"imprint"])
	add_child(feast)
	feast.build(world.stations.toast)
	var beacons := [Vector3(-3.7,0,24),Vector3(-5.8,0,17.4),Vector3(-6.8,0,-21.9),Vector3(-7.6,0,-57.5),Vector3(-3.8,0,-81.4)]
	for i in beacons.size():
		preload("res://scenes/dungeon/early/fittings.gd").way_lamp(self,beacons[i],i+1)
	# 日记实物藏在有铰链的函盖下。铭牌在左，正面留给取书。
	var at := Vector3(6.46,0,-77.68)
	Art.box(self,at+Vector3.UP*.27,Vector3(1.52,.54,1.02),wood)
	for y in [.08,.52]: Art.box(self,at+Vector3.UP*y,Vector3(1.55,.048,1.06),brass)
	add_child(lid)
	lid.position = at+Vector3(0,.55,-.52)
	Art.box(lid,Vector3(0,.10,.52),Vector3(1.56,.2,1.06),brass)
	Art.box(lid,Vector3(0,.14,.52),Vector3(1.38,.17,.86),wood)
	Art.box(lid,Vector3(0,0,1.06),Vector3(.22,.24,.09),gold)
	completed.connect(func(): create_tween().tween_property(lid,"rotation:x",-1.87,.54).set_trans(Tween.TRANS_SINE))

func _shelf() -> void:
	world._add_station(&"shelf",[Vector2(-15.4,-11.6),"倒悬书架 · 从上往下数",&"imprint"])
	inscription = LabelMaker.make_label(self,"取 □ 为 □",Vector3(-23.6,1.65,-11.3),GOLD)
	var start := Vector3(-15.4,3.55,-14.16)
	# 柜侧金属立柱在中心左右 2 米。背板、书册和立柱共用一具静态碰撞。
	var cabinet := StaticBody3D.new()
	cabinet.name = "InvertedBookshelf"
	cabinet.position = start - Vector3.UP * 1.48
	cabinet.collision_mask = 0
	var collider := CollisionShape3D.new()
	collider.shape = BoxShape3D.new()
	collider.shape.size = Vector3(4.11, 3.42, .85)
	cabinet.add_child(collider)
	world.architecture.add_child(cabinet)
	Art.box(cabinet, Vector3(0, 0, -.36), Vector3(4, 3.25, .08), wood)
	for i in 12:
		var p := start-Vector3.UP*.268*i
		Art.box(self,p,Vector3(3.84,.048,.7),wood)
		for j in 9:
			var book := Art.box(self,p+Vector3(-1.62+.397*j,.122,.03),Vector3(.35,.2,.53),brass if j==i%9 else wood)
			if j==i%9:
				books.append(book)
				Art.box(book,Vector3(0,0,.27),Vector3(.13,.13,.025),blue)
	for x in [-2,2]: Art.box(self,start+Vector3(x,-1.48,0),Vector3(.11,3.42,.85),brass)

func _pad(n:int,p:Vector2,throne:bool) -> void:
	var id := StringName(("ward" if throne else "seal")+str(n))
	world._add_station(id,[p,"刻印 · %d" % n,&"imprint"])
	var mark: Node3D = world.stations[id]
	marks[id] = n
	var bowl := Vector3(0,.12,-.59)
	Art.rod(mark,bowl,bowl+Vector3.UP*.32,.135,brass,1.8)
	Art.ring(mark,bowl+Vector3.UP*.32,.24,.025,brass)
	var flame := Art.ellipsoid(mark,bowl+Vector3.UP*.58,Vector3(.23,.56,.23),gold)
	flame.visible = throne and n not in Score.DARK
	fires[id] = flame
	if throne:
		mark.hide()
		var warning := Art.ring(mark,Vector3.UP*.09,1.02,.058,ember)
		warning.hide()
		warnings[n] = warning
	else:
		var number:Label3D=LabelMaker.make_label(mark,str(n),Vector3(0,.29,.52),Color("ffeaca"))
		number.pixel_size=.011

func handles(id:StringName) -> bool:
	return id in [&"toast",&"shelf"] or marks.has(id)

func available(id:StringName) -> bool:
	if id == &"toast": return world.lamp_lit and not banquet
	if id == &"shelf": return not seal
	if String(id).begins_with("ward"): return marks[id] in faults
	return not done()

func activate(id:StringName) -> bool:
	if not available(id): return false
	if id == &"toast":
		if not feast.ready_to_sit:
			world.progression_feedback.emit("群臣尚未落座。等杯子落下、金环亮起，再按 " + Keys.key("interact") + " 放灯。")
			return true
		banquet = true
		feast.place()
		world.progression_feedback.emit("第十三杯悬在半空。凿井大臣回席了！")
		return true
	if id == &"shelf":
		if not world.combat.is_clear(&"C"):
			world.progression_feedback.emit("这里缺一枚凿井令牌。去南侧翻覆宴厅看看空席。")
			return true
		return _books()
	var n:int = marks[id]
	if String(id).begins_with("ward"):
		_repair(n)
		return true
	var msg := board.imprint(n)
	for i in range(1,10):
		var name_id := "seal"+str(i)
		var pad:Node3D = world.stations[name_id]
		fires[name_id].visible = board.lit.has(i)
		pad.set_imprint_color(GOLD if board.lit.has(i) else (AQUA if board.pressed.has(i) else Color("876944")),board.lit.has(i) or board.pressed.has(i))
		if board.locked():
			pad.title = "检查亮灯" if board.lit.has(i) else ("栓已压下" if board.pressed.has(i) else "压下暗灯熄火栓")
		if board.pressed.has(i): pad.position.y = -.16
	if board.echo > 0 and not board.locked():
		_show_ghost(world.stations["seal"+str(board.echo)].position)
	else: ghost.hide()
	var ring := Art.ring(self,world.stations[id].position+Vector3.UP*.12,.75,.045,blue if n!=5 or board.locked() else ember)
	var pulse := create_tween()
	pulse.tween_property(ring,"position:y",.85,.35)
	pulse.tween_callback(ring.queue_free)
	count.text = "亮灯 %d / 5" % board.lit.size()
	if board.beats.size()>=2: count.text += " · 下拍影在 %d" % board.beats[-2]
	if board.locked(): count.text = "四盏暗灯 · 熄火栓 %d / 4" % board.pressed.size()
	if done():
		count.text = "安神灯阵已定 · 去王座厅"
		completed.emit()
		if world.story:
			world.story.discover("palace_king")
			world.story.note("ward_pattern","安神灯位","左列全亮，右列只亮两端。王冠若把正中点着，立刻将它熄灭。若两侧熄灭，站回破损的两印传火。")
	world.progression_feedback.emit(msg)
	return true

func _books() -> bool:
	return world.story.open_device(preload("res://scenes/dungeon/level05/inverted_shelf.gd").new(self))

func _pull(i:int) -> void:
	if i<0: return
	if i+1 != [3,7,9,12][volumes.size()]:
		volumes.clear()
		for book in books: book.position.z=.03
		world.progression_feedback.emit("书脊一齐缩回。令牌上的数要从天顶往下数。")
		return
	volumes.append(i+1)
	books[i].position.z = .36
	if volumes.size()<4: return
	seal = true
	inscription.text = "取 晦 为 薪"
	world.story.update_record("palace_order","restored")
	world.story.discover("palace_order")
	world.story.note("royal_seal","御印拓片","取晦为薪。残字上的金线，能映出王座厅里被改动的灯位。")
	world.progression_feedback.emit("御印拓片 · 王座厅受损灯座将显出金色轮廓。")

func _show_ghost(at:Vector3) -> void:
	ghost.position = at
	ghost.scale = Vector3(.8,.35,.8)
	ghost.show()
	create_tween().tween_property(ghost,"scale",Vector3.ONE,.22).set_trans(Tween.TRANS_BACK)

func split_crown(_phase:int) -> void:
	if not world.combat.boss.is_dead(): _fracture()

func _fracture() -> void:
	pattern += 1
	if pattern%2 == 1: faults.assign([5])
	else: faults.assign([4,9] if pattern%4==2 else [1,3])
	_display()
	var line := "正中被点亮 · 到中印灭火" if 5 in faults else "两侧熄灭 · 踏上两处缺灯按 E"
	world.progression_feedback.emit(line)
	crown_status.text = line

func _display() -> void:
	for i in range(1,10):
		var id := "ward"+str(i)
		var pad:Node3D = world.stations[id]
		pad.show()
		pad.title = "打灭正中灯" if i==5 else "残影接力 · 补灯"
		fires[id].visible = (i not in Score.DARK) != (i in faults)
		pad.set_imprint_color(Color("df694a") if i in faults else Color("9d7951"),i in faults)
		warnings[i].visible = i in faults and seal
		if seal: warnings[i].material_override = gold

func _repair(i:int) -> void:
	if i not in faults: return
	faults.erase(i)
	_display()
	if not faults.is_empty():
		_show_ghost(world.stations["ward"+str(i)].position)
		world.progression_feedback.emit("残影守住了这一盏。再补另一侧。")
		return
	ghost.hide()
	grace = 8.0
	world.progression_feedback.emit("安神灯位复原 · 王冠停止吸光 8 秒！")

func _physics_process(delta:float) -> void:
	if not world.active: return
	east.visible = not score
	if not banquet: feast.tick(delta,world.get_current_room_id()==&"C")
	clock += delta
	for id in fires:
		if fires[id].is_visible_in_tree(): fires[id].scale.y = 1+.135*sin(clock*6+marks[id])
	if world.combat.active_room != &"G": return
	if 5 in faults and Input.is_action_just_pressed("attack") and world.player.global_position.distance_to(world.stations.ward5.global_position)<1.5: _repair(5)
	if grace > 0:
		grace = maxf(0.,grace-delta)
		crown_status.text = "王冠失守  %.1f" % grace
		if grace == 0: _fracture()
