extends "res://scenes/dungeon/depths/depths.gd"
const Keys = preload("res://scripts/integration/game_controls.gd")
const Works = preload("res://scenes/dungeon/level06/works.gd")
const SAFE := [Vector2(32,-1.8),Vector2(42,-4.5),Vector2(42,4.5)]
var cycle := preload("res://scenes/dungeon/level06/foundry_cycle.gd").new()
var press: StaticBody3D
var lock_c: StaticBody3D
var lock_d: StaticBody3D
var hatch: StaticBody3D
var arrows: Array[Node3D] = []
var rail_light: Node3D
var tether: MeshInstance3D
var dock_label: Label3D
var caption: Label3D
var valve: Node3D
var hazard: Node3D
var safe_lamp: Node3D
var socket: Node3D
var fire_core: Node3D
var feeding := false
var cleared := false
var vented := false
var returning := false
var escort := false
var rail_x := 10.0
var crossed := false
var received := false
var stopped_at := 0.0
var reason := ""

func _ready() -> void:
	names = {"A":"接应井","B":"双侧检修道","C":"投料台","D":"吞光夜炉","E":"下行井"}
	zones = {"A":Rect2(-22,-7,10,14),"B":Rect2(-12,-4.8,24,9.6),"C":Rect2(12,-10.5,18,21),"D":Rect2(30,-12,28,24),"E":Rect2(-21,7,8,8)}
	names.merge({"F":"工号闸室","G":"炉壁敲击室","H":"工人宿舍","I":"设计图室","J":"渣池"})
	zones.merge({"F":Rect2(-8,4.8,16,11.2),"G":Rect2(-8,-19,16,14.2),"H":Rect2(-22,-18,10,11),"I":Rect2(12,-23,18,12.5),"J":Rect2(12,10.5,18,13)})
	Works.new().build(self)
	var beacons := [Vector3(-20.8,0,3.1), Vector3(-10.8,0,-3.86), Vector3(14,0,8.9), Vector3(31.8,0,6.8)]
	for i in beacons.size():
		preload("res://scenes/dungeon/early/fittings.gd").way_lamp(hall,beacons[i],i+1)
	lock_c = slab(Vector2(12.2,0),Vector2(0.28,9.3),1.4,BRASS)
	lock_d = slab(Vector2(30,0),Vector2(0.32,5.25),1.5,BRASS)
	hatch = slab(Vector2(-17,7),Vector2(4,0.45),1.42,BRASS)
	safe_lamp = lantern(Vector2(-17,0),BLUE,2.0)
	safe_lamp.hide()
	sign_at("接 应 井",Vector2(-17,0),2.35)
	station("ledger",Vector2(-18.6,-3.9),"翻开交接表")
	sign_at("交接表",Vector2(-18.6,-3.9),0.76)
	station("valve",Vector2(27,0),"冠片授权 · 翻看手册")
	valve = group_at(Vector2(27,0))
	Art.rod(valve,Vector3.ZERO,Vector3.UP,0.29,mat(BRASS))
	Art.ring(valve,Vector3.UP*1.1,0.69,0.12,mat(FIRE,true))
	for i in 3:
		Art.box(valve,Vector3.UP*1.1,Vector3(1.37,0.1,0.1),mat(BRASS)).rotation.y = i*PI/3
	sign_at("王 族 授 权 纹",Vector2(27,0),2.83)
	station("dock",Vector2(13.6,0),"接住轨道里的名字",2.15)
	socket = lantern(Vector2(13.6,0),BLUE)
	socket.hide()
	for p in SAFE: lantern(p,BLUE,2.45)
	hazard = group_at(Vector2(35,0))
	for i in 9:
		var tooth := Art.box(hazard,Vector3(0,0.095,i*0.86-3.44),Vector3(1.65,0.11,0.14),mat(WOUND,true))
		tooth.rotation.y = -0.32 if i%2 else 0.32
	light(hazard,Vector3.UP,WOUND,3.4)
	fire_core = group_at(Vector2(47,0))
	Art.rod(fire_core,Vector3.ZERO,Vector3.UP*0.42,1.93,mat(INK))
	Art.ring(fire_core,Vector3.UP*0.42,1.76,0.086,mat(FIRE,true))
	light(fire_core,Vector3.UP*2.4,FIRE,7,4)
	rail_light = mote(Vector2(-10,0))
	rail_light.hide()
	tether = Art.box(hall,Vector3.ZERO,Vector3.ONE,mat(BLUE,true))
	tether.hide()
	caption = sign_at("",Vector2.ZERO,1.86,BLUE)
	enemy("smelter","铸夜工",Vector2(20,-4),Enemy.Motion.level_hp(4,6))
	enemy("slag","炉渣兽",Vector2(28,3),Enemy.Motion.level_hp(4,6))
	enemy("furnace","吞光夜炉",Vector2(47,0),26,true)
	add_child(cycle)
	cycle.build(self)
	player.died.connect(_on_death)
	$Camera3D.reset_follow()

