extends "res://tests/dungeon/test_campaign_flow.gd"
## 使用正式关卡的敌人、门和 E 交互区分开路、看见与亲手拓印。

func run() -> void:
	var token := str(OS.get_process_id()) + "-" + str(Time.get_ticks_usec())
	PROFILE.override_path = "user://adventure-early-%s-profile.cfg" % token
	PROGRESS.override_path = "user://adventure-early-%s-progress.cfg" % token
	PROFILE.ensure_loaded()
	PROFILE.save()
	for id in ["iron","astra"]:
		if "--"+id not in OS.get_cmdline_user_args(): continue
		if id not in PROFILE.unlocked: PROFILE.unlocked.append(id)
		check(PROFILE.set_selected_character(id),"切换角色 "+id)
	change_scene_to_file(FIRST)
	await scene_ready()
	await castle(current_scene)
	if "lan" not in PROFILE.unlocked: PROFILE.unlocked.append("lan")
	check(PROFILE.set_selected_character("lan"),"切换 Lan 进入第二关")
	change_scene_to_file(SECOND)
	await scene_ready()
	await cave(current_scene)
	for path in [PROFILE.override_path, PROGRESS.override_path]:
		if FileAccess.file_exists(path): DirAccess.remove_absolute(ProjectSettings.globalize_path(path))
	print("ADVENTURE_EARLY: %d checks, %d failures" % [checks, failures])
	quit(1 if failures else 0)

func read_site(host: Node, site: Node3D) -> void:
	await go(host._player, site.global_position + Vector3(0, 0.05, 1.1))
	check(host._items.try_interact_nearest() and host._story.reader.is_open(), "E 读取现场物证 " + site.name)
	check(host._story.evidence.get(String(site.name), {}).get("read", false), "阅读留下署名 " + site.name)
	host._story.reader.close()

