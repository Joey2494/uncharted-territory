extends SceneTree
## 正式第三关接线回归：真实菜单、实际机关/伤害/出口，隔离用户档案。
const PROFILE = preload("res://scripts/integration/player_profile.gd")
const PROGRESS = preload("res://scripts/integration/campaign_progress.gd")
const CHARACTERS = preload("res://scenes/player/character_catalog.gd")
const Dispatch := preload("res://tests/dungeon/dispatch_steps.gd")
const THIRD := "res://scenes/dungeon/Level03Run.tscn"
var host: Node
var checks := 0
var failures := 0

func _initialize() -> void: run.call_deferred()

func run() -> void:
	var unique := "%d-%d" % [OS.get_process_id(), Time.get_ticks_usec()]
	PROFILE.override_path = "user://third-profile-" + unique + ".cfg"
	PROGRESS.override_path = "user://third-progress-" + unique + ".cfg"
	PROFILE.set_coins(1000)
	for role in ["lan", "iron", "astra"]: PROFILE.unlock_character(role)
	var progress := PROGRESS.new()
	check(progress.is_unlocked(&"level3") and progress.completed.is_empty(), "测试版新档直接开放第三关且不伪造通关")
	progress.complete(1)
	check(progress.is_unlocked(&"level3") and not progress.is_completed(&"level2"), "第三关不依赖第二关通关记录")
	progress.complete(2)
	check(progress.is_unlocked(&"level3") and progress.recommended_level() == StringName(PROGRESS.LEVEL_IDS.back()), "第三关仍可选择，测试版推荐最高可选关卡")
	var legacy := ConfigFile.new()
	legacy.set_value("campaign", "completed", ["level1", "level2"])
	legacy.set_value("campaign", "played", ["level1", "level2"])
	legacy.set_value("metadata", "kept", "legacy")
	var legacy_path := "user://third-legacy-" + unique + ".cfg"
	legacy.save(legacy_path)
	var active_path: String = PROGRESS.override_path
	PROGRESS.override_path = legacy_path
	var migrated := PROGRESS.new()
	check(migrated.is_unlocked(&"level3") and migrated.get_last_played_level() == &"level2", "旧双关存档解锁第三关且保留最近游玩")
	migrated.mark_played(3)
	legacy.load(legacy_path)
	check(legacy.get_value("metadata", "kept") == "legacy" and migrated.get_last_played_level() == &"level3", "升级保留无关字段并记录第三关")
	PROGRESS.override_path = active_path
	check(ResourceLoader.exists(THIRD), "正式第三关场景存在")
	if not ResourceLoader.exists(THIRD):
		finish()
		return
	# 用实际二关出口覆盖解锁、角色传递和直接开始。
	await second_to_third()
	if host.level_id != 3:
		finish()
		return
	await third_route()
	await lifecycle()
	finish()

func frames(count: int = 8) -> void:
	for i in count: await physics_frame

	# Transitions now await real threaded resources, not a fixed frame budget.
	var deadline := Time.get_ticks_msec()+15000
	while root.get_node_or_null("LoadingScreen") != null and Time.get_ticks_msec() < deadline:
		await process_frame

func go(point: Vector3) -> void:
	host._player.global_position = point
	host._player.velocity = Vector3.ZERO
	await frames()
	for frame in 80:
		if not host._player.has_meta("arrival_protection") or paused: break
		await physics_frame

