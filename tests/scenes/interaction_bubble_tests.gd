extends SceneTree
const PROFILE = preload("res://scripts/integration/player_profile.gd")
const PROGRESS = preload("res://scripts/integration/campaign_progress.gd")
var host: Node
var bubbles: Node
var checks := 0
var failures := 0
var capture_enabled := false
func _initialize() -> void: run.call_deferred()
func run() -> void:
	PROFILE.override_path = "user://bubble-profile.cfg"
	PROGRESS.override_path = "user://bubble-progress.cfg"
	capture_enabled = "--capture" in OS.get_cmdline_user_args()
	for level in [1,2,3]:
		change_scene_to_file("res://Main.tscn" if level == 1 else "res://scenes/dungeon/Level%02dRun.tscn" % level)
		await frames(12)
		host = current_scene
		root.mode = Window.MODE_WINDOWED
		root.size = Vector2i(1280,720)
		host._on_run_started()
		host._player._invulnerability_remaining = 10000
		if level == 1: host.get_node("RunBindings").tutorial.skip()
		bubbles = host._hud.hint_dock.bubbles
		await frames(85)
		await sizing_checks(level)
		if level == 2: await archive_copy_checks()
		if level == 3: await reset_copy_checks()
		var object: Node3D = host._dungeon.get_node("EntrancePotion" if level == 1 else ("Devices/Relay" if level == 2 else "Stations/model"))
		if level == 2: object = host._dungeon.get_node("EnergyRelayPuzzle/SurveyPlate")
		await go(object.global_position+Vector3(0,0.05,1.1))
		host._hud.show_item_message("")
		await frames(6)
		check(bubbles.target == host._items._get_nearest_interaction_target() and bubbles.target != null,"Bubble uses the same nearest target as actual E interaction")
		for size in [Vector2i(1280,720),Vector2i(720,720),Vector2i(480,800),Vector2i(640,360)]:
			root.size = size
			await frames(10)
			check(bubbles.interaction.visible,"Nearby object bubble is visible: level%d %s" % [level,size])
			check(not host._hud.pickup_prompt.is_visible_in_tree() ,"Key instructions are absent from the fixed left panel; ordinary state feedback remains separate")
			if bubbles.interaction.visible:
				var rect: Rect2 = bubbles.interaction.get_global_rect()
				check(root.get_visible_rect().encloses(rect),"Bubble remains inside viewport")
				check(bubbles.interaction.mouse_filter == Control.MOUSE_FILTER_IGNORE,"Bubble preserves combat input")
				var camera: Camera3D = host._dungeon.get_node("Camera3D")
				var point := camera.unproject_position(bubbles.target.global_position+Vector3.UP*1.5)
				check(rect.get_center().distance_to(point) < maxf(400,rect.size.x),"Bubble stays adjacent to actual projected object")
			await capture("level%d-object-%dx%d" % [level,size.x,size.y])
		await go(Vector3(1,0.05,-2.8) if level == 1 else (host._dungeon.get_node("Regions/Arrival").global_position+Vector3.UP*0.05 if level == 2 else host._dungeon.get_node("Rooms/B").global_position+Vector3(0,0.05,2)))
		await frames(6)
		check(not bubbles.interaction.visible,"Leaving the actual reach hides the bubble: level %d" % level)
		root.size = Vector2i(1280,720)
		var button: Button = host._hud.get_node("LevelObjective/%MapButton")
		var motion := InputEventMouseMotion.new()
		motion.position = button.get_global_rect().get_center()
		root.push_input(motion,true)
		await frames(8)
		check(bubbles.map_tip.visible,"M bubble appears beside hovered map button")
		await capture("level%d-map-button" % level)
		motion.position = Vector2(5,5)
		root.push_input(motion,true)
		await frames(3)
		check(not bubbles.map_tip.visible,"M bubble disappears after leaving the map operation position")
		check(host._hud.get_node("LevelObjective").quest_map.open_map(),"Existing map still opens")
		await frames(3)
		check(not bubbles.interaction.visible and not bubbles.map_tip.visible,"Opening map/pause hides bubbles")
		host._hud.get_node("LevelObjective").quest_map.close_map()
		await go(object.global_position+Vector3(0,0.05,1.1))
		host._hud.show_item_message("环境提示稍后继续",35)
		check(bubbles.interaction.visible,"按键前实体显示交互气泡")
		if level == 1:
			var old_count: int = host._items.potion_count
			host._items.potion_count = host._items.Catalog.MAX_STACK
			await press_interact()
			check(object.is_inside_tree() and host._hud.feedback_panel.visible and host._hud.item_message.text.contains("背包空间不足"),"拾取失败当场提示，地上道具仍在")
			host._items.potion_count = old_count
		await press_interact()
		var expected: String = ["获得 生命药剂", "取样从井口到井底", "仅预览通路，不改变潮位"][level-1]
		check(feedback_includes(expected),"按实体 E 后立即看见实际结果：第 %d 关，当前文案 %s" % [level,host._hud.item_message.text])
		if level == 1:
			check(not host._dungeon.has_node("EntrancePotion"),"Actual pickup and inventory lifecycle are retained")
			await first_coin_capacity()
			await first_rune_cooldown()
		if level == 2:
			for dimensions in [Vector2i(1280,720),Vector2i(640,360),Vector2i(480,800)]:
				root.size = dimensions
				await press_interact()
				check(feedback_includes(expected),"取样说明在窗口变化后仍可见 %s" % dimensions)
				await capture("第二关-矿工铸牌回应-%dx%d" % [dimensions.x,dimensions.y])
	check(paused and host._dungeon.devices.sandbox.visible, "第三关沙盘确实打开")
	preload("res://tests/dungeon/battle_reader_check.gd").press(self, KEY_ESCAPE)
	await frames(5)
	check(not paused, "关闭沙盘恢复游戏")
	await fourth_feedback_checks()
	paused = false
	await root.get_node("MusicManager").stop_music_and_drain()
	current_scene.queue_free()
	await frames(3)
	print("INTERACTION_BUBBLE_RESULT %d checks, %d failures" % [checks,failures])
	quit(1 if failures else 0)
