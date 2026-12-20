extends SceneTree
## 从原游戏的选关页进入，以真实移动与交互在检修桥换道。战斗结算单独验证，走位用伤害接口隔离。
const MAIN := "res://Main.tscn"
const RUN := "res://scenes/dungeon/Level06Run.tscn"
const Profile = preload("res://scripts/integration/player_profile.gd")
const Progress = preload("res://scripts/integration/campaign_progress.gd")
const MOVES := [&"move_left", &"move_right", &"move_forward", &"move_backward"]
var host: Node
var world: Node
var player: CharacterBody3D
var checks := 0
var failures := 0
var saw_unlock_card := false

func _initialize() -> void:
	run.call_deferred()

func run() -> void:
	var token := str(Time.get_ticks_usec())
	Profile.override_path = "user://depths-profile-" + token + ".cfg"
	Progress.override_path = "user://depths-campaign-" + token + ".cfg"
	Profile.ensure_loaded()
	var first_pass := OS.get_cmdline_user_args().has("--lan")
	if first_pass:
		Profile.unlocked.append("lan")
		Profile.set_selected_character("lan")
	check(Profile.save(),"隔离试玩档")
	root.size = Vector2i(1280,720)
	change_scene_to_file(MAIN)
	if not await arrive(MAIN): return
	var menu := current_scene.get_node("MenuNavigation")
	current_scene._start_screen.start_button.pressed.emit()
	menu.character_select.get_node("%ConfirmButton").pressed.emit()
	var direct := OS.get_cmdline_user_args().has("--seven")
	var final_path := "res://scenes/dungeon/Level07Run.tscn"
	var button: Button = menu.level_select.get_level_button(&"level7" if direct else &"level6")
	check(button != null and button.is_visible_in_tree() and not button.disabled,"原行旅图入口")
	await capture("行旅图")
	if not failures:
		button.pressed.emit()
		if not direct:
			if not await arrive(RUN): return
			bind_run()
			await foundry(first_pass)
			if not failures: check(host.advance_to_next_level(),"从六进七")
		if not failures:
			if not await arrive(final_path): return
			bind_run()
			await night()
	await cleanup()

func bind_run() -> void:
	host = current_scene
	world = host._dungeon
	player = host._player
	check(host._hud.visible and not host.practice_run and host.get_run_state()==host.RunState.PLAYING,"正式战役宿主")
	player._invulnerability_remaining = 500

func cleanup() -> void:
	await preload("res://tests/dungeon/battle_reader_check.gd").close_run(self)
	for path: String in [Profile.override_path, Progress.override_path]:
		if FileAccess.file_exists(path): DirAccess.remove_absolute(ProjectSettings.globalize_path(path))
	print("DEPTHS ", checks," checks / ",failures," failures")
	quit(1 if failures else 0)

func capture(label: String) -> void:
	var output := OS.get_environment("DEPTHS_CAPTURE_DIR")
	if output.is_empty() or DisplayServer.get_name()=="headless": return
	await RenderingServer.frame_post_draw
	check(root.get_texture().get_image().save_png(output.path_join(label + ".png")) == OK,label)

func map_check(total: int) -> void:
	var map: Node = host._hud.get_node("LevelObjective").quest_map
	check(map.open_map(),"M 地图")
	check(map.view.snapshot.rooms.size()==total,"地图区域数")
	await capture(str(host.level_id)+"-地图")
	map.close_map()
	await frames(3)

func foundry(first_pass: bool) -> void:
	check(host._story.has_evidence("field_note_6"),"交接表进手记")
	await capture("6-接应井")
	await walk(-16,-3)
	await walk(3,-3)
	await capture("6-检修桥")
	await map_check(5)
	await walk(15,-3)
	check(world.in_combat() and not world.can_use("valve"),"清场前锁闭")
	await capture("6-投料台")
	if failures: return
	for unit in world.actors.slice(0,2): check(unit.take_damage(999),"清理"+unit.enemy_id)
	await preload("res://tests/dungeon/battle_reader_check.gd").confirm(self, host)
	await walk(27,-3)
	await walk(27,0)
	await use()
	check(world.vented,"E 泄压")
	await walk(38,0)
	check(host._boss_bar.visible and world.boss.is_encounter_active(),"原首领血条")
	await capture("6-夜炉")
	world.boss.take_damage(999)
	check(world.boss.phase==2 and not world.boss.is_dead(),"不跳过半血")
	await revival()
	world.boss.take_damage(999)
	await preload("res://tests/dungeon/battle_reader_check.gd").confirm(self, host)
	check(not world.is_completion_ready() and world.returning,"炉停不结算")
	await walk(27,0)
	await walk(26,-3)
	await walk(14,-3)
	await walk(14,0)
	await use()
	check(world.escort,"E 接回记忆")
	if failures: return
	if first_pass:
		check(player.character_id=="lan","Lan 路线")
		await walk(13,3)
		await walk(0,3)
		await frames(8)
		check(world.crossed and world.rail_x==0.0,"步长未对齐时仍停在桥心")
	else:
		await walk(13,-3)
		await walk(6.8,-3)
		check(is_equal_approx(world.rail_x,8.0) and world.reason.contains("挡光"),"北侧料斗截光")
		await capture("6-挡光")
		await walk(-15,-3)
		check(world.reason.contains("远") and not world.door_open,"跑远不吸附，不提前通关")
		await walk(13,-3)
		await walk(13,3)
		await walk(-5.35,3)
		check(is_equal_approx(world.rail_x,-4.0) and world.reason.contains("挡光"),"南侧料斗截光")
		await walk(0,3)
	await walk(0,-3)
	await walk(-6,-3)
	await capture("6-引光")
	await walk(-10.13,-3)
	await frames(8)
	check(world.received and host._story.reader.is_open(),"接应后打开手记")
	if failures: return
	check(not world.door_open and world.hatch.position.y >= 0, "井下回信未读时井盖关闭")
	await close_page("foundry_reply")
	check(world.door_open and world.hatch.position.y < 0, "井下回信读完后开井")
	await walk(-17,-3)
	await walk(-17,11)
	check(host.get_run_state()==host.RunState.VICTORY and host.get_node("MenuNavigation").progress.is_completed(&"level6"),"真实第六关结算")
	await capture("6-结算")

