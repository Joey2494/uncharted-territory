extends RefCounted
## Read-only journals for the existing campaign maps. No progression commands.
const LEGACY = preload("res://scenes/ui/objective_presenter.gd")

static func read(world: Node3D) -> Dictionary:
	var result: Dictionary
	if world.has_method("get_campaign_objectives"):
		result = world.get_campaign_objectives()
	else:
		result = _fourth(world) if world.has_method("optional_count") else (_third(world) if world.has_method("get_storage_state") else _second(world))
	var completed: Array[String] = []
	var current: int = result.tasks.size()
	for i in result.tasks.size():
		if result.tasks[i].done: completed.append(result.tasks[i].id)
		elif current == result.tasks.size(): current = i
	# A live encounter takes precedence even if the player approached out of order.
	for i in result.tasks.size():
		if result.tasks[i].get("active",false) and not result.tasks[i].done:
			current = i
			break
	result.current = current
	result.completed = completed
	result.complete = completed.size() == result.tasks.size()
	if world.has_method("optional_count") and world.combat.is_clear("B") and world.combat.active_room == "":
		if not world.puzzles.calibrated and not world.combat.is_clear("F"):
			result.focus = _task("wings","从分度大厅选择一翼","东翼观察试片并校准曝光柜；西翼清除折光栈道守卫。完成任一目标即可过横桥。","校准曝光柜 · 清除栈道守卫",0,2,false)
	if world.has_method("get_storage_state") and not result.complete and world._active_room == &"":
		if world._high and world._storage == world.Storage.EMPTY and result.current in [1,2,3]:
			result.focus = _task("lower_first","检查中央潮井的潮位总控","返回中央潮井，观察水路与石刻，在潮位总控尝试调节通路","[E] 检查潮位总控 ×1",0,1,false)
		if world._high and world._storage == world.Storage.RELEASED and not world.devices.brick_open:
			result.focus = _task("lower_first","回中央潮井退潮，露出井壁","闸庭水位已涨回刻度 2。回 B 操作潮位总控，等水面降到检修刻度。","[E] 退潮",0,1,false)
	result.context = _context(world)
	return result

static func _context(world: Node3D) -> Dictionary:
	var context: Dictionary = LEGACY.read(world).duplicate(true)
	if world.has_method("optional_count"): return context
	if world.has_method("get_storage_state"):
		var conductor: String = ["导体在沉沙库","导体已取用","导体接入蓄能工房","导体接入维修井"][world._conductor]
		var energy: String = ["未蓄能","已蓄能","已泄压"][world._storage]
		context.resource_summary = "%s · %s\n%s" % ["高水位" if world._high else "低水位",conductor,energy]
	return context

static func _fourth(world: Node3D) -> Dictionary:
	var combat: Node = world.combat
	var tasks: Array[Dictionary] = []
	for room: String in ["B", "F", "H", "I"]:
		if room == "F":
			tasks.append(_task("calibrated", "校准东翼曝光柜", "到东翼曝光记录室观察曝光轮与试片。栈道清场后，可从横桥进入并使用对照片灯。", "校准曝光记录室密码柜 ×1", int(world.puzzles.calibrated), 1, world.puzzles.calibrated))
		var done: bool = combat.is_clear(room)
		var total: int = combat.ROSTERS[room].size() + (1 if combat.REINFORCEMENTS.has(room) else 0)
		var count := total if done else 0
		if combat.active_room == room:
			count = total - combat.enemy_count() - int(combat.REINFORCEMENTS.has(room) and not combat._reinforced)
		var hints := {"B":"从到达台向北进入装卸场，清场后前往分度大厅。","F":"从分度大厅西门或东翼横桥进入折光栈道。跨入内场后，清除守卫及增援。","H":"双翼已就绪。东西试车门均可进入，先在入口观察扫光，再跨线作战。","I":"直走穹顶或经底片室绕行。进门后可先领邮包，越过门廊再迎战女巫与近卫。"}
		var task := _task("combat_" + room, "清除" + world.NAMES[room] + "守卫", hints[room], "击败守卫 ×%d" % total, maxi(0, count), total, done)
		if room == "I":
			task.title = "通过黎的试炼"
			task.detail = "走穹顶正门或经底片室侧门。暗场时交接星片会指出安全格，赶在落光前移入格内。"
		task.active = combat.active_room == room
		tasks.append(task)
	tasks.append(_task("gate", "等待北侧升降台通路开启", "清除主穹顶完整守卫名单后，等待实体闸门完全开启", "等待北侧闸门开启 ×1", int(world.is_exit_open()), 1, world.is_exit_open()))
	var arrival: bool = "J" in world.visited
	tasks.append(_task("lift", "登上北侧升降台", "读完黎的留言，穿过主穹顶北门。", "抵达北侧升降台 ×1", int(arrival), 1, arrival))
	tasks.back().point = Vector2(-8,-168)
	tasks.back().place = "北侧升降台"
	var light := _task("exit","开启供光通道","在重燃台右侧听黎说明，确认只烧库存，启动供光通道。","[E] 交谈并确认点灯",int(world.won),1,world.won)
	light.point = Vector2(-6.78,-169.95)
	light.place = "重燃台右杆"
	tasks.append(light)
	return {"tasks": tasks, "chapter": "穿越日晷观测站", "ending": "已登上北侧升降台，完成观测站主线"}

