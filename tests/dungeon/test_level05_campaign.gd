extends SceneTree
## 从原游戏的选关页进入，以真实移动与交互跑两翼。战斗结算单独验证，走位用伤害接口隔离。
const MAIN := "res://Main.tscn"
const RUN := "res://scenes/dungeon/Level05Run.tscn"
const Profile = preload("res://scripts/integration/player_profile.gd")
const Progress = preload("res://scripts/integration/campaign_progress.gd")
const MOVES := [&"move_left", &"move_right", &"move_forward", &"move_backward"]
var host: Node
var world: Node
var player: CharacterBody3D
var checks := 0
var failures := 0
var saw_unlock_card := false
var maid_already_known := false

func _initialize() -> void:
	run.call_deferred()

func run() -> void:
	if not ResourceLoader.exists(RUN):
		push_error("原游戏还没有第五关的共用战役宿主")
		quit(1)
		return
	var token := str(Time.get_ticks_usec())
	Profile.override_path = "user://palace-profile-" + token + ".cfg"
	Profile.ensure_loaded()
	Progress.override_path = "user://palace-campaign-" + token + ".cfg"
	check(Profile.save(), "准备已有角色档案，从主菜单进入行旅图")
	root.size = Vector2i(1280, 720)
	change_scene_to_file(MAIN)
	if not await arrive(MAIN): return
	print("LEVEL05_CAMPAIGN 菜单已载入")
	for index in (1 if OS.get_cmdline_user_args().has("--one") else 4):
		var east := index%2 == 0 and not OS.get_cmdline_user_args().has("--west")
		var right := index in [0,3]
		await open_preview()
		if failures: break
		print("LEVEL05_CAMPAIGN 开始", "东翼帷影" if east else "西翼宴厅")
		await route(east,right)
		if failures: break
		check(host.get_run_state() == host.RunState.VICTORY, "体验实际走到了结算")
		if failures: break
		print("LEVEL05_CAMPAIGN 完成", "东翼帷影" if east else "西翼宴厅")
		if index == 0:
			check(host.advance_to_next_level(), "第五关结算进入第六关")
			if not await arrive("res://scenes/dungeon/Level06Run.tscn"): return
			check(current_scene.level_id==6 and current_scene._hud.visible, "第六关使用共用 HUD")
		current_scene.get_node("MenuNavigation").return_to_level_select()
		if not await arrive(MAIN): return
		check(current_scene.get_node("MenuNavigation").level_select.visible, "结束体验后回到原选关页")
	await preload("res://tests/dungeon/battle_reader_check.gd").close_run(self)
	for path: String in [Profile.override_path, Progress.override_path]:
		if FileAccess.file_exists(path): DirAccess.remove_absolute(ProjectSettings.globalize_path(path))
	print("LEVEL05_CAMPAIGN %d checks, %d failures" % [checks, failures])
	quit(1 if failures else 0)

func open_preview() -> void:
	var menu := current_scene.get_node("MenuNavigation")
	if not menu.level_select.visible:
		current_scene._start_screen.start_button.pressed.emit()
		menu.character_select.get_node("%ConfirmButton").pressed.emit()
	var button := menu.level_select.get_level_button(&"level5") as Button
	check(button != null and button.is_visible_in_tree(), "从原选关页看得到第五关正式入口")
	if failures: return
	await capture("01-关卡选择")
	button.pressed.emit()
	if not await arrive(RUN): return
	host = current_scene
	world = host._dungeon
	player = host._player
	saw_unlock_card = false
	maid_already_known = "palace_maid" in host.get_node("EnemyCodexController").get_known()
	await frames(3)
	print("LEVEL05_CAMPAIGN 体验已载入")
	check(not host.practice_run and world.get_room_count() == 15 and host._hud.visible, "同一战役 HUD 显示十五个区域")
	check(host._story.reader.is_open() and host._story.has_evidence("field_note_5"), "下潜时使用游戏共用读物界面")
	check(host._story.evidence.field_note_5.body.contains("七天"), "幕间交代圣灯期限")
	await capture("02-下潜剧情")
	host._story.reader.close()
	await frames(3)

