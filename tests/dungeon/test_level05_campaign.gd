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
var closed_discovery := false

func _initialize() -> void:
	run.call_deferred()

func run() -> void:
	if not ResourceLoader.exists(RUN):
		push_error("原游戏还没有第五关的共用战役宿主")
		quit(1)
		return
	var token := str(Time.get_ticks_usec())
	Profile.override_path = "user://palace-profile-" + token + ".cfg"
	Progress.override_path = "user://palace-campaign-" + token + ".cfg"
	root.size = Vector2i(1280, 720)
	change_scene_to_file(MAIN)
	if not await arrive(MAIN): return
	print("LEVEL05_CAMPAIGN 菜单已载入")
	for east in [true, false]:
		await open_preview()
		if failures: break
		await route(east)
		if failures: break
		host.get_node("MenuNavigation").return_to_level_select()
		if not await arrive(MAIN): return
		check(current_scene.get_node("MenuNavigation").level_select.visible, "结束体验后回到原选关页")
	paused = false
	if is_instance_valid(current_scene): current_scene.queue_free()
	root.get_node("MusicManager").stop_music()
	await process_frame
	for path: String in [Profile.override_path, Progress.override_path]:
		if FileAccess.file_exists(path): DirAccess.remove_absolute(ProjectSettings.globalize_path(path))
	print("LEVEL05_CAMPAIGN %d checks, %d failures" % [checks, failures])
	quit(1 if failures else 0)

func open_preview() -> void:
	var menu := current_scene.get_node("MenuNavigation")
	if not menu.level_select.visible:
		current_scene._start_screen.start_button.pressed.emit()
		menu.character_select.get_node("%ConfirmButton").pressed.emit()
	var button := menu.level_select.get_node_or_null("%PalacePreviewButton") as Button
	check(button != null and button.is_visible_in_tree(), "从原选关页看得到第五关体验按钮")
	if failures: return
	await capture("01-关卡选择")
	button.pressed.emit()
	if not await arrive(RUN): return
	host = current_scene
	world = host._dungeon
	player = host._player
	closed_discovery = false
	await frames(3)
	print("LEVEL05_CAMPAIGN 体验已载入")
	check(host.practice_run and world.get_room_count() == 13 and host._hud.visible, "同一战役 HUD 显示十三个区域")
	check(host._story.reader.is_open() and host._story.has_evidence("field_note_5"), "下潜时使用游戏共用读物界面")
	check(host._story.evidence.field_note_5.body.contains("七天"), "幕间交代圣灯期限")
	await capture("02-下潜剧情")
	host._story.reader.close()
	await frames(3)