func second_to_third() -> void:
	PROFILE.set_selected_character("lan")
	CHARACTERS.start_pending = false
	change_scene_to_file("res://Main.tscn")
	await frames()
	host = current_scene
	var nav: Node = host.get_node("MenuNavigation")
	nav._open_levels()
	check(nav.level_select.get_level_button(&"level3") != null, "正式选关目录包含第三关")
	# 清除单元检查记录，确认测试版选关不依赖完成记录。
	nav.progress.completed.erase("level2")
	nav.level_select.refresh_progress()
	check(not nav.level_select.get_level_button(&"level3").disabled, "二关未完成时第三关按钮仍可用")
	nav.level_select.get_level_button(&"level2").pressed.emit()
	await frames(12)
	host = current_scene
	check(host.level_id == 2 and host.get_run_state() == host.RunState.PLAYING, "真实选关直接开始第二关")
	host._player._invulnerability_remaining = 1000.0
	var map: Node = host._dungeon
	for room in ["Hub", "Relay", "Antechamber", "Boss"]:
		await go(map.get_node("Regions/" + room).global_position + Vector3(0, 0.05, 2))
		if room == "Boss":
			check(host._boss.take_damage(999), "第二关真实 Boss 死亡")
		else:
			for enemy in map.get_node("Enemies").get_children():
				if enemy.name.begins_with(room): check(enemy.take_damage(999), "清除二关守卫 " + String(enemy.name))
		await preload("res://tests/dungeon/battle_reader_check.gd").confirm(self, host)
		if room == "Relay":
			await go(map.dispatch.nest.global_position + Vector3(0,0.05,1.1))
			check(host._items.try_interact_nearest(),"取幼蛛巢中的导线")
			await go(map.get_node("Devices/Relay").global_position + Vector3(0, 0.05, 1.35))
			check(host._items.try_interact_nearest() and Dispatch.wire(map),"拼接导线并启动二关导能")
		if room == "Antechamber":
			check(await Dispatch.authorize(self,map),"完成勘验、签发调度单并核验道岔")
		await create_timer(1.1).timeout
	check(not host.get_node("MenuNavigation").progress.is_completed(&"level2"), "仅击败二关 Boss 不能伪造二关通关记录")
	var exit_point: Vector3 = map.get_node("ExitArea").global_position
	exit_point.y = 0.05
	await go(exit_point)
	check(host.get_run_state() == host.RunState.VICTORY and host.get_node("MenuNavigation").progress.is_unlocked(&"level3"), "二关实际出口结算解锁第三关")
	var result: Control = host._hud.get_result_screen()
	check(result != null and result.next_level_button.visible, "第二关结算提供第三关按钮")
	if result == null: return
	# 场景资源故障注入：保留真实二关结算，恢复资源后重试相同第三关交接。
	var original: PackedScene = load(THIRD)
	var broken := PackedScene.new()
	broken.take_over_path(THIRD)
	print("EXPECTED_LOAD_FAILURE_BEGIN third-next")
	result.next_level_button.pressed.emit()
	await frames()
	print("EXPECTED_LOAD_FAILURE_END third-next")
	original.take_over_path(THIRD)
	nav = host.get_node("MenuNavigation")
	check(host.get_run_state() == host.RunState.VICTORY and nav.load_error.visible and not host._transition_queued and not CHARACTERS.start_pending, "第三关载入失败保留二关结算并释放交接状态")
	for i in 4: nav.load_error.get_node("%RetryButton").pressed.emit()
	await frames(12)
	host = current_scene
	check(host.level_id == 3 and host.get_run_state() == host.RunState.PLAYING and host._player.character_id == "lan", "第二关结算直接进入第三关并保留岚")

func use_station(id: StringName) -> void:
	await go(host._dungeon.get_node("Stations/" + id).global_position + Vector3(0, 0.05, 1.1))
	check(host._items.try_interact_nearest(), "实际 E 交互 " + String(id))
	await frames()

func clear_room(id: StringName) -> void:
	await go(host._dungeon.get_node("Rooms/" + id).global_position + Vector3(0, 0.05, 3))
	for enemy in host._dungeon.get_node("Enemies").get_children():
		if enemy.get_meta("room", &"") == id and not enemy.get_meta("summoned", false) and not enemy.is_dead():
			check(enemy.take_damage(999), "实际伤害清除第三关 " + String(enemy.name))
	await preload("res://tests/dungeon/battle_reader_check.gd").confirm(self, host)
	await create_timer(0.45).timeout