func route(east: bool,right: bool) -> void:
	player._invulnerability_remaining = 500
	await walk(0, 16.3)
	await clear_room(&"B")
	check("palace_maid" in host.get_node("EnemyCodexController").get_known(), "第一次击败侍女后解锁王城图鉴")
	if not OS.get_cmdline_user_args().has("--no-bestiary-popup"):
		check((maid_already_known or saw_unlock_card) and not paused, "首次击败显示侧边卡片，已知种类不重复提示且不暂停战斗")
	await walk(2.2, 16.9)
	await use()
	check(world.lamp_lit, "在前庭使用 E 点火")
	await frames(50)
	await walk(0, 13.5)
	if east:
		await walk(20, 13.5)
		await walk(20, 3.7)
		await walk(25.8, 3.7)
		check(world.gallery.is_sheltered(Vector2(20, 8)) and world.gallery.is_sheltered(Vector2(15, -5)), "沿两段帷影通行")
		check(not world.gallery.is_sheltered(Vector2(14.4, 8)) and world.gallery.is_sheltered(Vector2(18, 3.7)), "地面横带提供避险")
		await walk(26.6, 2.15)
		var potions: int = host._items.potion_count
		await use()
		await use()
		check(world.claimed.has(&"cache") and host._items.potion_count == potions + 1, "救援龛的实体箱子只给一次补给")
		await take_score()
		await walk(25.8, 3.7)
		await walk(20, 3.7)
		await walk(15, 3.7)
		await walk(15, -15)
		await walk(7, -15)
		check(not world.combat.is_clear(&"C"), "走东路无需打西宴厅")
	else:
		await walk(-17.5, 13.5)
		await walk(-18,6.8)
		var feast:Node = world.ritual.feast
		for i in 320:
			if feast.beat>.75 and feast.beat<1.6: break
			await frames(1)
		await capture("03-宴厅举杯")
		await use()
		check(not world.ritual.banquet and feast.guests.size()==12,"十二臣举杯时尚不能放灯")
		for i in 300:
			if feast.ready_to_sit: break
			await frames(1)
		await capture("03-宴厅落座")
		await use()
		check(world.ritual.banquet and feast.lamp.visible,"落座那一拍放灯迎战")
		if failures: return
		await clear_room(&"C")
		await walk(-17.5, 3.1)
		await walk(-21, 3.1)
		await walk(-21, -9)
		var guards: int = host._items.guard_count
		await walk(-30.3, -8.7)
		await use()
		check(world.claimed.has(&"collection") and host._items.guard_count == guards+1, "藏品室提供可选奖励")
		await walk(-21, -9)
		await walk(-21, -13.5)
		await walk(-15.4, -13.0)
		await walk(-15.4, -11.6)
		await use()
		check(paused and is_instance_valid(host._story.panel),"倒悬书架实景可用")
		if failures: return
		var key := preload("res://tests/dungeon/battle_reader_check.gd")
		key.press(self,KEY_E)
		check(world.ritual.volumes.is_empty(),"取错则书脊缩回")
		key.press(self,KEY_N)
		check(host._story.reader.is_open() and not host._story.panel.visible,"书架查令牌")
		host._story.reader.close()
		await frames(2)
		for n in [3,7,9,12]:
			for j in posmod(n-1-host._story.panel.current,12): key.press(self,KEY_DOWN)
			key.press(self,KEY_E)
			await frames(2)
			if n==3:
				key.press(self,KEY_ESCAPE)
				check(not paused and world.ritual.volumes==[3],"离开保留取书进度")
				await frames(2)
				await use()
			if n==7: await capture("04-倒悬书架")
		check(world.ritual.seal and "取晦为薪" in host._story.evidence.palace_order.body,"倒悬书架从上往下抽取四册并复原刻石")
		await walk(-15.4, -13.0)
		await walk(-7, -13.5)
		check(world.combat.is_clear(&"C"), "宴厅清场解锁王令廊")
	check(not world.gates[&"DM"].is_open(), "传灯前室入场时门仍闭合")
	await walk(player.position.x, -13.9)
	await walk(2.8, -13.9)
	await use()
	check(host._story.reader.is_open() and host._story.has_evidence("palace_echo_lesson"), "真实刻牌显示传烛说明")
	if failures: return
	host._story.reader.close()
	await frames(4)
	await visit_mark(world.lesson, -1, 0)
	await visit_mark(world.lesson, 0, 1)
	await visit_mark(world.lesson, 1, 2)
	await frames(50)
	if not east:
		check(not world.gates[&"DM"].is_open(),"缺灯谱时不能进大礼厅")
		await walk(0,-15)
		await walk(15,-15)
		check(world.gallery.active,"先做教学再回东廊也保留抽光和帷影")
		await walk(15,3.7)
		await walk(25.8,3.7)
		await take_score()
		await walk(25.8,3.7)
		await walk(15,3.7)
		await walk(15,-15)
		await walk(0,-15)
	check(world.lesson.opened and world.gates[&"DM"].is_open(), "按三枚印后开启真实礼厅门")
	var map: Node = host._hud.get_node("LevelObjective").quest_map
	check(map.open_map(), "共享 M 地图可以打开")
	check(map.view.snapshot.rooms.size() == 15 and map.view.snapshot.target.id == "echo_ritual", "地图显示十五房和礼厅目标")
	if east: await capture("05-十五房礼厅地图")
	map.close_map()
	await walk(0, -25.5)
	await walk(-1.0, -26.8)
	await use()
	check(host._story.reader.is_open() and host._story.has_evidence("palace_rehearsal"), "入口可读完整排演单")
	if failures: return
	host._story.reader.close()
	await frames(3)
	if not await walk_rehearsal(east,right): return
	await walk(0, -48)
	await capture("05-传灯"+world.trial.lit_side())
	if east:
		await walk(-2.34,-47.2)
		await use()
		check(world.combat.remaining(&"K")==1 and world.lamps.watch_lamp.is_lit() and world.combat.get_encounter_enemies().all(func(e):return e.enemy_id=="headless_guard"),"礼火直接驱散冠影，只剩宫卫")
		await walk(0,-48)
	await clear_room(&"K")
	check(world.gates[&"KL"].is_open() == east, "可选储烬间由本轮首次送火决定")
	if east:
		await walk(0, -51.2)
		await walk(-18.7, -51.4)
		await use()
		check(not world.has_station_action(&"store"),"储烬奖励不能重复领取")
		check(world.visited.has(&"L") and world.claimed.has(&"store"), "首次送火成功后步行进入储烬间并领奖")
		await walk(0, -51.2)
		await walk(15.5, -50)
		await clear_room(&"O")
		await walk(0, -50)
	await walk(0, -65)
	check(not world.gates[&"NG"].is_open(),"缺寝殿灯阵时王座厅关闭")
	await walk(5.04,-76.3)
	await use()
	check(host._story.reader.is_open() and host._story.has_evidence("palace_casket"),"开函前可读国王的刻字")
	if failures: return
	host._story.reader.close()
	await frames(2)
	await walk(0,-75.4)
	for n in ([1,4,3,9,7,5,2,6,8] if east else [1,4,6,9,7,1,3,5,8,6,2]):
		var at:Vector3 = world.stations["seal"+str(n)].position
		await walk(at.x,at.z)
		await use()
		if (n==7 and east) or (n==3 and not east): check(world.ritual.board.locked() and not world.ritual.done(),"五亮锁定后还要压暗灯")
	if failures: return
	await frames(50)
	check(world.ritual.done() and world.gates[&"NG"].is_open(),"九灯机关开门")
	await walk(0, -88)
	check(host._boss_bar.visible and world.get_campaign_boss().is_encounter_active(), "正式 Boss 血条由王座战斗触发")
	if east: await capture("06-王座战")
	var boss: Node = host._boss
	var hp: int = boss.hp
	check(not boss.take_damage(3) and boss.hp==hp and boss.crown_target.invalid.visible,"本体攻击无效且飘字")
	check(world.throne._body_hp.value==1. and world.throne._timers.size()==2,"王冠、本体、双灯计时分栏")
	boss.crown_target.take_damage(3)
	check(boss.hp <= hp - 6, "双灯同亮确实放大对王冠的伤害")
	boss.crown_target.take_damage(ceili((boss.hp - boss.max_hp * 0.5) / 2.0))
	check(boss.boss_phase == 2, "过半血进入无光之王第二阶段")
	if east:
		await frames(490)
		var left:Node=world.lamps.king_left
		var before_light:float=left.charge
		boss._siphon_lamps()
		check(left.charge < before_light and left.time_left()>=2.99, "八秒后朝贡能吸弱宫灯，保留三秒预警")
		await frames(185)
		check(not world.throne_lamps_lit(),"预警结束后失去双灯加成")
		var hp_after_tribute: int = boss.hp
		boss.crown_target.take_damage(2)
		check(boss.hp == hp_after_tribute, "灯阵受损时王冠挡伤")
		await walk(-4.05, -86.9)
		await use()
		await walk(4.1, -86.9)
		await use()
		check(world.throne_lamps_lit(), "战斗中可从真实宫灯重新取得加成")
		await walk(0,-88)
		await verify_revival()
		if right and "--retry" in OS.get_cmdline_user_args():
			await preload("res://tests/dungeon/depths_retry_check.gd").repeat(self)
			if failures: return
	await walk(0,-92.9)
	await use()
	check(world.ritual.grace > 0, "修复灯阵后王冠无法吸光")
	if not east:
		for pair in [[4,9],[5],[1,3]]:
			await frames(481)
			check(world.ritual.faults==pair,"八秒后应破坏 %s" % str(pair))
			if failures: return
			for n in pair:
				check(world.ritual.warnings[n].visible,"御印拓片标记破坏位置")
				var mark:Vector3 = world.stations["ward"+str(n)].position
				await walk(mark.x,mark.z)
				await use()
				check(n not in world.ritual.faults,"修复 %d 号灯" % n)
			check(world.ritual.grace>7.8,"双侧修复后重新打开八秒窗口")
	boss.crown_target.take_damage(999)
	await confirm_clear(&"G")
	await frames(3)
	check(world.is_completion_ready() and not world.is_exit_open(), "国王倒下后仍要调查碎冠")
	await walk(3.4, -95.7)
	await use()
	check(host._story.reader.is_open() and host._story.has_evidence("palace_verdict"), "王冠剧情使用共用读物")
	await create_timer(0.55).timeout
	preload("res://tests/dungeon/battle_reader_check.gd").press(self, KEY_ESCAPE)
	check(host._story.reader.is_open() and not world.is_exit_open(), "王冠剧情未确认时不能离场")
	await preload("res://tests/dungeon/battle_reader_check.gd").finish_pages(self, host._story.reader)
	if failures: return
	await frames(55)
	await walk(0, -98)
	await walk(0, -107)
	check(host._run_result.get("completion_summary", "").contains("夜炉") and host.get_node("MenuNavigation").progress.is_completed(&"level5"), "剧情指向夜炉，并记录第五关正式通关")

