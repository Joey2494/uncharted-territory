extends SceneTree
## 默认在无窗口模式验证交互；带 -- --capture=绝对目录 可在正式关卡画面上留存材质对比。

const Reader := preload("res://scripts/integration/adventure_reader.gd")
const PAPER_FONT := preload("res://scenes/ui/hand_paper_font.tres")
const LEDGER_FONT := preload("res://scenes/ui/hand_ledger_font.tres")
const STONE_FONT := preload("res://scenes/ui/hand_stone_font.tres")
const METAL_FONT := preload("res://scenes/ui/hand_metal_font.tres")
const SAMPLE_TITLE := "城门下的贝壳"
const SAMPLE_TEXT := "离海还有六个月的路。这枚贝壳却一直是湿的。\n\n把它翻过来，内壁贴着一点青苔。水顺着掌纹流到旧地图上，慢慢洇出一条从来没人画过的岸线。"
var failures := 0
var read_ids: Array[String] = []
var shots := ""


func _initialize() -> void:
	run.call_deferred()


func check(ok: bool, description: String) -> void:
	if not ok:
		failures += 1
		push_error(description)


func wait_frames(count: int) -> void:
	for index in count:
		await process_frame


func capture(label: String) -> void:
	if shots.is_empty():
		return
	await wait_frames(3)
	await RenderingServer.frame_post_draw
	var path := shots.path_join(label + ".png")
	check(root.get_texture().get_image().save_png(path) == OK, "写入截图 " + path)


func send_key(keycode: Key, echo := false) -> void:
	var event := InputEventKey.new()
	event.keycode = keycode
	event.pressed = true
	event.echo = echo
	root.push_input(event)


