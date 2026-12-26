extends SceneTree
const PROFILE = preload("res://scripts/integration/player_profile.gd")
const PROGRESS = preload("res://scripts/integration/campaign_progress.gd")
var checks := 0
var failures := 0
var host: Node
var world: Node
func _initialize() -> void:
	PROFILE.override_path = "user://walkway-art-profile.cfg"
	PROGRESS.override_path = "user://walkway-art-progress.cfg"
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
	if out.is_empty(): out = "user://walkway-art"
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(out))
	RenderingServer.force_draw()
	check(root.get_texture().get_image().save_png(out.path_join(label+".png")) == OK,"Screenshot "+label)
func go(local: Vector3) -> void:
	world.player.global_position = world.layout.room_center("F")+local
	world.player.velocity = Vector3.ZERO
	await frames(8)
	for frame in 90:
		if not world.player.has_meta("arrival_protection"): break
		await physics_frame
	world.get_node("Camera3D").reset_follow()
	await frames(3)
func run() -> void:
	change_scene_to_file("res://scenes/dungeon/Level04Run.tscn")
	await frames(12)
	host = current_scene
	host._on_run_started()
	world = host._dungeon
	world.player._invulnerability_remaining = 100000
	root.size = Vector2i(1280,720)
	var art: Node3D = world.layout.get_node("F/WalkwayArt")
	check(art.find_children("*","CollisionObject3D",true,false).all(func(body): return body is StaticBody3D and body.is_in_group("observatory_art_colliders") and body.collision_layer == 1 and body.collision_mask == 0),"Solid decor uses world collision without adding interaction or enemy bodies")
	check(art.glass_surfaces.size() == 6,"Room and all five connecting bridges have glass surfaces")
	check(art.dressed_rails.size()>12,"Original perimeter and connecting bridge railings receive brass details")
	for body: StaticBody3D in art.dressed_rails:
		var collision: CollisionShape3D = body.get_child(0)
		check(not collision.disabled and is_equal_approx(collision.shape.size.x,0.30) and is_equal_approx(collision.shape.size.y,1.5),"Original rail collider stays enabled")
		check(body.has_node("CarvedBrassRail") and body.get_node("CarvedBrassRail").find_children("*","CollisionShape3D",true,false).is_empty(),"Brass rail detail does not add blockers")
	var deck: StaticBody3D = world.layout.get_node("F/Deck")
	for x: float in [-3.8,3.8]:
		for z: float in [-3.3,0.4,4.4]:
			var at: Vector3 = world.layout.room_center("F")+Vector3(x,0,z)
			var query := PhysicsRayQueryParameters3D.create(at+Vector3.UP*0.3,at-Vector3.UP,1,[world.player.get_rid()])
			var hit: Dictionary = world.get_world_3d().direct_space_state.intersect_ray(query)
			check(not hit.is_empty() and hit.collider == deck,"Transparent prism lane retains solid original floor")
	world.combat._cleared.B = true
	world.combat._cleared.D = true
	world.puzzles.calibrated = true
	world._refresh_gates()
	await frames(70)
	check(world.use_station(&"left") and world.combat.cage_side == -1,"Original left chain wheel still positions the cage")
	check(world.use_station(&"right") and world.combat.cage_side == 1,"Original right chain wheel still positions the cage")
	check(world.use_station(&"left"),"Restore left cage for actual encounter")
	await go(Vector3(-3.8,0.05,5.7))
	await capture("entrance")
	await go(Vector3(-3.8,0.05,0.4))
	check(world.combat.active_room == "F" and world.combat.enemy_count() == 2,"Actual walkway encounter begins with original guards")
	check(not world.layout.passage_open("E","F"),"Original combat entry seal remains effective")
	check(is_equal_approx(world.get_node("Camera3D")._distance,15.0),"Walkway retains the unified player camera")
	await capture("combat")
	for enemy in world.combat._enemies.duplicate(): enemy.take_damage(999)
	await frames(120)
	check(world.combat._reinforced and world.combat.enemy_count() == 1,"Original announced reinforcement still enters the walkway")
	await capture("reinforcement")
	for enemy in world.combat._enemies.duplicate(): enemy.take_damage(999)
	await frames(2)
	if world.after_battle.is_valid(): await preload("res://tests/dungeon/battle_reader_check.gd").confirm(self,host)
	await frames(75)
	check(world.combat.is_clear("F") and world.layout.passage_open("F","H") and world.layout.passage_open("F","G"),"Actual clearance still opens main and optional passages")
	await go(Vector3(4.6,0.05,-1.0))
	await capture("cleared")
	paused = false
	root.get_node("MusicManager").stop_music()
	current_scene.queue_free()
	await frames(3)
	print("LEVEL04_WALKWAY_ART_RESULT %d checks, %d failures" % [checks,failures])
	quit(1 if failures else 0)