func take_score() -> void:
	await walk(26.65,0.0)
	await use()
	check(host._story.reader.is_open() and not world.ritual.score, "读完前未取得灯谱")
	await preload("res://tests/dungeon/battle_reader_check.gd").finish_pages(self,host._story.reader)
	await frames(4)
	check(world.ritual.score,"已收录灯谱")

func walk_rehearsal(east: bool,right: bool) -> bool:
	var board: RefCounted = world.trial
	check(not world.gates[&"MK"].is_open(), "北门等候送火")
	check(world.get_region_at(Vector3(0, 0.05, -37.1)) == null and world.get_region_at(Vector3(0, 0.05, -35.5)) != null,
		"洼水留空，中间是可走的跨水石梁")
	if east:
		await visit_mark(board, -1, 0)
		await walk_edge(board, 0, 1)
		await visit_mark(board, 1, 2)
		check(board.history == [0] and not world.gates[&"MK"].is_open(), "走过宴案而未刻印时，直接刻仪剑会拒绝")
		await walk_edge(board, 2, 1)
		await walk_edge(board, 1, 0)
		var bell: Vector2 = board.plan.reset
		await walk(bell.x, bell.y - 1.22)
		await use()
		check(board.history.is_empty() and board.shadow() == -1, "真实鸣铃清除本轮历史")
	var sequence: Array = [0,1,2,3] if east else [0,1,2,3,2,3,4,3]
	sequence.append_array([2,4] if right else [4,2])
	var previous := -1
	for i in sequence.size():
		await visit_mark(board, previous, sequence[i])
		previous = sequence[i]
		if i == 3:
			check(board.stage == 1 and board.shadow() == 1, "第四拍真人在王阶，残影在宴案")
		if i == 6 and not east:
			check(board.failed_transfer and board.stage==1,"空座送火退回")
		if i == 4 and east and right: await capture("04-回声礼厅")
	if failures: return false
	await frames(50)
	check(board.opened and board.cache_opened == east and world.gates[&"MK"].is_open(), "送火开北门，首次送到才开储烬间")
	check(world.side_lamps[4].is_lit()==right and world.side_lamps[2].is_lit()!=right,"两侧副灯只亮所选一侧")
	await walk_edge(board, previous, 3)
	return failures == 0

