extends SceneTree
## Real scenes, disposable profiles, actual death animation and retry button.
const Keys = preload("res://scripts/integration/game_controls.gd")
const Profile = preload("res://scripts/integration/player_profile.gd")
const Progress = preload("res://scripts/integration/campaign_progress.gd")
const Items = preload("res://data/item_catalog.gd")
const MapData = preload("res://scenes/ui/quest_map_data.gd")
const Shake = preload("res://scenes/cinematics/camera_motion.gd")
var failures := 0
var checks := 0
var host: Node

func _initialize() -> void:
	Profile.override_path = "user://playtest-fixes.cfg"
	Progress.override_path = "user://playtest-fixes-progress.cfg"
	run.call_deferred()

func frames(count: int) -> void:
	for i in count: await physics_frame

func check(ok: bool, label: String) -> void:
	checks += 1
	if not ok:
		print("FAIL ",label)
		failures += 1

func key(code: int) -> void:
	var event := InputEventKey.new()
	event.keycode = code
	event.physical_keycode = code
	event.pressed = true
	root.push_input(event,true)
	await frames(2)
	event.pressed = false
	root.push_input(event,true)
	await frames(2)

func check_bindings() -> void:
	# Change the underlying map so stale key literals cannot pass by coincidence.
	var examples := ["按 E 拾取","按 E 翻页","[E] 开灯","按 I 切换武器","按 R 治疗","按 J 攻击","按住 J 射击","按 K 充能","按 K 换弹","按 L 反击","按住 L 瞄准","按 M 看地图","按 N 看手记","按 P 打开商城","按 F 强化"]
	for line in examples:
		var cap: String = line[1 if line.begins_with("[") else line.find(" ")+1]
		var action: String = Keys.ACTIONS[cap]
		var original := InputMap.action_get_events(action)
		var event := InputEventKey.new()
		event.physical_keycode = KEY_V
		event.pressed = true
		InputMap.action_erase_events(action)
		InputMap.action_add_event(action,event)
		check(Keys.text(line) == line.replace(cap,"V") and Keys.pressed(event,action),"live remap "+line)
		InputMap.action_erase_events(action)
		for old in original: InputMap.action_add_event(action,old)

func check_room_title(level: int, safety: Node) -> void:
	var original := root.size
	var label: Label = safety._location
	for size in [Vector2i(540,850),Vector2i(720,720),Vector2i(1280,720)]:
		root.size = size
		await frames(4)
		var bounds := label.get_global_rect()
		var context := " %d %s" % [level,size]
		check(label.is_visible_in_tree() and not label.text.is_empty() and label.get_visible_line_count() == label.get_line_count(),"full room name"+context)
		check(root.get_visible_rect().encloses(bounds) and bounds.end.y < 100,"room name above notices"+context)
		for panel in ["Panel","ResourcesPanel"]:
			check(not bounds.intersects(host._hud.get_node(panel).get_global_rect()),"title clear of "+panel+context)
	root.size = original
	await frames(4)

