extends SceneTree
## 通过真实 E 输入、玩家移动、门体和背包验证档案室全流程。

const Survey = preload("res://scenes/puzzles/energy_relay/core_survey.gd")
const Steps = preload("res://tests/dungeon/archive_survey_steps.gd")
const MAP := preload("res://scenes/dungeon/level02/Level02.tscn")
var checks := 0
var failures := 0
var feedback_text := ""
var reward_events := 0
var reentrant_claim := false

func _initialize() -> void:
	run.call_deferred()

func check(ok: bool, message: String) -> void:
	checks += 1
	if not ok:
		failures += 1
		print("FAIL: ", message)

func new_map() -> Node3D:
	var map := MAP.instantiate()
	root.add_child(map)
	map.begin_run()
	map.feedback.connect(func(message: String) -> void: feedback_text = message)
	return map

func settle(frames: int = 3) -> void:
	for frame in frames:
		await physics_frame

func go(player: CharacterBody3D, point: Vector3) -> void:
	player.global_position = point
	await settle()

func press_e() -> void:
	var event := InputEventAction.new()
	event.action = &"interact"
	event.pressed = true
	root.push_input(event)
	event = event.duplicate()
	event.pressed = false
	root.push_input(event)

func use_control(puzzle: Node3D, player: CharacterBody3D, id: String, offset := Vector3(0, 0.05, 1.25)) -> void:
	var control := puzzle.get_node(id) as Node3D
	await go(player, control.global_position + offset)
	press_e()

func move(direction: StringName, frames: int) -> void:
	Input.action_press(direction)
	await settle(frames)
	Input.action_release(direction)
	await settle(2)

func enable_supply(map: Node3D, player: CharacterBody3D) -> void:
	await go(player, map.get_node("Regions/Hub").global_position + Vector3(0, 0.05, 0))
	for id in ["Hub1", "Hub2", "Hub3", "Hub4"]:
		check(map.get_node("Enemies/" + id).take_damage(999), "清除中庭守卫 " + id)
	await go(player, map.get_node("Regions/Relay").global_position + Vector3(0, 0.05, 0))
	for id in ["Relay1", "Relay2", "Relay3", "Relay4"]:
		check(map.get_node("Enemies/" + id).take_damage(999), "清除回廊守卫 " + id)
	await use_control(map.get_node("Devices"), player, "Relay")
	check(map.dispatch.pieces==2 and not map.relay_activated,"仅清敌不能给勘验台供电")
	await go(player,map.dispatch.nest.global_position+Vector3(0,.05,1.12))
	press_e()
	await use_control(map.get_node("Devices"), player, "Relay")
	check(map.dispatch.pieces==3 and preload("res://tests/dungeon/dispatch_steps.gd").wire(map),"补齐蛛巢残片、拼接铜线才能供电")
	check(not map.puzzle.get_node("SurveyBoard").button_nodes.has("Journal"),"独立勘验台不提供战役手记")

func enumerate_surveys() -> void:
	var mineral := 0
	var groove := 0
	var solutions := 0
	for a in 3:
		for b in 3:
			if a == b: continue
			for mask in 8:
				var sample := Survey.new()
				sample.order.assign([a,b,3-a-b])
				for slot in 3:
					if mask & (1 << slot): sample.flip_core(slot)
				var matched := sample.test_fit()
				var result := sample.snapshot()
				if result.flow.all(func(joint: Vector2i): return joint.x == 1): mineral += 1
				if result.flow.all(func(joint: Vector2i): return joint.y == 1): groove += 1
				if matched:
					solutions += 1
					check(sample.order == [2,0,1] and mask == 3 and not sample.choose_drawer(0) and not sample.choose_drawer(2) and sample.choose_drawer(1),"唯一解对应真实骨纹岩芯所在孔深")
	check(mineral == 4 and groove == 4 and solutions == 1,"48 种排法中，两种痕迹各留四种，同时成立只留一种")