func visit_mark(board: RefCounted, from: int, to: int) -> void:
	if from < 0:
		var at: Vector2 = board.plan.points[to]
		await walk(at.x, at.y)
	else:
		await walk_edge(board, from, to)
	if failures: return
	check(host._items._get_nearest_interaction_target() == world.stations[board.station_id(to)],
		"E 对准真实地印 " + String(board.plan.names[to]))
	await use()

func walk_edge(board: RefCounted, from: int, to: int) -> void:
	var key := Vector2i(mini(from, to), maxi(from, to))
	var bends: Array = board.plan.corners.get(key, []).duplicate()
	if from > to: bends.reverse()
	for bend: Vector2 in bends:
		await walk(bend.x, bend.y)
	var at: Vector2 = board.plan.points[to]
	await walk(at.x, at.y)

func capture(label: String) -> void:
	var output := OS.get_environment("PALACE_CAPTURE_DIR")
	if output.is_empty() or DisplayServer.get_name()=="headless": return
	await RenderingServer.frame_post_draw
	check(root.get_texture().get_image().save_png(output.path_join(label + ".png")) == OK, "截取 " + label)

func verify_revival() -> void:
	var before: int = host._items.get_revive_card_count()
	player._invulnerability_remaining = 0.0
	check(player.take_damage(999), "战斗中可触发正式死亡流程")
	await frames(150)
	check(host.get_run_state() == host.RunState.REVIVE and host._revive.panel.visible, "第五关显示共用复活界面")
	if failures: return
	host._revive.use_button.pressed.emit()
	check(host.get_run_state() == host.RunState.PLAYING and world.combat.active_room == &"G" and host._boss_bar.visible, "复活回到同一场王座战")
	check(host._items.get_revive_card_count() == before-1, "战役复活只消耗一张卡")
	player._invulnerability_remaining = 500