func run() -> void:
	for arg in OS.get_cmdline_user_args():
		if arg.begins_with("--capture="):
			shots = arg.trim_prefix("--capture=")
			DirAccess.make_dir_recursive_absolute(shots)
	if not shots.is_empty():
		preload("res://scripts/integration/player_profile.gd").override_path = "res://.godot/reader_capture_profile.cfg"
		load("res://scripts/integration/campaign_progress.gd").override_path = "res://.godot/reader_capture_progress.cfg"
		change_scene_to_file("res://Main.tscn")
		await wait_frames(10)
		current_scene._on_run_started()
		var tutorial := current_scene.get_node_or_null("RunBindings/TutorialController")
		if tutorial:
			tutorial.skip()
		await wait_frames(8)
		var first_board: Node3D = current_scene._dungeon.get_node("castle_board")
		var adventurer: CharacterBody3D = current_scene._player
		adventurer.global_position = first_board.global_position + Vector3(0, 0.1, 1.1)
		await physics_frame
		check(first_board.try_interact(adventurer), "正式地图的冒险板能交互")
		await capture("castle_board")
		current_scene._story.reader.close()

	var reader := Reader.new()
	root.add_child(reader)
	reader.record_read.connect(func(id: String) -> void: read_ids.append(id))
	var long_text := SAMPLE_TEXT.repeat(16)
	paused = true
	for kind in ["wood", "stone", "metal", "glass", "paper"]:
		reader.open_record(kind, SAMPLE_TITLE, SAMPLE_TEXT)
		await wait_frames(3)
		check(reader.is_open() and reader._heading.text == SAMPLE_TITLE, "打开物证 " + kind)
		check(reader._column.get_child(0).text == SAMPLE_TEXT, "阅读正文")
		var expected: Font = {"wood":LEDGER_FONT,"stone":STONE_FONT,"metal":METAL_FONT,"glass":LEDGER_FONT,"paper":PAPER_FONT}[String(kind)]
		check(reader._column.get_child(0).get_theme_font("font") == expected, "载体手写字体 " + String(kind))
		check(reader._column.get_child(0).get_theme_constant("line_spacing") == 7, "载体行距保持清晰 " + String(kind))
		await capture("reader_" + kind)
	reader.open_record("stone", "石刻残卷", long_text)
	await wait_frames(4)
	send_key(KEY_PAGEDOWN)
	await wait_frames(2)
	check(reader._scroll.scroll_vertical > 0, "长文可以键盘翻页")
	send_key(KEY_ESCAPE, true)
	check(reader.is_open(), "长按不重复触发关闭")
	send_key(KEY_ESCAPE)
	check(not reader.is_open() and paused, "关闭时由宿主接管暂停")
	var entries: Array = []
	for level in range(1, 5):
		for index in range(6):
			entries.append({"id": "%d-%d" % [level, index], "kind": "paper", "read": index == 0, "mark": ["传闻", "实测", "拓印"][index % 3],
				"level": level, "title": ["贝壳拓片", "旧路标的背面", "试水刻度", "逆着潮声的箭头", "岸线手稿", "封存的返程单"][index],
				"body": SAMPLE_TEXT})
	reader.open_journal(entries)
	await wait_frames(4)
	check(reader._column.get_child_count() == 28, "纸背按四关分组")
	await capture("journal")
	var selected := reader._column.get_child(25) as Button
	selected.grab_focus()
	selected.pressed.emit()
	check(read_ids == ["4-3"] and reader._heading.text == entries[21]["title"], "回看对应物证")
	send_key(KEY_ESCAPE)
	await wait_frames(3)
	check(reader.is_open() and reader._on_index and root.gui_get_focus_owner().text.contains("传闻   已读"), "从正文回到原条目并标记已读")
	var original_scale := root.content_scale_mode
	var original_size := root.size
	root.content_scale_mode = Window.CONTENT_SCALE_MODE_DISABLED
	root.size = Vector2i(380, 420)
	await wait_frames(5)
	check(root.get_visible_rect().encloses(reader._sheet.get_global_rect()), "窄屏纸背位于视口内")
	root.gui_get_focus_owner().pressed.emit()
	reader._display("stone", "黑石上的潮位刻度", long_text)
	await wait_frames(4)
	for index in 24:
		send_key(KEY_PAGEDOWN)
	await wait_frames(3)
	var bar := reader._scroll.get_v_scroll_bar()
	check(bar.value >= bar.max_value - bar.page - 1, "窄屏可滚动到全文末尾")
	check(reader._sheet.get_global_rect().encloses(reader._footer.get_global_rect()), "窄屏保留关闭按钮")
	await capture("narrow")
	for down in [true, false]:
		var mouse := InputEventMouseButton.new()
		mouse.button_index = MOUSE_BUTTON_LEFT
		mouse.position = reader._footer.get_global_rect().get_center()
		mouse.pressed = down
		root.push_input(mouse, true)
	await wait_frames(2)
	check(reader.is_open() and reader._on_index, "窄屏可点击正文返回按钮")
	root.content_scale_mode = original_scale
	root.size = original_size
	send_key(KEY_E)
	check(not reader.is_open(), "从纸背返回游戏")
	reader.open_journal([])
	check(reader._column.get_child_count() == 1, "空档案有可读提示")
	reader.close()
	var page := {"id":"return_bay", "kind":"paper", "title":"还岸湾", "body":"把实际走过的路留给后来的人。", "read":false, "level":4,
		"rooms":["A","B","C","E","F","H","I","J"], "links":["BA","BC","CE","EF","FH","HI","IJ","CD"]}
	reader.open_journal([page], "return_bay")
	var sketch := reader._column.get_child(1)
	check(sketch.rooms.size() == 8 and sketch.links.size() == 7 and "CD" not in sketch.links, "归途图按走过的通道落墨，不补相邻支路")
	check("AB" in sketch.links and reader._footer.text.contains("结算"), "返向经过的通道和结算返回键")
	await capture("return_bay")
	send_key(KEY_ESCAPE)
	check(not reader.is_open(), "从结算打开归途后可直接返回")
	reader.queue_free()
	paused = false
	await wait_frames(2)
	if failures == 0:
		print("ADVENTURE_READER_TESTS_PASS")
	quit(1 if failures else 0)
