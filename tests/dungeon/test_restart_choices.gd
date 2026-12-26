extends "res://tests/playtest_fixes.gd"
## 正式死亡选择页，连续点击重开后只能出现一个同关新场景。
var transitions := 0

func run() -> void:
	Profile.ensure_loaded()
	Profile.inventory = {Items.REVIVE_CARD:2}
	Profile.coins = 120
	check(Profile.save(),"保存独立角色档案")
	scene_changed.connect(func(): transitions += 1)
	for level in range(1,8):
		var scene := "res://Main.tscn" if level == 1 else "res://scenes/dungeon/Level%02dRun.tscn" % level
		change_scene_to_file(scene)
		await scene_changed
		host = current_scene
		host._on_run_started()
		await ready_to_play()
		var start: Vector3 = host._player.global_position
		var role: String = host._player.character_id
		var cards: int = host._items.get_revive_card_count()
		var coins: int = host._items.gold
		var old: WeakRef = weakref(host)
		var before := transitions
		host._items.add_gold(11)
		if level == 2:
			host._dungeon.dispatch.ticket = true
			host._dungeon.dispatch.switches[2] = true
		if level == 6: host._dungeon.cycle.labeled = 2
		host._player._invulnerability_remaining = 0.0
		check(host._player.take_damage(9999),"%d 关触发阵亡" % level)
		for tick in 240:
			if host.get_run_state() == host.RunState.REVIVE: break
			await physics_frame
		var choice: Node = host._revive
		check(choice.panel.visible and choice.panel.has_node("%RetryButton"),"独立的存档点按钮")
		if not choice.panel.visible: break
		for size in [Vector2i(1280,720), Vector2i(720,720), Vector2i(540,850)]:
			root.size = size
			await frames(3)
			check(root.get_visible_rect().encloses(choice.panel.get_node("%Card").get_global_rect()),"死亡选项不超出视口 %s" % size)
		for repeat in 4: choice.abandon_button.pressed.emit()
		check(host._transition_queued and not host.restart_run(), "禁止连续重开")
		var limit := Time.get_ticks_msec()+60000
		while Time.get_ticks_msec()<limit:
			await process_frame
			if current_scene and current_scene != old.get_ref() and current_scene.is_node_ready() and not root.has_node("LoadingScreen"): break
		check(old.get_ref()==null and current_scene!=null, "重开后释放旧场景")
		if not current_scene or old.get_ref()!=null: break
		host = current_scene
		await ready_to_play()
		check(transitions==before+1 and host.level_id==level and host._player.character_id==role, "同关同角色只载入一次")
		check(host._player.hp==host._player.max_hp and start.distance_to(host._player.global_position)<0.4,"从本关入口满血重开")
		check(host._items.get_revive_card_count()==cards and host._items.gold==coins, "重开不扣复活卡，不带走未结算奖励")
		if level==2:
			check(not host._dungeon.dispatch.ticket and host._dungeon.dispatch.switches==[false,false,false],"重开重置调度单与三条道岔")
		if level==6: check(host._dungeon.cycle.labeled==0,"重开重置铭牌")
		print("RESTART ",level," failures=",failures)
	paused = false
	if current_scene: current_scene.queue_free()
	await frames(5)
	await root.get_node("MusicManager").stop_music_and_drain()
	print("RESTART_CHOICES ",checks," checks, ",failures," failures")
	quit(1 if failures else 0)

func ready_to_play() -> void:
	await frames(10)
	if host.level_id==5 and host._story.reader.is_open():
		host._story.reader.close()
		await frames(8)
	check(host.get_run_state()==host.RunState.PLAYING and not paused, "直接进入可操作状态")
