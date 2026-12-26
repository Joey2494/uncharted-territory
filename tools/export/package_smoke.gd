extends SceneTree
## 通过正式行旅图依次进入七关，检查开场手记和返回选关。
const MAIN := "res://Main.tscn"
var failures := 0

func _initialize() -> void:
	run.call_deferred()

func check(ok: bool, description: String) -> void:
	print("PACKAGE ", "PASS: " if ok else "FAIL: ", description)
	if not ok:
		failures += 1

func _arrive(path: String, selecting: bool) -> bool:
	var deadline := Time.get_ticks_msec() + 60000
	while Time.get_ticks_msec() < deadline:
		await process_frame
		if current_scene != null and current_scene.scene_file_path == path and not root.has_node("LoadingScreen"):
			var menu: Node = current_scene.get_node("MenuNavigation")
			if selecting and menu.level_select.is_visible_in_tree() and not current_scene._transition_queued:
				for frame in 4: await process_frame
				return true
			# Level five pauses immediately to show its opening journal.
			if not selecting and (current_scene.get_run_state() == current_scene.RunState.PLAYING or
					(current_scene.level_id == 5 and current_scene._story.reader.is_open())):
				await physics_frame
				return true
		if DisplayServer.get_name() == "headless": OS.delay_msec(1)
	check(false, "未进入行旅图" if selecting else "未启动关卡 " + path)
	return false

func _click(button: Button) -> void:
	var center := button.get_global_rect().get_center()
	for down in [true,false]:
		var event := InputEventMouseButton.new()
		event.position = center
		event.button_index = MOUSE_BUTTON_LEFT
		event.pressed = down
		root.push_input(event,true)
		await process_frame

func _visit_levels() -> void:
	preload("res://scripts/integration/menu_navigation.gd").pending_level_select = true
	if change_scene_to_file(MAIN) != OK:
		check(false, "主场景加载失败")
		return
	for level in range(1,8):
		if not await _arrive(MAIN,true): return
		var menu: Node = current_scene.get_node("MenuNavigation")
		var button: Button = menu.level_select.get_level_button(StringName("level%d" % level))
		var ready := button != null and button.is_visible_in_tree() and not button.disabled
		check(ready,"可直接进入第 %d 关" % level)
		if not ready: return
		var path := MAIN if level == 1 else "res://scenes/dungeon/Level0%dRun.tscn" % level
		check(ResourceLoader.exists(path), "资源可加载：" + path)
		await _click(button)
		if not await _arrive(path,false): return
		var scene := current_scene
		check(scene.level_id == level and not scene.practice_run,"行旅图进入正式第 %d 关" % level)
		if level == 5:
			var reader: Node = scene._story.reader
			check(reader.is_open() and paused and scene._story.has_evidence("field_note_5"),"下潜时先展示第五关开场手记")
			reader.close()
			await process_frame
		check(not paused and scene.get_run_state() == scene.RunState.PLAYING and scene._story.has_evidence("field_note_%d" % level),"进入第%d关并取得本章手记" % level)
		if level == 1:
			check(scene.get_node("DungeonTest/RoomProgress").is_complete(&"l1_entrance"),"第一关入口目标随开局完成")
		else:
			check(scene._dungeon.is_run_active(),"本关地图已开始运行")
		for frame in 90: await physics_frame
		scene.get_node("MenuNavigation").return_to_level_select()
	if await _arrive(MAIN,true):
		check(not paused,"第七关返回行旅图后可继续选关")

func run() -> void:
	var revision := str(ProjectSettings.get_setting("application/config/version", "")).split("-")[-1]
	check(revision.length() >= 7 and revision.is_valid_hex_number(), "固定提交版本已注入")
	preload("res://scripts/integration/player_profile.gd").override_path = "user://smoke-profile.cfg"
	preload("res://scripts/integration/campaign_progress.gd").override_path = "user://smoke-progress.cfg"
	await _visit_levels()
	paused = false
	if is_instance_valid(current_scene):
		current_scene.queue_free()
		await process_frame
	await root.get_node("MusicManager").stop_music_and_drain()
	print("PACKAGE_SMOKE: ", failures, " failures")
	quit(0 if failures == 0 else 1)
