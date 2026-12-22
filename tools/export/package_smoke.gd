extends SceneTree
## 从发行包进入七个正式关卡，确认开局时加载了对应的剧情。
var failures := 0

func _initialize() -> void:
	run.call_deferred()

func check(ok: bool, description: String) -> void:
	print("PACKAGE ", "PASS: " if ok else "FAIL: ", description)
	if not ok:
		failures += 1

func run() -> void:
	var revision := str(ProjectSettings.get_setting("application/config/version", "")).split("-")[-1]
	check(revision.length() >= 7 and revision.is_valid_hex_number(), "固定提交版本已注入")
	preload("res://scripts/integration/player_profile.gd").override_path = "user://smoke-profile.cfg"
	preload("res://scripts/integration/campaign_progress.gd").override_path = "user://smoke-progress.cfg"
	for level in range(1,8):
		var path := "res://Main.tscn" if level==1 else "res://scenes/dungeon/Level0%dRun.tscn" % level
		var packed := load(path) as PackedScene
		check(packed != null, "资源可加载：" + path)
		if packed == null:
			continue
		var scene := packed.instantiate()
		root.add_child(scene)
		current_scene = scene
		await process_frame
		if level==1:
			var menu:Node=scene.get_node("MenuNavigation")
			menu._open_levels()
			for i in range(1,8):
				var button:Button=menu.level_select.get_level_button("level%d"%i)
				check(button!=null and button.is_visible_in_tree() and not button.disabled,"可直接进入第 %d 关" % i)
			menu.level_select.get_level_button(&"level1").pressed.emit()
		else: scene._on_run_started()
		await physics_frame
		if level==5:
			var reader:Node = scene._story.reader
			check(reader.is_open() and paused and scene._story.has_evidence("field_note_5"),"下潜时先展示第五关开场手记")
			reader.close()
			await process_frame
		check(not paused and scene.get_run_state() == scene.RunState.PLAYING and scene._story.has_evidence("field_note_%d" % scene.level_id), "进入第%d关并取得本章手记" % scene.level_id)
		if scene.level_id == 1:
			check(scene.get_node("DungeonTest/RoomProgress").is_complete(&"l1_entrance"),
				"第一关入口目标随开局完成")
		else:
			check(scene._dungeon.is_run_active(), "本关地图已开始运行")
		for i in 90:
			await physics_frame
		paused = false
		scene.queue_free()
		await process_frame
	root.get_node("MusicManager").stop_music()
	await process_frame
	print("PACKAGE_SMOKE: ", failures, " failures")
	quit(0 if failures == 0 else 1)
