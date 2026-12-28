extends SceneTree
## 前两关衔接回归。定位玩家以隔离移动距离，用真实伤害、交互与物理出口推进。

const FIRST := "res://Main.tscn"
const SECOND := "res://scenes/dungeon/Level02Run.tscn"
const START := "UILayer/StartScreen/%StartButton"
const PROFILE := preload("res://scripts/integration/player_profile.gd")
const PROGRESS := preload("res://scripts/integration/campaign_progress.gd")
var checks := 0
var failures := 0

func _initialize() -> void:
	run.call_deferred()

func check(ok: bool, message: String) -> void:
	checks += 1
	if not ok:
		failures += 1
		print("FAIL: ", message)

func press(owner: Node, path: String) -> bool:
	var button := owner.get_node_or_null(path) as Button
	if button == null or not button.is_visible_in_tree() or button.disabled:
		check(false, "可操作按钮缺失：" + path)
		return false
	button.pressed.emit()
	if path == START:
		var nav: Node = owner.get_node("MenuNavigation")
		nav.character_select.get_node("%ConfirmButton").pressed.emit()
		nav.level_select.get_level_button(StringName("level%d" % owner.level_id)).pressed.emit()
	return true

func action(name: String) -> void:
	var event := InputEventAction.new()
	event.action = name
	event.pressed = true
	root.push_input(event)
	var released := event.duplicate() as InputEventAction
	released.pressed = false
	root.push_input(released)

func pause_host(host: Node) -> bool:
	action("pause")
	var opened: bool = host.get_run_state() == host.RunState.PAUSED
	check(opened, "ESC 打开共享暂停菜单")
	return opened

func go(player: CharacterBody3D, point: Vector3) -> void:
	player.global_position = point
	for i in 6: await physics_frame
	for i in 90:
		if not player.has_meta("arrival_protection"): break
		await physics_frame
	await physics_frame

func defeat(map: Node, paths: Array) -> void:
	for path in paths:
		check(map.get_node(path).take_damage(999), path + " 实际死亡")
	await preload("res://tests/dungeon/battle_reader_check.gd").confirm(self, map.get_parent())

func scene_ready() -> void:
	# Scene handoff now includes actual threaded resources and optional baked art.
	# A fixed four frames can exit while loading is still in progress.
	var deadline := Time.get_ticks_msec()+45000
	while Time.get_ticks_msec() < deadline:
		await process_frame
		if current_scene == null or root.get_node_or_null("LoadingScreen") != null: continue
		if current_scene.get("_transition_queued") == true or current_scene.get("_transition_executing") == true: continue
		break
	for i in 4:
		await process_frame

## 可见窗口采集复用同一条测试主线。
func checkpoint(_label: String) -> void:
	pass

