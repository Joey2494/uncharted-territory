extends "res://tests/dungeon/test_depths_campaign.gd"
## 独立验证第七关，直接走原行旅图。--lan 测未受伤、无追击的另一条路径。
func run() -> void:
	var token := str(Time.get_ticks_usec())
	Profile.override_path = "user://depths-profile-" + token + ".cfg"
	Progress.override_path = "user://depths-campaign-" + token + ".cfg"
	Profile.ensure_loaded()
	var first_pass := OS.get_cmdline_user_args().has("--lan")
	if first_pass:
		Profile.unlocked.append("lan")
		Profile.set_selected_character("lan")
	if "--hazards" in OS.get_cmdline_user_args():
		Profile.unlocked.append("iron")
		Profile.set_selected_character("iron")
	check(Profile.save(),"隔离试玩档")
	root.size = Vector2i(1280,720)
	change_scene_to_file(MAIN)
	if not await arrive(MAIN): return
	var menu := current_scene.get_node("MenuNavigation")
	current_scene._start_screen.start_button.pressed.emit()
	menu.character_select.get_node("%ConfirmButton").pressed.emit()

	var final_path := "res://scenes/dungeon/Level07Run.tscn"
	var button: Button = menu.level_select.get_level_button(&"level7")
	check(button != null and button.is_visible_in_tree() and not button.disabled,"原行旅图入口")
	await capture("行旅图")
	if not failures:
		button.pressed.emit()
		if not await arrive(final_path): return
		bind_run()
		if "--hazards" in OS.get_cmdline_user_args(): await _check_quake()
		else: await night()
	await cleanup()

func _health() -> int:
	return player.hp+player.shield

func _check_quake() -> void:
	# 让最慢的近战角色在近身距离迎接实际蓄力。每轮只控制招式顺序，靠移动键进圈。
	check(player.character_id=="iron","以守卫的基础步速验收环震")
	world.step=world.Step.SIGNAL
	world.route.unlock_heart()
	for lamp in world.lamps: lamp.show()
	player.position=Vector3(1.72,.05,-.96)
	await frames(3)
	var enemy: Node=world.boss
	var initial:=_health()
	for i in 3:
		player._invulnerability_remaining=0.
		player.position=world.pos(world.LAMPS[i].normalized()*1.9,.05)
		enemy.cycle=2
		enemy.cooldown=0.
		world.conflict.skip=30.
		await frames(3)
		check(enemy.wind>2. and is_equal_approx(enemy.radius,10.5),"环震覆盖三灯")
		check(world.gale.playing and world.refuge_rings.all(func(v): return v.visible),"风声与金圈同步预警")
		await frames(20)
		await walk(world.LAMPS[i].x,world.LAMPS[i].y)
		print("NIGHT_QUAKE lamp=",i," speed=",player.walk_speed," time_left=",enemy.wind)
		check(enemy.wind>.1,"观察三分之一秒后步行仍赶得及避震")
		await frames(ceili(enemy.wind*60.)+4)
		check(_health()==initial and not world.gale.playing,"亮灯免除环震，风声结束")
	await frames(28)
	check(world.drained and not world.lamps[2].visible,"第三灯等到环震结束才会熄灭")
	await use()
	check(world.lamps[2].visible,"补亮第三灯可以继续避震")
	# 灯下可射击的位置仍应被红印和弦月命中。
	player.position=Vector3(0,.05,-5.9)
	enemy.cycle=0
	enemy.cooldown=0.
	await frames(66)
	check(_health()<initial,"红印命中亮灯范围内的玩家")
	var after:=_health()
	player._invulnerability_remaining=0.
	enemy.cooldown=30.
	world.conflict.skip=0.
	world.rings.angry=true
	await frames(75)
	check(_health()<after,"狂暴弦月也能命中亮灯范围内的玩家")
