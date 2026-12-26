extends "res://tests/dungeon/test_depths_campaign.gd"
## 独立战斗场景。直接布置至战前，角色通过原有移动、普攻、补给和交互入口打完整首领。
func run() -> void:
	var token := str(Time.get_ticks_usec())
	Profile.override_path = "user://combat-profile-"+token+".cfg"
	Progress.override_path = "user://combat-campaign-"+token+".cfg"
	Profile.ensure_loaded()
	Profile.unlocked.append("lan")
	Profile.save()
	for level in [6,7]:
		if level==6 and "--seven" in OS.get_cmdline_user_args(): continue
		if level==7 and "--six" in OS.get_cmdline_user_args(): continue
		var id := "knight" if level==6 else "lan"
		check(Profile.set_selected_character(id),"选择"+id)
		var path := "res://scenes/dungeon/Level0%dRun.tscn" % level
		change_scene_to_file(path)
		if not await arrive(path): return
		current_scene._on_run_started()
		bind_run()
		player._invulnerability_remaining = 0.0
		check(player.character_id==id,"选角进入战斗")
		if level==6:
			world.feeding = true
			world.cleared = true
			world.cycle.labeled = 3
			world.raise_press()
			player.position = Vector3(39,0.05,-6.8)
			await frames(5)
			check(player.can_process() and player.has_meta("arrival_protection") and not player.take_damage(1),"进入断管区不冻结，入场保护有效")
			await frames(25)
			check(player.can_process() and player.has_meta("arrival_protection"),"可继续交互，保护仍在")
			await use()
			check(world.cycle.cuts==1,"按交互键切断回流管")
			await frames(194)
			await walk(39,6.8)
			await use()
			await walk(42,4.5)
			await use()
			await answer([2,1,0,3])
			await frames(281)
			await answer([0])
			check(world.cycle.window>9.0,"按 E 断管唤名，真实暴露炉眼")
			if failures: break
		else:
			world.step = world.Step.SIGNAL
			world.shut = true
			world.rings.ring = true
			world.rings.has_shadow = true
			world.refuge.book = true
			world.route.unlock_heart()
			for lamp in world.lamps: lamp.show()
			player.position = Vector3(5,0.05,2)
			await walk(2.5,1.25)
			check(world.boss.is_encounter_active() and world.route.stripes[1].visible,"沿灯路踏入夜心与晦交战")
		await frames(5)
		await battle()
		await preload("res://tests/dungeon/battle_reader_check.gd").confirm(self, host)
		check(world.boss.is_dead() and not player.is_dead(),"实际攻击完成"+str(level))
		if failures: break
	await cleanup()

func battle() -> void:
	var enemy: Node = world.boss
	var ranged: bool = player.character_id == "lan"
	var slot: Node = player.get_node("WeaponLoadout")
	var attacks := 0
	var steps := 0
	var count := 0
	var saved := false
	while not enemy.is_dead() and not player.is_dead() and steps<2400:
		_release()
		steps += 1
		if enemy.shield:
			# 第三灯先解除伤夜，再向北借影，最后到西南安装散光环。
			for i in [2,1,0]:
				var point: Vector2=world.LAMPS[i]
				await walk(point.x,point.y)
				await use()
				if i==2: await answer([0,0,0,0])
				if i==1:
					await walk(world.rings.WICK.x,world.rings.WICK.y)
					await use()
				if failures: break
			var panel: Node=host._story.panel
			check(is_instance_valid(panel),"一灯散光与聚光选择")
			if failures: break
			panel.buttons[0].pressed.emit()
			await frames(75)
			saved = not enemy.shield and world.lamps.all(func(lamp): return lamp.visible)
			check(saved,"原交互重燃三盏灯，恢复攻击窗口")
			if failures: break
		if player.hp <= 6 and host._items.potion_count > 0:
			host._items.try_use_potion()
		var offset: Vector2 = enemy.point()-world.here()
		var dir := offset.normalized()
		var distance := 5.35 if ranged else 1.89
		if offset.length()>distance or count < 10:
			if absf(dir.x) > 0.03: Input.action_press(&"move_right" if dir.x>0 else &"move_left",absf(dir.x))
			if absf(dir.y) > 0.03: Input.action_press(&"move_backward" if dir.y>0 else &"move_forward",absf(dir.y))
			count += 1
		elif ranged and slot.slots[slot.active].ammo<=0:
			if slot.reserve_ammo()>0: slot.try_reload()
			else: slot.try_switch()
		elif slot.try_attack():
			attacks += 1
		await physics_frame
	_release()
	print("REAL_ATTACK ",player.character_id," hits attempted=",attacks," hp=",player.hp," target=",enemy.hp," relit=",saved," frames=",steps)