static func _task(id: String, title: String, detail: String, target: String, count: int, total: int, done: bool) -> Dictionary:
	return {"id":id,"title":title,"detail":detail,"target":target,"count":count,"total":total,"done":done}

static func _arrival(world: Node, progress: Node, room: StringName, id: String, title: String, detail: String, target: String) -> Dictionary:
	var reached: bool = progress.get_room_state(room) > 0
	return _task(id,title,detail,target,int(reached),1,reached)

static func _battle(progress: Node, room: StringName, id: String, title: String, target: String) -> Dictionary:
	var total: int = progress.get_total_enemies(room)
	var task := _task(id,title,"击败本室的 %d 名敌人，解除通路封锁" % total,target,total-progress.get_remaining_enemies(room),total,progress.is_complete(room))
	task.active = progress.get_room_state(room) == 1
	return task

static func _second(world: Node3D) -> Dictionary:
	var p: Node = world.progress
	var boss_name: String = world.boss.boss_name if is_instance_valid(world.boss) else "灾厄巨蝎"
	var tasks: Array[Dictionary] = [
		_arrival(world,p,world.HUB,"hub_arrival","穿过北门进入分流中庭","从到达平台沿北侧通道进入分流中庭","进入分流中庭 ×1"),
		_battle(p,world.HUB,"hub","击败分流中庭守卫","击败中庭守卫 ×%d" % p.get_total_enemies(world.HUB)),
		_arrival(world,p,world.RELAY,"relay_arrival","进入东侧导能回廊","穿过中庭东侧闸门，进入导能回廊","进入导能回廊 ×1"),
		_battle(p,world.RELAY,"relay_guards","击败导能回廊守卫","击败导能守卫 ×%d" % p.get_total_enemies(world.RELAY)),
		_task("relay","启动导能核心","在导能回廊靠近导能核心，按 E 为前厅闸门和西侧取样灯供电","[E] 启动导能核心 ×1",int(world.relay_activated),1,world.relay_activated),
		_arrival(world,p,world.ANTECHAMBER,"ante_arrival","进入共鸣前厅","沿导能回廊北侧主路进入共鸣前厅","进入共鸣前厅 ×1"),
		_battle(p,world.ANTECHAMBER,"ante","击败共鸣前厅守卫","击败前厅守卫 ×%d" % p.get_total_enemies(world.ANTECHAMBER)),
		_arrival(world,p,world.BOSS,"boss_arrival","进入北侧巨蝎大厅","穿过前厅北侧闸门，进入巨蝎大厅","进入巨蝎大厅 ×1"),
		_battle(p,world.BOSS,"boss","击败"+boss_name,"击败%s ×%d" % [boss_name,p.get_total_enemies(world.BOSS)]),
		_task("gate","等待北侧出口闸门升起","闸门完全开启后，再沿北侧通道前往出口","等待出口闸门开启 ×1",int(world.is_exit_open()),1,world.is_exit_open()),
		_task("exit","穿过北侧遗迹出口","沿北侧出口通道进入出口，离开本关","穿过遗迹出口 ×1",int(world._exit_recorded),1,world._exit_recorded),
	]
	return {"tasks":tasks,"chapter":"穿越蜘蛛巢穴","ending":"已穿过遗迹出口，成功离开蜘蛛巢穴"}

