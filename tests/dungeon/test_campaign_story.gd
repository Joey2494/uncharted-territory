extends "res://tests/dungeon/test_level04_routes.gd"
## 正式入口的记录、按钮和相机；用事件重放检查重复通知，不替代关卡实走测试。
const PROFILE := preload("res://scripts/integration/player_profile.gd")
const PROGRESS := preload("res://scripts/integration/campaign_progress.gd")
const STORY_TEXT := preload("res://scripts/integration/expedition_text.gd")
const PATHS := ["res://Main.tscn", "res://scenes/dungeon/Level02Run.tscn", "res://scenes/dungeon/Level03Run.tscn", "res://scenes/dungeon/Level04Run.tscn"]

func run() -> void:
	check(not bool(ProjectSettings.get_setting("audio/general/text_to_speech", false)), "游玩配置关闭系统语音合成")
	var token := str(OS.get_process_id())
	verify_saved_journal(token)
	PROFILE.override_path = "user://story-profile-" + token + ".cfg"
	PROGRESS.override_path = "user://story-progress-" + token + ".cfg"
	var legacy := ConfigFile.new()
	legacy.set_value("expedition", "pages", {
		"cave_sign": {"id":"cave_sign","kind":"wood","level":2,"title":"旧牌","body":"两盏灯都亮。我想去西边。","read":true},
		"return_bay": {"id":"return_bay","kind":"paper","level":4,"title":"旧图","body":"绘图人：铁誓守卫。","read":true,"rooms":["A","B"],"links":["AB"]}
	})
	legacy.set_value("campaign", "completed", ["level2"])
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
			check(not story.evidence.has("cave_sign") and not story.evidence.has("return_bay"), "旧手记和结局都不载入")
			check(host.get_node("MenuNavigation").progress.is_completed(&"level2"), "清理手记仍保留章节进度")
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
			check(remark not in story.records.castle_board.body and "日蚀" in story.records.castle_board.body and not speech.visible, "木牌记载王室动员令，阅读中没有角色独白")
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
			check(not speech.visible and speech.spoken.has("castle_board"), "在手记或现场重读都不会重复台词")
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
	await preload("res://tests/dungeon/battle_reader_check.gd").close_run(self)
	print("战役剧情与取景：%d 项，%d 失败" % [checks, failures])
	quit(1 if failures else 0)

func verify_saved_journal(token: String) -> void:
	PROGRESS.override_path = "user://story-map-migration-" + token + ".cfg"
	var save := ConfigFile.new()
	save.set_value("campaign", "completed", ["level3"])
	save.set_value("campaign", "played", ["level3", "level4"])
	save.set_value("campaign", "last_played", "level4")
	save.set_value("campaign", "acquired_items", ["lamp_machine"])
	save.set_value("other", "marker", 73)
	save.set_value("expedition", "pages", {
		"return_bay": {"id": "return_bay", "kind": "paper", "level": 4, "title": "旧图",
			"body": "旧正文。\n\n绘图人：铁誓守卫。", "read": true, "rooms": ["A", "B"], "links": ["AB"]},
		"half_list": {"id": "half_list", "level": 3, "kind": "paper", "body": "旧正文。"},
		"cave_sign": {"id": "cave_sign", "level": 2, "kind": "wood", "body": "两盏灯都亮。"},
		"obsolete": {"id": "obsolete", "level": 1, "body": "应清除的旧设定。"},
	})
	check(save.save(PROGRESS.override_path) == OK, "准备主线藏宝图版的旧存档")
	var migrated := PROGRESS.new()
	var pages := migrated.story_pages
	var route: Dictionary = pages.get("return_bay", {})
	check(migrated.has_acquired("lamp_machine") and migrated.is_completed(&"level3")
		and migrated.get_last_played_level() == &"level4", "迁移保留灯机、正式通关和继续游戏")
	check(route.get("body", "").contains("绘图人：铁誓守卫") and not route.body.contains("旧正文")
		and route.read and route.rooms == ["A", "B"] and route.links == ["AB"], "按新正文恢复已读状态、绘图人及归路")
	check(pages.get("half_list", {}).get("body","").contains("1 至 6") and not pages.half_list.visual.get("erased_first_line",false),
		"搜查清单迁移后可读到已经撬开的六层，旧刮痕不再遮住数字")
	check(pages.get("cave_sign", {}).get("variant") == "powered" and not pages.has("obsolete"),
		"保留导能变体并清退过期读物")
	migrated.mark_played(4)
	check(save.load(PROGRESS.override_path) == OK and save.get_value("other", "marker", 0) == 73
		and save.get_value("expedition", "revision", "") == STORY_TEXT.REVISION, "保存新版本手记时保留无关字段")
	DirAccess.remove_absolute(ProjectSettings.globalize_path(PROGRESS.override_path))

	PROGRESS.override_path = "user://story-preview-migration-" + token + ".cfg"
	save.clear()
	save.set_value("expedition", "revision", STORY_TEXT.PREVIEW_REVISION)
	save.set_value("expedition", "pages", {
		"lamp_lit": {"id": "lamp_lit", "level": 4, "kind": "metal", "body": "此前的重燃正文。", "read": true},
	})
	check(save.save(PROGRESS.override_path) == OK, "准备原功能分支的重燃手记")
	var light: Dictionary = PROGRESS.new().story_pages.get("lamp_lit", {})
	check(light.get("read", false) and light.get("body", "").contains("七天"), "重燃手记保留阅读状态并刷新正文")
	DirAccess.remove_absolute(ProjectSettings.globalize_path(PROGRESS.override_path))
