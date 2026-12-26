extends "res://tests/scenes/revive_gameplay_tests.gd"
## Regression: restoring the actor must also preserve the live dungeon lifecycle.
func _initialize() -> void:
	PROFILE.override_path = "user://revive-world-profile.cfg"
	PROGRESS.override_path = "user://revive-world-progress.cfg"
	PROFILE.ensure_loaded()
	run.call_deferred()

func revive_in_battle(enemies: Array, level: int) -> void:
	var health: Array = []
	for enemy in enemies: health.append(enemy.hp)
	await kill()
	host._revive.request_use()
	await physics(3)
	var preserved := true
	for index in enemies.size():
		preserved = preserved and enemies[index].can_process() and enemies[index].hp == health[index]
	check(preserved,"Level %d revival during an active encounter preserves and resumes its enemies" % level)

func run() -> void:
	for level in range(1,5):
		PROFILE.inventory = {CATALOG.REVIVE_CARD:2}
		PROFILE.coins = 2*PRICE
		PROFILE.save()
		await start("res://Main.tscn" if level == 1 else "res://scenes/dungeon/Level%02dRun.tscn" % level)
		host._on_run_started()
		await physics(12)
		var world: Node = host._dungeon
		var player: Node3D = host._player
		var elapsed: float = host._elapsed_seconds
		for paid in [false,true]:
			await kill()
			check(host._run_state == host.RunState.REVIVE,"Level %d completes death animation before offering revival" % level)
			if paid: host._revive.request_purchase()
			else: host._revive.request_use()
			await physics(5)
			var active := false
			match level:
				1: active = not world._run_stopped and not world._progress._stopped and not world._encounters[0]._stopped
				2: active = world.is_run_active() and not world._stopped and not world.progress._stopped
				3: active = world.is_run_active() and not world._progress._stopped
				4: active = world.is_run_active() and not world.finished and not world.combat._stopped
			check(active,"Level %d %s revival keeps dungeon progression active" % [level,"paid" if paid else "card"])
			check(player.can_process() and not paused and host._run_state == host.RunState.PLAYING,"Level %d restores world and input processing" % level)
			var position: Vector3 = player.global_position
			Input.action_press("move_backward")
			await physics(10)
			Input.action_release("move_backward")
			check(player.global_position.distance_to(position) > 0.1,"Level %d can actually move after revival" % level)
			check(player.get_node("WeaponLoadout").try_attack(),"Level %d can attack after revival" % level)
			await physics(200)
			check(player.take_damage(1),"Level %d can receive damage after protection expires" % level)
		check(host._elapsed_seconds > elapsed,"Level %d run clock continues" % level)
		match level:
			1:
				await physics(70)
				check(world.get_node("Gates/EntranceGate").is_open(),"Level 1 entrance gate resumes opening after revival")
				world.watch._answer(3)
				player.global_position = Vector3(0,0.05,-21)
				await physics(58)
				var guards: Array = world._encounters[0].get_encounter_enemies()
				check(guards.size()==4 and world._encounters[0]._active,"挑战巡守后四位守卫参战")
				await revive_in_battle(guards,level)
				for guard in guards: guard.take_damage(999)
				await preload("res://tests/dungeon/battle_reader_check.gd").confirm(self,host)
				await physics(75)
				check(world._progress.is_complete(&"l1_crossroads") and world.get_node("Gates/CourtyardGate").is_open(),"Level 1 killing enemies advances progress and opens the route")
			2:
				player.global_position = Vector3(0,0.05,-26)
				await physics(58)
				check(world._encounters[world.HUB]._active and world.get_node("Enemies").can_process(),"Level 2 hub combat and enemy processing resume")
				var guards: Array = world._encounters[world.HUB].get_encounter_enemies()
				check(guards.size()==4,"第二关中庭四名守卫")
				await revive_in_battle(guards,level)
				for guard in guards: guard.take_damage(999)
				await preload("res://tests/dungeon/battle_reader_check.gd").confirm(self,host)
				await physics(75)
				check(world.progress.is_complete(world.HUB) and world.get_node("Gates/HubEast").is_open(),"Level 2 clearing revived combat opens onward gates")
			3:
				check(world.station_available(&"tide"),"Level 3 tide mechanism remains usable after revival")
				var high: bool = world._high
				world.use_station(&"tide")
				check(world._high != high,"Level 3 tide mechanism actually changes the world after revival")
			4:
				player.global_position = world.layout.room_center("B") + Vector3(0,0.1,0)
				await physics(58)
				check(world.combat.active_room == "B" and world.combat.enemy_count() > 0,"Level 4 can trigger a new combat room after revival")
				await revive_in_battle(world.combat._enemies.duplicate(),level)
				for enemy in world.combat._enemies.duplicate(): enemy.take_damage(999)
				await preload("res://tests/dungeon/battle_reader_check.gd").confirm(self,host)
				await physics(12)
				check(world.combat.is_clear("B") and world.combat.active_room == "","Level 4 revived encounter can be cleared to unlock progression")
	root.get_node("MusicManager").stop_music()
	current_scene.queue_free()
	await frames()
	print("REVIVE_WORLD_RESULT: %d checks, %d failures" % [checks,failures])
	quit(1 if failures else 0)
