extends Node3D
const Spawns = preload("res://scripts/rendering/frame_spawns.gd")
const Keys = preload("res://scripts/integration/game_controls.gd")
## 玩家可选择交战。答错只提供线索，交岗成功与清敌共用腰牌这一进度。
const Fit = preload("res://scenes/dungeon/early/fittings.gd")
const CLIPS = preload("res://assets/characters/kaykit/skeletons/animations/warrior.tres")
const GUARD = preload("res://assets/characters/kaykit/skeletons/Skeleton_Warrior.glb")
const EMPTY := Vector3(4,0,-17.8)
const BOX := Vector3(23,0,-23)
const PLAQUES := Vector3(27.5,0,-26.3)
var world: Node3D
var player: CharacterBody3D
var desk := preload("res://scenes/dungeon/early/mechanism.gd").new()
var station: Node3D
var flame: MeshInstance3D
var wick: Label3D
var seal: Node3D
var names: Node3D
var tablets: Array[Node3D] = []
var backs: Array[Node3D] = []
var verified := [false,false,false]
var handed_over := false
const CANDIDATES := ["陆恪","严衡","沈崇"]
const INSCRIPTIONS := [
	"第一班、第二班的格子里各有一道铜刻。第三班的格子空着。",
	"三格各有一道刻痕。熄灯那夜的烟灰覆在铜面上，刻槽底也积着一层。",
	"三格各有一道刻痕。熄灯那夜留下的焦痕被刀口划断，槽底露着新铜。"
]
var salute: Node3D
var sword: Node3D
var hand: Node3D
var bell: Node3D
var ash: Node3D
var lanterns: Array[MeshInstance3D] = []
var lit := false
var patrol := false
var penalty := false
var named := false
var reached := false
var rang := false
var elapsed := 0.0
var story: Node

func _ready() -> void:
	world = get_parent()
	player = world.get_node("Player")
	add_child(desk)
	_build_watch()
	_build_desk()
	_build_ash()
	Fit.way_lamp(self,Vector3(8.4,0,2.4),1)
	Fit.way_lamp(self,Vector3(-8.5,0,-25.5),2)
	Fit.way_lamp(self,Vector3(10.6,0,-46.3),3)
	var boss: Node3D = world.get_node("RuinGatekeeper")
	boss.allow_salute = true
	salute = Fit.post(boss,Vector3.ZERO,"交付撤令",_release,6.0)
	salute.hide()
	salute.add_to_group("combat_story_interaction")
	Fit.tag(salute,Vector3(0,4.4,0),"敬礼   [%s] 交令" % Keys.key("interact")).modulate = Fit.GOLD
	hand = boss.get_node("Visuals/Model/Barbarian/Rig_Medium/Skeleton3D/BossAxe")
	sword = preload("res://assets/characters/kaykit/weapons/sword_1handed.gltf").instantiate()
	salute.add_child(sword)
	sword.scale = Vector3.ONE*1.53
	boss.state_changed.connect(_salute.bind(boss))
	var elite: Node3D = world.get_node("BronzeGuard")
	var model: Node3D = elite.get_node("Visuals/Model")
	model.scale *= 1.23
	for mesh: MeshInstance3D in model.find_children("*","MeshInstance3D"):
		var metal := StandardMaterial3D.new()
		metal.albedo_color = Fit.BRASS
		metal.metallic = 0.68
		metal.emission_enabled = true
		metal.emission = Color("511e09")
		mesh.material_override = metal
	Fit.tag(elite,Vector3(0,2.45,0),"铜甲骸骨")

func _process(delta: float) -> void:
	if not world._run_started or world._run_stopped: return
	if is_instance_valid(salute) and salute.visible:
		sword.global_position = hand.global_position
	elapsed += delta
	for i in lanterns.size():
		lanterns[i].scale.y = 1 + sin(elapsed*7+i)*0.115
	if not reached and world.get_region_at(player.global_position) == world.get_node("Regions/Crossroads"):
		reached = true
	if not rang and world.get_region_at(player.global_position) == world.get_node("Regions/DutyRoom"):
		rang = true
		Fit.chime(bell)
		var strike := create_tween()
		for i in 3:
			strike.tween_property(bell,"rotation:z",0.43,0.13)
			strike.tween_property(bell,"rotation:z",-0.22,0.22)
			strike.tween_property(bell,"rotation:z",0.0,0.30)
	if not ash.visible and world.get_node("RunePuzzle").is_solved() and player.global_position.distance_to(ash.global_position) < 3.6:
		ash.show()
		ash.scale.z = 0.01
		create_tween().tween_property(ash,"scale:z",1.0,0.45)
		world.progression_feedback.emit("灰还是温的。一道新鲜的拖痕通向灯座下方。")