func run() -> void:
	var run_id := str(OS.get_process_id()) + "-" + str(Time.get_ticks_usec())
	PROFILE.override_path = "user://campaign-test-profile-" + run_id + ".cfg"
	PROGRESS.override_path = "user://campaign-test-progress-" + run_id + ".cfg"
	# 已有档案走选角流程。初次启动另有独立序章，不能在其背后点选隐藏按钮。
	PROFILE.ensure_loaded()
	check(PROFILE.save(), "创建独立的选角测试档案")
	change_scene_to_file(FIRST)
	await scene_ready()
	var first := current_scene
	var dungeon := first.get_node("DungeonTest")
	var player := dungeon.get_node("Player") as CharacterBody3D
	var hud := first.get_node("UILayer/HUD")
	await checkpoint("01_first_menu")
	if not press(first, START):
		finish()
		return
	check(dungeon.get_node("RoomProgress").is_complete(&"l1_entrance"), "菜单开始后完成入口目标")
	await checkpoint("02_first_entrance")
	if first.open_guide():
		check(paused and not dungeon.can_process(), "指引冻结第一关世界")
		await checkpoint("03_first_guide")
		action("pause")
		check(not paused and dungeon.can_process(), "ESC 关闭指引恢复探索")
	if pause_host(first):
		await checkpoint("04_first_paused")
		var seconds: float = first._elapsed_seconds
		var position := player.position
		hud.show_item_message("测试暂停提示")
		var remaining: float = hud._message_remaining
		Input.action_press("move_forward")
		await create_timer(0.22).timeout
		Input.action_release("move_forward")
		check(paused and first._elapsed_seconds == seconds and player.position == position, "暂停冻结世界和通关计时")
		check(hud._message_remaining == remaining, "暂停冻结反馈计时")
		action("pause")
		check(not paused, "ESC 关闭暂停")
	check(not first.has_method("advance_to_level02") or not first.advance_to_level02(), "游戏中拒绝直接跨关")
	# 第一关携带补给房间的真实药剂，验证胜利结算后的永久背包随角色进入下一关。
	await go(player, dungeon.get_node("SupplyPotion").global_position + Vector3(0, 0, 1))
	action("interact")
	check(player.get_node("ItemInventory").potion_count == 1, "第一关实际拾取药剂")
	await create_timer(1.1).timeout
	check(dungeon.get_node("Gates/EntranceGate").is_open(), "入口门实际打开")
	await watch_order(first,true)
	await go(player, Vector3(0, 0.05, -45))
	await defeat(dungeon, ["RuinGatekeeper"])
	check(hud.get_result_screen() == null, "只击败 Boss 不显示通关按钮")
	await create_timer(1.1).timeout
	check(dungeon.is_exit_open(), "第一关出口实际开门")
	await go(player, Vector3(0, 0.05, -72))
	var result: Control = hud.get_result_screen()
	check(is_instance_valid(result) and first._run_state == first.RunState.VICTORY, "实体出口触发第一关胜利")
	if result == null:
		finish()
		return
	action("pause")
	check(not paused and first._run_state == first.RunState.VICTORY, "第一关终局拒绝 ESC")
	await checkpoint("05_first_victory")
	if not press(result, "%NextLevelButton"):
		finish()
		return
	check(not first.advance_to_level02() and not first.restart_run(), "同帧跨关或重开只接收一次")
	await scene_ready()
	check(not is_instance_valid(first), "旧地图已被释放")
	var second := current_scene
	check(second.scene_file_path == SECOND and not paused, "胜利按钮直接进入第二关且树未暂停")
	if second.scene_file_path != SECOND:
		finish()
		return
	var map := second.get_node("DungeonTest")
	player = map.get_node("Player")
	check(second.get_run_state() == second.RunState.PLAYING and map.is_run_active(), "第二关直接开始")
	check(player.hp == player.max_hp, "第二关以满生命开始")
	check(player.get_node("ItemInventory").potion_count == 2, "值房与第一关结算的药剂随永久背包进入第二关")
	await checkpoint("06_second_started")
	await go(player, map.get_node("Regions/Hub").global_position + Vector3.UP * 0.05)
	await defeat(map, ["Enemies/Hub1", "Enemies/Hub2"])
	await create_timer(1.1).timeout
	await go(player, map.get_node("Regions/Relay").global_position + Vector3.UP * 0.05)
	await defeat(map, ["Enemies/Relay1", "Enemies/Relay2"])
	await reconnect(second)
	check(map.relay_activated, "按 E 真正启动导能核心")
	await create_timer(1.1).timeout
	await go(player, map.get_node("Regions/Antechamber").global_position + Vector3.UP * 0.05)
	await defeat(map, ["Enemies/Antechamber1", "Enemies/Antechamber2", "Enemies/Antechamber3"])
	await create_timer(1.1).timeout
	check(not map.get_node("Gates/AntechamberNorth").is_open(), "清除前厅敌人后缺调度单不得入内")
	await console_at(second,map.dispatch.terminal)
	check(not map.dispatch.checked and not map.dispatch.ticket,"调度单缺失时核验不能开门")
	await console_at(second,map.dispatch.switch_points[0])
	check(map.dispatch.switches==[false,false,false] and map.dispatch.indicator.text.contains("G 勘验室") and map.dispatch.indicator.text.contains("H 档案区"),"没票扳岔不改变轨道，路牌明确指出两处地点")
	await console_at(second,map.get_node("Devices/Shortcut"))
	check(map.shortcut_unlocked, "前厅可以先开回环")
	await assay(second)
	await ticket_and_switch(second)
	await go(player, map.get_node("Regions/Boss").global_position + Vector3(0, 0.05, 4))
	await defeat(map, ["Boss"])
	check(second.get_run_state() == second.RunState.PLAYING, "第二关击败 Boss 后仍需抵达出口")
	await create_timer(1.1).timeout
	check(map.get_node("Gates/BossNorth").is_open(), "第二关真实出口门开放")
	var exit_point: Vector3 = map.get_node("ExitArea").global_position
	exit_point.y = 0.05
	await go(player, exit_point)
	check(second.get_run_state() == second.RunState.VICTORY, "第二关实际出口触发胜利")
	var second_result: Control = second._hud.get_result_screen()
	check(is_instance_valid(second_result) and second_result.next_level_button.visible, "第二关结束显示正式第三关入口")
	action("pause")
	check(not second.open_guide() and not second.set_paused(false) and not paused, "第二关终局拒绝恢复")
	await checkpoint("07_second_victory")
	if second_result != null and press(second_result, "%RestartButton"):
		check(not second.restart_run(), "第二关结算同帧只接收一次重开")
		await scene_ready()
		check(current_scene.scene_file_path == SECOND and current_scene.get_run_state() == current_scene.RunState.PLAYING and not paused, "第二关结算重开直接开始干净新局")
	await verify_restarts()
	finish()