func route(east: bool) -> void:
	player._invulnerability_remaining = 500
	await walk(0, 16.3)
	await clear_room(&"B")
	check("palace_maid" in host.get_node("EnemyCodexController").get_known(), "第一次真实遭遇解锁王城图鉴")
	if not OS.get_cmdline_user_args().has("--no-bestiary-popup"):
		check(closed_discovery and not paused, "点击首次遭遇的「稍后阅读」后恢复战斗")
	await walk(2.2, 16.9)
	await use()
	check(world.lamp_lit, "在前庭使用 E 点火")
	await frames(50)
	await walk(0, 13.5)
	if east:
		await walk(14.5, 13.5)
		await use()
		await walk(20, 13.5)
		await walk(20, 3.7)
		await walk(25.8, 3.7)
		await walk(25.8, 4.05)
		await use()
		check(world.gallery.target_x == 15, "从救援龛拨回内侧挡闸")
		await walk(26.6, 2.15)
		var potions: int = host._items.potion_count
		await use()
		await use()
		check(world.claimed.has(&"cache") and host._items.potion_count == potions + 1, "救援龛的实体箱子只给一次补给")
		await walk(25.8, 3.7)
		await walk(20, 3.7)
		await walk(15, 3.7)
		await walk(15, -15)
		await walk(7, -15)
		check(not world.combat.is_clear(&"C"), "走东路无需打西宴厅")
	else:
		await walk(-17.5, 13.5)
		await capture("03-宴厅掩体")
		await clear_room(&"C")
		await walk(-17.5, 3.1)
		await walk(-21, 3.1)
		await walk(-21, -9)
		await walk(-30.3, -8.7)
		await use()
		check(world.claimed.has(&"collection") and host._items.guard_count == 1, "藏品室提供可选奖励")
		await walk(-21, -9)
		await walk(-21, -13.5)
		await walk(-7, -13.5)
		check(world.combat.is_clear(&"C"), "宴厅清场解锁王令廊")
	await walk(-1, -18.5)
	await use()
	check(world.panel.is_open() and paused, "E 打开配灯盘并暂停战斗")
	if failures: return
	world.panel.valves[1].pressed.emit()
	world.panel.valves[2].pressed.emit()
	world.panel.confirm_button.pressed.emit()
	if east: await capture("04-配灯盘")
	check(not world.circuit.solved and not world.gates[&"DM"].is_open(), "错误灯路不解锁回水闸室")
	world.panel.valves[1].pressed.emit()
	world.panel.valves[0].pressed.emit()
	if east:
		world.panel.valves[2].pressed.emit()
		world.panel.valves[4].pressed.emit()
	world.panel.confirm_button.pressed.emit()
	check(world.circuit.solved and world.circuit.store_lit == east, "两种解法都过主路，只有汇流封堵为储烬间供光")
	world.panel.close()
	await frames(55)
	check(world.gates[&"DM"].is_open(), "试流成功驱动真实门体")
	check(world._service_conduit.visible and world._store_conduit.visible == east, "两种定线结果反映到地图管路亮灯")
	var map: Node = host._hud.get_node("LevelObjective").quest_map
	check(map.open_map(), "共享 M 地图可以打开")
	check(map.view.snapshot.rooms.size() == 13 and map.view.snapshot.target.id == "sluice", "地图显示十三房间和回水阀目标")
	if east: await capture("05-十三房地图")
	map.close_map()
	await walk(1.45, -18.5)
	await walk(1.45, -22)
	await walk(0, -22)
	if not await walk_sluice(east): return
	await walk(0, -48)
	await clear_room(&"K")
	check(world.gates[&"KL"].is_open() == east, "可选储烬间状态来自实际线路解法")
	if east:
		await walk(0, -49.6)
		await walk(14.2, -49.6)
		await walk(14.2, -51.1)
		await use()
		check(world.visited.has(&"L") and world.claimed.has(&"store"), "额外供光以后可以步行进入储烬间并领奖")
		await walk(14.2, -49.6)
		await walk(0, -49.6)
	await walk(0, -68)
	check(host._boss_bar.visible and world.get_campaign_boss().is_encounter_active(), "正式 Boss 血条由王座战斗触发")
	if east: await capture("06-王座战")
	var boss: Node = host._boss
	var hp: int = boss.hp
	boss.take_damage(3)
	check(boss.hp <= hp - 6, "双灯同亮确实放大对王冠的伤害")
	boss.take_damage(ceili((boss.hp - boss.max_hp * 0.5) / 2.0))
	check(boss.boss_phase == 2, "过半血进入无光之王第二阶段")
	if east:
		await frames(490)
		check(not world.throne_lamps_lit(), "王的真实朝贡招式能吸弱宫灯")
		var hp_after_tribute: int = boss.hp
		boss.take_damage(2)
		check(boss.hp == hp_after_tribute - 2, "熄灯时不再得到伤害加成")
		await walk(-4.05, -66.9)
		await use()
		await walk(4.1, -66.9)
		await use()
		check(world.throne_lamps_lit(), "战斗中可从真实宫灯重新取得加成")
		await walk(0, -68)
		await verify_revival()
	boss.take_damage(999)
	await frames(3)
	check(world.is_completion_ready() and not world.is_exit_open(), "国王倒下后仍要调查碎冠")
	await walk(3.4, -75.7)
	await use()
	check(host._story.reader.is_open() and host._story.has_evidence("palace_verdict"), "王冠剧情使用共用读物")
	host._story.reader.close()
	if failures: return
	await frames(55)
	await walk(0, -78)
	await walk(0, -87)
	check(host.get_run_state() == host.RunState.VICTORY, "从地缝真实结算")
	check(host._run_result.get("completion_summary", "").contains("夜炉") and not host.get_node("MenuNavigation").progress.has_played(&"level5"), "剧情指向夜炉，体验不写战役进度")