func castle(host: Node) -> void:
	host._on_run_started()
	var world: Node3D = host._dungeon
	var player: CharacterBody3D = host._player
	var story: Node = host._story
	check(world.get_node("courtyard").visible and not world.get_node("castle_exit").visible, "中庭可提前查阅交接簿，出口证词仍未揭示")
	# 先读交接簿，验证缺落款时不能靠直接猜乙牌完成拓印。
	await read_site(host, world.get_node("courtyard"))
	await watch_order(host,false)
	check(not world.get_node("MeleeEnemy").can_process() and not world.watch.patrol,"正确交接免战")
	check(story.has_evidence("watch_seal"),"教官封条原文已入手记")
	check(world.watch.lanterns.size()==12 and world.watch.rang,"十二盏岗灯与值房换班钟")
	if player.character_id=="iron": check(story.evidence.watch_badge.body.contains("这是我的岗"),"Iron 认出岗哨")
	verify_lamps(world,world.watch,["EntranceHall","Crossroads","BossArena"])
	await console_at(host,world.watch.names)
	check(not paused and not world.watch.named,"未核对铭牌时不能填写收令人")
	var plates: Variant=world.watch.get("tablets")
	check(plates is Array and plates.size()==3,"三块铭牌各自可揭看背面")
	if plates is Array and plates.size()==3:
		for i in [2,0,1]:
			await console_at(host,plates[i])
			check(story.has_evidence("watch_plate_"+str(i)),"铭牌背面压痕入手记 "+str(i))
		await console_at(host,world.watch.names)
		check(not paused and not world.watch.named,"未核对动员令落款不能凭猜测拓补")
		await read_site(host,world.get_node("castle_board"))
	await console_at(host,world.watch.names)
	await choice(host,-1)
	check(not world.watch.penalty and not world.watch.named,"取消拓印不误算成选错")
	await console_at(host,world.watch.names)
	await choice(host,0)
	check(not world.watch.penalty and not world.watch.named and world.watch.names.enabled, "拓错铭牌允许重试且不刷怪")
	await console_at(host,world.watch.names)
	await choice(host,3)
	check(world.watch.penalty and not world.watch.named,"主动挑战铜甲战")
	await defeat(world,["BronzeGuard", "Reserve2", "Reserve3", "Reserve4"])
	await console_at(host,world.watch.names)
	await choice(host,2)
	check(not world.watch.named and world.watch.names.enabled,"选丙不重复触发精英战")
	await console_at(host,world.watch.names)
	await choice(host,1)
	check(world.watch.named and story.has_evidence("watch_signed"),"拓补乙牌")
	if player.character_id=="iron": check(story.evidence.watch_signed.body.contains("是我的教官"),"Iron 认出教官")
	var rune: Node3D = world.get_node("RunePuzzle")
	var cliff := world.get_node("Regions/HiddenRewardRoom/castle_cliff")
	check(not cliff.is_visible_in_tree() and not story.has_evidence("castle_cliff"), "清场不代领符文密室拓印")
	for name_ in ["MoonRune", "StarRune", "SunRune"]:
		await go(player, rune.get_node(name_).global_position + Vector3(0, 0.05, 1.2))
		check(host._items.try_interact_nearest(), "玩家触碰 " + name_)
		await create_timer(0.25).timeout
	await create_timer(1.0).timeout
	check(cliff.is_visible_in_tree() and not story.has_evidence("castle_cliff"), "符文暗门打开后才可拓印")
	await read_site(host, cliff)
	await console_at(host,rune.get_node("RewardChest"),Vector3(0,0.05,1.33))
	check(story.has_token("convoy_map") and world.watch.ash.visible,"温灰拖痕与押运路线图")
	if player.character_id=="astra": check(story.evidence.watch_route.body.contains("那是我的火"),"Astra 温灰独白")
	await go(player, Vector3(1, 0.05, -47.8))
	var boss: Node3D = world.get_node("RuinGatekeeper")
	for i in 250:
		if world.watch.salute.visible: break
		await physics_frame
	check(world.watch.salute.visible,"守门者一轮攻击后敬礼")
	await console_at(host,world.watch.salute,Vector3(0,0.05,2.2))
	check(boss.recalled and host._boss_defeated and world.watch.get("handed_over")==true,"交令免战结算")
	var ending := "battle_1_l1_boss_iron" if player.character_id=="iron" else "battle_1_l1_boss"
	check(host._story._battle_page==ending and story.records[ending].body.contains("命令……现在到了"),"署名后交令专属结局")
	await preload("res://tests/dungeon/battle_reader_check.gd").confirm(self,host)
	await create_timer(1.2).timeout
	check(world.is_exit_open() and story.has_evidence("castle_exit"), "交令仍需阅读才能开放矿道")
	await go(player,Vector3(0,0.05,-72))
	check(host.get_run_state()==host.RunState.VICTORY, "交令后触及出口胜利")

	check(host._run_result.completion_summary.contains("铜卫终于交岗"),"交令结局的结算文案")
	if player.character_id=="iron": check(host._run_result.completion_summary.contains("当年的新兵"),"Iron 交令后的特殊结算")

func verify_lamps(world:Node3D,group:Node3D,rooms:Array) -> void:
	for i in 3:
		var lamp := group.get_node_or_null("Landmark"+str(i+1))
		check(is_instance_valid(lamp) and world.get_region_at(lamp.global_position)==world.get_node("Regions/"+rooms[i]),"灯台位置 "+rooms[i])