func verify_restarts() -> void:
	change_scene_to_file(FIRST)
	await scene_ready()
	var first := current_scene
	if first.scene_file_path != FIRST or not press(first, START):
		return
	if pause_host(first) and press(first._commerce.pause_menu, "%RestartButton"):
		await scene_ready()
		check(not paused and current_scene._run_state == current_scene.RunState.PLAYING and current_scene.level_id == 1, "第一关暂停重开直接进入本关")
	first = current_scene
	var player = first.get_node("DungeonTest/Player")
	check(player.take_damage(999), "第一关真实死亡")
	action("pause")
	check(first._run_state == first.RunState.DYING and not paused, "死亡动画期间不能暂停")
	await create_timer(2.0).timeout
	check(first.get_run_state() == first.RunState.REVIVE, "死亡动画后先开放复活选择")
	first._revive.abandon()
	check(first.get_run_state() == first.RunState.DEAD and not first.open_guide() and not first.set_paused(false), "死亡界面不能恢复探索")

	change_scene_to_file(SECOND)
	await scene_ready()
	var second := current_scene
	check(not second.restart_run(), "第二关菜单拒绝无效重开")
	press(second, START)
	pause_host(second)
	if press(second._commerce.pause_menu, "%RestartButton"):
		await scene_ready()
		check(not paused and current_scene.get_run_state() == current_scene.RunState.PLAYING and current_scene.level_id == 2, "第二关暂停重开直接进入本关")
	second = current_scene
	pause_host(second)
	if press(second._commerce.pause_menu, "%MainMenuButton"):
		await scene_ready()
		check(current_scene.scene_file_path == FIRST and not paused, "第二关暂停中返回第一关并恢复树")
	change_scene_to_file(SECOND)
	await scene_ready()
	second = current_scene
	press(second, START)
	check(second.get_node("DungeonTest/Player").take_damage(999), "第二关真实死亡")
	await create_timer(2.0).timeout
	check(second.get_run_state() == second.RunState.REVIVE, "死亡动画后先开放复活选择")
	second._revive.abandon()
	check(second.get_run_state() == second.RunState.DEAD, "第二关死亡动画后进入结算")
	var death_result: Control = second._hud.get_result_screen()
	if death_result != null and press(death_result, "%RestartButton"):
		await scene_ready()
		check(current_scene.scene_file_path == SECOND and not paused, "第二关死亡后重开本关")

func finish() -> void:
	print("CAMPAIGN_FLOW: ", checks, " checks, ", failures, " failures")
	quit(1 if failures else 0)

func console_at(host: Node, device: Node3D, offset := Vector3(0,0.05,1.13)) -> void:
	await go(host._player, device.global_position+offset)
	check(host._items.try_interact_nearest(),"按 E 操作 " + str(device.get_path()))

func choice(host: Node, option: int) -> void:
	var panel: Node = host._story.panel
	check(is_instance_valid(panel) and paused,"现场判断面板打开且冻结战斗")
	if is_instance_valid(panel): panel.decide(option)
	await process_frame

func journal_roundtrip(host: Node,desk: CanvasLayer,id: String) -> void:
	var record: Dictionary=host._story.evidence.get(id,{})
	check(not record.is_empty(),"自动收录 "+id)
	if record.is_empty(): return
	var draft: Array=desk.settings.duplicate()
	var tab: Button
	var bounds:=Rect2(Vector2.ZERO,desk.desk.size)
	for widget in desk.desk.get_children():
		if widget is Button and widget.text.contains("手记"): tab=widget
		if widget is Label or widget is Button:
			check(bounds.encloses(widget.get_rect()),"机关面板内完整显示 "+widget.text)
	preload("res://tests/dungeon/battle_reader_check.gd").press(self,KEY_N)
	await process_frame
	check(host._story.reader.is_open() and paused,"工作台 N 翻手记 "+id)
	if host._story.reader.is_open(): host._story.reader.close()
	await process_frame
	check(paused and desk.visible and draft==desk.settings,"手记返回机关保持草稿并暂停 "+id)
	check(is_instance_valid(tab) and tab.is_visible_in_tree(),"机关手记按钮可见 "+id)
	if not is_instance_valid(tab): return
	tab.grab_focus()
	tab.pressed.emit()
	await process_frame
	check(host._story.reader.is_open() and paused,"手记按钮打开日志 "+id)
	if host._story.reader.is_open(): host._story.reader.close()
	await process_frame
	check(tab.has_focus() and paused and draft==desk.settings,"手记按钮恢复焦点和草稿 "+id)

