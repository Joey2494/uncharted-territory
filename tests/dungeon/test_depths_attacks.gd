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
			world.use_fixture("valve")
			player.position = Vector3(40,0.05,0)
		else:
			world.step = world.Step.SIGNAL
			world.shut = true
			player.position = Vector3(5,0.05,0)
			for lamp in world.lamps: lamp.show()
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
			await walk(8,4)
			await use()
			saved = true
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
