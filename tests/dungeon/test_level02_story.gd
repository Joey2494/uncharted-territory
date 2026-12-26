extends SceneTree
## 第二关《深矿 · 地底的太阳》剧情回归：读物、交互、星煤演出、Boss、死亡动画与通关。
const PROFILE := preload("res://scripts/integration/player_profile.gd")
const PROGRESS := preload("res://scripts/integration/campaign_progress.gd")
const COPY := preload("res://scripts/integration/expedition_text.gd")
const Dispatch = preload("res://tests/dungeon/dispatch_steps.gd")
const LEVEL := "res://scenes/dungeon/Level02Run.tscn"
var checks := 0
var failures := 0
var host: Node

func _initialize() -> void:
	var token := str(OS.get_process_id()) + "-" + str(Time.get_ticks_usec())
	PROFILE.override_path = "user://l2-story-%s-profile.cfg" % token
	PROGRESS.override_path = "user://l2-story-%s-progress.cfg" % token
	PROFILE.ensure_loaded()
	PROFILE.save()
	run.call_deferred()

func check(ok: bool, label: String) -> void:
	checks += 1
	if not ok:
		failures += 1
		printerr("FAIL: ", label)

func frames(n := 20) -> void:
	for i in n: await process_frame

func physics(n := 12) -> void:
	for i in n: await physics_frame

func enter() -> void:
	change_scene_to_file(LEVEL)
	await frames(20)
	host = current_scene
	host._on_run_started()
	host.get_node("EnemyCodexController")._auto_popup = false
	var tutorial = host.get_node("RunBindings").get("tutorial")
	if tutorial != null and tutorial.has_method("skip"): tutorial.skip()
	await physics()

func go(player: Node3D, at: Vector3) -> void:
	player.global_position = at
	await physics()
	for frame in 90:
		if not player.has_meta("arrival_protection"): break
		await physics_frame
	await physics_frame

func shares_run(a: String, b: String, length: int) -> bool:
	for i in range(a.length() - length + 1):
		var piece := a.substr(i, length)
		if piece.strip_edges() == piece and b.contains(piece): return true
	return false

func clear_room(world: Node3D, player: Node3D, region: String, enemy_ids: Array) -> void:
	await go(player, world.get_node("Regions/" + region).global_position)
	await physics(10)
	for id: String in enemy_ids:
		check(world.get_node("Enemies/" + id).take_damage(999), "清敌 " + id)
	await preload("res://tests/dungeon/battle_reader_check.gd").confirm(self, world.get_parent())
	await physics(20)

