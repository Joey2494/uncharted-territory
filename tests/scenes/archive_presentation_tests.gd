extends SceneTree
## 正式宿主、取样台实物交互与岩芯勘验面板的联合验证。
const PROFILE = preload("res://scripts/integration/player_profile.gd")
const PROGRESS = preload("res://scripts/integration/campaign_progress.gd")
var host: Node
var puzzle: Node3D
var panel: Control
var checks := 0
var failures := 0

func _initialize() -> void:
	run.call_deferred()

func run() -> void:
	PROFILE.override_path = "user://archive-ui-profile-%d.cfg" % Time.get_ticks_usec()
	PROGRESS.override_path = "user://archive-ui-campaign-%d.cfg" % Time.get_ticks_usec()
	change_scene_to_file("res://scenes/dungeon/Level02Run.tscn")
	await frames(8)
	host = current_scene
	host._on_run_started()
	host._player._invulnerability_remaining = 100000.0
	puzzle = host._dungeon.puzzle
	panel = host._hud.get_node("LevelObjective")
	await approach("SurveyBench", Vector3(0, 0.05, 1.6))
	check(host._items._get_nearest_interaction_target() == puzzle.get_node("SurveyBench"), "走到台前时选中取样台")
	check(host._items.try_interact_nearest() and not host._dungeon.is_modal_open(), "断电台灯可检查，无法试接")
	verify_resources("取样台与前厅共用东侧电源")
	# 真实通电和通关物证另由 test_adventure_early 验证，这里观察宿主的交互与排版。
	puzzle.enable_supply()
	await frames(3)
	for dimensions in [Vector2i(1280,720),Vector2i(720,720),Vector2i(480,800),Vector2i(640,360)]:
		root.size = dimensions
		host._hud.show_item_message("")
		await frames(8)
		var bubble: PanelContainer = host._hud.hint_dock.bubbles.interaction
		var prompt: Label = bubble.get_child(0).get_child(-1)
		check(bubble.is_visible_in_tree() and root.get_visible_rect().encloses(bubble.get_global_rect())
			and prompt.text.contains("勘验岩芯") and prompt.get_visible_line_count() == prompt.get_line_count(), "取样台交互气泡位于屏内 %s" % dimensions)
		await use_control("SurveyBench", Vector3(0, 0.05, 1.6))
		var board: Node = puzzle.get_node("SurveyBoard")
		check(host._is_dungeon_modal_open() and board.is_open(), "试接面板占用宿主交互 %s" % dimensions)
		for button: Button in board.button_nodes.values():
			if button.is_visible_in_tree():
				check(root.get_visible_rect().grow(1).encloses(button.get_global_rect()), "操作按钮位于屏内 %s %s" % [button.text, dimensions])
		if "--capture" in OS.get_cmdline_user_args():
			var out := OS.get_environment("GODOT_TEST_OUTPUT_DIR")
			DirAccess.make_dir_recursive_absolute(out)
			await process_frame
			RenderingServer.force_draw()
			check(root.get_texture().get_image().save_png(out.path_join("survey-board-%dx%d.png" % [dimensions.x,dimensions.y])) == OK, "实际取样台截图")
		for down in [true, false]:
			var esc := InputEventKey.new()
			esc.keycode = KEY_ESCAPE
			esc.physical_keycode = KEY_ESCAPE
			esc.pressed = down
			root.push_input(esc,true)
			await frames(2)
		check(not host._is_dungeon_modal_open() and not paused and not host._commerce.pause_menu.visible, "Esc 关闭取样台返回探索")
	root.size = Vector2i(1280,720)
	await use_control("SurveyBench", Vector3(0, 0.05, 1.6))
	var board: Node = puzzle.get_node("SurveyBoard")
	var buttons: Dictionary = board.button_nodes
	buttons[&"TestFit"].pressed.emit()
	check(puzzle.get_survey_status().tested and not puzzle.get_survey_status().aligned, "真实试接按钮反馈断口")
	for action in [&"Slot1",&"SwapRight",&"Slot0",&"SwapRight",&"Slot0",&"Flip",&"Slot1",&"Flip",&"TestFit"]:
		buttons[action].pressed.emit()
	check(puzzle.get_survey_status().aligned, "使用换位、翻转按钮使矿脉与沟痕贯通")
	buttons[&"Drawer0"].pressed.emit()
	check(board.is_open() and not puzzle.is_solved(), "错误的留样可重新核对")
	buttons[&"Drawer1"].pressed.emit()
	check(not board.is_open(), "取出对应留样后离开操作台")
	await create_timer(1.1).timeout
	check(host._dungeon.get_node("Gates/Vault").is_open(), "实体库门完全打开")
	await go(host._dungeon.get_node("Regions/Vault").global_position + Vector3(0,0.05,1.0))
	verify_resources("用骨纹切片比对三只档案匣的刻痕")
	await go(Vector3(0, 0.05, 2))
	check(not panel.get_node("%ObjectiveResources").visible, "离开解谜房后收起支线说明")
	await use_control("SurveyBench", Vector3(0, 0.05, 1.6))
	check(board.is_open() and paused, "查看已归档岩芯时仍暂停探索")
	var old_board: WeakRef = weakref(board)
	host.queue_free()
	await frames(3)
	check(old_board.get_ref() == null and not paused, "直接卸载关卡会归还勘验台持有的暂停")

	change_scene_to_file("res://scenes/dungeon/Level02Run.tscn")
	await frames(8)
	host = current_scene
	host._on_run_started()
	paused = true
	board = host._dungeon.puzzle.get_node("SurveyBoard")
	board.open_board()
	check(board.is_open(), "已暂停的场景可以展示勘验面板")
	root.get_node("MusicManager").stop_music()
	host.queue_free()
	await frames(3)
	check(paused, "卸载勘验台不会解除外部暂停")
	paused = false
	await frames(3)
	finish.call_deferred()

func finish() -> void:
	print("ARCHIVE_PRESENTATION_RESULT %d checks, %d failures" % [checks, failures])
	quit(1 if failures else 0)

func verify_resources(expected: String) -> void:
	var label := panel.get_node_or_null("%ObjectiveResources")
	check(label != null and label.visible and label.text == expected, "任务记录中的勘验信息：" + expected)

func approach(name: String, offset := Vector3(0, 0.05, 1.35)) -> void:
	await go(puzzle.get_node(name).global_position + offset)

func use_control(name: String, offset := Vector3(0, 0.05, 1.35)) -> void:
	await approach(name, offset)
	check(host._items.try_interact_nearest(), "实际交互：" + name)
	await frames(2)

func go(point: Vector3) -> void:
	host._player.global_position = point
	await frames(6)

func frames(count: int) -> void:
	for i in count:
		await physics_frame
		await process_frame

func check(ok: bool, message: String) -> void:
	checks += 1
	if not ok:
		failures += 1
		print("FAIL " + message)