func _build_watch() -> void:
	var posts := [
		Vector3(-7.6,0,-15),Vector3(-4.4,0,-15),Vector3(-9.9,0,-18),
		Vector3(-9.9,0,-27),Vector3(-7.6,0,-30.85),Vector3(-4.1,0,-30.85),
		Vector3(4.1,0,-30.85),Vector3(7.6,0,-30.85),Vector3(9.9,0,-27),
		Vector3(9.9,0,-18),Vector3(7.6,0,-15),EMPTY]
	for pos: Vector3 in posts:
		var holder: Node3D
		if pos == EMPTY:
			station = Fit.post(self,pos,"第十二岗 · 查验口令",_speak,2.35)
			holder = station
			wick = Fit.tag(holder,Vector3(0,2.42,0),"十二岗 · 空")
			Fit.disc(holder,Vector3(0,0.05,0),1.02,0.05,Fit.BRASS)
		else:
			holder = Node3D.new()
			add_child(holder)
			holder.position = pos
			Spawns.enqueue(holder, _mount_sentry.bind(holder, pos))
		Fit.solid(holder,Vector3(0.49,1.8,0.49))
		Fit.disc(holder,Vector3(0,0.19,0),0.36,0.38,Fit.IRON)
		Fit.disc(holder,Vector3(0,0.87,0),0.09,1.45,Fit.BRASS)
		for y in [1.47,2.05]:
			Fit.disc(holder,Vector3(0,y,0),0.32,0.10,Fit.BRASS)
		var light := Fit.disc(holder,Vector3(0,1.76,0),0.19,0.44,Fit.GOLD,1.35)
		lanterns.append(light)
		if pos == EMPTY:
			flame = light
			light.hide()

func _mount_sentry(holder: Node3D, pos: Vector3) -> void:
	var sentry := GUARD.instantiate() as Node3D
	var inward := pos.direction_to(Vector3(0,0,-23))
	sentry.position = inward*0.90
	sentry.rotation.y = atan2(inward.x,inward.z)
	sentry.scale = Vector3.ONE*0.59
	holder.add_child(sentry)
	var anim := AnimationPlayer.new()
	sentry.add_child(anim)
	anim.add_animation_library(&"watch",CLIPS)
	anim.play(&"watch/Idle_A")
	anim.advance(0)
	anim.pause()

func _build_desk() -> void:
	seal = Fit.post(self, BOX, "阅读教官封条 · 拨动铜锁", _lock)
	Fit.cabinet(seal)
	Fit.tag(seal,Vector3(0,2.37,-0.35),"教官封条 · 铜锁")
	var art := preload("res://scenes/dungeon/almsyone_visuals.gd").new()
	var fixtures := StaticBody3D.new()
	fixtures.add_to_group("camera_occluders")
	add_child(fixtures)
	art.add_model(fixtures,preload("res://assets/dungeon/almsyone/SM_WeaponRack.glb"),"ReserveArms",Transform3D(Basis(Vector3.UP,-PI/2),Vector3(32.15,0,-23)),"weapon_rack")
	art.add_model(fixtures,preload("res://assets/dungeon/almsyone/SM_Bench.glb"),"WatchBench",Transform3D(Basis.IDENTITY,Vector3(27,0,-17.45)),"bench")
	art.add_model(fixtures,preload("res://assets/dungeon/almsyone/SM_Bookshelf.glb"),"Roster",Transform3D(Basis.IDENTITY,Vector3(19.34,0,-29.23)),"shelf")
	art.add_model(seal,preload("res://assets/dungeon/almsyone/SM_Scroll.glb"),"Warrant",Transform3D(Basis(Vector3.UP,0.25),Vector3(0,1.4,0)))
	for side in [-1,1]:
		Fit.bar(self,Vector3(23+0.82*side,1.58,-28.95),Vector3(0.16,3.16,0.18),Color("4c3326"))
		Fit.bar(self,Vector3(23+0.82*side,0.23,-28.95),Vector3(0.45,0.46,0.45),Fit.IRON)
	Fit.bar(self,Vector3(23,3.08,-28.95),Vector3(2.21,0.19,0.23),Color("61402b"))
	bell = Node3D.new()
	add_child(bell)
	bell.position = Vector3(23,2.9,-28.95)
	Fit.disc(bell,Vector3(0,-0.4,0),0.31,0.8,Fit.BRASS)
	Fit.disc(bell,Vector3(0,-0.73,0),0.46,0.17,Fit.GOLD)
	Fit.disc(bell,Vector3(0,-0.84,0),0.09,0.28,Fit.IRON)
	_build_tablets()