func feedback_includes(text: String) -> bool:
	var hud: Control = host._hud
	var aux: Label = host.get_node("QuestGuidance")._aux
	return (hud.feedback_panel.is_visible_in_tree() and hud.item_message.text.contains(text)) or (aux.is_visible_in_tree() and aux.text.contains(text))

func press_interact() -> void:
	for down in [true,false]:
		var event := InputEventKey.new()
		event.physical_keycode = KEY_E
		event.pressed = down
		root.push_input(event,true)
		await frames(2)

func first_coin_capacity() -> void:
	var coin := preload("res://scenes/items/coin_pickup.gd").spawn(
		host._dungeon, host._player.global_position + Vector3(0.6,0,0), 1, "test:coin-capacity")
	await frames(6)
	check(bubbles.target == coin and bubbles.interaction.visible,"金币提示对应地上的实体")
	var gold_before: int = host._items.gold
	host._items.gold = PROFILE.MAX_COINS if host._items.uses_shared_wallet else host._items.Catalog.MAX_GOLD
	await press_interact()
	check(is_instance_valid(coin) and host._hud.feedback_panel.visible and host._hud.item_message.text.contains("金币无法入账"),"金币上限立即显示原因，并保留拾取物")
	host._items.gold = gold_before
	await press_interact()
	check(not is_instance_valid(coin) and host._items.gold == gold_before + 1,"恢复容量后金币只入账一次")

func first_rune_cooldown() -> void:
	var puzzle: Node3D = host._dungeon.get_node("RunePuzzle")
	var moon: Node3D = puzzle.get_node("MoonRune")
	await go(moon.global_position+Vector3(0,0.05,1.2))
	check(bubbles.target == moon and bubbles.interaction.visible,"冷却前月纹可交互")
	await press_interact()
	check(puzzle.progress == 1 and not bubbles.interaction.visible,"符文输入冷却期间不再显示可执行的 E")
	await frames(20)
	check(bubbles.target == moon and bubbles.interaction.visible,"冷却结束后可继续操作符文")

func fourth_feedback_checks() -> void:
	change_scene_to_file("res://scenes/dungeon/Level04Run.tscn")
	await frames(12)
	host = current_scene
	host._on_run_started()
	host._player._invulnerability_remaining = 10000
	await frames(85)
	var hud: Control = host._hud
	bubbles = hud.hint_dock.bubbles
	var route_tip := "向北前往 B 装卸场。按 M 可查看观测站路线。"
	hud.show_item_message("")
	host._dungeon.note(route_tip)
	await frames(4)
	check(feedback_includes(route_tip),"观测站保留完整路线说明和 M 提示")
	# 只测试清场后的药箱；战斗中急救站不提供交互。
	host._dungeon.combat._cleared["H"] = true
	var aid: Node3D = host._dungeon.get_node("Stations/supply")
	await go(aid.global_position+Vector3(0,0.05,1.1))
	check(bubbles.target == aid and bubbles.interaction.visible,"试车场药箱显示真实交互")
	host._items.potion_count = host._items.Catalog.MAX_STACK
	hud.show_item_message("")
	hud.show_item_message("环境提示稍后继续",35)
	await press_interact()
	check(hud.feedback_panel.visible and hud.item_message.text.contains("背包已满"),"满包按 E 当场说明药箱为何没有入袋")
	check(not host._items.has_claimed("observatory_aid"),"满包没有消耗药箱")
	host._items.potion_count -= 1
	await press_interact()
	check(host._items.has_claimed("observatory_aid") and hud.feedback_panel.visible and hud.item_message.text.contains("已收起生命药剂"),"腾出格子后同一实体当场领取且覆盖上次反馈")

