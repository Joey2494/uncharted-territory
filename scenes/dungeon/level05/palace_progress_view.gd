extends RefCounted
const Keys = preload("res://scripts/integration/game_controls.gd")
## 只读第五关状态。与共享任务栏、地图和结算同步，不在 UI 中解锁机关。

const Layout = preload("res://scenes/dungeon/level05/sunken_city_layout.gd")

static func objectives(world: Node3D) -> Dictionary:
	var tasks: Array[Dictionary] = [
		_battle(world, &"B", "清除前庭的宫灯侍女", "从搜救碑向北进入前庭，留意她举灯夺能。"),
		_task("lamp", "点亮前庭宫灯", "走近宫灯按 " + Keys.key("interact") + "，清场并点灯后开放东西两路。", world.lamp_lit, world.STATIONS[&"lamp"][0], "沉城前庭"),
		_task("score","去东侧救援龛翻看侍从日记","沿东侍从廊的帷影找到救援龛，读完日记即收录灯谱。西路宴厅可选。",world.ritual.score,Vector2(27.9,-.12),"救援龛"),
		_rehearse(world.lesson, "echo_lesson", "让残影和你一起传烛"),
		_rehearse(world.trial, "echo_ritual", "开宴，让残影留在宴案"),
		_battle(world, &"K", "清除祭灯所的宫卫和冠影", "%s侧已传来礼火。用它补亮入口西侧的灯可驱散冠影。" % world.trial.lit_side()),
		_task("royal_score","寝殿 · 压下四盏暗灯" if world.ritual.board.locked() else "寝殿 · 两拍残影接力点灯","对照手记中的侍从日记，真人和残影须各守一侧。五灯锁定后压下暗灯熄火栓。",world.ritual.done(),Vector2(0,-71.6),"寝殿"),
		_battle(world, &"G", "击碎王座前的日蚀王冠", "只打金框内的王冠。到南侧两盏宫灯旁按 " + Keys.key("interact") + " 补灯，双灯同亮时伤害翻倍。"),
		_task("verdict", "调查碎裂的日蚀冠", "走近王座右侧的碎冠，听国王和白鸦说完。", world.revelation_confirmed, world.STATIONS[&"verdict"][0], "王座厅"),
		_task("exit", "沿引管进入夜炉地缝", "王座北门开启后，循着仍在流动的光离开。", world.finished, Rect2(Layout.ROOMS[&"H"]).get_center(), "夜炉地缝"),
	]
	var result := {"tasks": tasks, "chapter": "追查夺光的王冠", "ending": "已抵达夜炉地缝"}
	if world.combat.active_room == &"O":
		result.focus = _battle(world,&"O","清除冠影巢","利用残柱切断冠影的视线。")
	if world.combat.active_room == &"G" and not world.ritual.faults.is_empty():
		result.focus = _task("restore","修复安神灯位","正中打灭，左右补亮。等王冠停止吸光再攻击。",false,_point(world.stations["ward"+str(world.ritual.faults[0])]),"王座厅")
	if world.get_current_room_id()==&"C" and not world.ritual.banquet:
		result.focus = _task("toast","找到第十三席","十二只杯子的微光指向空席。",false,Vector2(-18,6.8),"翻覆宴厅")
	if world.combat.active_room == &"C":
		result.focus = _battle(world, &"C", "击败凿井大臣", "绕开翻倒的长桌，等大臣出招后再还击。")
	return result

static func context(world: Node3D) -> Dictionary:
	var room: StringName = world.get_current_room_id()
	var cache_id: StringName = {&"F": &"cache", &"J": &"collection", &"L": &"store"}.get(room, &"")
	var claimed: Array[String] = []
	for id: StringName in world.claimed: claimed.append(String(id))
	if room == &"M" and world.trial.opened and not world.trial.cache_opened:
		return {"title": "首次送火成功可开储烬间", "progress": "可从门鼓旁鸣铃重排", "category": "支线任务",
			"is_optional": true, "completed": claimed}
	return {
		"title": "取用" + Layout.NAMES[room] + "的补给" if cache_id != &"" else "",
		"progress": "已取用" if world.claimed.has(cache_id) else "靠近箱子按 E",
		"category": "支线任务" if cache_id != &"" else "当前任务",
		"is_optional": cache_id != &"", "completed": claimed,
	}