func close_page(id: String) -> void:
	if id=="new_pact":
		var connection: Node=world.get_node_or_null("FireNightConnection")
		while connection!=null and connection.playing: await process_frame
	check(host._story.reader.is_open() and host._story.has_evidence(id),"共用手记 "+id)
	if host._story.reader.required_read:
		await create_timer(0.55).timeout
		await preload("res://tests/dungeon/battle_reader_check.gd").finish_pages(self, host._story.reader)
	elif host._story.reader.is_open(): host._story.reader.close()
	await frames(4)

func night() -> void:
	check(host._story.has_evidence("field_note_7"),"第七关手记")
	await capture("7-起点")
	await walk(-8,4)
	await frames(8)
	await use()
	await close_page("first_keeper")
	await map_check(4)
	if failures: return
	await walk(-3,0)
	await walk(0,-5)
	check(world.eater.lure,"噬光者奔向第二灯")
	await capture("7-护灯")
	if player.character_id != "lan":
		await frames(285)
		check(not world.lamps[1].visible and not world.eater.lure,"未拦住，灯熄灭")
	else:
		check(world.lamps[1].visible and world.eater.lure,"提前拦截")
	check(world.eater.take_damage(100),"击退干扰")
	await preload("res://tests/dungeon/battle_reader_check.gd").confirm(self, host)
	await walk(0,-8)
	await use()
	await close_page("second_keeper")
	check(world.lamps[1].visible,"二灯修复")
	await walk(8,4)
	await use()
	await close_page("lan_reunion" if player.character_id=="lan" else "unsent_letter")
	await close_page("quiet_fire")
	if failures: return
	await capture("7-月帘")
	await walk(6.3,4)
	await use()
	await frames(150)
	check(world.shut and not world.seen and world.resting==0,"只移帘不休眠")
	await walk(9,0)
	await use()
	await frames(31)
	check(not world.shut,"可移回原位")
	await walk(6.2,4)
	await use()
	await walk(4.9,4)
	check(world.seen and world.resting==0,"碎火认主")
	await capture("7-靠近")
	await walk(4,7)
	await frames(42)
	var partial: float = world.resting
	check(partial>0 and partial<2 and not world.can_use("fire"),"提前无法取火")
	await walk(4,4)
	await frames(12)
	var held: float = world.resting
	await walk(4,6)
	await frames(30)
	check(world.resting==held,"边缘不会反复吸引")
	await walk(4,7)
	await frames(128)
	check(world.can_use("fire"),"退开合环")
	await capture("7-安眠")
	await walk(4,4)
	await use()
	await close_page("sky_signal")
	if failures: return
	check(world.boss.is_encounter_active() and host._boss_bar.visible,"晦现身")
	await capture("7-晦")
	world.boss.take_damage(999)
	check(world.boss.shield and not world.boss.take_damage(999),"强攻无法跳过抢光")
	await revival()
	await walk(8,4)
	await use()
	check(not world.boss.shield and world.lamps[2].visible,"复活后可以重燃")
	if failures: return
	world.boss.take_damage(999)
	await preload("res://tests/dungeon/battle_reader_check.gd").confirm(self, host)
	check(not world.boss.take_damage(999) and not world.is_completion_ready(),"破壳后无敌且不结算")
	await walk(0,0)
	await use()
	await close_page("broken_pipe")
	check(not world.is_exit_open(),"出示断管后仍需归还半颗火种")
	await capture("7-归还名字")
	await use()
	while world.get_node("FireNightConnection").playing: await process_frame
	for id in ["new_pact","sunrise"]:
		check(host._story.has_evidence(id) and host._story.evidence[id].read,"片尾手记归档 "+id)
	await frames(15)
	check(host.get_run_state()==host.RunState.VICTORY,"日夜新约后才结算")
	check(not host.advance_to_next_level(),"最终关无虚构下关")
	check(host.get_node("MenuNavigation").progress.is_completed(&"level7"),"写入第七关通关")
	await capture("7-结算")

func revival() -> void:
	player._invulnerability_remaining = 0.0
	check(player.take_damage(999),"触发死亡选择")
	await frames(160)
	check(host.get_run_state()==host.RunState.REVIVE,"正式复活界面")
	if failures: return
	host._revive.use_button.pressed.emit()
	check(host.get_run_state()==host.RunState.PLAYING and host._boss_bar.visible and world.boss.phase==2,"复活保留二阶段")
	player._invulnerability_remaining = 500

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
	for frame in 460:
		_dismiss_discovery()
		var offset := target - Vector2(player.position.x, player.position.z)
		_release()
		if host._story.reader.is_open() or offset.length() < 0.17 or host.get_run_state() == host.RunState.VICTORY:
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