func clear_room(id: StringName) -> void:
	await frames(4)
	check(world.combat.active_room == id, "进入房内才封场 " + String(id))
	for enemy in world.combat.get_encounter_enemies():
		check(enemy.take_damage(999), "伤害入口可击败 " + enemy.enemy_id)
	for gate_id in world.combat.LOCKS[id]: check(world.gates[gate_id]._combat_locked, "确认前保持实体门 " + gate_id)
	await confirm_clear(id)
	await frames(64)

func confirm_clear(id: StringName) -> void:
	var page := "battle_5_" + String(id)
	var story: Node = host._story
	if not story.evidence.get(page,{}).get("read",false):
		await preload("res://tests/dungeon/battle_reader_check.gd").confirm(self, host)
		check(story.evidence.get(page,{}).get("read",false),"首次确认对应房间的手记 "+page)
	else:
		check(not world.combat.is_clear(id) and story.has_pending_battle_page(),"已读存档也先核实本轮清场 "+page)
		for tick in 15:
			if not story.has_pending_battle_page(): break
			await process_frame
		check(not story.reader.is_open() and not paused and not story.has_pending_battle_page(),"已读手记不重复暂停 "+page)
	check(world.combat.is_clear(id),"验证后放行 "+page)

func use() -> void:
	var event := InputEventAction.new()
	event.action = &"interact"
	event.pressed = true
	root.push_input(event)
	await frames(2)
	event.pressed = false
	root.push_input(event)
	await frames(3)

func walk(x: float, z: float) -> void:
	if failures: return
	var target := Vector2(x, z)
	for frame in 750:
		_dismiss_discovery()
		var offset := target - Vector2(player.position.x, player.position.z)
		_release()
		if offset.length() < 0.17 or host.get_run_state() == host.RunState.VICTORY:
			await frames(2)
			return
		var direction := offset.normalized()
		if absf(direction.x) > 0.03:
			Input.action_press(&"move_right" if direction.x > 0 else &"move_left", absf(direction.x))
		if absf(direction.y) > 0.03:
			Input.action_press(&"move_backward" if direction.y > 0 else &"move_forward", absf(direction.y))
		await physics_frame
	_release()
	check(false, "走到 %s，实停 %s" % [target, player.position])

func _release() -> void:
	for action: StringName in MOVES: Input.action_release(action)

func frames(count: int) -> void:
	for i in count:
		_dismiss_discovery()
		await physics_frame

func _dismiss_discovery() -> void:
	if not is_instance_valid(host) or host != current_scene: return
	var codex := host.get_node("EnemyCodexController")
	if codex.unlock_card.visible: saw_unlock_card = true

func arrive(path: String) -> bool:
	var deadline := Time.get_ticks_msec() + 60000
	while Time.get_ticks_msec() < deadline:
		await process_frame
		if current_scene != null and current_scene.scene_file_path == path and root.get_node_or_null("LoadingScreen") == null:
			await frames(4)
			return true
		if DisplayServer.get_name() == "headless": OS.delay_msec(1)
	push_error("没有完成场景载入 " + path)
	quit(1)
	return false

func check(ok: bool, label: String) -> void:
	checks += 1
	if not ok:
		failures += 1
		print("FAIL ", label)
