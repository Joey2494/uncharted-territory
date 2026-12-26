extends RefCounted
## 给通用战役 HUD 提供一份与地图相同的关卡进度。

static func read(world: Node3D) -> Dictionary:
	if world.has_method("get_hud_objective"): return world.get_hud_objective()
	var journal: Dictionary = world.get_campaign_objectives()
	var completed: Array[String] = []
	var focus := {}
	for task in journal.tasks:
		if task.done: completed.append(task.id)
		elif focus.is_empty() or task.get("active",false): focus = task
	var room: StringName = world.get_current_room_id()
	var result := {"id":focus.get("id","exit"),"title":focus.get("title",journal.ending),
		"progress":"探索 %d/%d" % [world.get_visited_count(),world.get_room_count()],
		"completed":completed,"category":"当前任务","is_optional":false}
	if room == world.ARCHIVE and not world.dispatch.sample:
		result.title = world.puzzle.get_objective()
		if not world.relay_activated:
			result.resource_summary = "取样台与前厅共用东侧电源"
	elif room == world.VAULT and world.dispatch.sample and not world.dispatch.ticket:
		result.resource_summary = "用骨纹切片比对三只档案匣的刻痕"
	elif room == world.ANTECHAMBER and world.progress.is_complete(room) and not world.dispatch.ticket:
		result.title = "沿西侧回环经中庭去 G 勘验室、H 档案区"
	elif room == world.VAULT and world.dispatch.ticket:
		result.title = "经东侧调度廊直达共鸣前厅"
		result.resource_summary = "补给与小满的留言可另行调查"
	elif room == world.BOSS and not world.progress.is_complete(room):
		result.title = "引巨蝎上坡轨，按 E 松开车闸"
	return result

static func mine(world: Node3D) -> Dictionary:
	var run: Node3D = world.dispatch
	var tasks: Array[Dictionary] = [
		_combat(world,world.HUB,"清理分流中庭","由到达平台向北进入中庭。清场后沿铜线去东侧回廊。",Vector2(0,-26)),
		_combat(world,world.RELAY,"击退回廊母蛛","集中攻击一只母蛛。用法术清理逼近的幼蛛，趁母蛛召唤后短暂停顿时贴近挥剑。",Vector2(28,-26)),
		_step("nest","取回三块线路残片","清场后，按 E 搜查回廊西南角的幼蛛巢。",run.pieces == 3,Vector2(24,-22)),
		_step("relay","拼接导能核心","靠近导能核心，转动铜边的三块导线，接通西口和核心。",world.relay_activated,Vector2(29.25,-28.6)),
		_step("survey","去 G 勘验岩芯","从中庭向西到勘验室。接好两条纹路，按骨纹所在深度取样。",run.sample,Vector2(-34,-26.8)),
		_step("dispatch","在 H 核准末班出库量","到北侧样本库，靠近三只档案匣比对弧纹，再调配重和供燃天数。",run.ticket,Vector2(-34,-52)),
		_combat(world,world.ANTECHAMBER,"清理共鸣前厅","经样本库东侧调度廊或回廊北路到达前厅。",Vector2(14,-45)),
		_step("switch","按车痕核验道岔","南侧扳动道岔，只有出库的轨道可通。去北门前按 E 核验。",run.checked,Vector2(14,-51.5)),
		_combat(world,world.BOSS,"击败灾厄巨蝎","将巨蝎引到轨上，按 E 松闸撞裂外壳，趁十秒破绽反击。",Vector2(14,-69)),
		_step("exit","通过北侧出口","沿坡轨向北，穿过巨蝎大厅的出口。",world._exit_recorded,Vector2(14,-90))
	]
	tasks[2].count = run.pieces
	tasks[2].total = 3
	return {"chapter":"第二关 · 深矿","ending":"最后一车星煤出库","tasks":tasks}

static func _step(id: String, title: String, detail: String, done: bool, point: Vector2) -> Dictionary:
	return {"id":id,"title":title,"target":title,"detail":detail,"done":done,
		"count":int(done),"total":1,"point":point}

static func _combat(world: Node3D,id: StringName,title: String,detail: String,point: Vector2) -> Dictionary:
	var step := _step(String(id),title,detail,world.progress.is_complete(id),point)
	step.total = world.progress.get_total_enemies(id)
	step.count = step.total-world.progress.get_remaining_enemies(id)
	step.active = world.progress.get_room_state(id) == 1
	return step