# Reuse the actual gate and exit sequence in tests of persistence and settlement.
func finish_castle(game: Node, replay := false) -> void:
	await create_timer(1.1).timeout
	await watch_order(game,true,replay)
	await go(game._player,Vector3(0,0.05,-45))
	if replay:
		await defeat_again(game,["RuinGatekeeper"],&"l1_boss","battle_1_l1_boss_force")
	else:
		await defeat(game._dungeon,["RuinGatekeeper"])
	await create_timer(1.1).timeout
	check(game._dungeon.is_exit_open(),"读完铜卫战后纸页再开出口")
	await go(game._player,Vector3(0,0.05,-72))

# Only callers exercising a previous settlement opt into this path. All fresh
# encounters still use defeat() and require the actual reader confirmation.
func defeat_again(game: Node, enemies: Array, room: StringName, page: String) -> void:
	var world: Node = game._dungeon
	var story: Node = game._story
	var progress: Node = world._progress if game.level_id == 1 else world.progress
	check(story.evidence.get(page,{}).get("read",false),"重玩保留已读手记 "+page)
	for enemy: String in enemies:
		check(not progress.is_complete(room) and not world.is_exit_open(),"重玩清场前出口锁定 "+enemy)
		check(not story.has_pending_battle_page() and not story.reader.is_open(),"活敌未清空时不能提前发页 "+enemy)
		check(world.get_node(enemy).take_damage(999),"再战实际击败 "+enemy)
	check(story.has_pending_battle_page() and not world.is_exit_open(),"再战核验本轮清场 "+page)
	for frame in 6: await process_frame
	check(progress.is_complete(room) and story._published_battles.has(String(room)),"本轮完成战斗 "+page)
	check(not paused and not story.reader.is_open() and not story.has_pending_battle_page(),"已读手记不重复弹出 "+page)

func watch_order(host: Node, mistake: bool, replay := false) -> void:
	var world: Node3D = host._dungeon
	var watch: Node3D = world.watch
	await console_at(host,watch.station)
	if not mistake:
		await choice(host,0)
		check(watch.lit and not watch.patrol,"先点灯不惊动巡守")
		await console_at(host,watch.station)
	await choice(host,1 if mistake else 0)
	if mistake:
		check(not watch.patrol and watch.station.enabled, "答错口令不刷怪，可再次核对")
		await console_at(host,watch.station)
		await choice(host,3)
		await go(host._player,Vector3(0,0.05,-21))
		check(watch.patrol and world.get_node("MeleeEnemy").can_process(),"主动挑战触发巡守战")
		if replay:
			await defeat_again(host,["MeleeEnemy"],&"l1_crossroads","battle_1_l1_crossroads")
		else:
			await defeat(world,["MeleeEnemy"])
	check(world._progress.is_complete(&"l1_badge"),"腰牌已取得")
	await create_timer(1.1).timeout
	check(world.get_node("Gates/CourtyardGate").is_open() and not world.get_node("Gates/OrderGate").is_open(),"腰牌仅开东门")
	await console_at(host,watch.seal)
	var desk: Node = watch.desk
	check(desk.visible and paused,"铁匣三轮可操作")
	await process_frame
	desk.check()
	check(desk.failed == 0 and desk.visible,"铜轮指示第一处错误")
	var input = preload("res://tests/dungeon/battle_reader_check.gd")
	for code in [KEY_UP,KEY_RIGHT,KEY_KP_SUBTRACT]: input.press(self,code)
	check(desk.settings == [1,9,0], "方向键选位并用小键盘减号回绕")
	await journal_roundtrip(host,desk,"watch_seal")
	for code in [KEY_PLUS,KEY_LEFT,KEY_DOWN]: input.press(self,code)
	check(desk.settings == [0,0,0], "合上手记保留选位，主键盘加号和方向键可恢复原值")
	for i in 3:
		if i>0:
			desk.check()
			check(desk.failed==i and desk.visible and not watch.penalty,"铜锁标明第 %d 轮错误且不刷怪"%(i+1))
		for n in [6,1,3][i]: desk.adjusters[i].pressed.emit()
	input.press(self,KEY_ENTER)
	await create_timer(1.10).timeout
	check(world.get_node("Gates/OrderGate").is_open() and not watch.named,"缺收令人仍可通过北门")
	check(watch.seal.get_node("IronLid").rotation.x < -1,"正确拨锁后铁匣打开")

