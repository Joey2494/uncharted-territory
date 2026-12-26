extends SceneTree
const PROFILE = preload("res://scripts/integration/player_profile.gd")
const PROGRESS = preload("res://scripts/integration/campaign_progress.gd")
var checks := 0
var failures := 0
func _initialize() -> void:
	PROFILE.override_path = "user://camera-profile.cfg"
	PROGRESS.override_path = "user://camera-campaign.cfg"
	run.call_deferred()
func frames(n: int) -> void:
	for i in n:
		await physics_frame
		await process_frame
func check(ok: bool, message: String) -> void:
	checks += 1
	if not ok:
		failures += 1
		print("FAIL "+message)
func run() -> void:
	for path in ["res://scenes/dungeon/Level04Run.tscn","res://scenes/dungeon/Level04Practice.tscn"]:
		change_scene_to_file(path)
		await frames(12)
		var host: Node = current_scene
		if host.get_run_state() != host.RunState.PLAYING: host._on_run_started()
		host._player._invulnerability_remaining = 100000
		var camera: Camera3D = host._dungeon.get_node("Camera3D")
		for dimensions in [Vector2i(1280,720),Vector2i(1920,1080),Vector2i(640,360),Vector2i(480,800)]:
			root.size = dimensions
			host._player.global_position = Vector3(0,0.05,0)
			host._player.velocity = Vector3.ZERO
			await frames(8)
			camera.reset_follow()
			var approach_distance: float = camera._distance
			for spot in [Vector3(0,0.05,-12),Vector3(0,0.05,-17),Vector3(1,0.05,-21),Vector3(-6,0.05,-26),Vector3(6,0.05,-27)]:
				host._player.global_position = spot
				host._player.velocity = Vector3.ZERO
				await frames(5)
				camera.reset_follow()
				check(is_equal_approx(camera._distance,approach_distance),"A to B keeps scale %s %s %s: %.2f -> %.2f" % [path,dimensions,spot,approach_distance,camera._distance])
			check(host._dungeon.current_room == "B" and host._dungeon.combat.active_room == "B","Entering B still starts the real encounter")
			check(host._dungeon.layout._room_seals.has("BA") and not host._dungeon.layout._room_seals.BA.is_open(),"B combat still seals the entry")
			if "--capture" in OS.get_cmdline_user_args() and dimensions == Vector2i(1280,720):
				var out := OS.get_environment("GODOT_TEST_OUTPUT_DIR")
				if out.is_empty(): out = "user://level04-camera"
				DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(out))
				RenderingServer.force_draw()
				root.get_texture().get_image().save_png(out.path_join("B-fixed.png"))
		for frame in 90:
			if not host._player.has_meta("arrival_protection"): break
			await physics_frame
		for enemy in host._dungeon.combat._enemies.duplicate(): enemy.take_damage(999)
		await frames(2)
		if host._dungeon.after_battle.is_valid():
			await preload("res://tests/dungeon/battle_reader_check.gd").confirm(self,host)
		await frames(70)
		camera.reset_follow()
		check(host._dungeon.combat.is_clear("B") and host._dungeon.layout.passage_open("B","C"),"Clearing B still opens the onward passage")
		check(is_equal_approx(camera._distance,camera.minimum_distance),"B clearance preserves exploration scale")
		await all_rooms(host,camera)
	paused = false
	root.get_node("MusicManager").stop_music()
	current_scene.queue_free()
	await frames(3)
	print("LEVEL04_CAMERA_RESULT %d checks, %d failures" % [checks,failures])
	quit(1 if failures else 0)

func all_rooms(host: Node, camera: Camera3D) -> void:
	# Isolate the camera tour after the real B encounter checks; later encounters
	# and the ending are covered by the campaign and continuous combat tests.
	host._dungeon.set_physics_process(false)
	host._dungeon.combat.stop()
	var plan = load("res://scenes/dungeon/level04/observatory_plan.gd")
	for dimensions in [Vector2i(1280,720),Vector2i(1920,1080),Vector2i(640,360),Vector2i(480,800)]:
		root.size = dimensions
		await frames(8)
		var initial_fov: float = camera.fov
		var initial_basis: Basis = camera.global_basis
		var tour: Dictionary = {}
		for id: String in plan.CENTERS: tour[id] = plan.CENTERS[id]
		for link: String in plan.LINKS:
			tour[link] = (plan.doorway(link[0],link[1])+plan.doorway(link[1],link[0]))*0.5
		for id: String in tour:
			var at: Vector2 = tour[id]
			host._player.global_position = Vector3(at.x,0.05,at.y)
			host._player.velocity = Vector3.ZERO
			# Exercise the live frame loop without reset_follow between rooms.
			await frames(6)
			check(is_equal_approx(camera._distance,camera.minimum_distance),"Unified live camera scale "+id+" "+str(dimensions))
			check(is_equal_approx(camera.fov,initial_fov) and camera.global_basis.is_equal_approx(initial_basis),"Fixed angle and FOV "+id)
			camera.reset_follow()
			var focus: Vector3 = host._player.global_position
			focus.y = host._dungeon.global_position.y + 1.0
			check(camera._focus.is_equal_approx(focus),"Camera follows the player on the shared fixed ground plane "+id)
			check(is_equal_approx(camera._distance,camera.minimum_distance),"Reset also preserves the common scale "+id)
			if "--capture" in OS.get_cmdline_user_args() and dimensions == Vector2i(1280,720) and plan.CENTERS.has(id):
				var out := OS.get_environment("GODOT_TEST_OUTPUT_DIR")
				if out.is_empty(): out = "user://level04-camera"
				DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(out))
				RenderingServer.force_draw()
				root.get_texture().get_image().save_png(out.path_join("room-"+id+".png"))