func add_feed_support() -> void:
	for i in 2:
		var unit:=enemy("slag" if i else "smelter","炉渣兽" if i else "铸夜工",Vector2(16.,6.) if i else Vector2(24.,-7.),Enemy.Motion.level_hp(4,6))
		unit.set_meta("reinforcement",true)
		unit.cooldown=1.6+.6*i

func _platform_clear() -> bool:
	return actors.size()==5 and actors.all(func(unit): return unit.chief or unit.is_dead())

func _on_death() -> void:
	if escort and not received and not cycle.waiting: rail_x = 0.0 if crossed else 10.0

func protected_at(p: Vector2) -> bool:
	for lamp in SAFE:
		if p.distance_to(lamp) <= 2.45: return true
	return false

func advance(delta: float) -> void:
	var p := here()
	cycle.advance(delta,p)
	if not feeding and cycle.core and p.x >= 14 and actors.size()==5:
		feeding = true
		lock_c.position.y = 0.7
		for unit in actors:
			if not unit.chief: unit.wake()
	if vented:
		if cycle.labeled==3 and not boss.awake and p.x > 31.4:
			lock_d.position.y = 0.75
			boss.wake()
		if not returning and boss.awake:
			hazard.position.z = 4.3*sin(elapsed*(1.65 if boss.phase == 2 else 0.8))
			if absf(p.x-35)<0.95 and absf(p.y-hazard.position.z)<3.9 and not protected_at(p): burn()
	if returning:
		for i in arrows.size():
			if arrows[i].rotation.y == 0.0 and elapsed-stopped_at >= (arrows.size()-i)*0.105:
				arrows[i].rotation.y = PI
				for piece in arrows[i].get_children(): piece.material_override = mat(BLUE,true)
		if escort and not received:
			var before:=rail_x
			if not cycle.waiting: guide(p,delta)
			cycle.stop_at(before)
			if cycle.waiting:
				caption.text = cycle.fragment()+"   " + Keys.key("interact") + " · 呼唤"
				caption.position=Vector3(rail_x,2.28,0)
				caption.modulate=GOLD if sin(elapsed*9)>0 else BLUE
				reason=caption.text
				rail_light.position.x=rail_x+.055*sin(elapsed*38)
				tether.hide()
			else:
				caption.modulate=BLUE
		if received:
			rail_light.position.x = move_toward(rail_light.position.x,-17,delta*6)
			if p.distance_to(Vector2(-17,11)) < 2.15: finish()
	elif not feeding:
		# 去程，光点隔栅短暂同行，到北料斗前被截断。
		rail_light.visible = p.x > -13 and p.x < 10
		rail_light.position.x = clampf(p.x-0.75,-10,4 if p.y < 0 else 10)
		tether.visible = rail_light.visible and p.y < 0 and p.x < 5
		if tether.visible: trace(tether,rail_light.position,pos(p,1.1),0.026)
	rail_light.rotation.y += delta*1.9
	rail_light.position.y = 1.13+0.11*sin(elapsed*4.5)

func guide(p: Vector2,delta: float) -> void:
	var north := p.y < 0.0
	var blocked := (north and rail_x > 4.0 and rail_x <= 8.0) or (not north and rail_x > -8.0 and rail_x <= -4.0)
	var gap := p.distance_to(Vector2(rail_x,0))
	var before := reason
	reason = ""
	tether.show()
	var end := pos(p,1.12)
	if gap > 4.5:
		reason = "离远了 · 回到青光旁"
		tether.hide()
	elif blocked:
		reason = "料斗挡光 · 到另一侧"
		end = Vector3(rail_x,1.23,-1.02 if north else 1.02)
	elif rail_x == 0 and absf(p.y) < 1.8:
		reason = "桥下等你"
	elif p.x < rail_x:
		var next := move_toward(rail_x,p.x,delta*5.85)
		if rail_x > 8 and north: next = maxf(8,next)
		if rail_x > -4 and not north: next = maxf(-4,next)
		# 角色用离散步长移动，桥心和站台接受短于一只脚的偏差。
		if rail_x > 0 and next <= 0.24:
			crossed = true
			next = 0.0
		rail_x = -10.0 if next <= -9.76 else next
	rail_light.position.x = rail_x
	if tether.visible: trace(tether,rail_light.position,end,0.065 if blocked else lerpf(0.064,0.015,gap/4.5))
	caption.position = Vector3(rail_x,2.22,0)
	caption.text = reason
	if reason != before and reason != "": progression_feedback.emit(reason)
	if rail_x <= -10:
		received = true
		tether.hide()
		caption.hide()
		safe_lamp.show()
		if story != null:
			story.read_before_release("foundry_reply", _open_hatch)
		else:
			_open_hatch()

