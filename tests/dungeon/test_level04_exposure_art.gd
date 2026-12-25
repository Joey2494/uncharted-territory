extends SceneTree
const PROFILE = preload("res://scripts/integration/player_profile.gd")
const PROGRESS = preload("res://scripts/integration/campaign_progress.gd")
const PLAN = preload("res://scenes/dungeon/level04/observatory_plan.gd")
var checks := 0
var failures := 0
var host: Node
var world: Node
func _initialize() -> void:
	PROFILE.override_path = "user://exposure-art-profile.cfg"
	PROGRESS.override_path = "user://exposure-art-campaign.cfg"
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
	if out.is_empty(): out = "user://exposure-art"
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(out))
	RenderingServer.force_draw()
	check(root.get_texture().get_image().save_png(out.path_join(label+".png")) == OK,"Screenshot "+label)
func go(local: Vector3) -> void:
	world.player.global_position = world.layout.room_center("E")+local
	world.player.velocity = Vector3.ZERO
	await frames(8)
	for frame in 90:
		if not world.player.has_meta("arrival_protection"): break
		await physics_frame
	world.get_node("Camera3D").reset_follow()
	await frames(3)
func use(id: String) -> void:
	var station: Node3D = world.get_node("Stations/"+id)
	world.player.global_position = station.global_position+Vector3(1.1,0.05,0.6)
	world.player.velocity = Vector3.ZERO
	await frames(6)
	check(station.can_interact(world.player) and host._items.try_interact_nearest(),"Actual nearest E interaction reaches "+id)
	await frames(3)
func run() -> void:
	change_scene_to_file("res://scenes/dungeon/Level04Run.tscn")
	await frames(12)
	host = current_scene
	host._on_run_started()
	world = host._dungeon
	world.player._invulnerability_remaining = 100000
	root.mode = Window.MODE_WINDOWED
	root.size = Vector2i(1280,720)
	var art: Node3D = world.layout.get_node("E/ExposureArchiveArt")
	check(art.cabinets.size() == 4 and art.exposure_units.size() == 3,"Archive has cabinet banks and a row of exposure instruments")
	check(art.find_children("*","CollisionObject3D",true,false).all(func(body): return body is StaticBody3D and body.is_in_group("observatory_art_colliders") and body.collision_layer == 1 and body.collision_mask == 0),"Solid decor uses world collision without adding interaction or enemy bodies")
	check(world.layout.get_node("E/Deck").get_child(0).polygon == PLAN.outline("E"),"Original floor outline is preserved")
	check(world.get_node("Stations/p_dial").global_position == world.layout.room_center("E")+Vector3(-2.5,0,2.6),"Actual exposure wheel location is unchanged")
	check(world.get_node("Stations/p_safe").global_position == world.layout.room_center("E")+Vector3(2.7,0,-2),"Actual safe location is unchanged")
	check(world.puzzles.hood.has_node("HingedSafeTrim"),"Safe trim follows the original opening hood")
	world.combat._cleared.B = true
	world._refresh_gates()
	await frames(70)
	await go(Vector3(0,0.05,3.6))
	await capture("archive-entrance")
	for phase in 3:
		await use("p_dial")
		if phase>0: world.puzzles.operate(&"turn")
		check(world.puzzles.exposure == phase,"Original wheel selects the correct phase")
		for i in 3:
			var constellation: Node3D = world.puzzles.phase_displays[i]
			check(constellation.visible == (i == phase),"Only the original selected phase is illuminated")
			check(constellation.get_child_count() == 10,"每张底片有定位缺口和九个冲孔")
			var lit: Array[int] = []
			for cell in range(1,10):
				var bulb: MeshInstance3D = constellation.get_child(cell)
				if bulb.material_override.emission_enabled: lit.append(cell)
			check(lit == world.puzzles.STAR_CELLS[i],"墙上亮孔必须和曝光轮的交接星一致")
		world.puzzles.operate(&"close")
		await frames(60)
	check(absf(angle_difference(art.index_collar.rotation.y,float(world.puzzles.exposure)*TAU/3))<0.05,"Decorative collar follows the real exposure state")
	await go(Vector3(0,0.05,0.8))
	await capture("observation-records")
	await use("p_safe")
	world.puzzles.operate(&"digit",0,1)
	world.puzzles.operate(&"submit")
	check(not world.puzzles.calibrated and not world.layout.passage_open("E","F"),"Wrong reading still keeps the northern passage locked")
	world.puzzles.operate(&"close")
	await use("p_safe")
	check(world.puzzles.digits == [1,0,0],"Original safe preserves unfinished dial settings")
	world.puzzles.operate(&"digit",0,1)
	world.puzzles.operate(&"digit",1,9)
	world.puzzles.operate(&"digit",2,8)
	world.puzzles.operate(&"submit")
	await frames(75)
	check(world.puzzles.calibrated and world.layout.passage_open("E","F") and not world.layout.passage_open("E","K"),"Exposure opens the bridge. The ledger still guards the mirror room.")
	check(is_equal_approx(world.puzzles.hood.rotation.y,-1.1),"Original safe opening animation remains intact")
	await go(Vector3(1.5,0.05,2.0))
	check(is_equal_approx(world.get_node("Camera3D")._distance,15.0),"Archive preserves unified camera scale")
	await capture("archive-calibrated")
	paused = false
	root.get_node("MusicManager").stop_music()
	current_scene.queue_free()
	await frames(3)
	print("LEVEL04_EXPOSURE_ART_RESULT %d checks, %d failures" % [checks,failures])
	quit(1 if failures else 0)