func run() -> void:
	check_bindings()
	for token in Keys.ACTIONS:
		check(Keys.key(Keys.ACTIONS[token]) == token,"InputMap "+token)
	check(Profile.PRICES == {"lan":50,"iron":60,"astra":70},"unlock costs")
	check(Items.ITEMS[Items.ENERGY_POTION].price == 10,"mana price")
	var level_ids := [1,2,3,4,5,6,7]
	if "--quick" in OS.get_cmdline_user_args(): level_ids = [1]
	for level in level_ids:
		change_scene_to_file("res://Main.tscn" if level == 1 else "res://scenes/dungeon/Level%02dRun.tscn" % level)
		await scene_changed
		host = current_scene
		check(not host._start_screen.has_node("%NewUserTestButton"),"public menu")
		host._on_run_started()
		await frames(8)
		var actor: CharacterBody3D = host._player
		var safety: Node = host._safety
		var card: Control = host._hud.get_node("LevelObjective")
		var view: Dictionary = MapData.read(host._dungeon,card._snapshot,level)
		check(view.rooms.size() > 2 and not view.target.is_empty(),"map goal %d" % level)
		for room in view.rooms:
			check(room.name.begins_with(room.letter+" ") and room.letter.length() == 1,"letter "+room.name)
		check(card.get_node("%QuestDetail").get_theme_font_size("font_size") >= 14,"location font")
		check(safety.checkpoint_name.begins_with("A "),"initial save "+str(level)+" "+safety.checkpoint_name)
		if level == 5:
			check(host._story.reader.is_open(),"mandatory prologue in 05")
			host._story.reader.close()
			await frames(8)
		await check_room_title(level,safety)
		if level == 1: await interface_checks()
		if "--remap" in OS.get_cmdline_user_args():
			await remap_actions(card)
		if host.get_run_state() != host.RunState.PLAYING:
			check(false,"blocked start %d" % level)
			paused = false
			continue
		for attempt in 2:
			actor._invulnerability_remaining = 0
			actor.take_damage(9999)
			for i in 300:
				if host.get_run_state() == host.RunState.REVIVE: break
				await physics_frame
			check(host.get_run_state() == host.RunState.REVIVE,"choice %d/%d" % [level,attempt])
			if host.get_run_state() != host.RunState.REVIVE: break
			check(not host._commerce.shortcut.visible,"倒地时隐藏商店入口")
			host._revive.retry_button.pressed.emit()
			check(host.get_run_state() == host.RunState.PLAYING and not host._transition_queued and actor.hp == actor.max_hp,"retry %d/%d" % [level,attempt])
			check(host._commerce.shortcut.visible, "重试后恢复商店入口")
			check(not host.restart_run(),"no second launch")
			check(actor.can_process() and not actor.take_damage(1) and actor.has_meta("arrival_protection"),"立即可移动且受到保护")
			check(not host.retry_checkpoint() and not host._transition_queued,"重试不会重复触发")
			await frames(45)
			check(actor.can_process() and not actor.take_damage(1),"保护期覆盖前 0.75 秒")
			await frames(6)
			check(not actor.has_meta("arrival_protection") and not actor.is_dead(),"grace ends")
			check(actor.global_position.distance_to(safety.checkpoint)<2.0,"checkpoint location")
		print("PLAYTEST level ",level," ",safety.room_label," checks=",checks," failures=",failures)
	paused = false
	current_scene.queue_free()
	await frames(4)
	await root.get_node("MusicManager").stop_music_and_drain()
	print("PLAYTEST_RESULT ",checks," checks, ",failures," failures")
	quit(1 if failures else 0)

func remap_actions(card: Control) -> void:
	await frames(85)
	for pair in [["M",KEY_M,KEY_U],["N",KEY_N,KEY_T],["P",KEY_P,KEY_Y]]:
		var action: String = Keys.ACTIONS[pair[0]]
		var original := InputMap.action_get_events(action)
		var mapped := InputEventKey.new()
		mapped.physical_keycode = pair[2]
		InputMap.action_erase_events(action)
		InputMap.action_add_event(action,mapped)
		await key(pair[1])
		check(not paused, "旧绑定不再打开界面 "+pair[0])
		await key(pair[2])
		match pair[0]:
			"M": check(paused and card.quest_map.root.visible, "新键打开地图")
			"N": check(paused and host._story.reader.is_open(), "新键打开手记")
			"P": check(paused and host._commerce.view == host._commerce.View.SHOP, "新键打开商店")
		await key(KEY_ESCAPE)
		check(not paused, "新绑定界面可正常退出 "+pair[0])
		InputMap.action_erase_events(action)
		for old in original: InputMap.action_add_event(action,old)

