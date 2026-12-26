extends "res://tests/dungeon/test_campaign_flow.gd"
## Real map progression drives the compact tracker.
const OUT := "user://objective-captures"
var host: Node
var panel: Control

func _initialize() -> void: run.call_deferred()
func run() -> void:
	PROFILE.override_path = "user://objective-profile-%d.cfg" % Time.get_ticks_usec()
	PROGRESS.override_path = "user://objective-campaign-%d.cfg" % Time.get_ticks_usec()
	PROFILE.set_coins(300)
	PROFILE.unlock_character("lan")
	PROFILE.set_selected_character("lan")
	if "--capture" in OS.get_cmdline_user_args(): await shop_captures()
	await boot()
	verify("清理分流中庭","0/2")
	check(panel.get_node("%ObjectiveDetail").text == "探索 1/8","entry records one visited room")
	check(panel.get_node("%ObjectiveCategory").text == "当前任务", "fresh scene does not celebrate historical or automatic arrival completion")
	if "--capture" in OS.get_cmdline_user_args(): await capture("objective-arrival")
	var map: Node3D = host._dungeon
	await visit(Vector3(0,0.05,-26))
	verify("清理分流中庭","0/2")
	check(map.get_node("Enemies/Hub1").take_damage(999), "first actual guard accepts fatal damage")
	await frames(2)
	verify("清理分流中庭","1/2")
	check(panel.get_node("%ObjectiveCategory").text != "目标完成", "one defeated guard does not falsely complete the encounter")
	if "--capture" in OS.get_cmdline_user_args(): await capture("objective-combat")
	check(map.get_node("Enemies/Hub2").take_damage(999), "last actual guard accepts fatal damage")
	await preload("res://tests/dungeon/battle_reader_check.gd").confirm(self,host)
	await frames(2)
	verify("击退回廊母蛛","0/2")
	check(panel.get_node("%ObjectiveCategory").text == "目标完成", "encounter completion shows an inline acknowledgement while advancing to the next task")
	var remaining: float = panel._feedback_remaining
	await frames(3)
	check(panel._feedback_remaining < remaining, "unchanged completed state does not restart the feedback every frame")
	host.set_paused(true)
	remaining = panel._feedback_remaining
	await create_timer(0.18).timeout
	check(is_equal_approx(panel._feedback_remaining,remaining), "pause freezes lightweight feedback along with gameplay")
	host.set_paused(false)
	await create_timer(1.7).timeout
	check(panel.get_node("%ObjectiveCategory").text == "当前任务", "completion acknowledgement expires without adding a persistent text row")
	await visit(Vector3(0,0.05,2))
	await visit(Vector3(0,0.05,-26))
	check(panel.get_node("%ObjectiveCategory").text != "目标完成", "revisiting a cleared room does not celebrate it twice")
	await visit(map.get_node("Regions/Relay").global_position + Vector3.UP * 0.05)
	verify("击退回廊母蛛","0/2")
	await defeat(map,["Enemies/Relay1","Enemies/Relay2"])
	verify("取回三块线路残片","2/3")
	await reconnect(host)
	await frames(3)
	verify("去 G 勘验岩芯","0/1")
	await visit(map.get_node("Regions/Antechamber").global_position + Vector3.UP * 0.05)
	verify("清理共鸣前厅","0/3")
	await defeat(map,["Enemies/Antechamber1","Enemies/Antechamber2","Enemies/Antechamber3"])
	await assay(host)
	verify("在 H 核准末班出库量","0/1")
	await ticket_and_switch(host)
	await visit(map.get_node("Regions/Boss").global_position + Vector3(0,0.05,4))
	verify("击败灾厄巨蝎","0/1")
	root.size = Vector2i(720,720)
	await frames(5)
	check(panel.visible and panel._compact and host._boss_bar.visible, "compact combat retains both the current quest and Boss health bar")
	check(map.get_node("Boss").take_damage(999), "actual Boss defeat advances the real room state")
	check(not host._boss_bar.visible and host._boss_bar.is_defeated(), "Boss death immediately hides the defeated health bar")
	await preload("res://tests/dungeon/battle_reader_check.gd").confirm(self,host)
	await frames(2)
	check(panel.visible and panel.get_node("%ObjectiveCategory").text == "目标完成", "tracker returns with completion acknowledgement immediately after Boss death")
	verify("通过北侧出口","0/1")
	remaining = panel._feedback_remaining
	await create_timer(0.25).timeout
	check(panel.visible and panel._feedback_remaining > 0 and panel._feedback_remaining < remaining, "visible post-Boss tracker advances its completion acknowledgement normally")
	await create_timer(1.9).timeout
	check(panel.visible and not host._boss_bar.visible and panel.get_node("%ObjectiveCategory").text == "当前任务", "completion acknowledgement expires while the exit task stays visible and the Boss bar stays hidden")
	verify("通过北侧出口","0/1")
	check(map.get_node("Gates/BossNorth").is_open(),"exit opens after the final page")
	root.size = Vector2i(1280,720)
	await frames(4)
	if "--capture" in OS.get_cmdline_user_args(): await capture("objective-complete")
	await visit(map.get_node("ExitArea").global_position * Vector3(1,0,1) + Vector3.UP * 0.05)
	await frames(10)
	check(host.get_run_state() == host.RunState.VICTORY, "tracking objectives preserves the physical-exit victory flow")
	await boot()
	check(panel.get_node("%ObjectiveCategory").text == "当前任务" and panel._feedback_remaining == 0, "new run clears the tracker completion history")
	await puzzle_checks()
	paused = false
	root.get_node("MusicManager").stop_music()
	current_scene.queue_free()
	await frames(3)
	print("OBJECTIVE_HUD_RESULT %d checks, %d failures" % [checks,failures])
	quit(1 if failures else 0)