static func _third(world: Node3D) -> Dictionary:
	var p: Node = world._progress
	var charged: bool = world._storage >= world.Storage.STORED
	var released: bool = world._storage == world.Storage.RELEASED
	var obtained: bool = world._conductor != world.Conductor.RACK
	var east: bool = world._conductor == world.Conductor.EAST or charged
	var west: bool = world._conductor == world.Conductor.WEST or released
	var high: bool = (world._high and east) or charged
	var lowered: bool = (charged and not world._high) or released
	var reached: bool = &"B" in world._visited
	var boss: Node = world.get_campaign_boss()
	var boss_name: String = boss.boss_name if is_instance_valid(boss) else "沙缚王"
	var tasks: Array[Dictionary] = [
		_task("control","进入中央潮井","从入口检修台前往中央潮井，找到潮位总控","找到中央潮井潮位总控 ×1",int(reached),1,reached),
		_battle(p,&"C","c_guards","进入沉沙库，击败守卫","击败沉沙库守卫 ×%d" % p.get_total_enemies(&"C")),
		_task("conductor","在沉沙库托架取用导体","在沉沙库找到导体托架，靠近后按 E 取用导体","[E] 取用导体 ×1",int(obtained),1,obtained),
		_task("east","检查折流廊导向台","前往折流廊，观察导向台的石刻与接口符号，按 E 尝试调整连接","[E] 调整折流导向台 ×1",int(east),1,east),
		_task("high","调节中央潮井的潮位总控","返回中央潮井，观察潮位总控与浮栈变化，寻找通往浮栈战区的路线","[E] 调节潮位总控 ×1",int(high),1,high),
		_battle(p,&"E","e_guards","击败浮栈战区守卫","击败浮栈守卫 ×%d" % p.get_total_enemies(&"E")),
		_battle(p,&"F","f_guards","击败蓄能工房守卫","击败工房守卫 ×%d" % p.get_total_enemies(&"F")),
		_task("charge","调稳蓄能工房压力表","清除守卫后，按锻造记录的节拍给蓄能器加压。指针稳在第四格时蓄能完成。","[E] 三涨一停",world.devices.pressure,4,charged),
		_task("highwalk","拉动蓄能工房维修手柄","在蓄能工房找到高架与维修门手柄，按 E 操作并观察通路变化","[E] 拉动维修手柄 ×1",int(world._highwalk),1,world._highwalk),
		_task("low","检查中央潮井的潮位总控","从蓄能工房返回中央潮井，观察水路与总控石刻，寻找维修井通路","[E] 检查潮位总控 ×1",int(lowered),1,lowered),
		_task("west","返回折流廊检查回流连接","返回折流廊，观察回流刻纹与导向台接口，按 E 尝试调整连接","[E] 检查回流连接 ×1",int(west),1,west),
		_battle(p,&"I","i_guards","清除干涸维修井的双链执刑官","击败双链执刑官 ×%d" % p.get_total_enemies(&"I")),
		_task("release","检查干涸维修井的泄压装置","前往干涸维修井，观察泄压装置与周边回流刻纹，按 E 尝试操作","[E] 操作泄压装置 ×1",int(released),1,released),
		_battle(p,&"G","g_guards","在中心闸庭击败%s" % boss_name,"击败%s ×%d" % [boss_name,p.get_total_enemies(&"G")]),
		_task("gate","等待远航出口闸门升起","最终守卫清除后，等待实体出口闸门完全开启","等待远航闸门开启 ×1",int(world.is_exit_open()),1,world.is_exit_open()),
		_task("exit","穿过远航出口","完成维修井泄压与中心闸庭清场后，穿过远航出口","穿过远航出口 ×1",int(world._exit_recorded),1,world._exit_recorded),
	]
	var brick := _task("well","寻找坊主的暗格","从中央潮井北闸进入中心闸庭。沿西侧井壁移动，对照遗书和水线挑一块砖。","[E] 撬开井壁暗格",int(world.devices.brick_open),1,world.devices.brick_open)
	brick.point = Vector2(-6.75,-25)
	brick.place = "中心闸庭西壁"
	var lamp := _task("lamp","接过灯机","在西壁暗格旁接过灯机，读完警报残影。","[E] 取灯机并读警报",int(world.devices.alarm_read),1,world.devices.alarm_read)
	lamp.point = Vector2(-5.35,-24.25)
	lamp.place = "灯机"
	tasks.insert(13,brick)
	tasks.insert(14,lamp)
	tasks[15].detail = "把坊主引入涨潮的水槽，冲掉沙甲。听他发问后，可按 E 出示工牌。"
	# Water/orientation can be reversed and all puzzle state can be reset.
	# Correct the current action instead of leaving a stale gold checkmark.
	if not released:
		if world._high and (not obtained or not east):
			var index := 2 if not obtained else 3
			tasks[index].title = "检查中央潮井的潮位总控"
			tasks[index].target = "[E] 检查潮位总控后" + ("取用沉沙库导体" if not obtained else "检查折流廊导向台")
		elif charged and world._highwalk and world._high:
			tasks[9].done = false
			tasks[9].count = 0
	return {"tasks":tasks,"chapter":"找回潮汐工坊的灯机","ending":"带着灯机，穿过远航出口"}
