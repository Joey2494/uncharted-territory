extends "res://tests/dungeon/test_level04_routes.gd"
## 正式入口的记录、按钮和相机；用事件重放检查重复通知，不替代关卡实走测试。
const PROFILE := preload("res://scripts/integration/player_profile.gd")
const PROGRESS := preload("res://scripts/integration/campaign_progress.gd")
const PATHS := ["res://Main.tscn", "res://scenes/dungeon/Level02Run.tscn", "res://scenes/dungeon/Level03Run.tscn", "res://scenes/dungeon/Level04Run.tscn"]

func run() -> void:
	var token := str(OS.get_process_id())
	PROFILE.override_path = "user://story-profile-" + token + ".cfg"
	PROGRESS.override_path = "user://story-progress-" + token + ".cfg"
	for path: String in PATHS:
		change_scene_to_file(path)
		await frames(10)
		var host: Node = current_scene
		var story: Node = host._story
		var hud: Control = host._hud
		var world: Node = host._dungeon
		check(story.seen.is_empty(), "菜单期间没有剧情记录")
		host._on_run_started()
		await frames(3)
		check(story.seen.has("arrival"), "开局显示本关交班记录")
		# 其它开局文字排队，危险提示可以抢占，跳过只清除当前这一条剧情。
		check(hud._feedback_active.get("source", "") == story.RECORDS[host.level_id][0], "交班簿来自本关")
		paused = true
		var before: float = hud._message_remaining
		await frames(3)
		check(is_equal_approx(hud._message_remaining, before), "暂停保存阅读进度")
		paused = false
		hud.show_item_message("危险！", 100)
		hud.dismiss_story()
		check(hud._feedback_active.text == "危险！", "剧情略过不能跳过战斗警告")
		hud._feedback_active.clear()
		hud._advance_feedback(0.0)
		hud.hint_dock.refresh_layout()
		check(hud.hint_dock._skip.is_visible_in_tree(), "故事卡有可用略过按钮")
		hud.hint_dock._skip.pressed.emit()
		check(hud._feedback_active.get("source", "") == "", "略过恢复普通提示")
		var next: String
		match host.level_id:
			1:
				world.room_completed.emit(&"l1_crossroads")
				next = "courtyard"
				check(story.signal_lamp.material_override.emission_enabled, "内庭灯亮")
			2:
				world.relay_powered.emit()
				next = "relay"
			3:
				world.pressure_released.emit()
				next = "pressure"
			4:
				world.puzzles.progress_changed.emit()
				check(not story.seen.has("calibration"), "读片不提前触发校准剧情")
				world.puzzles.calibrated = true
				world.puzzles.progress_changed.emit()
				next = "calibration"
				world.current_room = "J"
				world.room_changed.emit("出口", 8)
				check(not story.seen.has("portrait"), "主线结局不误触发合影")
				world.puzzles.film_claimed = true
				world.room_changed.emit("出口", 8)
				check(story.seen.has("portrait"), "合影支线收束")
		check(story.seen.has(next), "真实事件的订阅已接通")
		var queue_size: int = hud._feedback_queue.size()
		story.begin()
		check(queue_size == hud._feedback_queue.size(), "往返不重复入场剧情")
		var camera := root.get_camera_3d()
		for size: Vector2i in [Vector2i(1280,720), Vector2i(800,800), Vector2i(720,960)]:
			root.content_scale_aspect = Window.CONTENT_SCALE_ASPECT_EXPAND
			root.mode = Window.MODE_WINDOWED
			root.size = size
			camera.reset_follow()
			var height: float = camera.global_position.y
			for action: String in ["move_right", "move_left", "move_forward"]:
				Input.action_press(action)
				await frames(12)
				Input.action_release(action)
				var screen := camera.unproject_position(host._player.global_position + Vector3.UP)
				var center := root.get_visible_rect().size / 2.0
				check(absf(height - camera.global_position.y) < 0.01 and is_equal_approx(camera.fov,60), "转向时固定高度与视场")
				check((screen/center - Vector2.ONE).length() < 0.45, "四关角色保持在中央区域")
		host._on_player_died()
		check(not hud.hint_dock.is_running(), "死亡优先接管")
		paused = false
	print("战役剧情与取景：%d 项，%d 失败" % [checks, failures])
	quit(1 if failures else 0)
