extends SceneTree
## 正式入口验证 D 房视距、固定视点高度与屏幕上的玩家位置。
## 实战截图另由 test_level03_enemy_integration.gd -- --capture 验证。
const Profile = preload("res://scripts/integration/player_profile.gd")
const Progress = preload("res://scripts/integration/campaign_progress.gd")
var host: Node3D
var camera: Camera3D
var checks := 0
var failures := 0

func _initialize() -> void: run.call_deferred()
func frames(n := 6) -> void:
	for i in n:
		await physics_frame
		await process_frame
func check(ok: bool, message: String) -> void:
	checks += 1
	if not ok:
		failures += 1
		print("FAIL ", message)
func fits(point: Vector3) -> bool:
	return not camera.is_position_behind(point) and camera.get_safe_frame().grow(0.001).has_point(camera.unproject_position(point) / camera.get_viewport().get_visible_rect().size)

func check_player_camera(player: CharacterBody3D, label: String, eye_height: float) -> void:
	var at := player.global_position + Vector3.UP
	var screen := camera.unproject_position(at) / root.get_visible_rect().size
	check(is_equal_approx(camera._distance, 15.0) and is_equal_approx(camera.rotation_degrees.x, -55.0), label + " 保持折流廊的机位和俯角")
	var fighting := false
	for actor in camera._get_actors():
		if actor != player and actor.is_encounter_active():
			fighting = true
			check(camera.is_position_in_frustum(actor.global_position + Vector3.UP), label + " 交战敌人在画面内")
	if not fighting:
		check(is_equal_approx(camera.fov, 60.0), label + " 探索时使用默认视场")
	check(absf(camera.get_camera_transform().origin.y - eye_height) < 0.001, label + " keeps the D height")
	check(screen.distance_to(Vector2(0.5, 0.5)) < 0.09 and fits(at), label + " keeps the player near screen center")

func run() -> void:
	root.mode = Window.MODE_WINDOWED
	var token := "%d-%d" % [OS.get_process_id(),Time.get_ticks_usec()]
	Profile.override_path = "user://camera3-first-profile-" + token + ".cfg"
	Progress.override_path = "user://camera3-first-progress-" + token + ".cfg"
	var first: Node3D = load("res://scenes/dungeon/DungeonTest.tscn").instantiate()
	var reference: Camera3D = first.get_node("Camera3D")
	var preview: Node3D = load("res://scenes/dungeon/level03/Level03Preview.tscn").instantiate()
	var preview_camera: Camera3D = preview.get_node("Camera3D")
	var tomb_script = load("res://scenes/dungeon/level03/tomb_camera.gd")
	check(preview_camera.get_script() == tomb_script and tomb_script.get_base_script() == load("res://scenes/dungeon/level03/tide_camera.gd") and tomb_script.get_base_script().get_base_script() == preload("res://scenes/dungeon/fixed_follow_camera.gd"), "墓穴专用相机继承共享相机")
	for key in ["near","far","follow_speed","zoom_speed","actor_padding"]:
		check(is_equal_approx(float(preview_camera.get(key)),float(reference.get(key))), "预览相机参数与第一关相同：" + key)
	check(is_equal_approx(preview_camera.pitch_degrees,55.0) and is_equal_approx(preview_camera.minimum_distance,15.0) and is_equal_approx(preview_camera.fov,60.0),"恢复墓穴相机俯角、最短距离与视场")
	preview.free()
	for size in [Vector2i(1280,720),Vector2i(1920,1080),Vector2i(720,720)]:
		root.size = size
		change_scene_to_file("res://scenes/dungeon/Level03Run.tscn")
		await frames(10)
		host = current_scene
		host._on_run_started()
		host.get_node("EnemyCodexController")._auto_popup = false
		var map: Node3D = host._dungeon
		var player: CharacterBody3D = host._player
		player.set_physics_process(false)
		player._invulnerability_remaining = 1000
		camera = map.get_node("Camera3D")
		for enemy in map.get_node("Enemies").get_children(): enemy.set_physics_process(false)
		await frames()
		check(camera.get_script() == tomb_script, "%s 正式入口使用墓穴专用相机" % size)
		check(host.get_node("UILayer/ResponsiveLayout").compact_combat_layout and host._commerce.external_shortcut_layout, "第三关保留美术 HUD 并接入稳定战斗布局")
		check(is_equal_approx(camera.rotation_degrees.x,-55.0), "实际俯角使用墓穴构图")
		for key in ["near","far","follow_speed","zoom_speed","actor_padding"]:
			check(is_equal_approx(float(camera.get(key)),float(reference.get(key))), "正式入口参数与第一关相同：" + key)
		camera.reset_follow()
		var eye_height := camera.get_camera_transform().origin.y
		for id in [&"D",&"A",&"B",&"H",&"J",&"C",&"E",&"F",&"I",&"G"]:
			if id == &"G":
				map._storage = map.Storage.RELEASED
				map.devices.alarm_read = true
				map._refresh_world()
			player.global_position = map.get_node("Rooms/" + String(id)).global_position + Vector3(3,0.05,1)
			await frames()
			for frame in 90:
				if not player.has_meta("arrival_protection"): break
				await physics_frame
			if id == &"G":
				host._boss._pursue(0.0)
				host._boss.take_damage(host._boss.max_hp / 2)
				await frames()
				check(host._boss_bar.visible and host._boss._phase_two and map._summons.is_empty(), "首领栏与半血狂暴正常")
			camera.reset_follow()
			await frames(12)
			check_player_camera(player, "%s %s" % [size,id], eye_height)
			check(camera._get_actors().all(func(actor: Node3D) -> bool: return actor == player or actor.get_meta("room", &"") == id), "取景只包含当前战斗房的敌人")
			for enemy in map.get_node("Enemies").get_children():
				if enemy.get_meta("room", &"") == id and not enemy.get_meta("summoned",false) and not enemy.is_dead(): enemy.take_damage(999)
			if id in map.COMBAT_DOORS: await preload("res://tests/dungeon/battle_reader_check.gd").confirm(self, host)
			await frames()
		var paused_view: Transform3D = camera.get_camera_transform()
		host.set_paused(true)
		await create_timer(0.12).timeout
		check(camera.get_camera_transform().is_equal_approx(paused_view), "暂停冻结镜头")
		host.set_paused(false)
	first.free()
	host.queue_free()
	await frames(3)
	root.get_node("MusicManager").stop_music()
	await create_timer(0.15).timeout
	print("LEVEL03_CAMERA: %d checks, %d failures" % [checks,failures])
	quit(1 if failures else 0)
