extends SceneTree
## 第三关《潮汐工坊 · 沉沙的坊主》剧情回归：记录、沙缚王对白、记忆残响、死亡动画与通关。
const PROFILE = preload("res://scripts/integration/player_profile.gd")
const PROGRESS = preload("res://scripts/integration/campaign_progress.gd")
const COPY = preload("res://scripts/integration/expedition_text.gd")
const LEVEL := "res://scenes/dungeon/Level03Run.tscn"
var host: Node
var world: Node
var checks := 0
var failures := 0
var lines: Array[String] = []

func _initialize() -> void:
	var token := str(OS.get_process_id()) + "-" + str(Time.get_ticks_usec())
	PROFILE.override_path = "user://l3-story-%s-profile.cfg" % token
	PROGRESS.override_path = "user://l3-story-%s-progress.cfg" % token
	PROFILE.set_coins(1000)
	PROGRESS.new().complete(1)
	PROGRESS.new().complete(2)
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
	world = host._dungeon

func go(point: Vector3) -> void:
	host._player.global_position = point
	await frames()
	for frame in 80:
		if not host._player.has_meta("arrival_protection") or paused: break
		await physics_frame

func use_station(id: StringName) -> void:
	await go(world.get_node("Stations/" + String(id)).global_position + Vector3(0, 0.05, 1.1))
	check(host._items.try_interact_nearest(), "实际 E 交互 " + String(id))
	await frames()

func clear_room(id: StringName) -> void:
	await go(world.get_node("Rooms/" + String(id)).global_position + Vector3(0, 0.05, 3))
	for enemy in world.get_node("Enemies").get_children():
		if enemy.get_meta("room", &"") == id and not enemy.get_meta("summoned", false) and not enemy.is_dead():
			check(enemy.take_damage(999), "实际伤害清除第三关 " + String(enemy.name))
	await preload("res://tests/dungeon/battle_reader_check.gd").confirm(self, host)
	await create_timer(0.45).timeout

func read_site(id: String) -> void:
	var site: Node3D = world.get_node(id)
	await go(site.global_position + Vector3(0, 0.05, 1.1))
	check(host._items.try_interact_nearest() and host._story.reader.is_open(), "E 读取 " + id)
	host._story.reader.close()
	await frames(4)

func on_line(speaker: String, line: String) -> void:
	lines.append(speaker + "：" + line)

