extends "res://scenes/dungeon/depths/depths.gd"
const Works = preload("res://scenes/dungeon/level06/works.gd")
const SAFE := [Vector2(32,-1.8),Vector2(42,-4.5),Vector2(42,4.5)]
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
	Works.new().build(self)
	lock_c = slab(Vector2(12.2,0),Vector2(0.28,9.3),1.4,BRASS,-3)
	lock_d = slab(Vector2(30,0),Vector2(0.32,5.25),1.5,BRASS,-3)
	hatch = slab(Vector2(-17,7),Vector2(4,0.45),1.42,BRASS)
	safe_lamp = lantern(Vector2(-17,0),BLUE,2.0)
	safe_lamp.hide()
	sign_at("接 应 井",Vector2(-17,0),2.35)
	station("ledger",Vector2(-18.6,-3.9),"翻开交接表")
	sign_at("交接表",Vector2(-18.6,-3.9),0.76)
	station("valve",Vector2(27,0),"泄压，升起压模")
	valve = group_at(Vector2(27,0))
	Art.rod(valve,Vector3.ZERO,Vector3.UP,0.29,mat(BRASS))
	Art.ring(valve,Vector3.UP*1.1,0.69,0.12,mat(FIRE,true))
	for i in 3:
		Art.box(valve,Vector3.UP*1.1,Vector3(1.37,0.1,0.1),mat(BRASS)).rotation.y = i*PI/3
	sign_at("泄 压 阀",Vector2(27,0),1.95)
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
	enemy("smelter","铸夜工",Vector2(20,-4),5)
	enemy("slag","炉渣兽",Vector2(26,3),5)
	enemy("furnace","吞光夜炉",Vector2(47,0),26,true)
	player.died.connect(_on_death)
	$Camera3D.reset_follow()

func _on_death() -> void:
	if escort and not received: rail_x = 0.0 if crossed else 10.0

func protected_at(p: Vector2) -> bool:
	for lamp in SAFE:
		if p.distance_to(lamp) <= 2.45: return true
	return false

func advance(delta: float) -> void:
	var p := here()
	if not feeding and p.x >= 14:
		feeding = true
		lock_c.position.y = 0.7
		actors[0].wake()
		actors[1].wake()
	if vented:
		if not boss.awake and p.x > 31.4:
			lock_d.position.y = 0.75
			boss.wake()
		if not returning:
			hazard.position.z = 4.3*sin(elapsed*(1.65 if boss.phase == 2 else 0.8))
			if absf(p.x-35)<0.95 and absf(p.y-hazard.position.z)<3.9 and not protected_at(p): burn()
	if returning:
		for i in arrows.size():
			if arrows[i].rotation.y == 0.0 and elapsed-stopped_at >= (arrows.size()-i)*0.105:
				arrows[i].rotation.y = PI
				for piece in arrows[i].get_children(): piece.material_override = mat(BLUE,true)
		if escort and not received: guide(p,delta)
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
	match id:
		"ledger": return not in_combat()
		"valve": return cleared and not vented
		"dock": return returning and not escort
	return false

func use_fixture(id: String) -> void:
	if not can_use(id): return
	match id:
		"ledger": read("field_note_6")
		"valve":
			vented = true
			valve.create_tween().tween_property(valve,"rotation:y",PI,0.55)
			press.get_child(0).disabled = true
			# 高位缩进，保留模具，不遮住镜头下的通道。
			press.create_tween().tween_property(press,"position:y",4.2,0.62)
			press.create_tween().tween_property(press,"scale",Vector3.ONE*0.56,0.62)
			progression_feedback.emit("压模已升起。躲开翻涌的紫红伤夜，青灯下安全。")
		"dock":
			escort = true
			socket.hide()
			dock_label.hide()
			rail_light.show()
			rail_light.position.x = rail_x
			progression_feedback.emit("走在光的西面引它回井。栅栏透光，料斗会挡住光丝。")

func actor_down(actor: CharacterBody3D) -> void:
	if actor != boss and not (actors[0].is_dead() and actors[1].is_dead()): return
	if story != null:
		story.after_battle("D" if actor == boss else "C", _release_room.bind(actor))
	else:
		_release_room(actor)

func _release_room(actor: CharacterBody3D) -> void:
	if actor == boss:
		returning = true
		stopped_at = elapsed
		lock_d.position.y = -3
		hazard.hide()
		fire_core.hide()
		socket.show()
		Art.rod(hall,Vector3(47,0,0),Vector3(47,0.32,0),1.9,mat(INK))
		Art.ring(hall,Vector3(47,0.35,0),1.75,0.08,mat(BRASS))
		dock_label = sign_at("接回记忆",Vector2(13.6,0),2.24,BLUE)
	elif actors[0].is_dead() and actors[1].is_dead():
		cleared = true
		lock_c.position.y = -3
		progression_feedback.emit("投料台安静了。东侧压模旁的轮阀可以泄压。")

func half_phase() -> void:
	boss.state_changed.emit("炉潮加速")

func get_campaign_objectives() -> Dictionary:
	var tasks: Array[Dictionary] = [
		task("feed","沿检修道往东，清理投料台","穿过铁栅外的走道。绕矿车避开铸夜工。",cleared,Vector2(21,0),"投料台"),
		task("vent","转动东侧泄压阀","站到压模前的橙色轮阀旁按 E。",vented,Vector2(27,0),"泄压阀"),
		task("furnace","关停东侧吞光夜炉","避开紫红流纹和红圈，青色检修灯可以避险。",returning,Vector2(47,0),"炉口"),
		task("dock","回到投料台接回记忆","沿反向轨灯向西，在停靠灯旁按 E。",escort,Vector2(13.6,0),"停靠灯"),
		task("guide","引光向西回到接应井",reason if reason != "" else "贴近光，向西走。铁栅透光，利用检修桥换边。",received,Vector2(rail_x,0),"轨上记忆"),
		task("shaft","去接应井南侧下行","踏进井口，带着断管寻找守灯人。",finished,Vector2(-17,11),"下行井")]
	return {"tasks":tasks,"chapter":"轨道里的名字","ending":"井下有人回应"}

func get_map_snapshot(status: Dictionary) -> Dictionary:
	var map := super(status)
	map.locks = [{"point":Vector2(30,0),"open":vented,"name":"压模","reason":"清场后泄压"},{"point":Vector2(-17,7),"open":door_open,"name":"下行井","reason":"接回名字"}]
	return map

func get_completion_snapshot() -> Dictionary:
	return {"puzzle_name":"隔栅引光","puzzle_solved":received,"reward_name":"断裂的引管","reward_claimed":received}

func get_route_reference() -> Dictionary:
	return {"title":"深渊兵工厂 · 检修守则","body":"沿两侧检修道东行，清理投料台，在压模前按 E 泄压。青灯下可以避开伤夜和炉潮。\n\n炉停后沿轨灯向西。铁栅透光，实心料斗会截断光丝。走在光点西侧，别跑出牵引距离。若光点停住，回到它旁边，或从桥上换边。\n\n只有记忆到站，接应井南边的下行井才会开启。"}
