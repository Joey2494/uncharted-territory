extends "res://tests/dungeon/test_level04_routes.gd"
## 从正式选关开始，验证地图事件经过同一套 HUD、结算及持久化入口。
const PROFILE := preload("res://scripts/integration/player_profile.gd")
const PROGRESS := preload("res://scripts/integration/campaign_progress.gd")
const FOURTH := "res://scenes/dungeon/Level04Run.tscn"
const PALACE := "res://scenes/dungeon/Level05Run.tscn"
var host: Node
var progress

func run() -> void:
	var token := "%d-%d" % [OS.get_process_id(),Time.get_ticks_usec()]
	PROFILE.override_path = "user://observatory-profile-%s.cfg" % token
	PROGRESS.override_path = "user://observatory-progress-%s.cfg" % token
	PROFILE.set_coins(50)
	progress = PROGRESS.new()
	change_scene_to_file("res://Main.tscn")
	await frames(12)
	current_scene.get_node("EnemyCodexController")._auto_popup = false
	var nav := current_scene.get_node("MenuNavigation")
	current_scene._start_screen.start_button.pressed.emit()
	check(nav.character_select.is_visible_in_tree(), "已有角色档案从主菜单打开角色页")
	nav.character_select.get_node("%ConfirmButton").pressed.emit()
	await frames(3)
	var selector: Button = nav.level_select.get_level_button(&"level4")
	check(is_instance_valid(selector) and selector.is_visible_in_tree() and not selector.disabled,"选关页正式第四关卡片")
	if selector:
		selector.pressed.emit()
		await wait_handoff(FOURTH)
		host = current_scene
		check(host.scene_file_path == FOURTH and host.get_run_state() == host.RunState.PLAYING,"从正式卡片进入战役宿主")
		if not failures: await play_campaign()
		if not failures: await continue_and_lose()
	await preload("res://tests/dungeon/battle_reader_check.gd").close_run(self)
	for path in [PROFILE.override_path,PROGRESS.override_path]:
		if FileAccess.file_exists(path): DirAccess.remove_absolute(ProjectSettings.globalize_path(path))
	print("LEVEL04_CAMPAIGN: %d checks, %d failures" % [checks, failures])
	quit(1 if failures else 0)