func puzzle_checks() -> void:
	await visit(Vector3(-34,0.05,-26))
	verify("清理分流中庭","0/2")
	check(panel.get_node("%ObjectiveTask").text.contains("接通主电"), "unpowered bench points to the relay without replacing the main objective")
	check(await interact("SurveyBench") and not host._dungeon.is_modal_open(), "断电时可检查台灯")
	var map: Node3D = host._dungeon
	for room in ["Hub","Relay"]:
		await visit(map.get_node("Regions/"+room).global_position + Vector3.UP*0.05)
		var id: StringName = map.HUB if room == "Hub" else map.RELAY
		await defeat_again(host,["Enemies/"+room+"1","Enemies/"+room+"2"],id,"battle_2_"+String(id))
		await create_timer(1.1).timeout
	await reconnect(host)
	await visit(Vector3(-34,0.05,-26))
	verify("去 G 勘验岩芯","0/1")
	check(panel.get_node("%ObjectiveTask").text.contains("矿脉与渗水沟"), "display both paths to reconnect")
	check(await interact("SurveyBench") and map.is_modal_open(), "正式 E 交互打开取样台")
	var puzzle: Node = map.puzzle
	var board: Node = puzzle.get_node("SurveyBoard")
	check(not puzzle.test_fit(), "初始岩芯接缝未贯通")
	board.close_board()
	await frames(3)
	check(puzzle.get_survey_status().tested and not puzzle.get_survey_status().aligned, "断口反馈不会完成当前任务")
	verify("去 G 勘验岩芯","0/1")
	check(not map.get_node("Gates/Vault").is_open(), "试接失败时保留关闭的库门")
	check(await interact("SurveyBench"), "返回勘验保留断口状态")
	check(preload("res://tests/dungeon/archive_survey_steps.gd").align(puzzle), "接回两条踪迹")
	board.close_board()
	await frames(3)
	check(panel.get_node("%ObjectiveTask").text.contains("骨纹所在的孔深"),"试接完成，提示比对孔深")
	verify("去 G 勘验岩芯","0/1")
	if "--capture" in OS.get_cmdline_user_args(): await capture("objective-survey-drawer")
	check(await interact("SurveyBench"), "从取样台继续核对留样")
	check(not puzzle.choose_drawer(0) and map.is_modal_open(), "选错孔深可以重试")
	check(puzzle.choose_drawer(1) and not map.is_modal_open(), "实物匹配后开启样本库")
	await frames(2)
	check(panel.get_node("%ObjectiveTask").text.contains("闸门正在升起"),"opening precedes dispatch")
	await create_timer(1.05).timeout
	verify("在 H 核准末班出库量","0/1")
	var guards: int = host._items.guard_count
	check(await interact("Reward"), "actual inventory accepts the unique reward")
	verify("在 H 核准末班出库量","0/1")
	check(host._items.guard_count == guards+1 and puzzle.get_state() == puzzle.State.CLAIMED,"unique reward is separate from the dispatch order")
	await create_timer(1.65).timeout
	await visit(Vector3(0,0.05,2))
	await visit(Vector3(-34,0.05,-52))
	check(panel.get_node("%ObjectiveCategory").text != "目标完成" and host._items.guard_count == guards+1, "returning to the completed side room neither repeats completion nor grants another reward")
	for dimensions in [Vector2i(1280,720),Vector2i(720,720),Vector2i(480,800),Vector2i(640,360)]:
		root.size = dimensions
		await frames(5)
		verify("在 H 核准末班出库量","0/1")
		if "--capture" in OS.get_cmdline_user_args(): await capture("objective-compact")

