extends SceneTree
const PROFILE = preload("res://scripts/integration/player_profile.gd")
const PROGRESS = preload("res://scripts/integration/campaign_progress.gd")
const PLAN = preload("res://scenes/dungeon/level04/observatory_plan.gd")
var checks := 0
var failures := 0
var world: Node
func _initialize() -> void:
	PROFILE.override_path = "user://arrival-art-profile.cfg"
	PROGRESS.override_path = "user://arrival-art-campaign.cfg"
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
func go(at: Vector3) -> void:
	world.player.global_position = at
	world.player.velocity = Vector3.ZERO
	await frames(8)
	world.get_node("Camera3D").reset_follow()
	await frames(3)
func capture(label: String) -> void:
	if not "--capture" in OS.get_cmdline_user_args(): return
	var out := OS.get_environment("GODOT_TEST_OUTPUT_DIR")
	if out.is_empty(): out = "user://arrival-art"
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(out))
	RenderingServer.force_draw()
	check(root.get_texture().get_image().save_png(out.path_join(label+".png")) == OK,"Screenshot "+label)
func run() -> void:
	change_scene_to_file("res://scenes/dungeon/Level04Run.tscn")
	await frames(12)
	var host: Node = current_scene
	host._on_run_started()
	world = host._dungeon
	world.player._invulnerability_remaining = 100000
	root.mode = Window.MODE_WINDOWED
	root.size = Vector2i(1280,720)
	await frames(75)
	var art: Node3D = world.layout.get_node("A/ArrivalArt")
	check(art.find_children("*","CollisionObject3D",true,false).all(func(body): return body is StaticBody3D and body.is_in_group("observatory_art_colliders") and body.collision_layer == 1 and body.collision_mask == 0),"Solid decor uses world collision without adding interaction or enemy bodies")
	check(world.layout.get_node("A/Deck").get_child(0).polygon == PLAN.outline("A"),"Arrival retains its original tapered floor footprint")
	check(world.current_room == "A" and world.player.global_position.distance_to(Vector3(0,0,2)) < 0.12,"Actual run still spawns at the original safe arrival point")
	check(world.combat.active_room.is_empty() and world.combat.enemy_count() == 0,"Arrival stays a safe non-combat room")
	check(is_equal_approx(world.get_node("Camera3D")._distance,18.5),"Spawn uses the unified camera scale")
	await capture("arrival-spawn")
	var crates := get_nodes_in_group("breakable_cover").filter(func(c): return world.layout.room_at(c.global_position) == "A")
	check(crates.size() == 1,"Original arrival practice crate is retained")
	var crate: StaticBody3D = crates[0]
	await go(crate.global_position+Vector3(0,0.06,1.61))
	world.player.visuals.rotation.y = 0.0
	check(world.player.get_node("MeleeAttack").try_attack(),"Original sword attack starts beside the welcome mechanism")
	await frames(35)
	check(crate.hits_left == 2,"Sword still reaches the original crate past decorative equipment")
	var weapons: Node = world.player.get_node("WeaponLoadout")
	check(weapons.try_switch(),"Original weapon switch remains available")
	await frames(14)
	check(weapons.try_attack(),"Original wand projectile fires in the decorated arrival room")
	await frames(25)
	check(crate.hits_left == 1,"Wand projectile still reaches original crate")
	await go(Vector3(1.45,0.05,0.7))
	await capture("arrival-hub")
	check(world.layout.passage_open("A","B"),"North passage remains initially open")
	# Leave the real 0.4 m capsule clear of the original bridge side rails.
	for x: float in [-1.8,0,1.8]:
		await go(Vector3(x,0.05,-2.9))
		var blocked := false
		for n in 15:
			if world.player.move_and_collide(Vector3(0,0,-0.20)):
				blocked = true
				break
			await frames(1)
		check(not blocked and world.player.global_position.z < -5.8,"Real player capsule passes beneath the arch at x="+str(x))
	await go(Vector3(0,0.05,-2.1))
	await capture("entrance-arch")
	var map: CanvasLayer = host._hud.get_node("LevelObjective").quest_map
	check(map.open_map() and paused,"Existing M map opens at the new entrance")
	map.close_map()
	await go(Vector3(0,0.05,-18.0))
	check(world.current_room == "B" and world.combat.active_room.is_empty(),"Arrival still leads into the original loading yard safe approach")
	check(is_equal_approx(world.get_node("Camera3D")._distance,18.5),"Leaving arrival does not change camera scale")
	paused = false
	root.get_node("MusicManager").stop_music()
	current_scene.queue_free()
	await frames(3)
	print("LEVEL04_ARRIVAL_ART_RESULT %d checks, %d failures" % [checks,failures])
	quit(1 if failures else 0)