func play_campaign() -> void:
	level = host._dungeon
	var hud: Control = host._hud
	check(hud.scene_file_path == "res://scenes/ui/hud.tscn" and hud.is_visible_in_tree(),"显示前三关使用的 HUD 实例")
	check(hud.hp_bar.is_visible_in_tree() and hud.energy_bar.is_visible_in_tree() and hud.hotbar.is_visible_in_tree(),"生命、能量与快捷道具均可见")
	check(progress.get_last_played_level() == &"level4" and not progress.is_completed(&"level4"),"进房写最近游玩，尚未通关")
	check(hud.total_rooms == 12 and hud.room_segments.get_child_count() == 12,"按 12 个房间显示探索段")
	var tracker: Control = hud.get_node("LevelObjective")
	check(tracker._snapshot.tasks.size() == 8 and tracker._snapshot.tasks[0].id == "combat_B", "统一任务栏读取第四关主线，不访问第二关接口")
	check(tracker.quest_map.open_map() and paused, "统一地图按钮可打开第四关地图")
	check(tracker.quest_map.view.snapshot.rooms.size() == 12 and tracker.quest_map.view.snapshot.paths.size() == 16 and tracker.quest_map.view.snapshot.target.id == "combat_B", "第四关地图来自十二房和实际通路，标记首个主线目标")
	tracker.quest_map.close_map()
	check(not paused and host.get_run_state() == host.RunState.PLAYING, "统一地图关闭后恢复原战役")
	var player: CharacterBody3D = level.player
	player.take_damage(player.shield+1)
	await frames(3)
	check(hud.hp_bar.value == player.hp and player.hp == player.max_hp-1 and player.shield == 0,"真实掉盾与失血后血条更新")
	player.spend_energy(6)
	await frames(3)
	check(absf(hud.energy_bar.value-player.energy) < 1 and player.energy < player.max_energy,"真实消耗驱动能量条")
	check(not host._boss_bar.visible,"终战前隐藏首领面板")
	await clear("B",1,3)
	check(tracker._snapshot.tasks[0].done, "B 清场更新正式任务栏")
	await cross("B","C")
	check(level.layout.passage_open("C","E") and level.layout.passage_open("C","F"), "正式战役分岔同时开放")
	check(tracker._snapshot.get("focus",{}).get("id") == "wings", "统一任务栏允许同时选择东西翼")
	check(tracker.quest_map.open_map(), "从 C 打开任务地图")
	var markers: Array = tracker.quest_map.view.snapshot.target.get("markers",[])
	var wings: Array[String] = []
	for marker in markers: wings.append(marker.id)
	wings.sort()
	check(wings == ["E","F"], "地图同时标记 E、F 两个选择")
	tracker.quest_map.close_map()
	await cross("C","F")
	await clear("F",-2,3)
	check(tracker._snapshot.tasks[tracker._snapshot.current].id == "calibrated", "先打 F 后任务栏指向 E 柜")
	check_trial_gates(false)
	await cross("F","E")
	await use(&"p_safe")
	if failures: return
	check(level.puzzles.modal_open() and paused,"开密码柜冻结玩法")
	await key_press(KEY_ESCAPE)
	check(not level.puzzles.modal_open() and not paused and host.get_run_state() == host.RunState.PLAYING,"Esc 只退出当前密码柜")
	await use(&"p_safe")
	for code in [KEY_UP,KEY_KP_ADD,KEY_RIGHT,KEY_DOWN,KEY_RIGHT,KEY_MINUS,KEY_MINUS]: await key_press(code)
	check(level.puzzles.digits == [2,9,8], "在密码柜中选位、调整和回绕")
	await key_press(KEY_ENTER)
	await frames(75)
	check(level.puzzles.calibrated and not paused and host._story.has_evidence("coast_projection"),"数字柜解开后恢复战役并取得星片")
	check(not level.layout.passage_open("E","K"),"主线无需白鸦账本")
	await key_press(KEY_TAB)
	check(not paused and not host._hud.get_node("LevelObjective").quest_map.root.visible,"Tab 不再打开第四关地图")
	await key_press(KEY_M)
	check(paused and host._hud.get_node("LevelObjective").quest_map.root.visible,"M 打开统一地图")
	await key_press(KEY_ESCAPE)
	check(not level.is_modal_open() and host.get_run_state() == host.RunState.PLAYING and not paused,"关闭地图后继续同一局")
	check_trial_gates(true)
	await cross("E","H")
	await frames(370)
	await clear("H",1,2)
	await cross("H","I")
	check(level.combat.active_room == "" and not host._boss_bar.visible, "安全门廊尚未激活首领")
	await go("I",3,4)
	var boss = level.combat.boss_guard()
	check(is_instance_valid(boss) and host._boss_bar.is_visible_in_tree(),"跨入主穹顶显示共享 Boss 条")
	if not is_instance_valid(boss): return
	check_trial_stars()
	boss.take_damage(1)
	check(host._boss_bar.hp_bar.value == boss.hp and host._boss_bar.hp_bar.max_value == boss.max_hp,"Boss 条跟随实际生命")
	boss.take_damage(999)
	await frames(2)
	check(level.combat.enemy_count() > 0 and not level.is_exit_open() and not progress.is_completed(&"level4"),"女巫先倒下，尖蓟近卫仍能守门")
	await clear("I",3,4)
	var earnings: int = level.inventory.gold
	check(earnings > 50 and PROFILE.coins == 50 and not progress.is_completed(&"level4"),"本轮金币成功之前不入永久钱包")
	var carried := {}
	for id in PROFILE.BAG_IDS: carried[id] = level.inventory.get_count(id)
	await cross("I","J")
	await go("J",0,-2)
	host._on_exit_reached()
	check(host.get_run_state() == host.RunState.PLAYING,"只站在升降台上仍须亲手收针")
	await fold_needle(false)
	var result: Control = hud.get_result_screen()
	check(host.get_run_state() == host.RunState.VICTORY and is_instance_valid(result),"登台打开正式胜利结算")
	if not result: return
	check(not result.next_level_button.visible and progress.is_unlocked(&"level5"),"第四关结算使用下潜入口进入第五关，避免重复按钮")
	check(result.get_node("%PalaceDescentButton").visible,"重燃圣灯后的结算可随白鸦下潜")
	check(host._run_result.rooms_visited == 8 and host._run_result.rooms_total == 12,"零支线结算显示探索八房")
	var disk := ConfigFile.new()
	check(disk.load(PROGRESS.override_path) == OK,"能从磁盘重新打开穿行者手记")
	var pages: Dictionary = disk.get_value("expedition","pages",{})
	check(pages.has("coast_projection") and pages.has("needle_folded") and pages.has("lamp_lit"), "校准、收针和重燃写入正式手记")
	var route: Dictionary = pages.get("return_bay", {})
	check("A" in route.get("rooms", []) and "J" in route.get("rooms", []) and "IJ" in route.get("links", []),
		"结算纸背保留了走过的房间与通往升降台的线路")
	check(not pages.has("fourth_portrait") and host._run_result.completion_summary.contains("七天"),"跳过暗房仍可获得主线结局，支线档案未解锁")
	check("七天" in result.summary_label.text and "沉城" in pages.lamp_lit.body, "跳过可选手记也能交代救援窗口")
	check(progress.is_completed(&"level4") and PROFILE.coins == earnings,"通关写进度且不重复入账金币")
	check(PROFILE.inventory == carried,"成功通关将全部剩余道具保存到永久背包")
	check(tracker._snapshot.complete and tracker.get_node("%QuestTask").text == "关卡目标已完成", "实际登台同步更新统一任务栏完成状态")
	host._on_exit_reached()
	check(PROFILE.coins == earnings,"重复出口信号不重复发奖")
	result.get_node("%PalaceDescentButton").pressed.emit()
	await wait_handoff(PALACE)
	check(current_scene.scene_file_path == PALACE and not current_scene.practice_run and current_scene._story.reader.is_open(), "从第四关结算进入王城，当天故事使用正式读物")
	check(progress.get_last_played_level() == &"level5" and PROFILE.coins == earnings and PROFILE.inventory == carried, "正式下潜写第五关最近进度并保留已结算钱包和背包")