func frames(n: int) -> void:
	for i in n:
		await physics_frame
		await process_frame

# Read the actual visible bubble, never the hidden legacy pickup label.
func visible_copy(expected: String, context: String) -> void:
	var panel: PanelContainer = bubbles.interaction
	var label: Label = panel.get_child(0).get_child(1)
	check(panel.is_visible_in_tree() and label.is_visible_in_tree(),context+": bubble is visible")
	check(label.text == expected,context+": complete name, action and restrictions: "+label.text)
	check(label.get_visible_line_count() == label.get_line_count() and label.size.y >= label.get_minimum_size().y,context+": all wrapped lines are visible")
	check(root.get_visible_rect().encloses(panel.get_global_rect()),context+": complete bubble fits viewport")
	for obstacle in host._hud.hint_dock.obstacles():
		check(not panel.get_global_rect().intersects(obstacle),context+": bubble avoids HUD and actors")

func archive_copy_checks() -> void:
	var puzzle: Node = host._dungeon.puzzle
	await go(puzzle.get_node("SurveyBench").global_position + Vector3(0, 0.05, 1.6))
	await frames(60)
	visible_copy("断层取样台 · 等待供电\n检查台灯","断电时显示可执行的检查动作")
	puzzle.enable_supply()
	await frames(4)
	visible_copy("断层取样台\n勘验岩芯","供电后显示勘验操作")
	await go(puzzle.get_node("SurveyPlate").global_position + Vector3(0, 0.05, 1.25))
	for dimensions in [Vector2i(1280,720),Vector2i(720,720),Vector2i(480,800),Vector2i(640,360)]:
		root.size = dimensions
		await frames(8)
		visible_copy("矿工铸牌\n辨认取样方向","矿工铸牌 %s" % dimensions)
		await capture("archive-full-action-%dx%d" % [dimensions.x,dimensions.y])
	root.size = Vector2i(1280,720)

func station_use(id: String) -> void:
	await go(host._dungeon.get_node("Stations/"+id).global_position+Vector3(0,0.05,1.1))
	check(host._items.try_interact_nearest(),"Tide actual interaction: "+id)
	await frames(3)

func reset_copy_checks() -> void:
	var map: Node = host._dungeon
	await station_use("tide")
	# Register real encounter deaths and collect the actual optional reward.
	for id in ["E","F"]:
		await go(map.get_node("Rooms/"+id).global_position+Vector3(0,0.05,3))
		for enemy in map.get_node("Enemies").get_children():
			if enemy.get_meta("room",&"") == StringName(id): check(enemy.take_damage(999),"Actual enemy death "+id)
		await preload("res://tests/dungeon/battle_reader_check.gd").confirm(self,host)
		await frames(6)
	await station_use("highwalk")
	var guards: int = host._items.get_count(host._items.Catalog.GUARD_RUNE)
	await station_use("reward")
	await frames(185)
	await station_use("reward")
	var reward_count: int = host._items.get_count(host._items.Catalog.GUARD_RUNE)
	check(reward_count == guards + 1 and map._progress.is_complete(&"F"),"Reset fixture has genuine reward and combat clear")
	await station_use("reset")
	check(map._high and map._highwalk,"First E does not reset puzzle")
	var expected := "重置机关\n4秒内再次按 E 确认\n重置水位、导体、储能和机关门\n清场记录与已领取奖励保留"
	for dimensions in [Vector2i(1280,720),Vector2i(720,720),Vector2i(480,800),Vector2i(640,360)]:
		root.size = dimensions
		await frames(4)
		visible_copy(expected,"Reset armed %s" % dimensions)
		await capture("reset-confirm-%dx%d" % [dimensions.x,dimensions.y])
	check(host._items.try_interact_nearest(),"Second E confirms within four seconds")
	await frames(4)
	visible_copy("重置机关\n请求重置","Reset confirmed")
	check(not map._high and not map._highwalk and map.get_storage_state() == 0,"Confirmation restores puzzle state")
	check(map._progress.is_complete(&"E") and map._progress.is_complete(&"F") and host._items.get_count(host._items.Catalog.GUARD_RUNE) == reward_count and host._items.has_claimed(map.REWARD_ID),"Confirmation preserves clears and reward claim")
	root.size = Vector2i(1280,720)
	await station_use("tide")
	await station_use("reward")
	check(host._items.get_count(host._items.Catalog.GUARD_RUNE) == reward_count,"Reset cannot duplicate reward")
	await station_use("reset")
	visible_copy(expected,"Reset armed before timeout")
	await create_timer(4.2).timeout
	await frames(3)
	visible_copy("重置机关\n请求重置","Timeout cancels confirmation")
	check(map._reset_armed == 0.0 and map._high and host._items.get_count(host._items.Catalog.GUARD_RUNE) == reward_count and map._progress.is_complete(&"F"),"Timeout leaves gameplay and rewards unchanged")
	check(host._items.try_interact_nearest(),"E after timeout requests a fresh confirmation")
	await frames(3)
	visible_copy(expected,"Fresh request after timeout")
	check(map._high,"Late E cannot confirm expired request")
	await go(map.get_node("Rooms/B").global_position+Vector3(0,0.05,2))
	check(map._reset_armed == 0.0,"Leaving reset range still cancels confirmation")

