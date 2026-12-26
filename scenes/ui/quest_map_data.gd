extends RefCounted
## Physical floor plans and the journal's current location. Never executes a task.
const TIDE = preload("res://scenes/dungeon/level03/tide_layout.gd")
const OBSERVATORY = preload("res://scenes/dungeon/level04/observatory_plan.gd")
const FOURTH = preload("res://scenes/dungeon/level04/observatory_floor_map.gd")

static func clean_name(value: String) -> String:
	var parts := value.split(" · ",true,1)
	return parts[1] if parts.size() == 2 and parts[0].length() == 1 else value

const SAFETY = preload("res://scripts/integration/run_safety.gd")
const Keys = preload("res://scripts/integration/game_controls.gd")
const MINE_ROOMS := {"Arrival":"A","Hub":"B","Relay":"C","Antechamber":"D","Boss":"E","Exit":"F","Archive":"G","Vault":"H"}

static func read(world: Node3D, status: Dictionary, level: int) -> Dictionary:
	var map := _read(world,status,level)
	var target: Dictionary = map.get("target",{})
	var best := INF
	var destination := ""
	for room in map.rooms:
		var id: String = str(room.id)
		var letter: String = SAFETY.CASTLE.get(id,id) if level == 1 else (MINE_ROOMS.get(id,id) if level == 2 else id)
		room.letter = letter
		var plain := clean_name(str(room.name)).trim_prefix(letter+" ").trim_prefix("支线 · ")
		room.name = letter+" "+plain
		if map.location == plain or map.location == room.name or str(map.location) == letter+" · "+plain:
			map.location = room.name
		if target.has("point"):
			var bounds := Rect2(room.bounds)
			var p: Vector2 = target.point
			var dist := p.distance_squared_to(p.clamp(bounds.position,bounds.end))
			if dist < best:
				best = dist
				destination = room.name
	if not target.is_empty():
		if target.get("id","") == "wings": destination = "E 曝光记录室 / F 折光栈道"
		var previous: String = target.get("name","")
		if destination != "": target.name = destination
		target.action = Keys.text(target.get("action",""))
		target.place = location(target,destination,map.rooms)
		var feature := previous.get_slice(" · ",1) if previous.contains(" · ") else previous
		if feature != "" and not target.place.contains(feature) and feature != target.action and not feature.contains("/") and feature.length() <= 8:
			target.place += " · "+feature
		target.key = Keys.key(action_for(target.action))
	return map

static func action_for(action: String) -> String:
	for term in ["击","清理","清除","守卫","消灭","打败","压制","战胜"]:
		if action.contains(term): return "attack"
	for term in ["前往","穿过","进入","抵达","走到","沿","通过","返回","越过","离开"]:
		if action.begins_with(term): return "open_map"
	return "interact"

static func location(target: Dictionary, destination: String, rooms: Array) -> String:
	if target.get("id","") == "nest": return "C 导能回廊 · 西南角 · 线路板旁的幼蛛巢"
	var orientation := "中央"
	for r in rooms:
		if r.name != destination or not target.has("point"): continue
		var bounds := Rect2(r.bounds)
		var v: Vector2 = (target.point - bounds.get_center()) / bounds.size
		orientation = ("东" if v.x > .12 else ("西" if v.x < -.12 else "")) + ("南" if v.y > .12 else ("北" if v.y < -.12 else ""))
		if orientation == "": orientation = "中央"
		elif orientation.length() == 1: orientation += "侧"
		else: orientation += "角"
		break
	var landmarks := {"guard":"第十二岗灯","order":"值房铁匣","courtyard":"交接簿","relay":"导能核心","survey":"岩芯灯","dispatch":"三只档案匣","switch":"三道车辙","l2_boss":"坡轨与车闸","l2_hub":"矿车旁","l2_relay":"幼蛛巢","l2_antechamber":"道岔旁","battle_G":"双灯之间的金框王冠","well":"西壁水线","lamp":"第九层砖","echo_ritual":"门鼓与宴案","echo_lesson":"传烛印","verdict":"王座右侧碎冠","royal_score":"五盏灯","wheel":"工号闸","furnace":"发亮的炉眼","refuge":"四处灯龛","tune":"联调台","gate":"出口闸门","calibrated":"曝光柜","exit":"出口","charge":"蓄能器","control":"潮位总控"}
	var landmark: String = landmarks.get(target.get("id",""),"")
	return destination+" · "+orientation+(" · "+landmark if landmark != "" else "")

