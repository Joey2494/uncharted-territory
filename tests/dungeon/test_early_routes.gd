extends "res://tests/dungeon/test_campaign_flow.gd"
## 以实际玩家胶囊沿新走廊做连续碰撞查询。可在有渲染设备时附加 -- --early-capture 采集画面。

func run() -> void:
	var id := str(OS.get_process_id())
	PROFILE.override_path = "user://watch-route-"+id+".cfg"
	PROGRESS.override_path = "user://mine-route-"+id+".cfg"
	PROFILE.ensure_loaded()
	PROFILE.save()
	if "--iron" in OS.get_cmdline_user_args():
		if "iron" not in PROFILE.unlocked: PROFILE.unlocked.append("iron")
		check(PROFILE.set_selected_character("iron"),"切换 Iron")
	change_scene_to_file(FIRST)
	await scene_ready()
	var first := current_scene
	first._on_run_started()
	var world: Node3D = first._dungeon
	var player: CharacterBody3D = first._player
	await create_timer(1.1).timeout
	await go(player,Vector3(0,0.05,-18))
	await photo(world,"watch")
	track(player,Vector2(0,0),Vector2(0,-26))
	track(player,Vector2(0,-23),Vector2(15,-23),true)
	track(player,Vector2(0,-23),Vector2(0,-40),true)
	if "--retry" in OS.get_cmdline_user_args():
		await watch_order(first,true)
	else:
		await watch_order(first,false)
	track(player,Vector2(0,-23),Vector2(21,-23))
	track(player,Vector2(0,-23),Vector2(0,-41))
	track(player,Vector2(0,-23),Vector2(-22,-23))
	await photo(world,"order")
	await go(player,Vector3(1,0.05,-47.7))
	for frame in 220:
		if world.watch.salute.visible: break
		await physics_frame
	var boss: Node3D = first._boss
	check(world.watch.salute.visible,"未签名撤令仍有交令窗口")
	for i in 27: await physics_frame
	await photo(world,"salute")
	await console_at(first,world.watch.salute,Vector3(0,0.05,2.2))
	check(not boss.recalled and not first._boss_defeated and world.watch.get("handed_over")==false,"未签名撤令无法结束战斗")
	await defeat(world,["RuinGatekeeper"])
	var ending := "battle_1_l1_boss_force_iron" if player.character_id=="iron" else "battle_1_l1_boss_force"
	check(first._story.has_evidence(ending) and not first._story.evidence[ending].body.contains("命令……现在到了"),"拒绝后强攻不触发交令台词")
	await create_timer(1.2).timeout
	track(player,Vector2(0,-52),Vector2(0,-72))
	await go(player,Vector3(0,.05,-72))
	check(first.get_run_state()==first.RunState.VICTORY and first._run_result.completion_summary.contains("铜卫倒下了") and not first._run_result.completion_summary.contains("交岗"),"正面击败守门者的结算与交令分开")
	change_scene_to_file(SECOND)
	await scene_ready()
	var host := current_scene
	host._on_run_started()
	world = host._dungeon
	player = host._player
	await go(player,Vector3(0,0.05,-26))
	await defeat(world,["Enemies/Hub1","Enemies/Hub2", "Enemies/Hub3", "Enemies/Hub4"])
	await create_timer(1.1).timeout
	await console_at(host,world.get_node("Devices/WestPanel"))
	check(world.dispatch.sign_read and host._story.has_evidence("cave_plate"),"翻开供电牌并收录留言")
	await go(player,Vector3(28,0.05,-26))
	await defeat(world,["Enemies/Relay1","Enemies/Relay2", "Enemies/Relay3", "Enemies/Relay4"])
	await reconnect(host)
	await create_timer(1.1).timeout
	track(player,Vector2(28,-30),Vector2(28,-45))
	track(player,Vector2(28,-45),Vector2(18,-45))
	# 从西侧回环进入前厅时，最近的存档点应为刚经过的 B。
	if "--retry" in OS.get_cmdline_user_args(): await go(player,Vector3(0,0.05,-26))
	await assay(host)
	track(player,Vector2(-34,-29),Vector2(-34,-50))
	track(player,Vector2(-32,-52),Vector2(-23,-52),true)
	await ticket_and_switch(host)
	track(player,Vector2(-32,-52),Vector2(-22.5,-52))
	track(player,Vector2(-22.5,-52),Vector2(-22.5,-45))
	track(player,Vector2(-22.5,-45),Vector2(10,-45))
	track(player,Vector2(0,-45),Vector2(0,-29))
	track(player,Vector2(14,-45),Vector2(14,-60))
	await go(player,Vector3(14,0.05,-43))
	await photo(world,"switches")
	await go(player,Vector3(15,0.05,-64.5))
	await photo(world,"cart")
	await console_at(host,world.dispatch.brake)
	await create_timer(1.2).timeout
	check(world.dispatch.impact and world.boss.cracked>0,"矿车撞击实际命中")
	world.boss.set_physics_process(false)
	var shell: Node3D = world.boss
	# 用遮蔽场外的站位避免假人因长时间停留在轨上被反复击杀。
	await go(player,Vector3(0,0.05,-26))
	shell.set_physics_process(true)
	await create_timer(10.2).timeout
	check(shell.cracked == 0 and not world.dispatch.brake.enabled,"十秒后外壳恢复，矿车尚在冷却")
	await create_timer(14.3).timeout
	check(world.dispatch.brake.enabled,"回到坡顶后二十秒车闸复位")
	for path in [PROFILE.override_path, PROGRESS.override_path]:
		if FileAccess.file_exists(path): DirAccess.remove_absolute(ProjectSettings.globalize_path(path))
	await preload("res://tests/dungeon/battle_reader_check.gd").close_run(self)
	print("EARLY_ROUTES: %d checks, %d failures"%[checks,failures])
	quit(1 if failures else 0)

