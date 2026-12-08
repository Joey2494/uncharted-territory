extends "res://tests/dungeon/test_level04_routes.gd"
## 正式入口的记录、按钮和相机；用事件重放检查重复通知，不替代关卡实走测试。
const PROFILE := preload("res://scripts/integration/player_profile.gd")
const PROGRESS := preload("res://scripts/integration/campaign_progress.gd")
const PATHS := ["res://Main.tscn", "res://scenes/dungeon/Level02Run.tscn", "res://scenes/dungeon/Level03Run.tscn", "res://scenes/dungeon/Level04Run.tscn"]

func run() -> void:
	var token := str(OS.get_process_id())
	PROFILE.override_path = "user://story-profile-" + token + ".cfg"
	PROGRESS.override_path = "user://story-progress-" + token + ".cfg"
	var legacy := ConfigFile.new()
	legacy.set_value("expedition", "pages", {
		"cave_sign": {"id":"cave_sign","kind":"wood","level":2,"title":"旧牌","body":"两盏灯都亮。我想去西边。","read":true},
		"return_bay": {"id":"return_bay","kind":"paper","level":4,"title":"旧图","body":"绘图人：铁誓守卫。","read":true,"rooms":["A","B"],"links":["AB"]}
	})
	check(legacy.save(PROGRESS.override_path) == OK, "准备旧存档")
	for path: String in PATHS:
		change_scene_to_file(path)
		await frames(10)
		var host: Node = current_scene
		var story: Node = host._story
		var hud: Control = host._hud
		var world: Node = host._dungeon
		check(story.evidence.is_empty(), "菜单期间没有本局记录")
		host._on_run_started()
		await frames(3)
		var intro := "field_note_%d" % host.level_id
		check(story.has_evidence(intro) and not story.evidence[intro].read, "入境注记只标为发现")
		check(not story.reader.is_open(), "入境保留操作")
		var journal: Node = host.get_node("QuestMap")
		check(journal.open_map(), "正式地图可展开")
		journal.journal_button.pressed.emit()
		check(story.reader.is_open() and paused and not journal.root.visible,"从地图翻页并保留暂停")
		var note_button: Array = story.reader.find_children("*","Button",true,false).filter(func(b: Button): return b.text.contains(story.evidence[intro].title))
		check(note_button.size() == 1,"纸背有本章注记")
		if not note_button.is_empty(): note_button[0].pressed.emit()
		check(story.evidence[intro].read, "主动阅读与发现分开")
		story.reader.close()
		check(journal.root.visible and paused, "合上纸背回到地图")
		journal.close_map()
		check(not paused, "合上地图恢复行走")
		if host.level_id == 1:
			check("两盏灯都亮" in story.evidence.cave_sign.body and "我想去" not in story.evidence.cave_sign.body and story.evidence.cave_sign.read and story.evidence.cave_sign.kind == "metal", "旧铜牌换用已通电的新正文，保留已读")
			check("抄图人" in story.evidence.return_bay.body and "铁誓守卫" in story.evidence.return_bay.body and story.evidence.return_bay.links == ["AB"], "旧结局保留署名和实际路线")
			var site: Node3D = world.get_node("castle_board")
			host._player.global_position = site.global_position + Vector3(0,0.05,1.1)
			await frames(4)
			check(host._items._get_nearest_interaction_target() == site,"靠近冒险板时 E 对准实物")
			var press := InputEventAction.new()
			press.action = "interact"
			press.pressed = true
			root.push_input(press)
			await frames(2)
			check(story.reader.is_open() and paused and story.evidence.has("castle_board"),"通过正式 E 打开木牌")
			var speech: Label = story.speech
			var remark: String = story.COPY.AT_BOARD[host._player.character_id]
			check(remark not in story.records.castle_board.body and "回来再补上日期" in story.records.castle_board.body and not speech.visible, "木牌保留两种笔迹，阅读中没有角色独白")
			var close_event := InputEventKey.new()
			close_event.keycode = KEY_ESCAPE
			close_event.pressed = true
			root.push_input(close_event)
			await frames(2)
			check(not story.reader.is_open() and not paused, "Esc 只关闭阅读窗")
			await create_timer(0.55).timeout
			check(speech.visible and remark in speech.text and "自语" in speech.text and speech.mouse_filter == Control.MOUSE_FILTER_IGNORE and not paused, "合上读物后角色开口，仍可移动")
			check(speech.size.y < hud.size.y * 0.18 and hud.get_global_rect().encloses(speech.get_global_rect()), "两行字幕只占下半屏一小块")
			check(journal.open_map(), "说话时照常展开地图")
			story.open_journal("castle_board")
			check(not speech.visible, "手记遮罩接管时收起独白")
			story.reader.close()
			journal.close_map()
			check(story.inspect("castle_board"), "读过的木牌仍可查看")
			story.reader.close()
			await create_timer(1.6).timeout
			check(not speech.visible and speech.spoken.size() == 1, "在手记或现场重读都不会重复台词")
			check(not story.has_evidence("castle_cliff"),"未拓印的可选海崖留白")
			var saved := ConfigFile.new()
			check(saved.load(PROGRESS.override_path)==OK and not saved.get_value("expedition","pages",{}).has("castle_board"),"途中阅读不写永久地图")
		var count: int = story.evidence.size()
		story.begin()
		check(story.evidence.size() == count,"重复开始不生成记录")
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