static func _read(world: Node3D, status: Dictionary, level: int) -> Dictionary:
	if world.has_method("get_map_snapshot"):
		return world.get_map_snapshot(status)
	if level == 4:
		var snapshot: Dictionary = FOURTH.read(world)
		snapshot.target = goal(world,status,level)
		return snapshot
	var player: Node3D = world.get_node("Player")
	var rooms: Array[Dictionary] = []
	var paths: Array[Dictionary] = []
	var locks: Array[Dictionary] = []
	if level == 3:
		for id in TIDE.ROOMS:
			var node: Node3D = world.get_node("Rooms/"+String(id))
			rooms.append({"id":String(id),"name":TIDE.ROOM_NAMES[id],"bounds":node.get_world_bounds(),"visited":id in world._visited,"optional":id == &"H"})
		for id in TIDE.ROUTES:
			var barrier: Node3D = world.get_node_or_null("Barriers/"+String(id))
			var opened: bool = barrier.is_open() if barrier != null and barrier.has_method("is_open") else (not barrier.get_node("View").visible if barrier != null else true)
			for rect: Rect2 in TIDE.ROUTES[id]: paths.append({"id":String(id),"bounds":rect,"open":opened,"optional":id in [&"FH",&"ID"]})
		for group in [world.get_node("Barriers"),world.get_node("CombatGates")]:
			for gate in group.get_children():
				var opened: bool = gate.is_open() if gate.has_method("is_open") else not gate.get_node("View").visible
				locks.append({"point":_point(gate),"open":opened})
	else:
		for region in world.get_node("Regions").get_children():
			# Do not reveal the castle's concealed corridor or reward room early.
			if not region.visible: continue
			if not region.exploration_room:
				paths.append({"id":String(region.name),"bounds":region.get_world_bounds(),"open":true,"optional":region.optional_branch})
			else:
				var visited: bool = world._visited.has(region.name) if level == 1 else world._visited.has(world._room_ids.get(region,&""))
				rooms.append({"id":String(region.name),"name":clean_name(region.display_name),"bounds":region.get_world_bounds(),"visited":visited,"optional":region.optional_branch})
		for gate in world.get_node("Gates").get_children(): locks.append({"point":_point(gate),"open":gate.is_open()})
		if level == 1: locks.append({"point":_point(world.get_node("ExitGate")),"open":world.is_exit_open()})
	var target := goal(world,status,level)
	var bounds := Rect2(_point(player),Vector2.ONE)
	var location := "连接通道"
	for room in rooms:
		bounds = bounds.merge(room.bounds)
		if room.bounds.has_point(_point(player)): location = room.name
	for path in paths: bounds = bounds.merge(path.bounds)
	return {"rooms":rooms,"paths":paths,"locks":locks,"player":_point(player),"location":location,"target":target,"bounds":bounds.grow(3),"observatory":level == 4}