func _build_tablets() -> void:
	names = Fit.post(self,PLAQUES,"拓补撤令 · 选定收令人",_read_names,1.93)
	Fit.solid(names,Vector3(7.14,2.5,.30))
	Fit.bar(names,Vector3(0,1.25,-.1),Vector3(7.14,2.50,.22),Color("503628"))
	for y in [.05,.98,2.48]:
		Fit.bar(names,Vector3(0,y,.06),Vector3(7.24,.07,.1),Fit.BRASS)
	Fit.tag(names,Vector3(0,3.34,0),"轮值铭牌 · 拓印位")
	# 下排九名近卫，上排三名教官。拓印台单独占中间，不在翻牌时替玩家选人。
	for i in 9:
		var p := Vector3((i-4)*.76,.51,.06)
		Fit.bar(names,p,Vector3(.57,.73,.11),Fit.BRASS)
		for mark in range(i%3+1):
			Fit.bar(names,p+Vector3((mark-1)*.106,0,.08),Vector3(.036,.24,.03),Fit.IRON)
	Fit.bar(names,Vector3(0,1.66,.10),Vector3(1.12,1.14,.17),Fit.IRON)
	Fit.bar(names,Vector3(0,1.66,.20),Vector3(.86,.89,.04),Color("ead2a7"))
	Fit.tag(names,Vector3(0,1.72,.28),"拓印").font_size=29
	for i in 3:
		var x: float=[-2.88,-1.48,1.65][i]
		var site := Fit.post(names,Vector3(x,0,.36),"翻看%s牌 · %s"%["甲乙丙"[i],CANDIDATES[i]],_flip.bind(i),1.82)
		tablets.append(site)
		var card := Node3D.new()
		site.add_child(card)
		backs.append(card)
		card.position.y=1.71
		Fit.bar(card,Vector3.ZERO,Vector3(1.1,1.2,.09),Fit.BRASS)
		var title:=Fit.tag(card,Vector3(0,.04,.064),"北门教官\n%s · %s"%["甲乙丙"[i],CANDIDATES[i]])
		title.name="Front"
		title.font_size=24
		title.pixel_size=.0078
		title.billboard=BaseMaterial3D.BILLBOARD_DISABLED
		var soot:=Fit.bar(card,Vector3(.01,.03,-.064),Vector3(1.06,.16,.018),Color("2d2320"))
		soot.rotation.z=-.17
		for slot in 3:
			var sx: float=.32-slot*.32
			var notch:=Vector3(sx,.04,-.09)
			Fit.bar(card,notch,Vector3(.206,.71,.03),Fit.IRON)
			if i==0 and slot==2: continue
			Fit.bar(card,notch+Vector3(0,0,-.02),Vector3(.053,.59,.024),Fit.GOLD if i==2 else Color("af8962"),.6 if i==2 else 0.)
			if i!=2:
				Fit.bar(card,notch+Vector3(0,-.17*sx,-.045),Vector3(.195,.16,.015),Color("2d2320"))
		Fit.tag(site,Vector3(0,2.61,0),"%s · %s"%["甲乙丙"[i],CANDIDATES[i]]).font_size=24