func third_route() -> void:
	var map: Node = host._dungeon
	host._player._invulnerability_remaining = 1000.0
	var wallet_before: int = PROFILE.coins
	check(host._items.add_gold(37) and PROFILE.coins == wallet_before and host._items.gold == wallet_before+37, "第三关拾取显示本轮金币但成功前不入永久钱包")
	check(host._boss != null and host._boss.enemy_id == "sand_king" and not host._boss_bar.visible, "第三关接入字远沙缚王，入场前隐藏 Boss 血条")
	check(root.get_node("MusicManager").current_context == &"level_3", "第三关进入自己的游戏音乐上下文")
	check(map.get_node_or_null("HUD") == null, "正式宿主不叠加独立白盒 HUD")
	check(host._hud.visible and map.get_room_count() == 10 and map.get_visited_count() == 1, "共享 HUD 与第三关到达进度已绑定")
	var objective: Dictionary = map.get_hud_objective()
	check(objective.has_all(["id", "title", "category", "progress", "completed"]), "第三关目标提供共享展示协议")
	check(objective.completed is Array and objective.resource_summary.contains("低水位"), "常驻目标协议包含完成列表和潮汐资源状态")
	await frames()
	check(host._hud.get_node("LevelObjective/%ObjectiveResources").text.contains("导体在沉沙库"), "共享 HUD 实际显示第三关持续资源状态")
	await go(map.get_node("Rooms/J").global_position)
	host._on_exit_reached()
	check(host.get_run_state() == host.RunState.PLAYING, "提前到出口或伪发出口信号不能结算")
	await use_station(&"tide")
	check(map.get_hud_objective().title.contains("降低水位"), "高水位且导体未取时明确要求先降潮")
	await use_station(&"tide")
	await clear_room(&"C")
	await use_station(&"conductor")
	await use_station(&"tide")
	check(map.get_hud_objective().title.contains("降低水位"), "已取导体但未东向时，高水位提示先降潮再去 D")
	await use_station(&"tide")
	await use_station(&"director")
	await use_station(&"tide")
	await clear_room(&"E")
	await clear_room(&"F")
	for i in 4: await use_station(&"charge")
	check(map.devices.pressure == 0 and map.get_storage_state() == 0, "四连按过压并泄气复位")
	for i in 3: await use_station(&"charge")
	await frames(90)
	check(map.devices.pressure == 4 and map.get_storage_state() == 1, "三涨一停，压力稳定在第四格")
	await use_station(&"tide")
	check(map.get_hud_objective().title.contains("升高水位"), "提前降潮但未开手柄时先提示升潮才能到达 F")
	await use_station(&"tide")
	await use_station(&"highwalk")
	await go(map.get_node("Rooms/H").global_position + Vector3(0, 0.05, 2))
	check(map.get_hud_objective().category == "支线任务" and map.get_hud_objective().title.contains("移灯"), "花园提示可选日影锁")
	await use_station(&"tide")
	await use_station(&"director")
	await go(map.get_node("Rooms/G").global_position)
	check(not host._boss.is_encounter_active(), "玩家强行进入 G 时无权绕过泄压和井壁")
	await go(map.get_node("Rooms/J").global_position)
	host._on_exit_reached()
	check(host.get_run_state() == host.RunState.PLAYING, "G 和出口重叠不能绕过 I 泄压")
	var letter: Node3D = map.get_node("ShoreExperiment/half_list")
	check(not letter.visible and not host._story.has_evidence("shore_shift"),"切潮与清场均不提前揭露搜查清单")
	await clear_room(&"I")
	await use_station(&"release")
	check(map.get_storage_state() == 2 and host.get_run_state() == host.RunState.PLAYING, "真实泄压仍不能替代实际出口")
	await frames(65)
	check(letter.visible and host._story.has_evidence("shore_shift"),"亲手泄压才露出信件并更新手记")
	for mark: Node3D in host._story.chapter._tide_marks:
		check(is_equal_approx(mark.position.x,0.40),"井口与检视槽均显示刻度 12")
	check(map.devices._pulse_dials.size() == 2 and map.devices.clock > 0.0,"B、I 的小潮门指针在战前即运转")
	await use_station(&"tide")
	await frames(43)
	check(map.devices.waterline() == 2 and map.devices._tide_mark.text == "水线 2" and not letter.visible,"泄压后回访 H，水线重新涨到 2")
	for mark: Node3D in host._story.chapter._tide_marks:
		check(is_equal_approx(mark.position.x,-0.60),"涨潮时两把实物潮尺回到刻度 2")
	await go(Vector3(-5.50,0.05,-24.25))
	check(host._items.try_interact_nearest() and not map.devices.brick_open and map.devices.misses == 0,"涨潮时井壁在水里，不得提前撬砖")
	await use_station(&"tide")
	check(map.devices.waterline() == 12 and letter.visible and map.get_storage_state() == 2,"再退潮保留原泄压进度")
	map.devices.clock = 1.0
	await frames(2)
	check("涨潮前" in map.devices._pulse_labels[0].text and not map.devices._jet.get_child(6).visible,"战前潮尺预告与潮沟同步")
	map.devices.clock = 5.0
	await frames(2)
	check("冲刷" in map.devices._pulse_labels[0].text and map.devices._jet.get_child(6).visible,"战前潮尺青灯与实际水流同步")
	await go(Vector3(-5.50,0.05,-28))
	check(host._items.try_interact_nearest() and map.devices.misses == 0,"旧撬痕不累计惊醒")
	await go(Vector3(-5.50,0.05,-24.25))
	check(host._items.try_interact_nearest() and map.devices.brick_open,"第九块开砖")
	await frames(36)
	check(not host._boss.is_encounter_active() and not map.is_exit_open(), "撬砖后取机前仍可探索")
	await go(map.get_node("lamp_machine").global_position + Vector3(0,0.05,1.1))
	check(host._items.try_interact_nearest(), "E 接过灯机")
	await frames(100)
	check(host._story._battle_page == "workshop_alarm" and host._story.reader.required_read and not map.is_exit_open(), "灯机强制警报且门仍锁")
	await create_timer(0.6).timeout
	await preload("res://tests/dungeon/battle_reader_check.gd").finish_pages(self,host._story.reader)
	await frames(8)
	var boss: CharacterBody3D = host._boss
	check(map.devices.alarm_read and boss.is_encounter_active(),"读完警报才唤醒沙缚王")
	boss.global_position = Vector3(0,0.05,-25)
	map.devices.clock = (floori(map.devices.clock/map.devices.TIDE_PERIOD)+1)*map.devices.TIDE_PERIOD+4.6
	await frames(2)
	var hp: int = boss.hp
	check(boss.washed > 7.8 and boss.take_damage(1) and boss.hp == hp-2, "引入潮沟后沙甲消失，实伤翻倍")
	boss.take_damage(ceili(boss.max_hp * 0.25))
	await frames(6)
	check(boss._phase_two and host._items.try_interact_nearest() and boss.reminded, "二阶段 E 交工牌")
	await clear_room(&"G")
	check(map.devices.battle_read and map.is_exit_open(),"授予通路需同时读完警报和战后剧情")
	# 仅让钱包存档写入失败，保持同一档案的内存余额和本局结算身份。
	var profile_path: String = PROFILE.override_path
	PROFILE.override_path = "user://third-missing-%d/profile.cfg" % Time.get_ticks_usec()
	PROFILE._loaded_path = PROFILE.override_path
	var confirmed_balance: int = host._items.gold
	var carried := {}
	for id in PROFILE.BAG_IDS:
		carried[id] = maxi(0,host._items.get_count(id)-int(host._items._starter_ammo.get(id,0)))
	await go(map.get_node("Rooms/J").global_position)
	check(host.get_run_state() == host.RunState.VICTORY and map.is_victorious(), "I 泄压、G 清场、门打开并走入 J 才通关")
	check(host.get_node("MenuNavigation").progress.is_completed(&"level3"), "第三关完成写入进度")
	var result: Control = host._hud.get_result_screen()
	check(result != null and result.next_level_button.visible and host.get_next_level_block_reason().is_empty(), "第三关实际通关后结算页开放第四关")
	check(result.summary_label.text.contains("沙缚王") and result.summary_label.text.contains("守卫") and result.get_node("%PuzzleLabel").text.contains("潮汐"), "结算如实显示沙缚王、守卫和潮汐机关")
	check(not host._settled and PROFILE.coins == wallet_before and host._items.gold == confirmed_balance, "结算保存失败保留本轮金币道具且不污染永久钱包")
	check(result.get_node("%SettlementLabel").text.contains("保存失败") and result._retry.visible, "第三关展示保存失败和重试按钮")
	check(result.get_node("%RewardLabel").text == "溢流花园奖励：未领取", "共享钱包不覆盖第三关奖励名称和实际领取状态")
	check(not host.request_scene_change("res://Main.tscn") and not host.restart_run() and not host._transition_queued,"保存失败禁止离开并保留完整本轮背包")
	await result_layout(result)
	PROFILE.override_path = profile_path
	PROFILE._loaded_path = profile_path
	result._retry.pressed.emit()
	await frames()
	check(host._settled and PROFILE.coins == confirmed_balance and PROFILE.inventory == carried, "实际重试按钮一次保存本轮金币和所有道具")
	check(result.get_node("%SettlementLabel").text == "通关已存入永久背包 · 共享金币 %d" % confirmed_balance and not result._retry.visible, "成功存入永久背包的文案与实际余额一致")
	check(result.summary_label.text == map.get_completion_snapshot().completion_summary and result.get_node("%PuzzleLabel").text == "潮汐机关：已解开" and result.get_node("%RewardLabel").text == "溢流花园奖励：未领取", "重试刷新保留第三关完成摘要与机关奖励字段")
	result._retry.pressed.emit()
	host._on_exit_reached()
	check(PROFILE.coins == confirmed_balance, "重复保存重试与出口回调不重复入账")
	await result_layout(result)
	result.restart_button.pressed.emit()
	await frames(12)
	host = current_scene
	check(host.level_id == 3 and host.get_run_state() == host.RunState.PLAYING and host._dungeon.get_storage_state() == 0, "第三关胜利重开新局重置机关")

