extends SceneTree
const PROFILE = preload("res://scripts/integration/player_profile.gd")
const PROGRESS = preload("res://scripts/integration/campaign_progress.gd")
const PLAN = preload("res://scenes/dungeon/level04/observatory_plan.gd")
var checks := 0
var failures := 0
var host: Node
var world: Node
func _initialize() -> void:
	PROFILE.override_path = "user://shutter-art-profile.cfg"
	PROGRESS.override_path = "user://shutter-art-campaign.cfg"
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
func capture(label: String) -> void:
	if not "--capture" in OS.get_cmdline_user_args(): return
	var out := OS.get_environment("GODOT_TEST_OUTPUT_DIR")
	if out.is_empty(): out = "user://shutter-art"
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(out))
	RenderingServer.force_draw()
	check(root.get_texture().get_image().save_png(out.path_join(label+".png")) == OK,"Screenshot "+label)
func go(at: Vector3) -> void:
	world.player.global_position = world.layout.room_center("H")+at
	world.player.velocity = Vector3.ZERO
	await frames(5)
	world.get_node("Camera3D").reset_follow()
	await frames(2)
func run() -> void:
	change_scene_to_file("res://scenes/dungeon/Level04Run.tscn")
	await frames(12)
	host = current_scene
	host._on_run_started()
	world = host._dungeon
	world.player._invulnerability_remaining = 100000
	root.mode = Window.MODE_WINDOWED
	root.size = Vector2i(1280,720)
	var room: Node3D = world.layout.get_node("H")
	var art: Node3D = room.get_node("ShutterTestArt")
	var light: Node3D = world.combat._sweeps.H
	check(art.find_children("*","CollisionObject3D",true,false).all(func(body): return body is StaticBody3D and (body.is_in_group("observatory_art_colliders") or body.is_in_group("observatory_fixed_structures")) and body.collision_layer == 1 and body.collision_mask == 0),"Solid decor uses world collision without adding interaction or enemy bodies")
	check(art.blades.size() == 7 and art.gears.size() == 2,"Large louver rig and precision drive gears are present")
	check(room.get_node("Deck").get_child(0).polygon == PLAN.outline("H"),"Original room floor footprint stays unchanged")
	for view: MeshInstance3D in art.turntable.get_children():
		check(view.material_overlay == light.effect,"Original damage sweep overlays every turntable surface")
	for view in art.projections.get_children():
		check(view.material_overlay == null and view.get_meta("ignore_shutter_overlay",false),"Harmless optical projection is separate from the damage sweep")
	world.combat._cleared.B = true
	world.combat._cleared.F = true
	world.puzzles.calibrated = true
	world._refresh_gates()
	await frames(70)
	await go(Vector3(0,0.05,6))
	var health: int = world.player.hp
	check(light.active and light.harmless and world.combat.active_room.is_empty(),"Original harmless test demonstration starts before combat")
	check(art.projections.visible,"Blue-white calibration effects are visible in the harmless demonstration")
	await capture("demonstration")
	await frames(360)
	check(world.combat.demo_done and world.player.hp == health,"Original demonstration completes without hurting the player")
	check(world.combat.active_room.is_empty(),"Demonstration still permits observation before crossing the trigger")
	await go(Vector3(0,0.05,1.6))
	check(world.combat.active_room == "H" and world.combat.enemy_count() == 1,"Original combat trigger still starts the raven encounter")
	check(not art.projections.visible and not art.blue_parts[0].visible,"Decorative blue-white effects turn off for actual danger phases")
	await capture("combat")
	await frames(200)
	check(light.elapsed>=light.CHOOSE and not light.harmless,"Original locked danger phase is running")
	var angle: float = art.turntable.rotation.y
	await frames(3)
	check(is_equal_approx(angle,art.turntable.rotation.y),"Rotating platform stops during locked danger phases")
	await capture("locked-sweep")
	for tick in 240:
		if world.combat._reinforced: break
		await frames(1)
	check(world.combat._reinforced and world.combat.enemy_count() >= 1,"Original announced reinforcement still arrives")
	for tick in 900:
		for enemy in world.combat._enemies.duplicate(): enemy.take_damage(999)
		if world.combat.is_clear("H"): break
		await frames(1)
	if host._story.has_pending_battle_page(): await preload("res://tests/dungeon/battle_reader_check.gd").confirm(self,host)
	await frames(75)
	check(world.combat.is_clear("H") and world.layout.passage_open("H","I") and world.layout.passage_open("H","L"),"Original clearance opens dome and darkroom routes")
	check(art.projections.visible,"Harmless calibration lighting returns after combat")
	await go(Vector3(3.4,0.05,2.2))
	check(is_equal_approx(world.get_node("Camera3D")._distance,world.get_node("Camera3D").minimum_distance),"Test field preserves configured unified camera scale")
	await capture("calibration-field")
	var map: CanvasLayer = host._hud.get_node("LevelObjective").quest_map
	check(map.open_map(),"Existing M map still opens")
	angle = art.turntable.rotation.y
	await frames(12)
	check(is_equal_approx(angle,art.turntable.rotation.y),"Mechanical art respects the game pause")
	map.close_map()
	paused = false
	root.get_node("MusicManager").stop_music()
	current_scene.queue_free()
	await frames(3)
	print("LEVEL04_SHUTTER_ART_RESULT %d checks, %d failures" % [checks,failures])
	quit(1 if failures else 0)