func run() -> void:
	enumerate_surveys()
	var map := new_map()
	var puzzle = map.puzzle
	var gate = map.get_node("Gates/Vault")
	var player = map.player
	var inventory = player.get_node("ItemInventory")
	await settle()
	check(puzzle.get_state() == puzzle.State.SUPPLY_OFF and not gate.is_open(),"开局勘验台断电且库门上锁")
	await use_control(puzzle,player,"SurveyBench")
	check(not puzzle.is_modal_open() and feedback_text.contains("回廊"),"断电检查能指出供电来源")
	check(not puzzle.test_fit() and not puzzle.choose_drawer(1),"远处或未开台不能试接、开门")
	await use_control(puzzle,player,"SurveyPlate")
	check(feedback_text.contains("井口") and feedback_text.contains("矿脉"),"铸牌在停电时也可辨读")
	await enable_supply(map,player)
	await use_control(puzzle,player,"SurveyBench")
	check(paused and puzzle.is_modal_open() and puzzle.get_state() == puzzle.State.READY,"东侧供电后按 E 准确展开台面并冻结世界")
	check(not puzzle.swap_cores(-1,1) and not puzzle.flip_core(3) and not puzzle.swap_cores(0,2),"非法操作不能移动样芯")
	check(not puzzle.test_fit() and puzzle.get_survey_status().bad_joints.size() > 0 and not puzzle.choose_drawer(1),"初始错误排布会指出断缝，猜中孔深也不能开库")
	var shown: Dictionary = puzzle.get_survey_status()
	shown.order.clear()
	check(puzzle.get_survey_status().order.size() == 3,"显示层无法改写真正排布")
	puzzle.flip_core(0)
	check(not puzzle.get_survey_status().tested,"翻芯后旧试接记录失效")
	puzzle.get_node("SurveyBoard").close_board()
	check(not paused and not puzzle.flip_core(0),"退出取样台后恢复行动并锁定远程操作")
	await use_control(puzzle,player,"SurveyBench")
	check(puzzle.get_survey_status().flips == [true,false,false],"离台重返保留本局排布")
	puzzle.flip_core(0)
	check(Steps.align(puzzle),"转动、调换、试接后矿脉与渗沟同时贯通")
	var hp: int = player.hp
	check(not puzzle.choose_drawer(0) and puzzle.is_modal_open() and puzzle.get_survey_status().aligned and not gate.is_open(),"错抽屉保留勘验结果，可当场修正")
	check(player.hp == hp and inventory.guard_count == 0,"试错不扣血也不发奖")
	check(puzzle.choose_drawer(1) and not paused and puzzle.get_state() == puzzle.State.OPENING,"选择骨纹孔深，收台复行并启动门动画")
	check(not puzzle.get_node("Reward").can_interact(player) and not gate.is_open(),"门移动途中仍有碰撞且不能领奖")
	await create_timer(1.1).timeout
	check(gate.is_open() and puzzle.get_state() == puzzle.State.OPEN,"实体门开到位才可领奖")
	await go(player,gate.global_position + Vector3(0,0.05,1.5))
	await move(&"move_forward",40)
	check(player.global_position.z < gate.global_position.z - 1.0,"玩家可实际走过升起的北门")
	puzzle.reward_claimed.connect(func(): reward_events += 1)
	var reward = puzzle.get_node("Reward")
	await go(player,reward.global_position + Vector3(0,0.05,1.25))
	var before: int = inventory.potion_count
	var balance: int = inventory.gold
	inventory.guard_count = inventory.Catalog.MAX_STACK
	check(not reward.try_interact(player) and inventory.potion_count == before and inventory.gold == balance and reward_events == 0,"满包时整份补给留在库中")
	inventory.guard_count = 0
	inventory.inventory_changed.connect(func(_p: int,_r: int): reentrant_claim = reward.try_interact(player))
	press_e()
	press_e()
	check(puzzle.get_state() == puzzle.State.CLAIMED and inventory.guard_count == 1 and inventory.potion_count == before+1 and inventory.gold == balance+20 and reward_events == 1 and not reentrant_claim,"真实 E 一次发完三项奖励，重复和重入均无效")
	map.queue_free()
	await settle()
	map = new_map()
	puzzle = map.puzzle
	player = map.player
	gate = map.get_node("Gates/Vault")
	check(puzzle.get_state() == puzzle.State.SUPPLY_OFF and puzzle.get_survey_status().order == [0,1,2],"重新开局清空原部署")
	await enable_supply(map,player)
	await use_control(puzzle,player,"SurveyBench")
	check(Steps.unlock(puzzle),"新一局可独立开启样本库")
	await create_timer(0.16).timeout
	check(player.take_damage(999),"动画中发生真实死亡")
	var height: float = gate.get_node("Visuals").position.y
	await create_timer(1.02).timeout
	check(not gate.is_open() and is_equal_approx(gate.get_node("Visuals").position.y,height) and not puzzle.get_node("Reward").can_interact(player),"终局冻结动画，不能迟发奖励")
	map.queue_free()
	await settle()
	print("ENERGY_RELAY: %d checks, %d failures" % [checks,failures])
	quit(1 if failures else 0)