func result_layout(screen: Control) -> void:
	for dimensions in [Vector2i(1280, 720), Vector2i(720, 720)]:
		root.size = dimensions
		await frames()
		var panels: Array[Control] = [screen.get_node("%ResultDetails"), screen.get_node("%RewardsPanel"), screen.get_node("%SettlementLabel"), screen.get_node("%ProgressLabel"), screen.restart_button, screen.get_node("%LevelSelectButton"), screen.get_node("%MainMenuButton")]
		panels.append(screen.next_level_button)
		if screen._retry.visible: panels.append(screen._retry)
		var viewport := root.get_visible_rect()
		var bounded := true
		var separated := true
		for i in panels.size():
			bounded = bounded and viewport.encloses(panels[i].get_global_rect())
			for j in range(i + 1, panels.size()):
				if panels[i].get_global_rect().intersects(panels[j].get_global_rect()):
					print("LAYOUT_OVERLAP ", panels[i].name, " ", panels[j].name)
				separated = separated and not panels[i].get_global_rect().intersects(panels[j].get_global_rect())
		check(bounded and separated, "%s 金币状态、机关奖励、补给与操作按钮均在窗口内且互不重叠" % dimensions)
		var readable := true
		for name in ["PuzzleLabel", "RewardLabel", "SettlementLabel"]:
			var label: Label = screen.get_node("%" + name)
			readable = readable and label.get_theme_font("font").get_string_size(label.text, HORIZONTAL_ALIGNMENT_LEFT, -1, label.get_theme_font_size("font_size")).x <= label.size.x
		check(readable, "%s 机关奖励与金币保存文案完整可读" % dimensions)
	root.size = Vector2i(1280, 720)
	await frames()