func track(player: CharacterBody3D,a: Vector2,b: Vector2,blocked := false) -> void:
	var pose := player.global_transform
	pose.origin = Vector3(a.x,0.06,a.y)
	var travel := Vector3(b.x-a.x,0,b.y-a.y)
	var hit := KinematicCollision3D.new()
	var struck := player.test_move(pose,travel,hit,0.001)
	var object := str(hit.get_collider().get_path()) if struck and hit.get_collider() else "none"
	check(struck==blocked,"%s → %s 碰撞 %s"%( [a,b,object]))
	var query := PhysicsRayQueryParameters3D.new()
	query.collision_mask = 1
	for i in ceili(travel.length()):
		query.from = pose.origin+travel.normalized()*i+Vector3.UP*0.35
		query.to = query.from+Vector3.DOWN
		check(not player.get_world_3d().direct_space_state.intersect_ray(query).is_empty(),"地面连续 "+str(query.from))

func photo(world: Node3D, which: String) -> void:
	if "--early-capture" not in OS.get_cmdline_user_args(): return
	world.get_node("Camera3D").reset_follow()
	await snapshot(which)
	if which == "order":
		for step in ["lock","weight","circuit"]:
			world.watch.desk.open(step,func() -> void: pass)
			if step == "lock": world.watch.desk._turn(0,1)
			world.watch.desk.check()
			await snapshot(step)
			world.watch.desk.close()

func snapshot(which: String) -> void:
	await process_frame
	for frame in 5: await RenderingServer.frame_post_draw
	var image := root.get_texture().get_image()
	image.save_png(OS.get_environment("APPDATA")+"/"+which+".png")

# 在激活真实遭遇后阵亡，核对按钮承诺的房名、重生坐标和缓冲结束后的存档。
func defeat(map: Node, paths: Array) -> void:
	if "--retry" in OS.get_cmdline_user_args() and paths[0] in ["MeleeEnemy","Enemies/Relay1","Enemies/Antechamber1"]:
		var host: Node = map.get_parent()
		var player: CharacterBody3D = host._player
		var safety: Node = host._safety
		var fighting_at := player.global_position
		var point: Vector3 = safety.checkpoint
		var label: String = safety.checkpoint_name
		check(label.begins_with("B ") and safety.is_combat(),"从 B 存档点进入战斗 " + paths[0])
		for attempt in 2:
			player._invulnerability_remaining = 0.0
			player.take_damage(9999)
			for frame in 300:
				if host.get_run_state() == host.RunState.REVIVE: break
				await physics_frame
			check(host.get_run_state() == host.RunState.REVIVE,"真实阵亡后可重试")
			if host.get_run_state() != host.RunState.REVIVE: return
			var choice_text: Label = host._revive.panel.get_node("Center/Card/Padding/Content/Description")
			check(choice_text.text.contains(label),"重试提示显示最近的存档名")
			host._revive.abandon_button.pressed.emit()
			check(player.global_position.distance_to(point) < 0.1,"回到已记录的坐标 "+label)
			for frame in 85: await physics_frame
			check(safety.room_label == label and safety.checkpoint_name == label,"过门保护结束仍在原存档房")
			await go(player,fighting_at)
			check(safety.is_combat(),"可重新进入遭遇")
	await super.defeat(map,paths)