func reconnect(host: Node) -> void:
	var world: Node3D = host._dungeon
	var control: Node3D = world.get_node("Devices/Relay")
	var desk: Node = world.dispatch.desk
	await console_at(host,control)
	check(not desk.visible and not world.relay_activated and world.dispatch.pieces==2,"清场只有两块残片")
	await console_at(host,world.dispatch.nest)
	await console_at(host,control)
	await process_frame
	check(desk.visible and paused,"三块残片齐备，启动线路板")
	await journal_roundtrip(host,desk,"battle_2_l2_relay")
	desk.check()
	check(desk.failed==0 and not world.relay_activated,"断路给出断点且不通电")
	for code in [KEY_UP,KEY_RIGHT,KEY_UP,KEY_RIGHT,KEY_UP,KEY_UP,KEY_KP_ENTER]:
		preload("res://tests/dungeon/battle_reader_check.gd").press(self,code)
	check(world.relay_activated and not paused,"试通电成功同时恢复游戏")

func assay(host: Node) -> void:
	var map: Node3D = host._dungeon
	await console_at(host,map.puzzle.get_node("SurveyBench"),Vector3(0,0.05,1.58))
	check(preload("res://tests/dungeon/archive_survey_steps.gd").unlock(map.puzzle),"岩芯正确拼合、取中孔")
	await create_timer(1.2).timeout
	check(map.dispatch.sample and host._story.has_token("bone_sample"),"骨纹切片已取得")

func ticket_and_switch(host: Node) -> void:
	var world: Node3D = host._dungeon
	var run: Node3D = world.dispatch
	var desk: Node = run.desk
	await console_at(host,run.cabinet)
	await process_frame
	check(desk.visible and desk.kind=="weight","用骨纹打开配重台")
	var slider: Array = desk.desk.find_children("*","HSlider",false,false)
	check(not slider.is_empty(),"配重必须使用滑块")
	if not slider.is_empty():
		slider[0].value=13
		desk.check()
		check(desk.failed==0 and desk.pointer<0 and not run.ticket,"配重偏轻")
		slider[0].value=15
		desk.check()
		check(desk.failed==0 and desk.pointer>0 and not run.ticket,"配重偏重")
		await journal_roundtrip(host,desk,"cave_ledger")
		preload("res://tests/dungeon/battle_reader_check.gd").press(self,KEY_MINUS)
		check(slider[0].value == 14 and desk.settings[0] == 14, "键盘与配重滑轨同步")
	desk.check()
	check(desk.failed==1 and not run.ticket,"吨数正确、日期不符不给调度单")
	for i in 7: preload("res://tests/dungeon/battle_reader_check.gd").press(self,KEY_KP_ADD)
	desk.check()
	await create_timer(1.2).timeout
	check(run.ticket and world.get_node("Gates/Transfer").is_open() and not world.get_node("Gates/AntechamberNorth").is_open(), "持票开 H 到 D，仍须扳岔")
	if not world.progress.is_complete(world.ANTECHAMBER):
		await go(host._player,Vector3(9,0.05,-45))
		await defeat(world,["Enemies/Antechamber1","Enemies/Antechamber2","Enemies/Antechamber3"])
	await console_at(host,run.terminal,Vector3(0.9,0.05,0))
	check(run.pushing and not run.checked,"错岔滑出空车")
	check(run.get("empty_track")==-1,"全关只撞分流前拦木，不能从未开轨道滑出")
	await create_timer(1.4).timeout
	await console_at(host,run.switch_points[0])
	await console_at(host,run.terminal)
	check(run.pushing and not run.checked and run.empty_track==0,"仅开一号轨时空车撞上一号轨缓冲墩")
	await create_timer(1.4).timeout
	await console_at(host,run.switch_points[0])
	await console_at(host,run.switch_points[1])
	await console_at(host,run.switch_points[2])
	await console_at(host,run.terminal)
	check(run.pushing and not run.checked and run.get("empty_track")==2,"开二三轨时由误开的三号轨撞墩，不能把正确二轨标错")
	await create_timer(1.4).timeout
	await console_at(host,run.switch_points[2])
	await console_at(host,run.terminal)
	await create_timer(1.1).timeout
	check(run.checked and world.get_node("Gates/AntechamberNorth").is_open(),"关开关核验成功，前厅北门放行")
