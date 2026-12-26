extends RefCounted

static func read(world: Node3D) -> Dictionary:
	var progress: Node = world.get_node("RoomProgress")
	var puzzle: Node = world.get_node("RunePuzzle")
	var watch: Node = world.watch
	var badge: bool = progress.is_complete(&"l1_badge")
	var order: bool = progress.is_complete(&"l1_order")
	var boss: bool = progress.is_complete(&"l1_boss")
	var patrol: bool = watch.patrol and not badge
	var elite: bool = watch.penalty and not progress.is_complete(&"copper_guard")
	var tasks: Array[Dictionary] = [
		_task("courtyard","穿过北门到回廊中庭","动员令留有日期。穿过北门，查看交接簿和沿墙的岗灯。",watch.reached or badge,Vector2(0,-19)),
		_task("guard","击退巡守" if patrol else "核验第十二岗口令","击退拔剑的巡守，取下腰牌。" if patrol else "交接簿放在中庭南侧。查验空岗，按 E 报口令。",badge,Vector2(4,-17.8)),
		_task("order","去东侧值房取撤令","近卫值房在中庭以东。读教官封条，拨动铁匣上的三轮铜锁。",order,Vector2(23,-23)),
	]
	if watch.penalty: tasks.append(_task("copper","击退铜甲骸骨","刻痕与时间不符，击退铜甲骸骨后可重新拓印。",not elite,Vector2(27,-26)))
	tasks.append_array([
		_task("hall","穿过中庭北门","持令通过中庭北门。也可先在值房拓补收令人姓名。",progress.get_room_state(&"l1_boss")>0,Vector2(0,-42)),
		_task("boss","交令或击败守门者" if watch.named else "击败守门者","敬礼时靠近按 E 交令，或在冲锋后反击。" if watch.named else "侧闪躲开直线冲锋，趁敬礼反击。",boss,Vector2(0,-50)),
		_task("gate","等候出口升起","读完战后手记，等待出口闸门完全升起。",world.is_exit_open(),Vector2(0,-67.7)),
		_task("exit","进入北门矿道","沿出口走廊向北，进入矿道。",world._exit_announced,Vector2(0,-72))
	])
	var current := tasks.size()
	var completed: Array[String] = []
	for i in tasks.size():
		if tasks[i].done: completed.append(tasks[i].id)
		elif current == tasks.size(): current = i
	var optional: Array[Dictionary] = [
		_task("runes","换岗天象","对照交接簿上的换岗天象，依次激活西侧补给密室的符文。",puzzle.is_solved(),Vector2(-26,-26)),
		_task("chest","追踪灯芯去向","查看温灰中的拖痕，按 E 打开灯龛暗格。",puzzle.is_reward_claimed(),Vector2(-26,-41)),
		_task("recipient","补全撤令","在值房核对铭牌背面的刻痕，找出北门教官。",watch.named,Vector2(27.5,-26.3))
	]
	optional[0].count = puzzle.progress
	optional[0].total = 3
	var region: Node3D = world.get_region_at(world.get_node("Player").global_position)
	var in_branch := is_instance_valid(region) and region.name in [&"SupplyChamber",&"SecretPassage",&"HiddenRewardRoom",&"DutyRoom"]
	return {"tasks":tasks,"current":current,"completed":completed,"complete":current == tasks.size(),
		"optional":optional,"show_optional":in_branch or puzzle.is_solved()}

static func _task(id: String, title: String, detail: String, done: bool, point: Vector2) -> Dictionary:
	return {"id":id,"title":title,"detail":detail,"target":title,"count":int(done),"total":1,"done":done,"point":point}
