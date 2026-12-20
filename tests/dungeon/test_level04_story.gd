extends SceneTree
## 第四关《日晷观测站 · 最后的守灯人》剧情回归：记录、黎的对白、点灯选择、演出与通关。
const PROFILE = preload("res://scripts/integration/player_profile.gd")
const PROGRESS = preload("res://scripts/integration/campaign_progress.gd")
const COPY = preload("res://scripts/integration/expedition_text.gd")
const LEVEL := "res://scenes/dungeon/Level04Run.tscn"
var host: Node
var level: Node
var story: Node
var checks := 0
var failures := 0

func _initialize() -> void:
	var token := str(OS.get_process_id()) + "-" + str(Time.get_ticks_usec())
	PROFILE.override_path = "user://l4-story-%s-profile.cfg" % token
	PROGRESS.override_path = "user://l4-story-%s-progress.cfg" % token
	run.call_deferred()

func check(ok: bool, label: String) -> void:
	checks += 1
	if not ok:
		failures += 1
		printerr("FAIL: ", label)

func frames(n := 8) -> void:
	for i in n: await physics_frame

func enter() -> void:
	change_scene_to_file(LEVEL)
	for i in 20: await process_frame
	host = current_scene
	host._on_run_started()
	host.get_node("EnemyCodexController")._auto_popup = false
	await frames(6)
	level = host._dungeon
	story = host._story

func go(point: Vector3) -> void:
	host._player.global_position = point
	await frames()

func room(id: String, x: float = 0.0, z: float = 0.0) -> Vector3:
	return level.layout.room_center(id) + Vector3(x, 0.05, z)

func read_site(id: String) -> void:
	var site: Node3D = level.get_node(id)
	var opened := false
	for offset: Vector3 in [Vector3(0,0.05,1.1), Vector3(1.1,0.05,0), Vector3(-1.1,0.05,0), Vector3(0,0.05,-1.1)]:
		await go(site.global_position + offset)
		if host._items._get_nearest_interaction_target() == site and host._items.try_interact_nearest() and story.reader.is_open():
			opened = true
			break
	check(opened, "E 读取 " + id)
	if opened:
		story.reader.close()
	await frames(4)

func feedback_texts() -> Array[String]:
	var texts: Array[String] = []
	if not host._hud._feedback_active.is_empty(): texts.append(String(host._hud._feedback_active.text))
	for entry: Dictionary in host._hud._feedback_queue: texts.append(String(entry.text))
	return texts

