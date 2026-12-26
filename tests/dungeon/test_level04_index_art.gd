extends SceneTree
const PROFILE = preload("res://scripts/integration/player_profile.gd")
const PROGRESS = preload("res://scripts/integration/campaign_progress.gd")
const PLAN = preload("res://scenes/dungeon/level04/observatory_plan.gd")
var checks := 0
var failures := 0
func _initialize() -> void:
	PROFILE.override_path = "user://index-art-profile.cfg"
	PROGRESS.override_path = "user://index-art-campaign.cfg"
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
	if out.is_empty(): out = "user://index-hall-art"
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(out))
	RenderingServer.force_draw()
	check(root.get_texture().get_image().save_png(out.path_join(label+".png")) == OK,"Screenshot "+label)
func run() -> void:
	change_scene_to_file("res://scenes/dungeon/Level04Run.tscn")
	await frames(12)
	var host: Node = current_scene
	host._on_run_started()
	host._player._invulnerability_remaining = 100000
	root.mode = Window.MODE_WINDOWED
	root.size = Vector2i(1280,720)
	var world: Node = host._dungeon
	var room: Node3D = world.layout.get_node("C")
	var art: Node3D = room.get_node("IndexHallArt")
	check(art.rotors.size() == 4,"Central dial and three precision gears are present")
	check(art.find_children("*","CollisionObject3D",true,false).all(func(body): return body is StaticBody3D and (body.is_in_group("observatory_art_colliders") or body.is_in_group("observatory_fixed_structures")) and body.collision_layer == 1 and body.collision_mask == 0),"Solid decor uses world collision without adding interaction or enemy bodies")
	check(room.get_node("Deck").get_child(0).polygon == PLAN.outline("C"),"Original asymmetric floor outline is retained")
	world.combat._cleared.B = true
	world._refresh_gates()
	await frames(70)
	var camera: Camera3D = world.get_node("Camera3D")
	for spec in [["entrance",Vector3(0,0.05,4.7)],["control-hall",Vector3(0,0.05,0.8)],["western-branch",Vector3(-5.5,0.05,0)]]:
		world.player.global_position = world.layout.room_center("C")+spec[1]
		world.player.velocity = Vector3.ZERO
		await frames(20)
		camera.reset_follow()
		await frames(3)
		check(world.current_room == "C" and world.combat.active_room.is_empty(),"Arrival remains the original non-combat junction")
		check(is_equal_approx(camera._distance,camera.minimum_distance),"Index hall retains configured unified camera scale")
		await capture(spec[0])
	for neighbor: String in ["B","D","E","F"]:
		check(world.layout.passage_open("C",neighbor),"Original passage stays open toward "+neighbor)
		var doorway: Vector2 = PLAN.doorway("C",neighbor)-PLAN.CENTERS.C
		var from: Vector3 = world.layout.room_center("C")+Vector3(doorway.x,0.8,doorway.y)*0.85
		var to: Vector3 = world.layout.room_center("C")+Vector3(0,0.8,-0.75)
		var query := PhysicsRayQueryParameters3D.create(from,to,1,[world.player.get_rid()])
		check(world.get_world_3d().direct_space_state.intersect_ray(query).is_empty(),"Decorations leave the interior route clear from "+neighbor)
	var angle: float = art.rotors[0].node.rotation.y
	await frames(30)
	check(not is_equal_approx(angle,art.rotors[0].node.rotation.y),"Central dial rotates during gameplay")
	var quest_map: CanvasLayer = host._hud.get_node("LevelObjective").quest_map
	check(quest_map.open_map(),"Original M map opens in decorated hall")
	angle = art.rotors[0].node.rotation.y
	await frames(15)
	check(is_equal_approx(angle,art.rotors[0].node.rotation.y),"Mechanical animation pauses with the game")
	quest_map.close_map()
	await frames(10)
	check(not is_equal_approx(angle,art.rotors[0].node.rotation.y),"Animation resumes after closing map")
	paused = false
	root.get_node("MusicManager").stop_music()
	current_scene.queue_free()
	await frames(3)
	print("LEVEL04_INDEX_ART_RESULT %d checks, %d failures" % [checks,failures])
	quit(1 if failures else 0)
