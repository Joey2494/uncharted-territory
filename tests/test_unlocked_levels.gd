extends SceneTree
const Progress = preload("res://scripts/integration/campaign_progress.gd")
const Profile = preload("res://scripts/integration/player_profile.gd")
var checks := 0
var failures := 0
func _initialize() -> void: run.call_deferred()
func frames(n := 8) -> void:
	for i in n: await physics_frame
func check(ok: bool, label: String) -> void:
	checks += 1
	if not ok:
		failures += 1
		print("FAIL ", label)
func wait_for_run(level: int, playing: bool) -> void:
	var deadline := Time.get_ticks_msec() + 60000
	while Time.get_ticks_msec() < deadline:
		await physics_frame
		var scene := current_scene
		if not is_instance_valid(scene) or not scene.is_node_ready() or not scene.has_method("get_run_state"): continue
		var expected: int = scene.RunState.PLAYING if playing else scene.RunState.MENU
		if scene.level_id == level and scene.get_run_state() == expected and not scene._transition_queued:
			return
	var scene_path := current_scene.scene_file_path if is_instance_valid(current_scene) else "(none)"
	check(false, "scene transition timed out, expected level=%d playing=%s, current=%s" % [level, playing, scene_path])
func run() -> void:
	var token := str(Time.get_ticks_usec())
	await verify_prologue(token)
	if failures:
		quit(1)
		return
	Profile.override_path = "res://.godot/unlocked-profile-" + token + ".cfg"
	Progress.override_path = "res://.godot/unlocked-campaign-" + token + ".cfg"
	check(Profile.save(), "existing-profile fixture with no previous campaign runs")
	change_scene_to_file("res://Main.tscn")
	await frames()
	var host := current_scene
	var nav: Node = host.get_node("MenuNavigation")
	check(nav.progress.completed.is_empty() and nav.progress.played.is_empty(), "fresh save has no fabricated progress")
	check(host._start_screen.get_node("%ContinueButton").disabled, "fresh save still has no continue target")
	check(Profile.coins == 0 and Profile.unlocked == ["knight"], "level access does not alter wallet or character ownership")
	host._start_screen.start_button.pressed.emit()
	nav.character_select.get_node("%ConfirmButton").pressed.emit()
	await frames(3)
	for id in Progress.LEVEL_IDS:
		var button: Button = nav.level_select.get_level_button(StringName(id))
		check(nav.progress.is_unlocked(StringName(id)), id + " is accessible without prior completion")
		check(not button.disabled and button.icon == null, id + " has an enabled tile without a lock icon")
	check(not nav.progress.is_unlocked(&"level0") and not nav.progress.is_unlocked(&"level8"), "unknown levels remain invalid")
	nav.level_select.get_level_button(&"level4").pressed.emit()
	await wait_for_run(4, true)
	host = current_scene
	nav = host.get_node("MenuNavigation")
	check(host.level_id == 4 and not host.practice_run and host.get_run_state() == host.RunState.PLAYING, "fresh save directly starts the fourth campaign level")
	check(nav.progress.completed.is_empty() and nav.progress.played == ["level4"], "direct entry records only the level actually played")
	check(nav.progress.get_last_played_level() == &"level4", "direct entry becomes the real continue target")
	nav.host.get_node("RunBindings").return_to_menu()
	await wait_for_run(1, false)
	host = current_scene
	check(not host._start_screen.get_node("%ContinueButton").disabled, "returning home enables Continue after playing")
	host._start_screen.get_node("%ContinueButton").pressed.emit()
	await wait_for_run(4, true)
	host = current_scene
	check(host.level_id == 4 and not host.practice_run and host.get_run_state() == host.RunState.PLAYING, "Continue directly reopens the fourth campaign level")
	host.queue_free()
	await frames(3)
	root.get_node("MusicManager").stop_music()
	await create_timer(0.15).timeout
	print("UNLOCKED_LEVELS_RESULT %d checks, %d failures" % [checks, failures])
	quit(1 if failures else 0)

