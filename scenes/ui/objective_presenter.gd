extends RefCounted
## A read-only view of the real map, enemy roster and puzzle states.
const PUZZLE = preload("res://scenes/puzzles/energy_relay/energy_relay_puzzle.gd")

static func read(world: Node3D) -> Dictionary:
	# 新地图可提供同一只读目标契约，不要求伪造第二关的机关或 Boss。
	if world.has_method("get_hud_objective"):
		return world.get_hud_objective()
	var room: StringName = world.get_current_room_id()
	var progress: Node = world.progress
	var puzzle: Node = world.puzzle
	var state: int = puzzle.get_state()
	var completed: Array[String] = []
	for id in [world.HUB,world.RELAY,world.ANTECHAMBER,world.BOSS]:
		if progress.is_complete(id): completed.append(String(id))
	if world.relay_activated: completed.append("relay")
	if world.shortcut_unlocked: completed.append("shortcut")
	if state >= PUZZLE.State.OPENING: completed.append("drawer")
	if state == PUZZLE.State.CLAIMED: completed.append("reward")
	var status := {"id":"", "title":"", "category":"当前任务",
		"progress":"探索 %d/%d" % [world.get_visited_count(),world.get_room_count()], "completed":completed}
	if room in [world.ARCHIVE,world.VAULT]:
		var survey: Dictionary = puzzle.get_survey_status()
		if survey.tested and survey.aligned: completed.append("survey")
		status.category = "支线任务"
		status.id = "puzzle:%d" % state
		match state:
			PUZZLE.State.SUPPLY_OFF:
				status.title = "去东侧接通取样灯"
				status.progress = "未供电"
				status.resource_summary = "取样台与前厅共用东侧电源"
			PUZZLE.State.READY:
				if survey.tested and survey.aligned:
					status.title = "按贝屑所在的孔深选择样本抽屉"
					status.progress = "已试接"
				elif survey.attempted:
					status.title = "对照断口，调整岩芯后再试接"
					status.progress = "待复核"
				else:
					status.title = "在取样台拼合三段岩芯"
					status.progress = "待勘验"
			PUZZLE.State.OPENING:
				status.title = "等待样本库闸门开启"
				status.progress = "开启中"
			PUZZLE.State.OPEN:
				status.title = "进入样本库领取补给"
				status.progress = "待领取"
				status.resource_summary = "库内另存有可拓印的矿层切片"
			PUZZLE.State.CLAIMED:
				status.category = "当前任务"
				status.title = "样本库补给已领取"
				status.progress = "支线完成"
		return status
	if room == world.BOSS and not progress.is_complete(room):
		status.id = "boss"
		status.title = "击败" + (world.boss.boss_name if is_instance_valid(world.boss) else "大厅首领")
		status.progress = "0/1"
		return status
	if room in [world.HUB,world.RELAY,world.ANTECHAMBER] and not progress.is_complete(room):
		status.id = "combat:"+String(room)
		status.title = {world.HUB:"肃清中庭守卫",world.RELAY:"肃清导能守卫",world.ANTECHAMBER:"肃清前厅守卫"}[room]
		var total: int = progress.get_total_enemies(room)
		status.progress = "%d/%d" % [total-progress.get_remaining_enemies(room),total]
		return status
	if progress.is_complete(world.BOSS):
		status.id = "exit"
		status.title = "前往遗迹出口"
		status.progress = "出口已开启" if world.get_node("Gates/BossNorth").is_open() else "通路开启中"
	elif world.relay_activated:
		status.id = "travel:boss"
		status.title = "前往灾厄大厅" if progress.is_complete(world.ANTECHAMBER) else "进入共鸣前厅"
	elif progress.is_complete(world.RELAY):
		status.id = "activate:relay"
		status.title = "启动导能核心"
		status.progress = "待激活"
	elif progress.is_complete(world.HUB):
		status.id = "travel:relay"
		status.title = "前往导能回廊"
	else:
		status.id = "travel:hub"
		status.title = "前往分流中庭"
	return status