func sizing_checks(level: int) -> void:
	var fixture: PanelContainer = bubbles._bubble()
	for dimensions in [Vector2i(1920,1080),Vector2i(1280,720),Vector2i(720,720),Vector2i(480,800),Vector2i(640,360)]:
		root.size = dimensions
		await frames(4)
		bubbles._copy(fixture,["E"],"交互")
		var short: Vector2 = bubbles._measure(fixture)
		var factor: float = host._hud.hint_dock._text_scale()
		check(short.x/factor < 90 and short.y/factor < 50,"Short copy occupies only its key, glyphs and small margins")
		bubbles._copy(fixture,["E"],"拾取 生命药剂 ×12")
		var medium: Vector2 = bubbles._measure(fixture)
		check(medium.x > short.x and medium.y == short.y,"Single-line pickup content grows horizontally without excess height")
		bubbles._copy(fixture,["Space"],"闪避攻击")
		var cap: Control = fixture.get_child(0).get_child(0)
		var glyph: Label = cap.get_child(0)
		check(cap.size.x <= glyph.get_minimum_size().x+11*factor,"Wide key fits its actual letters and padding")
		for sample in [["E"],["W","A","S","D"]]:
			bubbles._copy(fixture,sample,"检查机关石刻与水路连接，观察周围装置的变化，靠近后交互以确认当前机关状态与可用通路")
			var long: Vector2 = bubbles._measure(fixture)
			var label: Label = fixture.get_child(0).get_child(sample.size())
			check(long.x <= minf(360*factor,root.get_visible_rect().size.x*0.44)+2,"Long content respects the responsive width cap")
			check(long.y > short.y and label.get_line_count() > 1,"Long content grows vertically with natural wrapping")
			check(label.size.y >= label.get_minimum_size().y and label.get_visible_line_count() == label.get_line_count(),"All wrapped content remains visible")
			check(float(label.get_theme_font_size("font_size"))*root.size.x/root.get_visible_rect().size.x >= 13,"Bubble type remains readable after window scaling")
		bubbles._copy(fixture,["E"],"交互")
		check(bubbles._measure(fixture).is_equal_approx(short),"Long-to-short update releases old blank space immediately")
		if level == 1:
			fixture.visible = bubbles.place_screen(fixture,root.get_visible_rect().size*0.5,[])
			await capture("compact-short-%dx%d" % [dimensions.x,dimensions.y])
			bubbles._copy(fixture,["Space"],"闪避攻击并观察周围机关的变化，寻找安全的行动位置")
			fixture.visible = bubbles.place_screen(fixture,root.get_visible_rect().size*0.5,[])
			await capture("compact-wrapped-%dx%d" % [dimensions.x,dimensions.y])
		fixture.hide()
	fixture.queue_free()
	root.size = Vector2i(1280,720)
	await frames(4)
func go(point: Vector3) -> void:
	host._player.global_position = point
	host._player.velocity = Vector3.ZERO
	await frames(8)
	for i in 90:
		if not host._player.has_meta("arrival_protection"): break
		await physics_frame
	await frames(3)
func check(ok: bool, text: String) -> void:
	checks += 1
	if not ok:
		failures += 1
		push_error(text)
func capture(name: String) -> void:
	if not capture_enabled: return
	var out := OS.get_environment("GODOT_TEST_OUTPUT_DIR")
	DirAccess.make_dir_recursive_absolute(out)
	await process_frame
	RenderingServer.force_draw()
	check(root.get_texture().get_image().save_png(out.path_join(name+".png")) == OK,"Capture "+name)