## 调整序章时钟经过六段实际场景，结尾仍由序章信号启动第一关。
func verify_prologue(token: String) -> void:
	Profile.override_path = "user://prologue-profile-" + token + ".cfg"
	Progress.override_path = "user://prologue-progress-" + token + ".cfg"
	change_scene_to_file("res://scenes/ui/LoadingEntry.tscn")
	await wait_for_run(1, false)
	if failures: return
	print("PROLOGUE_TEST title loaded")
	var host := current_scene
	var nav := host.get_node("MenuNavigation")
	host._start_screen.start_button.pressed.emit()
	var opening: CanvasLayer = nav._opening
	check(is_instance_valid(opening) and not nav.character_select.visible, "全新档案在入口播放序章")
	if failures: return
	var reel := opening.get_node("%Reel")
	var timeline := [
		[0.5, "KingdomOfLight.tscn"], [reel.KINGDOM_DURATION + 1.0, "ExtinctionStage.tscn"],
		[reel._night_end() + 1.0, "FracturedKingdom.tscn"], [reel._ember_start() + 1.0, "EmberTownStage.tscn"],
		[reel._ember_end() + 1.0, "FirebearerStage.tscn"], [reel._firebearer_end() + 1.0, "FirebearerStage.tscn"],
	]
	for sample: Array in timeline:
		reel._started_at = Time.get_ticks_msec() - roundi(sample[0] * 1000.0)
		await process_frame
		await process_frame
		check(reel._mounted_scene.resource_path.get_file() == sample[1] and reel._elapsed >= sample[0],
			"序章场景正常呈现：" + sample[1])
	reel._started_at = Time.get_ticks_msec() - roundi((reel._firebearer_end() + reel.JOURNEY_SHOT.DURATION + 1.0) * 1000.0)
	await wait_for_run(1, true)
	if failures: return
	print("PROLOGUE_TEST six acts completed")
	check(nav.progress.played == ["level1"] and host._story.has_evidence("field_note_1"), "序章结束实际开始第一关")
	await frames(40)

	# 走真实菜单验证两种入口与藏宝图可以共存。
	host.get_node("RunBindings").return_to_menu()
	await wait_for_run(1, false)
	if failures: return
	host = current_scene
	nav = host.get_node("MenuNavigation")
	host._start_screen.start_button.pressed.emit()
	check(nav.character_select.is_visible_in_tree(), "通关前已游玩的存档正常打开角色页")
	nav.character_select.get_node("%ConfirmButton").pressed.emit()
	await frames()
	var selector: Control = nav.level_select
	check(selector.is_visible_in_tree() and selector.get_node("%Map").texture != null, "确认角色后显示藏宝图")
	var original_size := root.size
	var original_scale := root.content_scale_mode
	root.content_scale_mode = Window.CONTENT_SCALE_MODE_DISABLED
	root.size = Vector2i(360, 800)
	await frames()
	var actions: Control = selector.get_node("%Actions")
	check(actions.get_child_count() == 1 and selector.start_button.is_visible_in_tree(), "窄屏页脚只保留返回按钮")
	var entry_rects: Array[Rect2] = []
	for id in Progress.LEVEL_IDS:
		var entry: Button = selector.get_level_button(StringName(id))
		var bounds := entry.get_global_rect()
		check(entry.is_visible_in_tree() and not entry.disabled and selector.get_global_rect().encloses(bounds), "窄屏可选关卡入口 "+id)
		for previous in entry_rects:
			check(not previous.intersects(bounds), "窄屏选关入口不相互遮挡 "+id)
		entry_rects.append(bounds)
	check(selector.get_global_rect().encloses(actions.get_global_rect()), "藏宝图底部按钮没有溢出窄屏")
	root.content_scale_mode = original_scale
	root.size = original_size
