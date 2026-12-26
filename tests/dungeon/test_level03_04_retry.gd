extends SceneTree
## 走宿主的死亡演出、重试与清场流程，验证房间重进时不会重复生成已击败的守卫。
const Profile = preload("res://scripts/integration/player_profile.gd")
const Progress = preload("res://scripts/integration/campaign_progress.gd")
const Reader = preload("res://tests/dungeon/battle_reader_check.gd")
var failures := 0
var checks := 0
var host: Node
var level: Node3D
var player: CharacterBody3D

func _initialize() -> void:
	var suffix := str(OS.get_process_id()) + ".cfg"
	Profile.override_path = "user://retry-mid-profile-" + suffix
	Progress.override_path = "user://retry-mid-progress-" + suffix
	run.call_deferred()

func check(ok: bool, label: String) -> void:
	checks += 1
	if not ok:
		failures += 1
		printerr("FAIL ",label)

func run() -> void:
	for index in [3, 4]:
		change_scene_to_file("res://scenes/dungeon/Level%02dRun.tscn" % index)
		for i in 10: await process_frame
		host = current_scene
		host._on_run_started()
		level = host._dungeon
		player = host._player
		await exercise(index)
		await Reader.close_run(self)
	for path in [Profile.override_path, Progress.override_path]:
		if FileAccess.file_exists(path): DirAccess.remove_absolute(ProjectSettings.globalize_path(path))
	print("LEVEL03_04_RETRY: %d checks, %d failures" % [checks,failures])
	quit(1 if failures else 0)

func arrive(point: Vector3) -> void:
	player.global_position = point
	player.velocity = Vector3.ZERO
	for i in 5: await physics_frame
	for i in 90:
		if not player.has_meta("arrival_protection"): break
		await physics_frame
	check(not player.has_meta("arrival_protection") and player.can_process(),"进房保护正常结束")

func roster(index: int) -> Array:
	return level._encounters[0].get_encounter_enemies() if index == 3 else level.combat._enemies.duplicate()

func exercise(index: int) -> void:
	var checkpoint: Vector3 = host._safety.checkpoint
	var battle := Vector3(-25, 0.05, 3) if index == 3 else Vector3(1, 0.05, -21)
	await arrive(battle)
	check(level.is_combat_active() and roster(index).size() == 4, "进场封门并唤醒四名守卫")
	if roster(index).is_empty(): return
	roster(index).front().take_damage(999)
	for tick in 3: await physics_frame
	var survivors := roster(index)
	check(survivors.size() == 3, "部分击杀后仍在战斗中")
	var coins: int = host._items.gold
	player._invulnerability_remaining = 0
	player.take_damage(999)
	for i in 220:
		if host.get_run_state() == host.RunState.REVIVE: break
		await physics_frame
	check(host.get_run_state() == host.RunState.REVIVE, "死亡后进入复活选择")
	if host.get_run_state() != host.RunState.REVIVE: return
	check(host.retry_checkpoint(), "选择从检查点重试")
	check(host.get_run_state() == host.RunState.PLAYING and host._dungeon == level and not paused, "继续同一关卡进度")
	check(not level.is_combat_active() and player.global_position.is_equal_approx(checkpoint), "解锁战斗并回到安全起点")
	check(player.hp == player.max_hp and player.energy == player.max_energy and player.has_meta("arrival_protection"), "满血满蓝复活并重新给予保护")
	check(host._items.gold == coins, "已获金币保留")
	for i in 85: await physics_frame
	check(not level.is_combat_active() and not player.is_dead(), "保护结束后检查点不受战斗干扰")
	await arrive(battle)
	check(roster(index) == survivors and survivors.all(func(guard): return guard.is_encounter_active()), "重返房间仅激活三名幸存者")
	for guard in roster(index): guard.take_damage(999)
	for i in 3: await process_frame
	if index == 4: check(not level.layout.passage_open("B","C"),"纸页未读时北桥仍锁闭")
	await Reader.confirm(self, host)
	# 共用升降闸的实测开门动画长 0.9 秒，碰撞更新还要等下一个物理帧。
	for i in 60:
		await physics_frame
		if index == 4 and level.layout.passage_open("B","C"): break
	check(not level.is_combat_active(),"重试后可正常清场")
	check(level._progress.is_complete(&"C") if index == 3 else level.layout.passage_open("B","C"), "%d 关阅读战后纸页后主路放行" % index)
	if index == 4:
		for link in ["DF","FH","HI"]:
			var point: Vector2 = level.REST_LANDINGS[link][0]
			await arrive(Vector3(point.x,.05,point.y))
			check(level._rested.has(link) and not level.is_combat_active(),"安全休整间 "+link)
			check(host._story.has_evidence("observatory_stop_"+link),"休整间可回看线索 "+link)
			var saved: Vector3 = host._safety.checkpoint
			check(saved.distance_to(player.global_position)<0.2 and host._safety.checkpoint_name.ends_with(level.REST_LANDINGS[link][1]), "桥面激活重试点 "+link)
			player._invulnerability_remaining = 0
			check(player.take_damage(999), "休整后模拟失败 "+link)
			for frame in 220:
				if host.get_run_state() == host.RunState.REVIVE: break
				await physics_frame
			check(host.retry_checkpoint() and player.global_position.is_equal_approx(saved), "重试准确回到休整间 "+link)
			for frame in 85: await physics_frame
			check(host._safety.checkpoint.is_equal_approx(saved) and not level.is_combat_active() and not player.is_dead(), "保护结束仍在安全区 "+link)
