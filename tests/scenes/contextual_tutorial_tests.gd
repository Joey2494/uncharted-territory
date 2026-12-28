extends SceneTree
const Profile = preload("res://scripts/integration/player_profile.gd")
var failures := 0
var checks := 0
func _initialize(): run.call_deferred()
func frames(n := 6):
	for i in n: await physics_frame
	await process_frame
func check(value: bool, label: String):
	checks += 1
	if not value:
		failures += 1
		print("FAIL ", label)
func run():
	# The PCK is read-only. Keep this run separate from existing player saves.
	var save_prefix := "user://contextual-tutorial-%d-%d-" % [OS.get_process_id(),Time.get_ticks_usec()]
	Profile.override_path = save_prefix + "profile.cfg"
	preload("res://scripts/integration/campaign_progress.gd").override_path = save_prefix + "campaign.cfg"
	Profile.ensure_loaded()
	Profile.save_tutorial([], false)
	change_scene_to_file("res://Main.tscn")
	await frames(12)
	var host = current_scene
	var tutorial = host.get_node("RunBindings/TutorialController")
	check(not tutorial.active, "menu does not start tutorial")
	var tagline: Label = host._start_screen.get_node("%Tagline")
	check(tagline.get_line_count() == 2 and tagline.autowrap_mode == TextServer.AUTOWRAP_WORD_SMART, "主菜单保留两行并允许窄栏按字换行")
	for copy_text in preload("res://scripts/integration/expedition_text.gd").MENU_LINES:
		var natural := tagline.get_theme_font("font").get_multiline_string_size(copy_text, HORIZONTAL_ALIGNMENT_LEFT, -1, tagline.get_theme_font_size("font_size"))
		check(copy_text.count("\n") == 1 and natural.x <= 282.0, "每关菜单文案适配最窄卡片")
	host._on_run_started()
	await frames(12)
	check(tutorial.active and not tutorial.finished, "new player starts guidance")
	var panel = host._hud.get_node("%TutorialPrompt")
	check(tutorial._lesson == "move" and panel.is_visible_in_tree() and tutorial._visual.visible, "获得控制权后立即显示移动键和灯路标记")
	host._hud.show_item_message("北门已开 · 前往回廊中庭")
	await frames()
	var level_hint: Control = host._hud.feedback_panel
	check(level_hint.is_visible_in_tree() and panel.is_visible_in_tree() and level_hint.get_global_rect().end.y < panel.get_global_rect().position.y, "关卡提示和移动教学在左侧分行保留")
	var quest = host.get_node("QuestGuidance")
	check(quest._banner_time > 4.5 and host._hud._message_remaining > 4.5, "开场任务横幅和关卡短提示都留出阅读时间")
	var safety = host._safety
	safety._teach("open_shop")
	safety._teach("open_map")
	await frames()
	var tip: Label = safety._prompt
	check(tip.is_visible_in_tree() and not tip.get_global_rect().intersects(level_hint.get_global_rect()) and not tip.get_global_rect().intersects(panel.get_global_rect()), "商店、关卡和操作教学同时显示且互不遮挡")
	safety._lessons_tick(safety.TIP_SECONDS)
	check("地图" in tip.text and "open_shop" in safety._lessons, "未打开商店也能看到下一条，未操作的提示仍保留")
	safety.acknowledge("open_shop")
	safety.acknowledge("open_map")
	var hp: int = host._player.hp
	tutorial._prepare_heal()
	check(host._player.hp == hp, "teaching never damages the player")
	check(host._player.try_dodge(), "actual dodge accepted before movement lesson")
	check("dodge" in tutorial.completed, "successful early action is retained out of order")
	var count: int = tutorial.completed.size()
	tutorial.observe("dodge")
	check(tutorial.completed.size() == count, "duplicate actions are idempotent")
	tutorial.set_physics_process(false)
	Input.action_press("move_forward")
	await frames(18)
	Input.action_release("move_forward")
	# Controller is intentionally stepped explicitly for timing checks.
	tutorial._physics_process(0.02)
	tutorial.observe("move")
	await frames(55)
	check(host._player.get_node("MeleeAttack").try_attack(), "current J attack accepted")
	check("attack" in tutorial.completed, "real attack event records teaching")
	await frames(55)
	var loadout = host._player.get_node("WeaponLoadout")
	check(loadout.try_switch(), "current I switches weapon")
	await frames(20)
	host._player.energy = host._player.max_energy
	check(loadout.try_attack(), "current secondary weapon fires through J")
	check("spell" in tutorial.completed, "secondary fire completes weapon lesson")
	await frames(40)
	tutorial._lesson = "explore"
	tutorial._idle = 12.1
	tutorial._read_time = 0.0
	tutorial._show()
	check(host._hud._tutorial_message == "explore", "exploration points to map and journal")
	var timer: float = tutorial._read_time
	host.set_paused(true)
	await frames(12)
	check(tutorial._read_time == timer, "pause does not consume reading time")
	host.set_paused(false)
	host._player.energy = host._player.max_energy
	check(not host._player.get_node("CharacterAbility").try_activate(), "full-energy knight cannot use supply")
	check("skill" not in tutorial.completed, "rejected skill cannot teach skill")
	host._player.energy = 0
	check(host._player.get_node("CharacterAbility").try_activate(), "real current L ability accepted")
	check("skill" in tutorial.completed, "successful L ability records skill")
	tutorial._restore_skill("iron")
	check("skill" not in tutorial.completed, "other characters still need their own skill lesson")
	tutorial._restore_skill("knight")
	check("skill" in tutorial.completed, "returning to the knight restores skill mastery")
	# Successful actions dismiss the tiny cue immediately.
	host._hud.show_item_message("")
	host._hud._feedback_active.clear()
	tutorial._lesson = "move"
	tutorial._show()
	tutorial._physics_process(0.1)
	check(tutorial._lesson != "move", "successful action dismisses completed cue immediately")
	check(tutorial.MIN_READ >= 6.0 and tutorial.GAP > 0 and tutorial.GAP < 1 and tutorial.STALL >= 12.0, "延长教学阅读时间，保留切换间隔和探索兜底")
	panel.set_lesson("puzzle")
	check(panel.get_child_count() == 1 and panel.get_child(0).get_child_count() == 3 and panel.find_children("*","Button",true,false).is_empty(), "no paragraph, header, or skip overlay")
	check(panel._title.text.length() <= 12, "fallback is a short single-line cue")
	tutorial._clear()

	check(not tutorial._relevant("heal"), "full health does not ask for potion")
	tutorial._on_pickup(host._dungeon.get_node("EntrancePotion"))
	check("interact" in tutorial.completed, "successful world interaction records interaction")
	tutorial._lesson = "explore"
	tutorial._read_time = tutorial.MIN_READ - 0.1
	tutorial._show()
	host._story.open_journal()
	await frames()
	check("journal" in tutorial.completed and "explore" not in tutorial.completed, "journal is recorded independently of map")
	check(tutorial._read_time == 0.0, "打开手记后，未学会的地图操作仍有完整阅读时间")
	if host._story.reader.is_open(): host._story.reader.close()
	if paused: host.set_paused(false)
	var map = host._hud.get_node("LevelObjective").quest_map
	check(map.open_map(), "actual map opens")
	check("map" in tutorial.completed and "explore" in tutorial.completed, "both exploration controls learned")
	check(tutorial._lesson != "explore", "两个探索动作均成功后立即收起")
	map.close_map()
	tutorial._on_room_completed(&"l1_crossroads")
	check("combat" in tutorial.completed, "enemy room completion records battle lesson")
	tutorial._lesson = ""
	tutorial._clear()
	host._player.hp = host._player.max_hp - 1
	host._items.add_item(host._items.HEALTH_POTION, 1)
	check(tutorial._relevant("heal"), "healing instruction requires actual injury and owned potion")
	check(host._items.try_use_potion(), "real healing succeeds")
	check("heal" in tutorial.completed, "real potion success records healing")
	var saved := Profile.tutorial_lessons.duplicate()
	Profile._loaded_path = ""
	Profile.ensure_loaded()
	check(Profile.tutorial_lessons == saved, "progress reloads from disk")
	var previous_path := Profile.override_path
	Profile.override_path = save_prefix + "fresh.cfg"
	Profile._loaded_path = ""
	for suffix in ["", ".bak"]:
		if FileAccess.file_exists(Profile.override_path+suffix): DirAccess.remove_absolute(Profile.override_path+suffix)
	Profile.ensure_loaded()
	check(Profile.tutorial_lessons.is_empty() and not Profile.tutorial_skipped, "fresh profile has no completion state")
	Profile.override_path = previous_path
	Profile._loaded_path = ""
	Profile.ensure_loaded()
	tutorial.skip()
	check(tutorial.finished and not tutorial.active and host._hud._tutorial_message == "", "skip clears the active hint")
	Profile._loaded_path = ""
	Profile.ensure_loaded()
	check(Profile.tutorial_skipped, "skip preference persists across reload")
	var resumed = preload("res://scenes/tutorial/tutorial_controller.gd").new()
	resumed.name = "TutorialResumeTest"
	host.get_node("RunBindings").add_child(resumed)
	resumed.set_physics_process(false)
	check(resumed.finished and not resumed.active, "reentering first level respects saved skip")
	resumed.free()
	check(Profile.save_tutorial([], false), "replay resets only tutorial ledger")
	tutorial.restart()
	check(not tutorial.finished and tutorial.completed.is_empty(), "replay allows another guided run")

	check(host._hud.get_node("SceneGuidance").mouse_filter == Control.MOUSE_FILTER_IGNORE, "visual guidance does not capture gameplay input")
	for step in tutorial.CORE: tutorial.completed.append(step)
	check(tutorial._all_done(), "optional potion, rune and puzzle do not block core completion")
	tutorial.completed.clear()
	tutorial._idle = 0.0
	check(tutorial._candidate() == "move", "重新开启后立即恢复移动教学")
	tutorial._shown.move = true
	tutorial._repeat.move = 1
	check(tutorial._candidate() == "move", "旧版仅记为展示过的移动教学仍会出现")
	tutorial.completed.append("move")
	check(tutorial._candidate() == "interact", "移动后主动介绍交互")
	tutorial._lesson = "interact"
	tutorial._show()
	host._hud.update_pickup_prompt("[E] 查看告示")
	panel.hide()
	tutorial._physics_process(tutorial.MIN_READ + 1.0)
	check(tutorial._read_time == 0.0 and "seen:interact" not in tutorial.completed, "被遮挡的教学不会消耗阅读时间")
	panel.show()
	tutorial._physics_process(tutorial.MIN_READ + 0.1)
	check(tutorial._lesson == "interact" and "seen:interact" not in tutorial.completed, "物品在交互范围内，等待真实操作")
	host._hud.update_pickup_prompt("")
	tutorial._physics_process(0.1)
	check("seen:interact" in tutorial.completed and tutorial._candidate() != "interact", "完整显示后才记录并限频")
	tutorial._idle = 20.1
	check(tutorial._candidate() == "interact", "长时间停滞时允许一次补充提示")
	tutorial._repeat.interact = 2
	check(tutorial._candidate() != "interact", "补充提示不会无休止重复")
	host._hud.update_pickup_prompt("[E] 拾取 生命药剂")
	tutorial._physics_process(0.1)
	check(tutorial._lesson == "interact", "走到另一件物品旁时，先前看过但没有成功操作的玩家仍能看见提示")
	tutorial._on_pickup(host._dungeon.get_node("EntrancePotion"))
	check(tutorial._lesson.is_empty() and "interact" in tutorial.completed, "交互成功即结束，避免长时间占位")
	var hints = host._hud.get_node("CastleHints")
	hints._process(1.0)
	check(not hints.card.visible and not hints.guide.visible, "old first-level hint cards remain suppressed")
	var copy = preload("res://scenes/tutorial/control_reference.gd")
	for step in ["move","interact","attack","spell","dodge","heal","rune","skill","explore","puzzle","combat"]:
		check(copy.LESSONS.has(step), "authored current lesson: "+step)
	current_scene = null
	host.free()
	await frames()
	print("CONTEXTUAL TUTORIAL: %d checks, %d failures" % [checks, failures])
	quit(1 if failures else 0)
