extends "res://tests/dungeon/test_campaign_flow.gd"
## Shared UI entry points, live objectives, compact layouts and result copy.
const SurveySteps = preload("res://tests/dungeon/archive_survey_steps.gd")
func _initialize() -> void:
	PROFILE.override_path = "user://level02-ui-profile-%d.cfg" % Time.get_ticks_usec()
	PROGRESS.override_path = "user://level02-ui-progress-%d.cfg" % Time.get_ticks_usec()
	preload("res://scenes/player/character_catalog.gd").selected_id = "knight"
	PROGRESS.new().complete(1)
	run.call_deferred()

func frames(count: int = 8) -> void:
	for i in count: await process_frame

func capture(label: String) -> void:
	if DisplayServer.get_name() == "headless": return
	await RenderingServer.frame_post_draw
	root.get_texture().get_image().save_png("res://.godot/level02_ui_%s.png" % label)

func run() -> void:
	for path in ["res://scenes/dungeon/Level02Run.tscn", "res://tests/scenes/Level02Preview.tscn"]:
		change_scene_to_file(path)
		await frames(12)
		root.mode = Window.MODE_WINDOWED
		root.size = Vector2i(1280, 720)
		await frames()
		var host := current_scene
		var world := host.get_node("DungeonTest")
		var hud := host.get_node("UILayer/HUD")
		var objective := hud.get_node("LevelObjective")
		var boss_bar := host.get_node("UILayer/BossHealthBar")
		check(host.level_id == 2, "both entry points run second campaign")
		check(host._start_screen.start_button.text == "开始游戏", "second level uses shared campaign entry")
		var menu_theme: Theme = load("res://scenes/ui/menu_theme.tres")
		check(host._start_screen.scene_file_path == "res://scenes/ui/start_screen.tscn" and host._start_screen.theme.get_color("font_color", "Button") == menu_theme.get_color("font_color", "Button"), "both entries reuse the styled campaign menu")
		host._start_screen.start_button.pressed.emit()
		var nav = host.get_node("MenuNavigation")
		nav.character_select.get_node("%ConfirmButton").pressed.emit()
		nav.level_select.get_level_button(&"level2").pressed.emit()
		await frames()
		check(objective.is_visible_in_tree(), "persistent objective shown after starting")
		check(objective.get_node("%QuestTask").text.contains("分流中庭"), "arrival objective from map")
		check(objective.get_node("%ObjectiveDetail").text.contains("1/8"), "actual exploration displayed")
		check(not objective.get_rect().intersects(hud.get_node("Panel").get_rect()), "objective clears health panel")
		await capture("wide")
		host.set_paused(true)
		await frames()
		var time_before: float = host._elapsed_seconds
		await frames()
		check(host._commerce.pause_menu.is_visible_in_tree(), "shared pause menu opens")
		check(host._elapsed_seconds == time_before, "pause freezes session clock")
		host.get_node("MenuNavigation").open_settings()
		check(host.get_node("MenuNavigation").settings_screen.visible, "shared settings accessible")
		host.get_node("MenuNavigation").settings_screen.go_back()
		check(host._commerce.pause_menu.visible, "settings returns to pause menu")
		host.set_paused(false)
		root.size = Vector2i(720, 720)
		await frames(20)
		check(objective.get_rect().end.x <= root.get_visible_rect().size.x, "compact objective stays in viewport")
		check(not objective.get_global_rect().intersects(hud.get_node("ResourcesPanel").get_global_rect()), "compact objective clears resource panel")
		check(not host._commerce.shop_button.get_global_rect().intersects(hud.get_node("ResourcesPanel").get_global_rect()), "compact shop shortcut clears ammo and gold")
		await capture("compact")
		boss_bar.begin_encounter(world.boss.boss_name,world.boss.hp,world.boss.max_hp)
		await frames()
		check(objective.visible and not objective.get_global_rect().intersects(boss_bar.get_global_rect()), "compact Boss and current objective occupy separate space")
		check(not boss_bar.get_global_rect().intersects(hud.get_node("Panel").get_global_rect()), "compact Boss clears player health panel")
		await capture("compact_boss")
		boss_bar.hide()
		await frames()
		check(objective.visible, "objective returns after Boss bar closes")
		var puzzle: Node = world.puzzle
		world.player._invulnerability_remaining = 10000
		for room in ["Hub", "Relay"]:
			await go(world.player, world.get_node("Regions/" + room).global_position + Vector3.UP*0.05)
			await defeat(world, ["Enemies/"+room+"1","Enemies/"+room+"2"])
			await create_timer(1.1).timeout
		await reconnect(host)
		check(world.relay_activated, "actual relay powers survey and northern gate")
		await go(world.player, puzzle.get_node("SurveyBench").global_position + Vector3(0,0.05,1.58))
		check(objective.get_node("%ObjectiveTask").text.contains("岩芯台") and objective.get_node("%QuestTask").text.contains("勘验"), "inspection instruction matches the main objective")
		check(host._items.try_interact_nearest() and puzzle.is_modal_open(), "E interaction opens survey board")
		check(SurveySteps.unlock(puzzle) and not puzzle.is_modal_open(), "fitted cores and matching sample start opening vault")
		await create_timer(1.1).timeout
		await go(world.player, puzzle.get_node("Reward").global_position + Vector3(0,0.05,1.35))
		check(host._items.try_interact_nearest() and puzzle.get_state() == puzzle.State.CLAIMED, "real branch reward claimed")
		await frames()
		check(world.dispatch.sample and objective.get_node("%QuestTask").text.contains("出库量"), "taking supplies does not bypass the dispatch order")
		await ticket_and_switch(host)
		await go(world.player,world.get_node("Regions/Boss").global_position+Vector3(0,0.05,4))
		check(objective.get_node("%QuestTask").text.contains(world.boss.boss_name), "Boss objective names actual second Boss")
		paused = true
		host._commerce.finish_run()
		hud.show_win_screen({"level_id": 2, "boss_name": "灾厄巨蝎", "player_hp": world.player.hp, "player_max_hp": world.player.max_hp, "rooms_total": 8, "rooms_visited": 8, "puzzle_solved": true, "reward_claimed": true}, false)
		await frames()
		var result: Control = hud.get_result_screen()
		check(result.get_node("%PuzzleLabel").text == "岩芯勘验：已解开", "result names correct second puzzle")
		check(result.get_node("%RewardLabel").text == "密室奖励：已领取", "result shows reward state")
		check(not result.next_level_button.visible, "result with advancement disabled hides next-level button")
		await capture("result")
		paused = false
		current_scene = null
		host.free()
		await frames()
	print("LEVEL02 UI: %d checks, %d failures" % [checks, failures])
	quit(1 if failures else 0)