func verify(title: String, progress: String) -> void:
	check(panel.get_node("%QuestTask").text == title and panel.get_node("%QuestQuantity").text == progress, "actual objective and relevant progress: "+title+" / "+progress)
	check(root.get_visible_rect().grow(1).encloses(panel.get_global_rect()), "unified quest, optional context and resource rows remain inside the viewport")
	var label: Label = panel.get_node("%QuestTask")
	if label.is_visible_in_tree():
		check(label.get_visible_line_count() == label.get_line_count() and label.size.y >= label.get_minimum_size().y, "optional task title wraps fully without truncation")

func boot(level: int = 2) -> void:
	paused = false
	change_scene_to_file("res://Main.tscn" if level == 1 else "res://scenes/dungeon/Level02Run.tscn")
	await frames(8)
	host = current_scene
	root.mode = Window.MODE_WINDOWED
	root.size = Vector2i(1280,720)
	host._on_run_started()
	host._player._invulnerability_remaining = 100000.0
	panel = host._hud.get_node_or_null("LevelObjective")
	if level == 1: host.get_node("RunBindings").tutorial.skip()
	await frames(5)

func interact(name: String, offset := Vector3(0,0.05,1.35)) -> bool:
	var control: Node3D = host._dungeon.get_node("EnergyRelayPuzzle/"+name)
	await visit(control.global_position+offset)
	var accepted: bool = host._items.try_interact_nearest()
	await frames(2)
	return accepted
func visit(position: Vector3) -> void:
	await go(host._player,position)
	await frames(6)
func frames(count: int) -> void:
	for i in count:
		await physics_frame
		await process_frame
func check(ok: bool, message: String) -> void:
	checks += 1
	print(("PASS " if ok else "FAIL ")+message)
	if not ok: failures += 1
func capture(label: String) -> void:
	await RenderingServer.frame_post_draw
	root.get_texture().get_image().save_png(OUT.path_join("%s-%dx%d.png" % [label,root.size.x,root.size.y]))

func shop_captures() -> void:
	await boot(1)
	var button: Button = host._commerce.shop_button
	for dimensions in [Vector2i(1280,720),Vector2i(720,720),Vector2i(480,800)]:
		root.size = dimensions
		await frames(5)
		await capture("shop-normal")
	root.size = Vector2i(1280,720)
	await frames(5)
	var motion := InputEventMouseMotion.new()
	motion.position = button.get_global_rect().get_center()
	root.push_input(motion,true)
	await frames(3)
	await capture("shop-hover")
	for pressed in [true,false]:
		var event := InputEventMouseButton.new()
		event.button_index = MOUSE_BUTTON_LEFT
		event.position = motion.position
		event.pressed = pressed
		root.push_input(event,true)
		await frames(2)
		await capture("shop-pressed" if pressed else "shop-open")
	host._commerce.shop.back_requested.emit()
	await frames(3)
	button.disabled = true
	await capture("shop-disabled")
	button.disabled = false
