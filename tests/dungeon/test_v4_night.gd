extends "res://tests/dungeon/test_depths_campaign.gd"
## 独立验证第七关，直接走原行旅图。--lan 测未受伤、无追击的另一条路径。
func run() -> void:
	var token := str(Time.get_ticks_usec())
	Profile.override_path = "user://depths-profile-" + token + ".cfg"
	Progress.override_path = "user://depths-campaign-" + token + ".cfg"
	Profile.ensure_loaded()
	var first_pass := OS.get_cmdline_user_args().has("--lan")
	if first_pass:
		Profile.unlocked.append("lan")
		Profile.set_selected_character("lan")
	check(Profile.save(),"隔离试玩档")
	root.size = Vector2i(1280,720)
	change_scene_to_file(MAIN)
	if not await arrive(MAIN): return
	var menu := current_scene.get_node("MenuNavigation")
	current_scene._start_screen.start_button.pressed.emit()
	menu.character_select.get_node("%ConfirmButton").pressed.emit()

	var final_path := "res://scenes/dungeon/Level07Run.tscn"
	var button: Button = menu.level_select.get_level_button(&"level7")
	check(button != null and button.is_visible_in_tree() and not button.disabled,"原行旅图入口")
	await capture("行旅图")
	if not failures:
		button.pressed.emit()
		if not await arrive(final_path): return
		bind_run()
		await night()
	await cleanup()