static func map_snapshot(world: Node3D, status: Dictionary) -> Dictionary:
	var bounds := Rect2(Layout.ROOMS[&"A"])
	var rooms: Array[Dictionary] = []
	var paths: Array[Dictionary] = []
	var locks: Array[Dictionary] = []
	var devices: Array[Dictionary] = []
	var enemies: Array[Dictionary] = []
	for id: StringName in Layout.ROOMS:
		var rect := Rect2(Layout.ROOMS[id])
		bounds = bounds.merge(rect)
		var entry := {"id":String(id), "name":Layout.NAMES[id], "bounds":rect, "visited":world.visited.has(id),
			"polygon": PackedVector2Array([rect.position, Vector2(rect.end.x, rect.position.y), rect.end, Vector2(rect.position.x, rect.end.y)]),
			"optional":id in Layout.OPTIONAL, "done":world.combat.is_clear(id),
			"zone":"交战中" if world.combat.active_room == id else ""}
		if Layout.FOOTPRINTS.has(id): entry.footprints = Layout.FOOTPRINTS[id]
		if id == &"D": entry.done = world.lesson.opened
		if id == &"M": entry.done = world.trial.opened
		if id == &"N": entry.done = world.ritual.done()
		if id == &"F": entry.done = world.ritual.score
		if id == &"I": entry.done = world.ritual.seal
		rooms.append(entry)
	for id: StringName in Layout.PASSAGES:
		paths.append({"id":String(id), "bounds":Rect2(Layout.PASSAGES[id]),
			"open":not world.gates.has(id) or world.gates[id].is_open(), "optional":id in [&"IJ", &"KL", &"KO", &"BC", &"CI", &"ID"]})
	for id: StringName in Layout.GATES:
		var gate: Node3D = world.gates[id]
		locks.append({"point":_point(gate), "open":gate.is_open(),
			"name": Layout.NAMES[StringName(String(id).right(1))] + "通路", "reason":Layout.GATES[id][4]})
	for enemy: Node3D in world.combat.get_encounter_enemies():
		enemies.append({"name":enemy.boss_name,"point":_point(enemy)})
	for id: StringName in world.stations:
		var device: Node3D = world.stations[id]
		var point := _point(device)
		if world.visited.has(Layout.room_at(point)):
			devices.append({"name":device.title,"point":point,"available":world.has_station_action(id)})
	var target := {}
	if not status.is_empty() and not status.complete:
		var task: Dictionary = status.get("focus", status.tasks[status.current])
		target = {"id":task.id, "name":task.place, "point":task.point, "action":task.title,
			"quantity":"%d/%d" % [task.count, task.total]}
	var location: String = Layout.NAMES.get(world.get_current_room_id(), "连接通道")
	return {"rooms":rooms,"paths":paths,"locks":locks,"devices":devices,"enemies":enemies,"target":target,
		"bounds":bounds.grow(3.0),"observatory":true,"location":location,"player":_point(world.player)}

static func _task(id: String, title: String, detail: String, done: bool, point: Vector2, place: String) -> Dictionary:
	return {"id":id,"title":title,"detail":detail,"target":title,"count":int(done),"total":1,"done":done,"point":point,"place":place}

static func _rehearse(board: RefCounted, id: String, title: String) -> Dictionary:
	var plan: Dictionary = board.plan
	var detail: String = "从「%s」起步。沿铜纹行走，站上地印按 %s。" % [plan.names[0],Keys.key("interact")]
	var point: Vector2 = plan.points[0]
	if not board.history.is_empty():
		detail = board.status_text()
		point = plan.reset if board.remaining() == 0 else plan.points[plan.goals[0].y]
		if board.is_palace() and board.stage == 1:
			title = "送火过桥，王阶不能空"
			if not board.failed_transfer: detail = detail.replace(board.goal_text()+"。","")
			point = Vector2(0,-35.5) if board.carrying < 0 else plan.points[6-board.carrying]
	var task := _task(id, title, detail, board.opened, point, Layout.NAMES[plan.room])
	task.total = plan.scenes.size()
	task.count = task.total if board.opened else board.stage
	return task

static func _battle(world: Node3D, id: StringName, title: String, detail: String) -> Dictionary:
	var task := _task("battle_" + String(id), title, detail, world.combat.is_clear(id), Rect2(Layout.ROOMS[id]).get_center(), Layout.NAMES[id])
	task.total = world.combat.ROSTERS[id].size()
	task.count = task.total - world.combat.remaining(id)
	task.active = world.combat.active_room == id
	return task

static func _point(node: Node3D) -> Vector2:
	return Vector2(node.global_position.x, node.global_position.z)