func _open_hatch() -> void:
	hatch.position.y = -3.0
	open_exit()

func can_use(id: String) -> bool:
	if in_combat() and id!="names" and not id.begins_with("cut"): return false
	match id:
		"ledger": return not in_combat()
		"valve": return cleared and not vented and not in_combat()
		"dock": return returning and not escort
	return cycle.can_use(id)

func use_fixture(id: String) -> void:
	if not can_use(id): return
	match id:
		"ledger": read("field_note_6")
		"dock":
			escort = true
			socket.hide()
			dock_label.hide()
			rail_light.show()
			rail_light.position.x = rail_x
			progression_feedback.emit("走在光的西面引它回井。栅栏透光，料斗会挡住光丝。")
		_: cycle.use(id)

func raise_press() -> void:
	vented = true
	valve.create_tween().tween_property(valve,"rotation:y",PI,0.55)
	press.get_child(0).disabled = true
	# 高位缩进，保留模具，不遮住镜头下的通道。
	press.create_tween().tween_property(press,"position:y",4.2,0.62)
	press.create_tween().tween_property(press,"scale",Vector3.ONE*0.56,0.62)
	progression_feedback.emit("压模已升起。躲开翻涌的紫红伤夜，青灯下安全。")

func furnace_locked() -> bool:
	return cycle.cuts<2 or (boss.phase==2 and cycle.window<=0)

func relief_delay() -> float: return cycle.saved*.32

func in_combat() -> bool:
	return super() or (cycle.battle!="" and cycle.encounters[cycle.battle].living_count()>0)

func retry_checkpoint(point: Vector3) -> Vector3:
	if cycle.battle!="":
		var room:String=cycle.battle
		var enc:Node=cycle.encounters[room]
		enc.withdraw()
		cycle.doors[room].position.y=-3.
		cycle.battle=""
	if not cleared and feeding:
		for unit in actors:
			if not unit.chief: unit.rest()
		feeding=false
		lock_c.position.y=-3.
	if boss.is_encounter_active():
		boss.rest()
		lock_d.position.y=-3.
	match zone_at(Vector2(point.x,point.z)):
		"I": return Vector3(21,.06,-13.)
		"C":
			if cleared: return Vector3(21,.06,0.)
		"H": return Vector3(-17,.06,-10.)
	return Vector3(-17,.06,3.)

func is_camera_target_relevant(actor: Node3D, target:Node3D) -> bool:
	if cycle.battle!="" and actor in cycle.encounters[cycle.battle].actors: return actor.is_encounter_active()
	return super(actor,target)

func actor_down(actor: CharacterBody3D) -> void:
	if actor != boss and not _platform_clear(): return
	if story != null:
		story.after_battle("D" if actor == boss else "C", _release_room.bind(actor))
	else:
		_release_room(actor)

func _release_room(actor: CharacterBody3D) -> void:
	if actor == boss:
		returning = true
		cycle.art.pressure.hide()
		if story: story.grant_token("broken_pipe")
		stopped_at = elapsed
		lock_d.position.y = -3
		hazard.hide()
		fire_core.hide()
		socket.show()
		Art.rod(hall,Vector3(47,0,0),Vector3(47,0.32,0),1.9,mat(INK))
		Art.ring(hall,Vector3(47,0.35,0),1.75,0.08,mat(BRASS))
		dock_label = sign_at("接回记忆",Vector2(13.6,0),2.24,BLUE)
	elif _platform_clear():
		cleared = true
		cycle.doors.J.position.y = -3
		lock_c.position.y = -3
		progression_feedback.emit("投料台安静了。东侧压模旁的轮阀可以泄压。")

func half_phase() -> void:
	boss.state_changed.emit("炉潮加速")