static func goal(world: Node3D, status: Dictionary, level: int) -> Dictionary:
	if status.is_empty() or status.get("complete",false): return {}
	var task: Dictionary = status.get("focus",status.tasks[status.current])
	var id: String = task.id
	if task.has("point"):
		return {"id":id,"name":task.get("place",task.title),"point":task.point,"action":task.title,"quantity":"%d/%d" % [task.get("count",0),task.get("total",1)]}
	var destinations: Dictionary
	if level == 4:
		if id == "wings":
			return {"id":id,"name":"曝光记录室 / 折光栈道","point":OBSERVATORY.CENTERS.E,"action":FOURTH.chinese_references(task.target),"quantity":"任选先后","markers":[{"id":"E","name":OBSERVATORY.NAMES.E,"point":OBSERVATORY.CENTERS.E},{"id":"F","name":OBSERVATORY.NAMES.F,"point":OBSERVATORY.CENTERS.F}]}
		var room: String = {"combat_B":"B","calibrated":"E","combat_F":"F","combat_H":"H","combat_I":"I","gate":"J","lift":"J","exit":"J"}.get(id,"")
		if room.is_empty(): return {}
		var point: Vector2 = OBSERVATORY.CENTERS[room]
		if id == "calibrated": point = _point(world.get_node("Stations/p_safe"))
		elif id == "gate": point = _point(world.layout._gates.IJ)
		elif id == "exit": point += Vector2(0,-1.8)
		return {"id":id,"name":OBSERVATORY.NAMES[room],"point":point,"action":FOURTH.chinese_references(task.title),"quantity":"%d/%d" % [task.count,task.total]}
	elif level == 1:
		destinations = {"courtyard":["Regions/Crossroads","回廊中庭"],"guard":["Regions/Crossroads","回廊中庭"],"hall":["Regions/BossArena","守门者大厅"],"boss":["Regions/BossArena","守门者大厅"],"gate":["ExitGate","守门者大厅 · 出口闸门"],"exit":["ExitTrigger","北门矿道"]}
	elif level == 2:
		destinations = {"hub_arrival":["Regions/Hub","分流中庭"],"hub":["Regions/Hub","分流中庭"],"relay_arrival":["Regions/Relay","导能回廊"],"relay_guards":["Regions/Relay","导能回廊"],"relay":["Devices/Relay","导能回廊 · 导能核心"],"ante_arrival":["Regions/Antechamber","共鸣前厅"],"ante":["Regions/Antechamber","共鸣前厅"],"boss_arrival":["Regions/Boss","巨蝎大厅"],"boss":["Regions/Boss","巨蝎大厅"],"gate":["Gates/BossNorth","巨蝎大厅 · 北侧出口闸门"],"exit":["ExitArea","出口"]}
	else:
		destinations = {"control":["Stations/tide","中央潮井 · 潮位总控"],"c_guards":["Rooms/C","沉沙库"],"conductor":["Stations/conductor","沉沙库 · 导体托架"],"east":["Stations/director","折流廊 · 折流导向台"],"high":["Stations/tide","中央潮井 · 潮位总控"],"e_guards":["Rooms/E","浮栈战区"],"f_guards":["Rooms/F","蓄能工房"],"charge":["Stations/charge","蓄能工房 · 蓄能器"],"highwalk":["Stations/highwalk","蓄能工房 · 维修手柄"],"low":["Stations/tide","中央潮井 · 潮位总控"],"west":["Stations/director","折流廊 · 折流导向台"],"release":["Stations/release","干涸维修井 · 泄压装置"],"g_guards":["Rooms/G","中心闸庭"],"gate":["Barriers/GJ","远航出口 · 闸门"],"exit":["Rooms/ExitTrigger","远航出口"],"lower_first":["Stations/tide","中央潮井 · 潮位总控"]}
	if level == 3:
		destinations["i_guards"] = ["Rooms/I","干涸维修井"]
	if not destinations.has(id): return {}
	var entry: Array = destinations[id]
	var node: Node3D = world.get_node_or_null(entry[0])
	return {"id":id,"name":entry[1],"point":_point(node),"action":task.title,"quantity":"%d/%d" % [task.count,task.total]} if node != null else {}

static func _point(node: Node3D) -> Vector2:
	return Vector2(node.global_position.x,node.global_position.z)