func run() -> void:
	await enter()
	check(host.level_id == 4 and level.get_campaign_boss() != null, "正式第四关接入主穹顶守卫")
	check(COPY.PAGES.field_note_4[0] == "日晷观测站 · 最后的守灯人", "入境手记标题按文档")
	check(COPY.PAGES.field_note_4[1].contains("星煤其实是夜骨") and COPY.PAGES.field_note_4[1].contains("灯不是永动的"), "入境手记交代夜骨与旧灯限制")
	check(COPY.PAGES.observatory_duty_log[1].contains("余量只够七天") and COPY.PAGES.observatory_duty_log[1].contains("灯不是永动的"), "值守记录标明七天与灯非永动")
	check(COPY.PAGES.holy_lamp_blueprint[1].contains("夜骨") and COPY.PAGES.holy_lamp_blueprint[1].contains("烧一夜，亮一天"), "设计图揭示导管与烧一夜亮一天")
	check(COPY.PAGES.mirror_calibration[1].contains("镜一折向灯芯") and COPY.PAGES.mirror_calibration[1].contains("三镜对齐后，灯机才能点火"), "镜面校准记录按文档")
	check(COPY.PAGES.li_year_one[1].contains("熄灯后第一年") and COPY.PAGES.li_year_one[1].contains("沿着山脊"), "第一年手记按文档")
	check(COPY.PAGES.li_year_hundred[1].contains("第一百年的今天") and COPY.PAGES.li_year_hundred[1].contains("最后一颗星煤"), "第一百的手记按文档")
	check(COPY.PAGES.li_dialogue[1].contains("星煤其实是夜骨") and COPY.PAGES.li_dialogue[1].contains("七天之后，夜会回来") and COPY.PAGES.li_dialogue[1].contains("灯岛的人接回来"), "黎的对话交代真相、七天代价与救人目的")
	for id: String in ["observatory_duty_log","holy_lamp_blueprint","mirror_calibration","li_year_one","li_year_hundred","li_dialogue","lamp_core","lamp_relit"]:
		check(story.records.has(id), "第四关记录存在：" + id)
	check(not story.speech.spoken.has("coast_projection") and not story.speech.spoken.has("habitat"), "开场没有残留自语")

	await read_site("observatory_duty_log")
	await read_site("mirror_log")
	await read_site("holy_lamp_blueprint")
	await read_site("mirror_calibration")
	check(not story.speech.spoken.has("observatory_duty_log") and not story.speech.spoken.has("holy_lamp_blueprint") and not story.speech.spoken.has("mirror_calibration"), "记录不添加重复自语")

	await go(room("B"))
	await frames(10)
	for enemy in level.combat.get_encounter_enemies():
		check(enemy.take_damage(999), "清除 B 房守卫以读取沿途手记")
	await frames(20)
	await read_site("li_year_one")
	await read_site("li_year_hundred")
	check(not story.speech.spoken.has("li_year_one") and not story.speech.spoken.has("li_year_hundred"), "黎的手记不添加重复自语")

	# 主穹顶：女巫倒地动画保留，清场后才出现黎的对白。
	level.combat._cleared["H"] = true
	level.puzzles.calibrated = true
	await go(room("I", 3, 4))
	await frames(10)
	var boss: CharacterBody3D = level.get_campaign_boss()
	check(is_instance_valid(boss) and boss.is_boss(), "主穹顶守卫为正式 Boss")
	check(boss.take_damage(999), "主穹顶守卫真实死亡")
	check(is_instance_valid(boss) and boss._visual.rotation.z < 0.1, "死亡当帧保留倒地动画起点")
	await create_timer(0.28).timeout
	check(is_instance_valid(boss) and boss._visual.rotation.z > 0.1, "Boss 倒地动画继续执行")
	for enemy in level.combat.get_encounter_enemies():
		check(enemy.take_damage(999), "清除主穹顶其余守卫")
	await frames(20)
	check(level.get_node("li_dialogue").visible and story.has_evidence("li_dialogue"), "穹顶清场后出现黎的对白")
	await read_site("li_dialogue")
	check(level.get_node("lamp_core").visible, "听完黎的讲述后灯机可选")

	# 点灯选择：第一次 E 只展示选择，第二次 E 才真正点灯。
	await read_site("lamp_core")
	var chapter = story.chapter
	check(not chapter.lamp_lit and chapter.lamp_choice_seen, "点灯前需要先看完选择")
	var lit := false
	for offset: Vector3 in [Vector3(0,0.05,1.1), Vector3(1.1,0.05,0), Vector3(-1.1,0.05,0), Vector3(0,0.05,-1.1)]:
		await go(level.get_node("lamp_core").global_position + offset)
		if host._items._get_nearest_interaction_target() == level.get_node("lamp_core") and host._items.try_interact_nearest():
			lit = true
			break
	check(lit and chapter.lamp_lit, "再次按 E 决定使用最后一车星煤")
	await frames(10)
	var feedback := feedback_texts()
	check(feedback.any(func(text: String) -> bool: return "圣灯重燃" in text and "黑潮退到海平线以下" in text), "点灯演出宣布圣灯重燃与黑潮退散")
	check(feedback.any(func(text: String) -> bool: return "地下通路已经打开" in text and "七天之内" in text), "点灯演出宣布通路开启与七天期限")
	check(story.has_evidence("lamp_relit"), "点灯结果写入手记")
	check(not story.speech.spoken.has("lamp_core") and not story.speech.spoken.has("lamp_relit"), "点灯选择不伪装成玩家自语")

	# 收针撤离与通关。
	await go(room("J", 0, -2))
	await frames(6)
	check(host._items.try_interact_nearest() and level.needle.is_folding, "E 接通归途轨道")
	for tick in 180:
		if level.finished: break
		await physics_frame
	await frames(12)
	check(host._run_state == host.RunState.VICTORY, "点灯并收针后完成通关")
	var summary: String = host._run_result.get("completion_summary", "")
	check("支线" in summary and "三个人" in summary, "通关摘要仍保留原支线与合影结论")
	check("黎还在穹顶上" in summary and "火种接回去了" in summary and "灯亮七天" in summary and "灯岛的人接回来" in summary, "通关由白鸦收束七天救人主线")

	for path: String in [PROFILE.override_path, PROGRESS.override_path]:
		if FileAccess.file_exists(path): DirAccess.remove_absolute(ProjectSettings.globalize_path(path))
	print("LEVEL04_STORY: %d checks, %d failures" % [checks, failures])
	quit(1 if failures else 0)