func cave(host: Node) -> void:
	host._on_run_started()
	var world: Node3D = host._dungeon
	var player: CharacterBody3D = host._player
	var story: Node = host._story
	var sample := world.get_node("Regions/Vault/cave_sample")
	check(not sample.visible and not world.get_node("relay").visible, "初入洞窟矿车记录和切片尚未揭示")
	await go(player, world.get_node("Regions/Hub").global_position)
	await defeat(world, ["Enemies/Hub1","Enemies/Hub2", "Enemies/Hub3", "Enemies/Hub4"])
	await create_timer(1.05).timeout
	await read_site(host, world.get_node("cave_sign"))
	await go(player, world.get_node("Regions/Relay").global_position)
	await defeat(world, ["Enemies/Relay1","Enemies/Relay2", "Enemies/Relay3", "Enemies/Relay4"])
	await reconnect(host)
	check(story.has_evidence("relay") and world.get_node("relay").visible, "灯亮后出现末班出库记录")
	check(story.evidence.cave_sign.body.contains("东线送电完成") and not story.evidence.cave_sign.read, "已调查的矿工牌记录现场变化，等待重读")
	await create_timer(0.6).timeout
	check(story.speech.current_id == "relay" and "谁接回来的" in story.speech.text and "？" not in story.records.relay.body, "通电后拾火者对恢复送电起疑，疑问保留在独白里")
	var puzzle: Node3D = world.get_node("EnergyRelayPuzzle")
	await go(player, puzzle.get_node("SurveyBench").global_position + Vector3(0, 0.05, 1.6))
	check(host._items.try_interact_nearest() and world.is_modal_open(), "来到取样台按 E 检查岩芯")
	var board: CanvasLayer = puzzle.get_node("SurveyBoard")
	var core_draft: Dictionary = puzzle.get_survey_status()
	var focus: Button = board.button_nodes.Slot0
	check(board.button_nodes.has("Journal") and focus.has_focus(),"勘验台手记入口和初始焦点")
	preload("res://tests/dungeon/battle_reader_check.gd").press(self,KEY_N)
	await process_frame
	check(paused and not board.visible and story.reader.is_open(),"勘验台打开手记")
	if story.reader.is_open(): story.reader.close()
	await process_frame
	check(board.visible and board.is_open() and paused and focus.has_focus() and core_draft==puzzle.get_survey_status(),"手记返回勘验台，保留焦点与岩芯排布")
	check(preload("res://tests/dungeon/archive_survey_steps.gd").unlock(puzzle), "勘验断层并取出对应孔深的样本")
	await create_timer(1.2).timeout
	check(world.get_node("Gates/Vault").is_open() and sample.visible and not story.has_evidence("cave_sample"), "样本库闸门全开且玩家尚未得到矿层拓印")
	await read_site(host, sample)
	verify_lamps(world,world.dispatch,["Arrival","Hub","Boss"])
	for i in [0,2]:
		await console_at(host,world.dispatch.cases[i])
		check(world.dispatch.slice_view.visible and not world.dispatch.desk.visible and not world.dispatch.ticket,"骨纹不吻合的匣子不会放行")
		check(not world.dispatch.drawer.visible,"错误的匣子不会提前揭示小满留言")
	await ticket_and_switch(host)
	check(story.has_evidence("cave_ledger"),"原始总账入手记")
	var letter: Node3D=world.dispatch.cabinet.get_node_or_null("cave_rescue_letter")
	check(is_instance_valid(letter) and letter.position.y<.8 and letter.visible,"下层档案夹出现小满留言")
	if is_instance_valid(letter):
		await read_site(host,letter)
		check(story.evidence.cave_rescue_letter.read,"小满的留言可以在柜子前读到")
		for frame in 100:
			if story.speech.current_id=="cave_rescue_letter": break
			await process_frame
		check(player.character_id=="lan" and story.speech.current_id=="cave_rescue_letter" and story.speech.text.contains(story.COPY.LAN_NOTE),"Lan 读信时触发专属对白，实际 %s %s %s"%[player.character_id,story.speech.current_id,story.speech.text])
	await console_at(host,world.dispatch.brake,Vector3(0,0.05,1.0))
	var hp: int = world.boss.hp
	check(world.boss.take_damage(1) and world.boss.hp==hp,"炽甲记住一半轻击")
	check(world.boss.take_damage(1) and world.boss.hp==hp-1,"两次基础伤害合并为一点")
	check(world.boss.take_damage(4) and world.boss.hp==hp-3,"未撞前炽甲减伤")
	await create_timer(1.05).timeout
	check(world.dispatch.impact and world.boss.cracked > 8,"坡轨碰撞撞裂甲壳")
	check(world.boss.take_damage(4) and world.boss.hp==hp-11,"裂甲时双倍伤害")
	await defeat(world, ["Boss"])
	await create_timer(1.2).timeout
	check(world.is_exit_open() and story.has_evidence("cave_nest") and story.has_evidence("cave_gauge"), "巨蝎出口留有断层及下一关水尺")
	await go(player, Vector3(14,0.05,-90))
	check(host.get_run_state()==host.RunState.VICTORY, "调度廊路线通过第二关")