func walk_sluice(test_detour: bool) -> bool:
	check(world.gates.has(&"MK") and world.stations.has(&"west_gear"), "配灯后有实际的回水闸室")
	if failures: return false
	check(not world.gates[&"MK"].is_open(), "配通灯路仍需打开回水闸室北门")
	await walk(0, -30.5)
	if test_detour: await capture("05A-回水闸室")
	check(world.get_region_at(Vector3(0, 0.05, -34.5)) == null, "中央水池不算作可走站台")
	if test_detour:
		await walk(1.85, -29.7)
		await use()
		await frames(47)
		await walk(1.85, -30.5)
		await walk(7.65, -30.5)
		await walk(7.65, -32.7)
		check(host._items._get_nearest_interaction_target() == world.stations[&"drain_gear"], "南岸近路可以碰到并操作真实回水阀")
		await use()
		check(not world.sluice.drained and not world.gates[&"MK"].is_open(), "从南岸抄近路到东台，回水阀真的无压")
		await walk(7.65, -30.5)
		await walk(1.85, -30.5)
		await walk(1.85, -29.7)
		await use()
		await frames(47)
		await walk(0, -30.5)
		check(not world.sluice.reversed and world.gates[&"MSW"].is_open(), "发现近路无效后可以返回并恢复通行")
	await walk(-7.65, -30.5)
	await walk(-7.65, -34.4)
	await use()
	await frames(47)
	check(world.gates[&"MWN"].is_open() and world.gates[&"MSE"].is_open(), "西台扳杆同时接通西北闸与东南闸")
	check(not world.gates[&"MSW"].is_open() and not world.gates[&"MEN"].is_open(), "互锁的另外两道闸确实关闭")
	check(not world.sluice.drain() and not world.gates[&"MK"].is_open(), "切到南东档时东台回水管无压，不解锁北门")
	await walk(-8.9, -34.4)
	await walk(-8.9, -38.5)
	await walk(-7.65, -38.5)
	await walk(1.4, -38.5)
	if failures: return false
	var probe := player.global_transform
	probe.origin = Vector3(2.6, 0.08, -38.5)
	var contact := KinematicCollision3D.new()
	check(player.test_move(probe, Vector3(2.7, 0, 0), contact) and contact.get_collider() == world.gates[&"MEN"],
		"闸门关闭时能在北台实际拦住玩家")
	await walk(1.4, -40.1)
	await use()
	await frames(47)
	check(world.gates[&"MEN"].is_open() and not world.gates[&"MWN"].is_open(), "在北台换向，才可从北台走到东台")
	if test_detour: await capture("05B-接通东台")
	await walk(1.4, -38.5)
	await walk(7.65, -38.5)
	await walk(7.65, -35.6)
	await use()
	await frames(47)
	check(world.gates[&"MK"].is_open() and world.gates[&"MSW"].is_open(), "在东台放水后开北门并解锁返回通道")
	await walk(7.65, -38.5)
	await walk(0, -38.5)
	return failures == 0

func capture(label: String) -> void:
	var output := OS.get_environment("PALACE_CAPTURE_DIR")
	if output.is_empty(): return
	await RenderingServer.frame_post_draw
	check(root.get_texture().get_image().save_png(output.path_join(label + ".png")) == OK, "截取 " + label)

func verify_revival() -> void:
	player._invulnerability_remaining = 0.0
	check(player.take_damage(999), "战斗中可触发正式死亡流程")
	await frames(150)
	check(host.get_run_state() == host.RunState.REVIVE and host._revive.panel.visible, "第五关显示共用复活界面")
	if failures: return
	host._revive.use_button.pressed.emit()
	check(host.get_run_state() == host.RunState.PLAYING and world.combat.active_room == &"G" and host._boss_bar.visible, "复活回到同一场王座战")
	check(host._items.get_revive_card_count() == 0, "试玩复活只消耗本局卡")
	player._invulnerability_remaining = 500

func clear_room(id: StringName) -> void:
	await frames(4)
	check(world.combat.active_room == id, "进入房内才封场 " + String(id))
	for enemy in world.combat.get_encounter_enemies():
		check(enemy.take_damage(999), "伤害入口可击败 " + enemy.enemy_id)
	await frames(64)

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
	if not codex.is_open() or not codex.screen.encounter_mode: return
	_release()
	codex.screen.back_button.pressed.emit()
	closed_discovery = true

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