func run() -> void:
	await enter()
	var story: Node = host._story
	var items: Node = host._player.get_node("ItemInventory")
	check(host.level_id == 3 and world.get_campaign_boss().enemy_id == "sand_king", "正式第三关接入沙缚王")

	# 手记、工坊记录、石刻与灯机。
	check(COPY.PAGES.field_note_3[0] == "潮汐工坊 · 沉沙的坊主", "入境手记标题按文档")
	check(COPY.PAGES.field_note_3[1].contains("封存了灯机") and COPY.PAGES.field_note_3[1].contains("坊主"), "入境手记说明灯机与坊主")
	check(COPY.PAGES.workshop_log[1].contains("水线往上数第三块砖") and COPY.PAGES.workshop_log[1].contains("潮退去取铜"), "坊主遗书交代潮序和暗格位置")
	check(COPY.PAGES.workshop_shutdown[1].contains("按三次") and COPY.PAGES.workshop_shutdown[1].contains("停一拍"), "总控记录说明蓄能节奏")
	check(COPY.PAGES.workshop_mural[1].contains("不肯让它落进王族手里") and COPY.PAGES.workshop_mural[1].contains("被沙埋住"), "石刻补充坊主守护线索")
	check(COPY.PAGES.lamp_machine[0].is_empty() and COPY.PAGES.lamp_machine[1].is_empty(), "灯机不再显示标题与动作说明文字")
	for id: String in ["workshop_log", "workshop_shutdown", "workshop_mural", "lamp_machine"]:
		check(story.records.has(id), "第三关记录存在：" + id)
		check(not COPY.PAGES[id][1].contains("夜骨"), "第三关 %s 不提前揭露星煤是夜骨" % id)
	check(not COPY.REACTIONS.has("tide_ruler") and not COPY.REACTIONS.has("rubbing_match") and not COPY.REACTIONS.has("shore_shift"), "已删除复述读物的第三关自语")
	check(COPY.PAGES.half_list[1].contains("1 至 6"), "王族搜查清单明确已撬层号")
	check(not COPY.PAGES.half_list[1].contains("被刮掉") and not COPY.PAGES.half_list[1].contains("纸背还有"), "刮除不再写成文字提示")
	check(not COPY.PAGES.tide_ruler[1].contains("小刀") and not COPY.PAGES.tide_ruler[1].contains("刻着水尺") and not COPY.PAGES.relay[1].contains("刻着一行小字"), "刀刻与刻字不再写成外观描述")
	check(not world.get_node("lamp_machine").visible, "灯机在击败坊主前不可取得")

	await read_site("workshop_log")
	await read_site("workshop_shutdown")
	for i in 4:
		check(world.has_node("Rooms/%s/Landmark%d" % ["ABFG"[i],i+1]),"第三关灯台实景编号 %d" % (i+1))
	await use_station(&"model")
	var model = world.devices.sandbox
	check(paused and world.is_modal_open() and model.PLACES.size()==10 and world.devices._sample_high, "检修沙盘展示十房实景潮位预览")
	preload("res://tests/dungeon/battle_reader_check.gd").press(self, KEY_E)
	await frames(3)
	check(not world.devices._sample_high and not world._high, "沙盘可切换低潮，真实潮位不变")
	preload("res://tests/dungeon/battle_reader_check.gd").press(self, KEY_N)
	await frames(3)
	check(story.reader.is_open() and paused and not model.visible, "沙盘内可直接翻阅遗书")
	preload("res://tests/dungeon/battle_reader_check.gd").press(self, KEY_ESCAPE)
	await frames(3)
	check(model.visible and world.is_modal_open() and not world.devices._sample_high,"回到原先的沙盘页")
	preload("res://tests/dungeon/battle_reader_check.gd").press(self, KEY_ESCAPE)
	await frames(3)
	check(not paused and not world.is_modal_open(), "关闭预览恢复操作")
	check(not story.speech.spoken.has("workshop_log") and not story.speech.spoken.has("workshop_shutdown") and not story.speech.spoken.has("workshop_mural"), "工坊记录不添加重复自语")

	var sand_story: Node = story.get_node("SandKingStory")
	sand_story.line_started.connect(on_line)
	await use_station(&"tide")
	await use_station(&"tide")
	await clear_room(&"C")
	await read_site("workshop_mural")
	await use_station(&"conductor")
	await use_station(&"tide")
	await use_station(&"tide")
	await use_station(&"director")
	await use_station(&"tide")
	await clear_room(&"E")
	await clear_room(&"F")
	for i in 3: await use_station(&"charge")
	await frames(90)
	await read_site("salt_tree")
	check(story.has_evidence("salt_tree") and "三道短线" in story.evidence.salt_tree.body,"回信匣谜面可阅读并收入手记")
	await use_station(&"reward")
	check(not world.devices._shade.visible,"入夜后日影消失")
	await use_station(&"reward")
	check(not story.has_token("old_plan"),"过早移灯无法取得旧图")
	await use_station(&"reward")
	await frames(185)
	check(world.devices.night == 3.0 and not world.devices.sundial_open, "等待三息后仍要亲自复明")
	await use_station(&"reward")
	check(story.has_token("old_plan"),"日影消失再复明取得跨关信物")
	await use_station(&"tide")
	await use_station(&"tide")
	await use_station(&"highwalk")
	await use_station(&"tide")
	await use_station(&"director")

	await clear_room(&"I")
	await use_station(&"release")
	await go(Vector3(-5.6,0.05,-25.75))
	for i in 3:
		check(host._items.try_interact_nearest(), "误撬未搜层")
		check(world.devices._warning.playing and world.devices._warning.stream.get_length() > 0.9, "误撬伴随井下低吼")
		await frames(8)
	check(world.devices.misses == 3 and not world.devices.brick_open and not world.is_combat_active(),"三次误撬仍能安全解谜，尚无工牌")
	check(not world.get_campaign_boss().is_encounter_active() and world.devices._tide_mark.text.contains("往上数三层"),"沙王继续休眠，水线出现刻度提示")
	check(not world.get_node("lamp_machine").visible and not world.is_exit_open(), "误撬没有交出灯机或开放出口")
	await go(Vector3(-5.6,0.05,-24.25))
	check(host._items.try_interact_nearest() and world.devices.brick_open, "误撬后仍能撬开第九层")
	await frames(40)
	check(story.inspect("half_list") and story.reader.is_open(), "搜查清单可读")
	story.reader.close()
	await frames(4)

	var site: Node3D = world.get_node("lamp_machine")
	check(site._revealed and site.prop.has_node("AmberCore") and site.prop.has_node("LeftGrip") and site.prop.has_node("RightGrip"), "散沙后露出有双握柄与微弱金光的真实灯机")
	var saved_camera: Camera3D = world.get_node("Camera3D")
	var camera_pose := saved_camera.global_transform
	var camera_fov := saved_camera.fov
	var camera_process := saved_camera.is_processing()
	var camera_physics := saved_camera.is_physics_processing()
	var player_mode: int = host._player.process_mode
	var triggered := false
	for offset: Vector3 in [Vector3(0,0.05,1.1), Vector3(1.1,0.05,0), Vector3(-1.1,0.05,0), Vector3(0,0.05,-1.1)]:
		await go(site.global_position + offset)
		camera_pose = saved_camera.global_transform
		if host._items._get_nearest_interaction_target() == site and host._items.try_interact_nearest():
			triggered = true
			break
	check(triggered, "E 接过灯机触发3D交付演出")
	check(not story.reader.is_open(), "灯机不再打开说明性读物")
	check(not host._player.is_physics_processing() and not world.get_node("Camera3D").is_processing(), "演出期间锁定操作与跟随镜头")
	check(not site.begin_pickup(), "连续按键不会重复开始拾取")
	while site._playing and site._elapsed < 0.44:
		await process_frame
		check_pickup_framing(site)
	var rig: Skeleton3D = site._rig
	check(rig.get_bone_pose_position(rig.find_bone("hips")).y < rig.get_bone_rest(rig.find_bone("hips")).origin.y - 0.2, "玩家真实骨骼蹲下")
	for side: String in ["l", "r"]:
		var hand := rig.to_global(rig.get_bone_global_pose(rig.find_bone("hand." + side)).origin)
		var grip: Marker3D = site.prop.get_node("LeftGrip" if side == "l" else "RightGrip")
		print("LAMP_GRIP_DISTANCE ", side, " ", hand.distance_to(grip.global_position))
		check(hand.distance_to(grip.global_position) < 0.12, "双手分别接触灯机握柄 " + side)
	if "--capture-pickup" in OS.get_cmdline_user_args():
		await capture_pickup("crouch", site)
	while site._playing and site._elapsed < 0.72:
		await process_frame
		check_pickup_framing(site)
	if "--capture-pickup" in OS.get_cmdline_user_args():
		await capture_pickup("lift", site)
	while site._playing:
		await process_frame
		check_pickup_framing(site)
	check(site._elapsed == 1.0, "拾取动作一秒完成")
	while site._returning: await process_frame
	check(root.get_camera_3d() == saved_camera, "动作完成后平滑交还原相机")
	check(saved_camera.global_transform.is_equal_approx(camera_pose) and saved_camera.fov == camera_fov
		and saved_camera.is_processing() == camera_process and saved_camera.is_physics_processing() == camera_physics
		and host._player.process_mode == player_mode, "完整恢复镜头和人物原有处理设置")
	var progress: RefCounted = host.get_node("MenuNavigation").progress
	var stored := ConfigFile.new()
	check(progress.has_acquired("lamp_machine") and stored.load(progress.path) == OK
		and "lamp_machine" in stored.get_value("campaign", "acquired_items", []), "实际拾取后记录并保存已取得灯机")
	check(not site.visible and not site.try_interact(host._player), "灯机入袋后不能重复拾取")
	var chapter = story.chapter
	check(is_instance_valid(chapter._lamp_prop) and chapter._lamp_prop.global_position.distance_to(host._player.global_position) < 2.5, "灯机从暗格移到玩家手中")
	await frames(8)
	check(story.reader.required_read and not world.is_exit_open() and not world.is_completion_ready(),"未读警报时没有出口权限")
	await create_timer(0.6).timeout
	await preload("res://tests/dungeon/battle_reader_check.gd").finish_pages(self,story.reader)
	await frames(6)
	check(host._player.is_physics_processing() and world.get_node("Camera3D").is_processing(), "动画结束后恢复操作与正常视角")
	var feedback: Array[String] = []
	if not host._hud._feedback_active.is_empty(): feedback.append(String(host._hud._feedback_active.text))
	for entry: Dictionary in host._hud._feedback_queue: feedback.append(String(entry.text))
	check(not feedback.any(func(text: String) -> bool: return "坊主让开了" in text or "交出了灯机" in text), "不显示动作解说字幕")
	check(story.evidence.workshop_alarm.body.contains("钻井凿穿了夜层") and story.evidence.workshop_alarm.body.contains("黑潮"), "取得灯机触发旧警报")
	check(story.evidence.workshop_alarm.read and story.evidence.workshop_alarm.body.contains("白鸦") and story.evidence.workshop_alarm.body.contains("黎"), "警报与白鸦的线索读完才放行")
	check(not story.speech.spoken.has("lamp_machine"), "记忆残响不伪装成玩家自语")

	# 沙缚王对白必须来自真实战斗信号，死亡动画不得被替换。
	await go(world.get_node("Rooms/G").global_position + Vector3(0, 0.05, 3))
	await frames(10)
	var boss: CharacterBody3D = world.get_campaign_boss()
	check(boss.is_encounter_active() and boss.is_boss(), "沙缚王进入真实战斗")
	check(lines.has("沙缚王：" + String(sand_story.CHALLENGE)), "战前对白按文档触发")
	check(sand_story.subtitle.size.x <= 490.0 and sand_story.subtitle.get_theme_font_size("font_size") == 17, "沙缚王字幕与玩家自语同样紧凑")
	var dialogue: Rect2 = sand_story.subtitle.get_global_rect()
	check(dialogue.size.y <= 100 and dialogue.end.y < host._hud.hotbar.get_global_rect().position.y, "沙缚王的第一句不会挡住物品栏")
	check(boss.take_damage(999), "沙缚王真实死亡")
	check(is_instance_valid(boss) and boss._visual.rotation.z < 0.1, "死亡当帧仍保留倒地动画起点")
	await preload("res://tests/dungeon/battle_reader_check.gd").confirm(self, host)
	await create_timer(0.28).timeout
	check(is_instance_valid(boss) and boss._visual.rotation.z > 0.1, "倒地动画继续执行")
	check(not world.get_node("lamp_machine").visible, "倒地动画不重复生成已交付的灯机")
	await create_timer(7.0).timeout
	check(lines.has("沙缚王：" + String(sand_story.DEFEAT)), "战败对白按文档触发")
	check(world.has_node("BossRemains") and world.get_node("BossRemains").process_mode == Node.PROCESS_MODE_DISABLED, "沙缚王遗体保持原有倒地状态")
	check(story.can_inspect(), "战后恢复手记与调查操作")
	await frames(65)
	await go(world.get_node("Rooms/J").global_position)
	await frames(12)
	check(host._run_state == host.RunState.VICTORY, "泄压、清场、取灯机并走入出口才通关")
	var summary: String = host._run_result.get("completion_summary", "")
	check("沙缚王" in summary and "守卫" in summary and "潮汐" in summary, "通关摘要仍如实记录战斗与机关")
	check("日晷观测站" in summary and "白鸦" in summary and "黎" in summary and "山顶" in summary, "通关引导玩家前往第四关寻找黎")

	for path: String in [PROFILE.override_path, PROGRESS.override_path]:
		if FileAccess.file_exists(path): DirAccess.remove_absolute(ProjectSettings.globalize_path(path))
	await preload("res://tests/dungeon/battle_reader_check.gd").close_run(self)
	print("LEVEL03_STORY: %d checks, %d failures" % [checks, failures])
	quit(1 if failures else 0)

func capture_pickup(label_text: String, site: Node3D) -> void:
	site.set_process(false)
	await process_frame
	await RenderingServer.frame_post_draw
	root.get_texture().get_image().save_png("res://.godot/lamp_pickup_%s.png" % label_text)
	site.set_process(true)

func check_pickup_framing(site: Node3D) -> void:
	if not site._playing or site._elapsed < 0.0: return
	var camera: Camera3D = site._shot
	var extent := root.get_visible_rect().size
	var safe := Rect2(extent * Vector2(0.16, 0.12), extent * Vector2(0.68, 0.76))
	var rig: Skeleton3D = site._rig
	var points: Array[Vector3] = [host._player.global_position, host._player.global_position + Vector3.UP * 1.9,
		site.prop.global_position + Vector3.UP * 0.2]
	for side: String in ["l", "r"]:
		points.append(rig.to_global(rig.get_bone_global_pose(rig.find_bone("hand." + side)).origin))
	for point: Vector3 in points:
		check(not camera.is_position_behind(point) and safe.has_point(camera.unproject_position(point)),
			"蹲下、拾取、起身与回镜全程保留人物和双手，时间 %.3f" % site._elapsed)
