extends "res://tests/dungeon/test_depths_campaign.gd"
## 按原主菜单、进度读盘和行旅图按钮进入。只读写隔离的测试档。
func run() -> void:
	var token := str(Time.get_ticks_usec())
	Profile.override_path = "user://access-profile-"+token+".cfg"
	Progress.override_path = "user://access-campaign-"+token+".cfg"
	Profile.ensure_loaded()
	Profile.unlocked.append("lan")
	Profile.save()
	var old := ConfigFile.new()
	old.set_value("campaign","played",["level1","level5"])
	old.set_value("campaign","completed",["level1","level5"])
	old.set_value("campaign","last_played","level5")
	check(old.save(Progress.override_path)==OK,"临时旧档")
	var digest := FileAccess.get_sha256(Progress.override_path)
	change_scene_to_file(MAIN)
	if not await arrive(MAIN): return
	var menu: Node = current_scene.get_node("MenuNavigation")
	check(menu.progress.is_completed(&"level5") and menu.progress.get_last_played_level()==&"level5","保留五关档案")
	check(digest==FileAccess.get_sha256(Progress.override_path),"加载不改写原存档")
	current_scene._start_screen.start_button.pressed.emit()
	menu.character_select.get_node("%ConfirmButton").pressed.emit()
	for size in [Vector2i(1280,720),Vector2i(720,720),Vector2i(540,900)]:
		root.size = size
		await frames(4)
		var rects: Array[Rect2] = []
		for i in range(1,8):
			var button: Button = menu.level_select.get_level_button(StringName("level%d"%i))
			check(button != null and button.is_visible_in_tree() and not button.disabled,"行旅图入口 "+str(i))
			var rect := button.get_global_rect()
			for prior in rects: check(not prior.intersects(rect),"入口无重叠 "+str(size)+" / "+str(i))
			rects.append(rect)
		await capture("选关-"+str(size.x))
	root.size = Vector2i(1280,720)
	if failures:
		await cleanup()
		return
	menu.level_select.get_level_button(&"level7").pressed.emit()
	if not await arrive("res://scenes/dungeon/Level07Run.tscn"): return
	bind_run()
	check(host.set_paused(true),"暂停")
	check(host.set_paused(false),"继续")
	host.get_node("MenuNavigation").return_to_level_select()
	if not await arrive(MAIN): return
	menu = current_scene.get_node("MenuNavigation")
	check(menu.progress.has_played(&"level7") and not menu.progress.is_completed(&"level7"),"直接进入不伪造通关")
	menu.level_select.start_button.pressed.emit()
	current_scene._start_screen.continue_requested.emit()
	if not await arrive("res://scenes/dungeon/Level07Run.tscn"): return
	check(current_scene._hud.visible and current_scene.level_id==7,"继续游戏返回上次探索")
	await cleanup()