func get_campaign_objectives() -> Dictionary:
	var tasks: Array[Dictionary] = [
		task("call","听炉壁敲出的工号",("横移引兽撞柱或墙破甲。去北墙按 " + Keys.key("interact") + "，短响计数，长鸣为零。已应答 %d / 3。") % cycle.segment,cycle.segment==3,Vector2(0,-15.5),"炉壁敲击室"),
		task("shift","回接应井北侧查排班","北边桌上有排班表，东侧铺位旁有家书。",cycle.roster,Vector2(-16.3,-10.25) if cycle.has_shift else Vector2(-17,-14.35),"工人宿舍"),
		task("wheel","依排班转动工号闸","与敲击室相对。按排班开四闸，避开锈闸。已排空 %d / 4。" % cycle.opened,cycle.core,Vector2(0,12),"工号闸室"),
		task("feed","沿检修道往东，清理投料台","穿过铁栅外的走道。绕矿车避开铸夜工。",cleared,Vector2(21,0),"投料台"),
		task("vent","反向关停投料台","依手册逆向操作北侧夜层闸、星煤车与南侧引火槽。已完成 %d / 3。"%cycle.feed_step if cycle.authorized else ("带着冠片和阀芯在东侧轮阀按 " + Keys.key("interact") + "。"),vented,Vector2(27,0),"投料台"),
		task("pipes","阅读批注，给三管贴签","从投料台向北。观察管壁迹象，走到每根引管前按 " + Keys.key("interact") + " 挂牌。",cycle.labeled==3,Vector2(21,-19 if cycle.annotated else -16.5),"设计图室"),
		task("cut","断两管，留检修出口","看清压力表。回流未断，严禁封闭主井。",cycle.cuts==2,Vector2(39,-6.8 if cycle.cuts==0 else 6.8),"夜炉管路"),
		task("names","在东南检修灯唤名","按开闸顺序唤回四人。已唤回 %d / 4。"%cycle.saved,cycle.saved==4,Vector2(42,4.5),"检修灯"),
		task("furnace","攻击炉眼  %.1f 秒"%cycle.window if cycle.window>0 and not returning else "在检修灯唤回最后一人","错过暴露窗口，可随时回检修灯复呼。",returning,Vector2(47,0) if cycle.window>0 else Vector2(42,4.5),"炉口"),
		task("dock","回到投料台接回记忆","沿反向轨灯向西，在停靠灯旁按 " + Keys.key("interact") + "。",escort,Vector2(13.6,0),"停靠灯"),
		task("guide","引光向西回到接应井",reason if reason != "" else "贴近光，向西走。铁栅透光，利用检修桥换边。",received,Vector2(rail_x,0),"轨上记忆"),
		task("shaft","去接应井南侧下行","踏进井口，带着断管寻找守灯人。",finished,Vector2(-17,11),"下行井")]
	return {"tasks":tasks,"chapter":"轨道里的名字","ending":"井下有人回应"}

func get_map_snapshot(status: Dictionary) -> Dictionary:
	var map := super(status)
	for r:Dictionary in map.rooms:
		if r.id=="J": r.optional=true
		if r.id in ["G","H","F","C","I","J","D"]:
			r.done={"G":cycle.segment==3,"H":cycle.roster,"F":cycle.core,"C":vented,"I":cycle.labeled==3,"J":cycle.cleared.has("J"),"D":returning}[r.id]
	map.locks = [{"point":Vector2(12,0),"open":cycle.core,"name":"投料台","reason":"凭阀芯通过"},{"point":Vector2(30,0),"open":cycle.labeled==3,"name":"检修门","reason":"先辨明三管"},{"point":Vector2(-17,7),"open":door_open,"name":"下行井","reason":"接回名字"}]
	map.locks.append({"point":Vector2(21,10.5),"open":cleared and cycle.battle!="J","name":"渣池","reason":"清理投料台，读完交接记录" if not cleared else "击败焦铁骑士，读完签收单"})
	map.locks.append({"point":Vector2(21,-10.5),"open":vented,"name":"设计图室","reason":"反向关停投料台"})
	return map

func get_completion_snapshot() -> Dictionary:
	return {"puzzle_name":"隔栅引光","puzzle_solved":received,"reward_name":"断裂的引管","reward_claimed":received}

func get_route_reference() -> Dictionary:
	return {"title":"深渊兵工厂 · 检修守则","body":"去北侧听敲击，回宿舍读排班，再到南侧开四闸。反向停机后去投料台北侧辨管。青灯下可以避开伤夜和炉潮。\n\n炉停后沿轨灯向西。铁栅透光，实心料斗会截断光丝。从南侧出发，过桥换到北侧。光点发抖时按 " + Keys.key("interact") + "，按工号片段呼唤。若光点停住，回到它旁边，或从桥上换边。\n\n只有记忆到站，接应井南边的下行井才会开启。"}