func lifecycle() -> void:
	for role in CHARACTERS.IDS:
		PROFILE.set_selected_character(role)
		CHARACTERS.start_pending = false
		change_scene_to_file("res://Main.tscn")
		await frames(12)
		host = current_scene
		var nav: Node = host.get_node("MenuNavigation")
		nav._open_levels()
		nav.level_select.get_level_button(&"level3").pressed.emit()
		await frames(12)
		host = current_scene
		check(host.level_id == 3 and host._player.character_id == role and host.get_run_state() == host.RunState.PLAYING, role + " 从正式选关进入第三关")
		check(host.set_paused(true) and paused and not host._dungeon.can_process(), role + " 暂停冻结地图")
		nav = host.get_node("MenuNavigation")
		host._commerce.pause_menu.get_node("%ControlsGuideButton").pressed.emit()
		var guide: Control = nav.settings_screen.get_node("ControlsGuide")
		var reference: Control = guide.find_child("LevelReference", true, false)
		check(guide.is_visible_in_tree() and reference != null and reference.is_visible_in_tree(), "共享指南显示第三关路线参考")
		if reference != null:
			check(reference.get_node("RouteBody").text.contains("C—D") and reference.get_node("RouteBody").text.contains("I 泄压"), "路线参考说明低潮路径和泄压出口")
		var elapsed: float = host._elapsed_seconds
		var position: Vector3 = host._player.global_position
		Input.action_press("move_forward")
		await create_timer(0.2).timeout
		Input.action_release("move_forward")
		check(host._elapsed_seconds == elapsed and host._player.global_position == position and not host._items.try_interact_nearest(), "查阅路线冻结计时、移动和机关交互")
		nav.settings_screen.go_back()
		check(host.get_run_state() == host.RunState.PAUSED and host._commerce.pause_menu.visible and paused, "关闭路线指南返回共享暂停菜单")
		nav.open_settings()
		check(nav.settings_screen.visible and paused, "暂停中打开设置")
		nav._close_settings()
		host._commerce.open_backpack()
		check(paused and host._commerce.view != host._commerce.View.NONE, "共享背包保持暂停")
		host._commerce.close_all()
		host._commerce.open_shop()
		check(paused and host._commerce.view == host._commerce.View.SHOP, "共享商城保持暂停")
		host._commerce.close_all()
		check(host.restart_run(), "暂停重开被接受")
		await frames(12)
		host = current_scene
		check(host.level_id == 3 and host._player.character_id == role and host.get_run_state() == host.RunState.MENU and not paused, role + " 暂停重开保留角色并回本关菜单")
		host._on_run_started()
		check(host._player.take_damage(999), "第三关真实死亡")
		await create_timer(2.0).timeout
		check(host.get_run_state() == host.RunState.REVIVE,"死亡动画后等待复活或重新开始的选择")
		host._revive.abandon()
		check(host.get_run_state() == host.RunState.DEAD, "死亡动画可结束并显示共享结算")
		check(host.restart_run(), "死亡重开被接受")
		await frames(12)
		host = current_scene
		check(host.level_id == 3 and host._player.hp == host._player.max_hp and host._dungeon.get_storage_state() == 0, "死亡重开刷新生命和机关")
	host.get_node("RunBindings").return_to_menu()
	await frames(12)
	host = current_scene
	check(host.level_id == 1 and host._start_screen.visible and not paused, "第三关返回正式主菜单")
	host.get_node("MenuNavigation")._continue_campaign()
	await frames(12)
	host = current_scene
	check(host.level_id == 3 and host.get_run_state() == host.RunState.PLAYING, "主菜单继续游戏进入最近第三关")

func check(ok: bool, message: String) -> void:
	checks += 1
	if not ok:
		failures += 1
		print("FAIL: " + message)

func finish() -> void:
	paused = false
	root.get_node("MusicManager").stop_music()
	if is_instance_valid(current_scene): current_scene.queue_free()
	await frames(3)
	print("LEVEL03_CAMPAIGN: %d checks, %d failures" % [checks, failures])
	quit(1 if failures else 0)