func run() -> void:
	await enter()
	var world: Node3D = host._dungeon
	var story: Node = host._story
	var player: CharacterBody3D = host._player
	var items: Node = player.get_node("ItemInventory")

	# 入口采矿记录、值班记录、运输记录、切片、留言、刻痕与七日用量。
	var expected := {
		"mine_entry_log": ["最后一页之后，无人再签"],
		"cave_sign": ["换班留言", "星煤停产前", "听见了光的声音"],
		"relay": ["103 号矿车", "末班总账"],
		"cave_sample": ["地底的太阳","骨头"],
		"cave_nest": ["救援队"],
		"cave_rescue_letter":["矿难后第九天","检修井","小满"],
		"cave_gauge": ["守着星煤"],
		"coal_cart_mark": ["够灯烧七天"],
	}
	check(story.records.mine_entry_log.title.contains("百年前"), "入口记录标题为百年前的采矿记录")
	check(story.records.coal_cart_mark.title.contains("七日用量"), "矿车刻痕标题为七日用量")
	for id: String in expected:
		check(story.records.has(id), "第二关记录存在：" + id)
		if story.records.has(id):
			for phrase: String in expected[id]:
				check(story.records[id].body.contains(phrase), "%s 含「%s」" % [id, phrase])
	check(not story.records.cave_sign.body.contains("两盏灯") and not story.records.relay.body.contains("系船"), "旧海湾文本已从第二关移除")
	check(preload("res://scripts/integration/campaign_story.gd").ARRIVALS[1].contains("最后一车星煤"), "入场消息指向最后一车星煤")
	var forbidden := ["夜骨", "凿穿夜层"]
	for id: String in expected:
		for word: String in forbidden:
			check(not story.records[id].body.contains(word), "第二关 %s 不提前揭露%s" % [id, word])

	# 自语不复制读物：只读物已删去自语，保留的自语只提供新反应。
	for id: String in ["mine_entry_log", "cave_sign", "cave_sample", "coal_cart_mark"]:
		check(not COPY.REACTIONS.has(id), "已删除与读物重复的自语：" + id)
	check("是谁接回来的" in COPY.REACTIONS.relay and "七天" not in COPY.REACTIONS.relay, "通电自语追问电源，不复述运输记录")
	check("不会再有人接应" in COPY.REACTIONS.cave_gauge and "守着星煤" not in COPY.REACTIONS.cave_gauge, "刻痕自语只作判断，不复述刻痕")
	check("用来救人" in COPY.REACTIONS.cave_nest and "矿难后第九天" not in COPY.REACTIONS.cave_nest, "留言自语只给决心，不复述日期")
	check("我替你先走一段" in COPY.LAN_NOTE and "矿难后第九天" not in COPY.LAN_NOTE and "救援站" not in COPY.LAN_NOTE, "小满自语保留情绪，不复述留言")
	for id: String in ["relay", "cave_nest", "cave_gauge"]:
		check(not shares_run(String(COPY.REACTIONS[id]), story.records[id].body, 4), "%s 自语与读物无整句重复" % id)
	check(not shares_run(COPY.LAN_NOTE, story.records.cave_rescue_letter.body, 4), "小满自语与留言无整句重复")

	# 真实 E 交互：入口记录可以展开并留下已读。
	check(world.get_node("mine_entry_log").visible and not world.get_node("coal_cart_mark").visible, "入口记录可见，矿车标记等击败巨蝎")
	await go(player, world.get_node("mine_entry_log").global_position + Vector3(0, 0.05, 1.1))
	check(items.try_interact_nearest() and story.reader.is_open(), "E 打开百年前的采矿记录")
	check(story.evidence.mine_entry_log.read, "入口阅读写入本局证据")
	story.reader.close()
	await physics(4)
	check(not story.speech.spoken.has("mine_entry_log"), "读完入口记录后没有自语")

	# 中庭值班记录需要清敌后交互。
	await clear_room(world, player, "Hub", ["Hub1", "Hub2", "Hub3", "Hub4"])
	await go(player, world.get_node("cave_sign").global_position + Vector3(0, 0.05, 1.1))
	check(items.try_interact_nearest() and story.reader.is_open(), "E 打开矿工值班记录")
	story.reader.close()
	await physics(4)
	check(not story.speech.spoken.has("cave_sign"), "读完值班记录后没有自语")

	# 打通主线房间，保持现有机关与战斗流程不变。
	await clear_room(world, player, "Relay", ["Relay1", "Relay2", "Relay3", "Relay4"])
	await go(player,world.dispatch.nest.global_position+Vector3(0,0.05,1.2))
	check(items.try_interact_nearest(),"E 搜幼蛛巢")
	await go(player, world.get_node("Devices/Relay").global_position + Vector3(0, 0.05, 1.25))
	check(items.try_interact_nearest() and Dispatch.wire(world), "E 启动导能核心")
	await physics(30)
	check(story.speech.spoken.has("relay") and "灯亮了" in story.speech.text, "通电时对电源起疑，自语不复述运输记录")
	await clear_room(world, player, "Antechamber", ["Antechamber1", "Antechamber2", "Antechamber3", "Antechamber4"])

	check(await Dispatch.authorize(self,world),"勘验与配重核准末班调度单")
	# Boss 与矿层重新亮起。
	await go(player, world.get_node("Regions/Boss").global_position + Vector3(0, 0.05, 4))
	await physics(10)
	check(world.boss.take_damage(999), "灾厄巨蝎真实死亡")
	await preload("res://tests/dungeon/battle_reader_check.gd").confirm(self, host)
	await create_timer(1.3).timeout
	await physics(10)
	check(story.has_evidence("coal_cart_mark") and world.get_node("coal_cart_mark").visible, "击败巨蝎后取得最后一车星煤，七日用量标记出现")
	check(story.records.cave_rescue_letter.body.contains("小满"), "档案匣留言保留小满线索")
	check(world.is_exit_open(), "Boss 死亡后出口开启")

	# 物理出口结算，白鸦给出下一关指引。
	var exit: Area3D = world.get_node("ExitArea")
	await go(player, Vector3(exit.global_position.x, player.global_position.y, exit.global_position.z))
	await physics(16)
	check(host._run_state == host.RunState.VICTORY, "进入出口区域完成通关")
	var summary: String = host._run_result.get("completion_summary", "")
	check("白鸦" in summary and "只有这一车" in summary and "七天" in summary and "潮汐工坊" in summary and "灯机" in summary, "通关文案由白鸦说明一车七天并指向第三关灯机")

	# 独立一局检查死亡动画仍完成后才进入复活选择。
	await enter()
	host._items.guard_active = false
	host._player.shield = 0
	host._player._invulnerability_remaining = 0.0
	host._player.take_damage(999)
	check(host._run_state == host.RunState.DYING, "致命伤进入死亡演出状态")
	for i in 300:
		if host._run_state != host.RunState.DYING: break
		await physics_frame
	check(host._run_state == host.RunState.REVIVE, "死亡动画播完后才出现复活选择")
	check(host._player.get_node("DeathAnimation")._completed, "死亡动画实际完成")

	for path: String in [PROFILE.override_path, PROGRESS.override_path]:
		if FileAccess.file_exists(path): DirAccess.remove_absolute(ProjectSettings.globalize_path(path))
	print("LEVEL02_STORY: %d checks, %d failures" % [checks, failures])
	quit(1 if failures else 0)