func interface_checks() -> void:
	var actor: CharacterBody3D = host._player
	var inventory := actor.get_node("ItemInventory")
	var hud: Control = host._hud
	var guidance := host.get_node("QuestGuidance")
	var panel: Control = hud.get_node("LevelObjective")
	var previous_duration := 0.0
	for length in range(4,104,5):
		var duration: float = hud.message_duration("例".repeat(length))
		check(duration >= previous_duration and duration >= 5.5 and duration <= 12.0,"longer hints never receive less reading time")
		previous_duration = duration
	check(hud.message_duration("例".repeat(40)) > hud.message_duration("短提示"), "longer copy receives extra time")
	check(is_equal_approx(panel.scale.x,panel._layout_scale*1.15),"task pulse respects viewport scale")
	guidance._messages.clear()
	guidance._aux_time = 0.0
	var previous_hint := ""
	for t in [180,360,600]:
		guidance._delay = 0
		guidance._idle = t
		guidance._process(0)
		check(guidance._aux.visible and not guidance._aux.text.is_empty() and guidance._aux.text != previous_hint,"tiered hints %d" % t)
		previous_hint = guidance._aux.text
		guidance._process(12.1)
	guidance.notify("新的线索",false)
	guidance.notify("下一条提示",false)
	guidance.notify("下一条提示",false)
	check(guidance._aux.text == "新的线索" and guidance._messages.size()==1,"queue & merge")
	guidance._process(2.6)
	check(guidance._aux.text == "新的线索" and guidance._aux.visible, "短线索不在旧时限到点后立即消失")
	guidance._process(guidance._aux_time+0.1)
	check(guidance._aux.text == "下一条提示","next message")
	guidance._process(1.5)
	var unread: float = guidance._aux_time
	guidance.notify("借影还击",false,true)
	check(guidance._aux.text == "借影还击" and is_equal_approx(guidance._aux_time,2.5),"warnings preempt ordinary feedback without lingering")
	guidance._process(2.6)
	check(guidance._aux.text == "下一条提示" and is_equal_approx(guidance._aux_time,unread), "预警结束后接着显示未读完的提示")
	panel._set_history_expanded(true)
	await frames(3)
	check(guidance._history.get_child(0).text.contains("分出") and guidance._branch_rows[0].detail.text.contains("完成后回到"),"branch history")
	var branch: Dictionary = guidance._branch_rows[0]
	var completed: Dictionary = panel._snapshot.duplicate(true)
	completed.optional = [{"done":true}]
	guidance._refresh_history(completed)
	check(branch.button.visible and not branch.detail.visible,"完成支线默认折叠")
	branch.button.button_pressed = true
	guidance._refresh_history(completed)
	check(branch.detail.visible and branch.detail.text.contains("完成后回到"),"展开详情后刷新仍可查阅返回路线")
	branch.button.button_pressed = false
	check(not branch.detail.visible,"支线可再次收起")
	guidance._refresh_history(panel._snapshot)
	panel._set_history_expanded(false)
	for example in [["charge","","三次"],["calibrated","","298"],["royal_score","点亮","1、4、3、9、7"],["royal_score","压暗灯","2、5、6、8"],["verdict","","碎冠"],["wheel","","314、205、108、412"],["tune","","四档"]]:
		var solution: String = guidance.solution_for({"id":example[0],"title":example[1],"detail":"等待提示"})
		check(solution.contains(example[2]),"十分钟提示匹配当前机关和阶段 "+example[0])
	await key(KEY_N)
	check(paused and host._story.reader.is_open(),"N opens journal")
	await key(KEY_ESCAPE)
	check(not paused and not host._story.reader.is_open(),"journal returns to game")
	await key(KEY_M)
	check(paused and panel.quest_map.root.visible,"M opens map")
	await key(KEY_M)
	check(not paused,"M returns")
	var camera: Camera3D = host._dungeon.get_node("Camera3D")
	for i in 60:
		var t := i*0.05
		var x := Shake.pulse(camera,t,0.0,2.0,3.0,0.0)
		check(absf(x) <= 0.04501 and (fmod(t,1.4) <= 0.4 or absf(x)<0.00001),"reduced shake")
	inventory.grant_reward("testing",{Items.HEALTH_POTION:2},50)
	check(inventory.try_purchase(Items.ENERGY_POTION),"buy mana")
	check(not inventory.try_purchase(Items.ENERGY_POTION),"no double purchase")
	actor.energy = 0
	check(inventory.try_use_energy_potion() and is_equal_approx(actor.energy,actor.max_energy*0.5),"half mana")
	await frames(18)
	actor.hp = 1
	check(inventory.try_use_potion() and actor.hp == 1+ceili(actor.max_hp*.5),"half health")
	await frames(18)
	check(not inventory.try_use_potion(),"health cooldown")
	inventory._physics_process(15.0)
	check(inventory.try_purchase(Items.ENERGY_POTION),"buy again after cooldown")
	var weapon := actor.get_node("WeaponLoadout")
	actor.energy = 0.0
	check(weapon.try_replenish() and actor.energy == actor.max_energy*.5,"knight charge")
	check(not weapon.try_replenish(),"12s cooldown")
	weapon._physics_process(12.01)
	check(weapon.try_switch(),"equip staff")
	await frames(14)
	check(weapon.try_attack(),"cast")
	await frames(22)
	check(not weapon.try_replenish(),"cast lock")
	await frames(74)
	check(weapon.try_replenish(),"charge returns")