func _flip(i: int) -> void:
	if penalty and not names.enabled and not named: return
	var id := "watch_plate_"+str(i)
	if verified[i]:
		if story: story.inspect(id)
		return
	verified[i]=true
	var title := "%s牌 · %s"%["甲乙丙"[i],CANDIDATES[i]]
	tablets[i].label="复核"+title
	var plate := backs[i]
	var spin:=plate.create_tween().set_trans(Tween.TRANS_SINE)
	spin.tween_property(plate,"position:z",.42,.17)
	spin.tween_property(plate,"rotation:y",PI,.37)
	spin.tween_property(plate,"position:z",0.,.19)
	if story: story.note(id,"北门教官 · "+title,INSCRIPTIONS[i])
	world.progression_feedback.emit(title+"　"+INSCRIPTIONS[i]+"　（已记入手记）")

func _build_ash() -> void:
	var puzzle: Node3D = world.get_node("RunePuzzle")
	puzzle.compartment_opened.connect(_map)
	var base: Node3D = puzzle.get_node("RewardChest")
	base.get_node("Base").hide()
	base.get_node("Lock").hide()
	base.get_node("LidPivot/Lid").hide()
	Fit.disc(base,Vector3(0,0.35,0),0.71,0.71,Fit.IRON)
	Fit.disc(base,Vector3(0,0.70,0),0.85,0.16,Fit.BRASS)
	Fit.disc(base,Vector3(0,0.80,0),0.71,0.08,Color("80665d"))
	Fit.bar(base.get_node("LidPivot"),Vector3(0,-0.43,1.16),Vector3(0.82,0.41,0.1),Fit.BRASS)
	for i in 8:
		Fit.disc(base,Vector3(cos(i*2.1)*0.46,0.85,sin(i*2.1)*0.44),0.04,0.025,Color("ff682b"),1.6)
	ash = Node3D.new()
	base.add_child(ash)
	ash.hide()
	for dx in [-0.24,0.25]:
		Fit.bar(ash,Vector3(dx,0.043,1.42),Vector3(0.09,0.026,1.68),Fit.GOLD,0.75)

func _speak() -> void:
	if story:
		story.choose("第十二岗","交接簿翻在最后一页。十二个名字下有一行小字。\n「口令说灯安。灯没有亮。」\n"+("灯焰已定。骸骨侧耳等着。" if lit else "灯罩里有灰，灯芯还在。"),
			["报口令「灯安」","报口令「撤岗」","挑战巡守，夺取腰牌（战斗）"] if lit else ["用火种点亮岗灯","报口令「灯安」","报口令「撤岗」","挑战巡守，夺取腰牌（战斗）"],_respond)
	elif not lit:
		_answer(0)
	else:
		_answer(1)

func _respond(index: int) -> void:
	if index >= 0: _answer(index + int(lit))

func _answer(index: int) -> void:
	if index < 0 or patrol or not station.enabled: return
	if index == 0:
		lit = true
		flame.show()
		wick.text = "十二岗 · 待报口令"
		world.progression_feedback.emit("第十二座岗灯亮了。再按 %s 报今夜口令。" % Keys.key("interact"))
		return
	if index == 1 and lit:
		station.enabled = false
		world._progress.activate_room(&"l1_badge")
	elif index == 3:
		station.enabled = false
		patrol = true
		world.reveal_guard_detail(&"l1_crossroads")
		wick.text = "巡守应战"
		world.progression_feedback.emit("巡守拔剑，远处两名哨兵举起了弩。留意脚下红线。")
	else:
		world.progression_feedback.emit("灯还没亮，先点亮第十二座岗灯。" if not lit else "听听交接簿里那声口令。灯亮后，该报平安了。")

func badge() -> void:
	wick.text = "交岗完成"
	var line := "腰牌已收好，东侧值房查验撤令。"
	if player.character_id == "iron": line = "这是我的岗。\n"+line
	if story: story.note("watch_badge","近卫腰牌",line)
	world.progression_feedback.emit(line)

func _lock() -> void:
	if not world._progress.is_complete(&"l1_badge"): return
	desk.open("lock",_take_order,story)

