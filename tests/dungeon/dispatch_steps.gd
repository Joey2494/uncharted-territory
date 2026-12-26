extends RefCounted
## 只操作已开启的机关面板。开面板、供能与门体变化由各自地图验证。

static func wire(world: Node3D) -> bool:
	var desk: Node = world.dispatch.desk
	if not desk.visible or desk.kind != "circuit": return false
	for i in 3:
		for n in [1,1,2][i]: desk._turn(i,1)
	desk.check()
	return world.relay_activated

static func issue(world: Node3D) -> bool:
	var desk: Node = world.dispatch.desk
	if not desk.visible or desk.kind != "weight": return false
	var sliders: Array = desk.desk.find_children("*","HSlider",false,false)
	if sliders.is_empty(): return false
	sliders[0].value = 14
	for n in 7: desk._turn(1,1)
	desk.check()
	return world.dispatch.ticket

static func authorize(tree: SceneTree, world: Node3D) -> bool:
	var inventory: Node = world.player.get_node("ItemInventory")
	for target in [world.puzzle.get_node("SurveyBench"),world.dispatch.cabinet,world.dispatch.switch_points[1],world.dispatch.terminal]:
		world.player.global_position = target.global_position+Vector3(0,0.05,1.31)
		for frame in 6: await tree.physics_frame
		for frame in 90:
			if not world.player.has_meta("arrival_protection"): break
			await tree.physics_frame
		if not inventory.try_interact_nearest(): return false
		if target == world.puzzle.get_node("SurveyBench"):
			if not preload("res://tests/dungeon/archive_survey_steps.gd").unlock(world.puzzle): return false
			await tree.create_timer(1.15).timeout
		if target == world.dispatch.cabinet and not issue(world): return false
	await tree.create_timer(1.15).timeout
	return world.dispatch.checked and world.get_node("Gates/AntechamberNorth").is_open()
