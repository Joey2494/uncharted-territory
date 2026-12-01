extends SceneTree
## 从发行包进入四个正式关卡，确认开局时加载了对应的剧情。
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
	for path in ["res://Main.tscn", "res://scenes/dungeon/Level02Run.tscn", "res://scenes/dungeon/Level03Run.tscn", "res://scenes/dungeon/Level04Run.tscn"]:
		var packed := load(path) as PackedScene
		check(packed != null, "资源可加载：" + path)
		if packed == null:
			continue
		var scene := packed.instantiate()
		root.add_child(scene)
		current_scene = scene
		await process_frame
		scene._on_run_started()
		await physics_frame
		check(scene.get_run_state() == scene.RunState.PLAYING and scene._story.has_evidence("field_note_%d" % scene.level_id), "进入第%d关并取得本章手记" % scene.level_id)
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
	print("PACKAGE_SMOKE: ", failures, " failures")
	quit(0 if failures == 0 else 1)