func continue_and_lose() -> void:
	var wallet: int = PROFILE.coins
	var backpack: Dictionary = PROFILE.inventory.duplicate(true)
	change_scene_to_file("res://Main.tscn")
	await wait_handoff("res://Main.tscn")
	current_scene._start_screen.get_node("%ContinueButton").pressed.emit()
	await wait_handoff(PALACE)
	host = current_scene
	if host._story.reader.is_open(): host._story.reader.close()
	check(host.scene_file_path == PALACE and not host.practice_run and host.get_run_state() == host.RunState.PLAYING,"从主菜单继续正式第五关")
	if failures: return
	level = host._dungeon
	check(host._player.hp == host._player.max_hp,"继续游戏按既有规则重新整备")
	if host._story.reader.is_open(): host._story.reader.close()
	host._items.add_gold(8)
	host._items.add_item(0,3)
	level.player.take_damage(999)
	await frames(180)
	check(host.get_run_state() == host.RunState.REVIVE,"死亡后先提供复活或重新开始的选择")
	host._revive.abandon()
	check(host.get_run_state() == host.RunState.DEAD and is_instance_valid(host._hud.get_result_screen()),"死亡显示统一失败面板")
	check(PROFILE.coins == wallet and PROFILE.inventory == backpack and host._items.pending_gold() == 0 and progress.is_completed(&"level4"),"最终失败只丢弃当局变动，保留已存金币、背包与通关记录")

func key_press(code: Key) -> void:
	var event := InputEventKey.new()
	event.keycode = code
	event.physical_keycode = code
	event.pressed = true
	root.push_input(event)
	await frames(2)
	event = event.duplicate()
	event.pressed = false
	root.push_input(event)
	await frames(2)

func check_trial_stars() -> void:
	var trial: Node3D = level.trial
	var player: CharacterBody3D = level.player
	var original := player.global_position
	var life: int = player.hp + player.shield
	var witch = level.combat.boss_guard()
	check(trial.cell_at(trial.global_position + Vector3(10.4,0,5)) == 9,"穹顶外沿归入对应投影，不按全场判伤")
	for digit in [2,9,8]:
		trial.advance(trial.START+0.26-trial.elapsed)
		check(trial.dark and trial.safe == digit and trial._chart.visible, "交接星片指出安全格 " + str(digit))
		player.global_position = trial.global_position + trial.cell_center(digit)
		var targeted: Array[int] = []
		for i in 8:
			var target: int = trial.brightest
			check(target != digit and target not in targeted and target == witch.star_target and trial._flashes[target-1].visible and not witch.begin_attack(witch.Move.TRIPLE),"黎只对最亮格施法，跳过安全格且不瞄玩家")
			targeted.append(target)
			trial.advance(trial.FIRST_CAST+i*trial.INTERVAL+0.01-trial.elapsed)
		check(player.hp + player.shield == life and trial.cell_at(player.global_position) == digit, "入安全格免疫落光 " + str(digit))
		trial.advance(trial.CYCLE-trial.elapsed+0.01)
		check(not trial.dark and not trial._wash.visible and witch.star_target == 0, "暗场后恢复明场及常规施法")
	level.puzzles.calibrated = false
	player.global_position = trial.global_position + trial.cell_center(3)
	player._invulnerability_remaining = 0
	trial.advance(trial.FIRST_CAST+0.02-trial.elapsed)
	check(not trial._chart.visible and trial._last_cell == 1 and player.hp + player.shield == life and trial.brightest == 3,"不看星片也可观察亮格躲开首次落光，不伤及别格")
	trial.advance(trial.INTERVAL)
	check(player.hp + player.shield < life and trial.impacts == 26, "玩家所在的 3 格被击中时才受伤")
	level.puzzles.calibrated = true
	var after: int = player.hp + player.shield
	player._invulnerability_remaining = 0
	trial.advance(0.1)
	check(player.hp + player.shield == after, "同一次落光只结算一次")
	trial.advance(trial.CYCLE-trial.elapsed+0.01)
	player.global_position = original