func _take_order() -> void:
	if not world._progress.activate_room(&"l1_order"): return
	seal.enabled = false
	seal.get_node("Warrant").hide()
	seal.create_tween().tween_property(seal.get_node("IronLid"),"rotation:x",-1.28,.49).set_trans(Tween.TRANS_SINE)
	if not player.get_node("ItemInventory").grant_reward("watch:order",{preload("res://data/item_catalog.gd").HEALTH_POTION:1}):
		var bottle := preload("res://scenes/items/HealthPotion.tscn").instantiate()
		add_child(bottle)
		bottle.position = BOX+Vector3(-1.4,0.05,0)
	if story: story.note("watch_order","撤令 · 收令人烧毁","北门诸卫，见令撤岗。收令人一栏已烧穿，可去值房墙边核对轮值铭牌。")
	world.progression_feedback.emit("撤令已取出。北门放行，可先到墙边核对教官姓名。")

func _read_names() -> void:
	if not world._progress.is_complete(&"l1_order"):
		world.progression_feedback.emit("十二块铭牌中有三块刻着「北门教官」。先打开值房的铁匣。")
		return
	if story:
		var missing:=PackedStringArray()
		if not story.evidence.get("castle_board",{}).get("read",false): missing.append("入口大厅《动员令》的落款")
		if not story.evidence.get("courtyard",{}).get("read",false): missing.append("中庭《交接簿》的轮值记录")
		for i in 3:
			if not verified[i]: missing.append("甲乙丙"[i]+"牌背面")
		if not missing.is_empty():
			world.progression_feedback.emit("补名还要核对"+"、".join(missing)+"。也可先持撤令进北门。")
			return
		var options := ["甲 · 陆恪","乙 · 严衡","丙 · 沈崇"]
		if not penalty: options.append("挑战铜甲守卫（可选战斗）")
		story.choose("北门教官 · 拓补收令人","撤令上的姓名烧毁了。三个人都挂过教官的牌子，谁在熄灯那晚当值？\n\n翻看手记，对照动员令的日期、交接簿的轮值规定和三块铜牌背面的刀痕。",options,_name)
	else:
		_name(1)

func _name(index: int) -> void:
	if index < 0 or named or not names.enabled: return
	if index == 1:
		named = true
		names.enabled = false
		var line := "收令人，严衡。等他举剑敬礼时按 %s 交令。" % Keys.key("interact")
		if player.character_id == "iron": line = "严衡……是我的教官。"+line
		if story: story.note("watch_signed","补全后的撤令",line)
		world.progression_feedback.emit(line)
	elif index == 3 and not penalty:
		penalty = true
		names.enabled = false
		var guard: Node3D = world.get_node("BronzeGuard")
		world.reveal_guard_detail(&"copper_guard")
		var figure: Node3D=guard.get_node("Visuals")
		var rest:=figure.position
		figure.position+=Vector3(0,1.27,-.65)
		figure.create_tween().tween_property(figure,"position",rest,.54).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN)
		world.progression_feedback.emit("铜甲守卫接受挑战，三名近卫随他列阵。")
	else:
		world.progression_feedback.emit("刻痕与值班时间对不上。再核一次交接簿。")

func _salute(_message: String, boss: Node3D) -> void:
	salute.visible = boss.state == boss.State.RECOVER
	hand.visible = not salute.visible
	if salute.visible:
		sword.global_position = hand.global_position
		sword.rotation.y = boss.get_node("Visuals").rotation.y
		sword.rotation.z = -0.15
		sword.rotation.x = -1.12
		sword.create_tween().tween_property(sword,"rotation:x",0.0,0.34).set_trans(Tween.TRANS_SINE)

func _release() -> void:
	if not named:
		world.progression_feedback.emit("遗迹守门者「这不是给我的。」")
		return
	# accept_order 同步触发战斗结束，战后记录必须在信号发出前就能辨别交令路线。
	var prior:=handed_over
	handed_over=true
	if world.get_node("RuinGatekeeper").accept_order():
		world.progression_feedback.emit("遗迹守门者「命令……现在到了。」")
	else:
		handed_over=prior

func _map() -> void:
	var line := "押运路线图上，103 号车原定走三号道。残损封条落款「近卫值房」。"
	if player.character_id == "astra": line = "漏下了一粒火星，那是我的火。\n"+line
	if story:
		story.grant_token("convoy_map")
		story.note("watch_route","押运路线图 · 103 号车",line)
	world.progression_feedback.emit(line)
