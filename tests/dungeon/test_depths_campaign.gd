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
			if OS.get_cmdline_user_args().has("--six"):
				await cleanup()
				return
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

func answer(choices:Array) -> void:
	for i in choices:
		check(is_instance_valid(host._story.panel),"等待机关输入 %s" % i)
		if failures: return
		host._story.panel.decide(i)
	await frames(4)

func knock(groups: String) -> void:
	for digit in groups:
		for beat in maxi(1,int(digit)):
			var e:=InputEventKey.new()
			e.keycode=KEY_E
			e.physical_keycode=KEY_E
			e.pressed=true
			root.push_input(e)
			await frames(38 if digit=="0" else 5)
			e.pressed=false
			root.push_input(e)
			await frames(8)
		await frames(36)

func _slag_blocked() -> bool:
	var query := PhysicsRayQueryParameters3D.create(Vector3(21,0.85,9),Vector3(21,0.85,12),1)
	return not world.get_world_3d().direct_space_state.intersect_ray(query).is_empty()

func foundry(first_pass: bool) -> void:
	check(host._story.has_evidence("field_note_6"),"交接表进手记")
	await capture("6-接应井")
	await walk(-16,-3)
	await walk(0,-3)
	await capture("6-检修桥")
	await map_check(10)
	var cycle:Node=world.cycle
	check(host._story.has_token("crown_piece") and not host._story.has_token("broken_pipe"), "独立进入只补冠片")
	await walk(0,-7.5)
	if failures: return
	var beast:Node = cycle.encounters.G.actors[0]
	check(not beast.take_damage(99),"撞柱前硬壳免伤")
	for i in 180:
		if beast.phase==beast.Phase.WINDUP and beast._remaining<.29: break
		await frames(1)
	await walk(2.45,-7.5)
	await frames(53)
	check(not beast.armored_roll,"横移诱导翻滚撞上闸门")
	if failures: return
	check(beast.take_damage(999),"破甲后可以击杀")
	check(cycle.encounters.G.living_count()==3 and not host._story.reader.is_open(),"炉渣兽击败后仍需清理铸夜工")
	for unit in cycle.encounters.G.get_encounter_enemies(): check(unit.take_damage(999),"清理敲击室守卫")
	await preload("res://tests/dungeon/battle_reader_check.gd").confirm(self,host)
	await walk(0,-7.5)
	await walk(0,-15.35)
	await use()
	for n in 3:
		await frames(355)
		check(cycle.heard and not paused and cycle.rhythm.visible, "炉壁敲完，现场回敲")
		if failures: return
		if n==0:
			await knock("311")
			check(cycle.segment==0 and cycle.art.play_segment==0,"敲错重听本段")
			await frames(355)
			await knock("3")
			preload("res://tests/dungeon/battle_reader_check.gd").press(self,KEY_Q)
			check(cycle.rhythm.digits.is_empty() and not cycle.heard,"重听清空草稿")
			await frames(355)
		await capture("6-炉壁"+str(n))
		await knock(["314","205","412"][n])
		check(cycle.segment==n+1,"键盘短敲、停顿、长按译出工号")
		if failures:return
	check(host._story.has_token("crew_list"),"三次应答取得班组名单")
	await close_page("shift_roll")
	await walk(0,-3)
	await walk(-17,-3)
	await walk(-17,-14.3)
	await use()
	await close_page("shift")
	check(not cycle.roster,"只看排班仍缺家书")
	await walk(-16.6,-10.25)
	await use()
	await close_page("miner_letter")
	check(cycle.roster,"核过两份线索")
	await walk(-17,-3)
	await walk(0,-3)
	await walk(0,12)
	await use()
	check(cycle.opened==0,"锈闸保持原压")
	for x in [6,3]:
		await walk(x,12)
		await use()
	check(cycle.opened==0 and cycle.art.needle_warning=="205" and cycle.art.alarmed_wheel.visible,"错序水压回顶，仪表指出未排空的闸")
	for x in [6,-6,3,-3]:
		await walk(x,12)
		await use()
	check(cycle.core and world.lock_c.position.y<0,"四道闸自松阀芯")
	if failures: return
	await walk(0,9)
	await walk(0,-3)
	await walk(15,-3)
	check(world.in_combat() and not world.can_use("valve"),"清场前锁闭")
	await capture("6-投料台")
	# 穿门前先检查实际物理阻挡，不能让可选战斗抢走 C 的战后阅读。
	await frames(3)
	check(_slag_blocked() and cycle.battle.is_empty(),"投料台未清场时，渣池入口有实墙")
	if not first_pass:
		await walk(21,-3)
		await walk(21,8)
		Input.action_press("move_backward")
		await frames(53)
		_release()
		check(world.here().y<10.5 and cycle.battle.is_empty(),"避开投料台的怪直冲渣池仍无法触发第二场封门")
	if failures: return
	for unit in world.actors:
		if unit.chief: continue
		check(not host._story.reader.is_open(),"最后一名守卫倒下前无战后手记")
		check(unit.take_damage(999),"清理"+unit.enemy_id)
	await frames(3)
	check(host._story.reader.is_open() and _slag_blocked() and not world.cleared,"战后阅读期间渣池保持封锁")
	await preload("res://tests/dungeon/battle_reader_check.gd").confirm(self, host)
	await frames(3)
	check(not _slag_blocked(),"读完投料台剧情后南门实际可通行")
	await walk(21,-3)
	if not first_pass:
		await walk(21,14)
		check(cycle.battle=="J", "选择渣池支线")
		for unit in cycle.encounters.J.get_encounter_enemies(): check(unit.take_damage(999),"清理渣池守卫")
		await preload("res://tests/dungeon/battle_reader_check.gd").confirm(self,host)
		await walk(21,0)
	await walk(27,0)
	await use()
	await close_page("furnace_manual")
	check(cycle.authorized and not world.vented,"冠片点亮王族纹，不能替代停炉操作")
	await walk(27.88,4.23)
	await use()
	check(not world.vented and cycle.feed_step==0, "照手册点炉无效")
	for i in 3:
		var part:Vector2=cycle.machine.POINTS[i]
		await walk(part.x,part.y)
		await use()
		check(cycle.feed_step==i+1,"现场操作第 %d 件设备" % (i+1))
	await walk(27.8,0)
	check(world.vented and world.lock_d.position.y>0,"压模升起仍要读图纸")
	if failures:return
	await walk(21,0)
	await walk(21,-16)
	await use()
	await close_page("stop_manual")
	await capture("6-三管辨认")
	check(cycle.art.speakers.heart is AudioStreamPlayer3D and cycle.art.speakers.backflow is AudioStreamPlayer3D,"声源位于墙面实体管")
	await walk(21,-18.8)
	await use()
	await answer([1])
	check(cycle.labeled==0 and world.lock_d.position.y>0,"贴错一管不放行")
	for i in [1,0,2]:
		await walk(16+i*5,-18.8)
		await use()
		if failures: return
		await answer([[1,2,0][i]])
		check(cycle.tagged.has(i) and not world.can_use("tag"+str(i)),"实地贴签不能重复计数")
	await walk(21,-18.8)
	check(cycle.labeled==3 and world.lock_d.position.y<0,"贴签完毕")
	if failures:return
	await walk(21,0)
	await walk(39,0)
	check(host._boss_bar.visible and world.boss.is_encounter_active(),"原首领血条")
	await capture("6-夜炉")
	await use()
	check(cycle.cuts==0 and cycle.art.pressure.text.contains("严禁"),"防误切检修口")
	await walk(39,6.8)
	await use()
	check(cycle.cuts==0 and cycle.art.pressure.text.contains("回流未断"),"先碰主井冲红")
	check(not world.boss.take_damage(999),"不能强行跳过断管")
	await walk(39,-6.8)
	await use()
	check(cycle.cuts==1,"切回流管")
	await frames(195)
	await walk(39,6.8)
	await use()
	check(world.boss.phase==2 and not world.boss.is_dead(),"第二根断开自动进入二阶段")
	if failures:return
	await revival()
	if "--retry" in OS.get_cmdline_user_args():
		await preload("res://tests/dungeon/depths_retry_check.gd").repeat(self)
		if failures: return
	await walk(42,4.5)
	await use()
	await answer([2,1,0,3])
	if failures:return
	check(host._story.panel.introducing and cycle.saved==4 and cycle.window<=0,"第四人先发声，名单未重开")
	preload("res://tests/dungeon/battle_reader_check.gd").press(self,KEY_E)
	await frames(281)
	check(not host._story.panel.introducing and cycle.window<=0,"对白期间输入不触发509")
	await answer([1])
	check(cycle.saved==4 and cycle.window<=0, "暂不念 509 保留矿工")
	await use()
	await answer([0])
	await frames(612)
	check(not world.boss.take_damage(999) and cycle.window<=0,"错过十秒窗口")
	await use()
	await answer([0])
	check(cycle.saved==4 and cycle.window>9,"直接复呼 509")
	check(world.boss.volleys>0,"夜炉真实发出折返紫焰")
	if failures:return
	world.boss.take_damage(999)
	await preload("res://tests/dungeon/battle_reader_check.gd").confirm(self, host)
	check(host._story.has_token("broken_pipe"), "停炉取得断管")
	check(not world.is_completion_ready() and world.returning,"炉停不结算")
	await walk(39,0)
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
		await recall(5,3,2)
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
		await recall(5,3,2)
		await walk(-5.35,3)
		check(is_equal_approx(world.rail_x,-4.0) and world.reason.contains("挡光"),"南侧料斗截光")
		await walk(0,3)
	await walk(0,-3)
	await recall(-6,-3,1)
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

func recall(x:float,z:float,who:int) -> void:
	await walk(x,z)
	await frames(16)
	check(world.cycle.waiting and world.caption.text.contains(["","20_","31_"][who]),"唯一工号片段")
	if failures:return
	await use()
	await answer([who])
	check(not world.cycle.waiting,"隔栅呼唤成功")

func close_page(id: String) -> void:
	check(host._story.reader.is_open() and host._story.has_evidence(id),"共用手记 "+id)
	if host._story.reader.required_read:
		await create_timer(0.55).timeout
		await preload("res://tests/dungeon/battle_reader_check.gd").finish_pages(self, host._story.reader)
	elif host._story.reader.is_open(): host._story.reader.close()
	await frames(4)

func night() -> void:
	await preload("res://tests/dungeon/night_route.gd").new().exercise(self)

func revival() -> void:
	for i in 90:
		if not player.has_meta("arrival_protection"): break
		await frames(1)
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
