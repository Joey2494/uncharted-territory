extends SceneTree
## 正式第四关：地图保留分身，女巫在有效射程内出招时仍能被玩家看到。
var failures := 0
const PROFILE = preload("res://scripts/integration/player_profile.gd")
const PROGRESS = preload("res://scripts/integration/campaign_progress.gd")
func _initialize() -> void:
	PROFILE.override_path = "user://combat-visibility-profile.cfg"
	PROGRESS.override_path = "user://combat-visibility-progress.cfg"
	run.call_deferred()
func frames(n := 8) -> void:
	for i in n:
		await physics_frame
		await process_frame
func run() -> void:
	change_scene_to_file("res://scenes/dungeon/Level04Run.tscn")
	await frames(16)
	var host := current_scene
	host._on_run_started()
	var world = host._dungeon
	var combat = world.combat
	var player = world.player
	world.set_physics_process(false)
	player._invulnerability_remaining = 10000
	player.position = world.layout.room_center("B")+Vector3(-3.8,0.06,3.3)
	combat.update_room("B",0.016)
	for enemy in combat._enemies: enemy.set_physics_process(false)
	var shade = combat._enemies[0]
	shade.position = world.layout.room_center("B")+Vector3(-6,0.06,-2)
	player.position = shade.position+Vector3(0,0,2)
	await frames()
	shade.take_damage(1)
	await frames(2)
	if ResourceLoader.exists("res://scenes/dungeon/level04/observatory_floor_map.gd"):
		var data: Dictionary = load("res://scenes/dungeon/level04/observatory_floor_map.gd").read(world)
		var echoes: Array = get_nodes_in_group("l4_enemies").filter(func(e): return e.has_method("is_decoy") and e.is_decoy())
		if echoes.size() != 2: failures += 1; print("VISIBILITY_FAIL line 34")
		var fake_marks := 0
		for echo in echoes:
			for mark in data.enemies:
				if mark.point.distance_to(Vector2(echo.global_position.x,echo.global_position.z)) < 0.01: fake_marks += 1
		var true_marks := 0
		for mark in data.enemies:
			if mark.point.distance_to(Vector2(shade.global_position.x,shade.global_position.z)) < 0.01: true_marks += 1
		print("SHADE_MAP_PROBE real_actors=",combat._enemies.size()," decoys=",echoes.size()," map_marks=",data.enemies.size()," real_shade_mark=",true_marks," decoy_marks=",fake_marks)
		if fake_marks != 2 or true_marks != 1 or data.enemies.size() != 4: failures += 1; print("VISIBILITY_FAIL line 43")
		paused = true
		var paused_map: Dictionary = load("res://scenes/dungeon/level04/observatory_floor_map.gd").read(world)
		if paused_map.enemies.size() != 4: failures += 1; print("VISIBILITY_FAIL line 46")
		paused = false
	for enemy in combat._enemies.duplicate(): enemy.take_damage(999)
	combat.update_room("B",0.016)
	player.position = world.layout.room_center("I")+Vector3(6,0.06,-4)
	combat.update_room("I",0.016)
	var witch = combat.boss_guard()
	witch.position = world.layout.room_center("I")+Vector3(-4,0.06,-4)
	witch.set_physics_process(false)
	var camera = world.get_node("Camera3D")
	root.mode = Window.MODE_WINDOWED
	for enemy in combat._enemies:
		if enemy != witch: enemy.set_encounter_active(false)
	camera.reset_follow()
	var eye_height: float = camera.global_position.y
	for dimensions in [Vector2i(1280,720),Vector2i(720,720),Vector2i(480,800)]:
		root.size = dimensions
		witch.set_encounter_active(true)
		await frames(2)
		if not camera.is_position_in_frustum(witch.global_position + Vector3.UP * 2.7):
			push_error("切换窗口后首领的施法位置不可见 %s" % dimensions)
			failures += 1; print("VISIBILITY_FAIL line 67")
		await frames(90)
		var settled_fov: float = camera.fov
		await frames(12)
		if absf(camera.fov - settled_fov) > 0.25: failures += 1; print("VISIBILITY_FAIL line 71")
		var anchor: Vector3 = player.global_position + Vector3.UP
		var screen: Vector2 = camera.unproject_position(anchor) / root.get_visible_rect().size
		if not camera.is_position_in_frustum(anchor) or screen.distance_to(Vector2(0.5, 0.5)) > 0.09 or not is_equal_approx(camera._distance,15.0): failures += 1; print("VISIBILITY_FAIL line 74")
		if not is_equal_approx(camera.global_position.y, eye_height) or not is_equal_approx(camera.rotation_degrees.x,-55.0): failures += 1; print("VISIBILITY_FAIL line 75")
		witch._pursue(0.016)
		if witch.state != witch.State.WINDUP: failures += 1; print("VISIBILITY_FAIL line 77")
		# 检查真实出招时的轮廓和杖尖，避免只把贴着屏幕边缘的一点算作可见。
		var margin := Rect2(Vector2(0.03,0.03),Vector2(0.94,0.94))
		for offset in [Vector3.LEFT, Vector3.RIGHT, Vector3.UP * 2.7]:
			var point: Vector3 = witch.global_position + offset
			if not camera.is_position_in_frustum(point) or not margin.has_point(camera.unproject_position(point) / root.get_visible_rect().size):
				push_error("女巫出招时超出安全边缘 %s %s" % [dimensions,offset])
				failures += 1; print("VISIBILITY_FAIL line 84")
		var ui = host._hud.get_node("CooldownBar/MeleeCooldown")
		print("CAMERA_PROBE size=",dimensions," player_visible=",camera.is_position_in_frustum(player.global_position+Vector3.UP)," boss_visible=",camera.is_position_in_frustum(witch.global_position+Vector3.UP)," boss_can_see=",witch._can_see(player.global_position)," distance=",witch.global_position.distance_to(player.global_position)," native_attack_reach=",witch.definition.reach," J_size=",ui.size," fov=",camera.fov)
		if "--capture" in OS.get_cmdline_user_args():
			RenderingServer.force_draw()
			var output := OS.get_environment("GODOT_TEST_OUTPUT_DIR")
			if root.get_texture().get_image().save_png(output.path_join("witch-%dx%d.png" % [dimensions.x, dimensions.y])) != OK: failures += 1; print("VISIBILITY_FAIL line 90")
		if dimensions != Vector2i(480,800): witch.set_encounter_active(false)
	# 复跑原问题的命中帧：只留女巫，用正式孢弹和玩家受击逻辑结算护盾或生命。
	witch.set_encounter_active(false)
	witch.set_encounter_active(true)
	player._invulnerability_remaining = 0
	var vitality: int = player.hp + player.shield
	witch.set_physics_process(true)
	if not witch.begin_attack(witch.Move.TRIPLE): failures += 1; print("VISIBILITY_FAIL line 98")
	for tick in 180:
		await physics_frame
		if not camera.is_position_in_frustum(witch.global_position + Vector3.UP * 2.7):
			failures += 1; print("VISIBILITY_FAIL line 102")
			break
		if player.hp + player.shield < vitality: break
	if player.hp + player.shield >= vitality: failures += 1; print("VISIBILITY_FAIL line 105")
	player._invulnerability_remaining = 10000
	# 竖屏按真实移动键穿过房间再转向，用相机投影验证角色始终靠近画面中央。
	var start: Vector3 = player.global_position
	var peak_screen_offset := 0.0
	var peak_lens_step := 0.0
	var previous_fov: float = camera.fov
	var max_travel := 0.0
	for action in ["move_left", "move_right"]:
		Input.action_press(action)
		for tick in 36:
			await physics_frame
			await process_frame
			var screen: Vector2 = camera.unproject_position(player.global_position + Vector3.UP) / root.get_visible_rect().size
			peak_screen_offset = maxf(peak_screen_offset, screen.distance_to(Vector2(0.5, 0.5)))
			peak_lens_step = maxf(peak_lens_step, absf(camera.fov - previous_fov))
			previous_fov = camera.fov
			max_travel = maxf(max_travel, player.global_position.distance_to(start))
		Input.action_release(action)
	print("PORTRAIT_WALK viewport=", root.get_visible_rect().size, " max_screen_offset=", peak_screen_offset, " max_lens_step=", peak_lens_step, " travel=", max_travel)
	if peak_screen_offset > 0.12 or peak_lens_step > 2.0 or max_travel < 1.0: failures += 1; print("VISIBILITY_FAIL line 125")
	witch.set_encounter_active(false)
	await frames(240)
	if absf(camera.fov - 60.0) > 0.1: failures += 1; print("VISIBILITY_FAIL line 128")
	current_scene.queue_free()
	await frames()
	print("LEVEL04_COMBAT_VISIBILITY_RESULT failures=%d" % failures)
	quit(1 if failures else 0)
