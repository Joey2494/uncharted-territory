extends SceneTree
const PROFILE = preload("res://scripts/integration/player_profile.gd")
const PROGRESS = preload("res://scripts/integration/campaign_progress.gd")
const PLAN = preload("res://scenes/dungeon/level04/observatory_plan.gd")
var checks := 0
var failures := 0
var world: Node
var host: Node

func _initialize() -> void:
	PROFILE.override_path = "user://loading-art-profile.cfg"
	PROGRESS.override_path = "user://loading-art-campaign.cfg"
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
	if out.is_empty(): out = "user://loading-art"
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(out))
	RenderingServer.force_draw()
	check(root.get_texture().get_image().save_png(out.path_join(label+".png")) == OK,"Screenshot "+label)
func go(at: Vector3) -> void:
	world.player.global_position = world.layout.room_center("B")+at
	world.player.velocity = Vector3.ZERO
	await frames(8)
	for frame in 90:
		if not world.player.has_meta("arrival_protection"): break
		await physics_frame
	world.get_node("Camera3D").reset_follow()
	await frames(3)
func ray(a: Vector3, b: Vector3) -> Dictionary:
	var center: Vector3 = world.layout.room_center("B")
	return world.get_world_3d().direct_space_state.intersect_ray(PhysicsRayQueryParameters3D.create(center+a,center+b,1,[world.player.get_rid()]))
func run() -> void:
	change_scene_to_file("res://scenes/dungeon/Level04Run.tscn")
	await frames(12)
	host = current_scene
	host._on_run_started()
	world = host._dungeon
	world.player._invulnerability_remaining = 100000
	root.mode = Window.MODE_WINDOWED
	root.size = Vector2i(1280,720)
	var room: Node3D = world.layout.get_node("B")
	var art: Node3D = room.get_node("LoadingWorkshopArt")
	check(art.find_children("*","CollisionObject3D",true,false).all(func(body): return body is StaticBody3D and body.is_in_group("observatory_art_colliders") and body.collision_layer == 1 and body.collision_mask == 0),"Solid decor uses world collision without adding interaction or enemy bodies")
	check(room.get_node("Deck").get_child(0).polygon == PLAN.outline("B"),"Original asymmetric loading yard floor is retained")
	check(art.find_children("GearedHoistPulley*","Node3D",true,false).size() == 3,"Three hoist pulleys are present")
	check(not ray(Vector3(4,0.8,3),Vector3(4,0.8,-1)).is_empty(),"Original stone tower remains physical cover")
	await go(Vector3(0,0.05,6.0))
	check(world.current_room == "B" and world.combat.active_room.is_empty(),"South entrance retains its original safe approach")
	check(not world.layout.passage_open("B","C"),"North gate stays locked before the encounter")
	await capture("loading-entrance")
	await go(Vector3(0,0.05,3.3))
	check(world.combat.active_room == "B" and world.combat.enemy_count() == 4,"Crossing the original line still starts the four-guard encounter")
	check(world.combat._enemies.filter(func(e): return e.enemy_id == "dawn_shade").size() == 2,"Both original dawn shades remain in the mixed roster")
	check(not world.layout.passage_open("A","B") and not world.layout.passage_open("B","C"),"Both real room exits seal during the encounter")
	check(is_equal_approx(world.get_node("Camera3D")._distance,15.0),"Combat retains the unified camera scale")
	await capture("loading-workshop")
	var crates := get_nodes_in_group("breakable_cover").filter(func(c): return is_instance_valid(c) and world.layout.room_at(c.global_position) == "B")
	check(crates.size() == 2,"Both original central breakable crates remain present")
	for crate in crates:
		crate.take_damage(1)
		crate.take_damage(1)
		check(crate.hits_left == 1 and crate.collision_layer != 0,"Original crates retain three-hit durability")
		check(crate.take_damage(1) and crate.collision_layer == 0 and not crate.visible,"Destroying a crate removes its actual obstruction")
	await frames(3)
	check(ray(Vector3(0,0.8,6.5),Vector3(0,0.8,-6.5)).is_empty(),"Central approach remains clear after breaking the original crates")
	var map: CanvasLayer = host._hud.get_node("LevelObjective").quest_map
	check(map.open_map() and paused,"Existing M map remains available during the encounter")
	map.close_map()
	for enemy in world.combat._enemies.duplicate(): enemy.take_damage(999)
	await frames(2)
	if world.after_battle.is_valid(): await preload("res://tests/dungeon/battle_reader_check.gd").confirm(self,host)
	await frames(80)
	check(world.combat.is_clear("B") and world.layout.passage_open("B","C"),"Clearing the real guards still opens the north progression gate")
	for point in [Vector3(-6,0.8,1),Vector3(6,0.8,-1)]:
		check(ray(point+Vector3(-0.7,0,0),point+Vector3(0.7,0,0)).is_empty(),"Original guard area remains free of new solid objects")
	await go(Vector3(0,0.05,2.2))
	await capture("loading-cleared")
	await go(Vector3(-3.3,0.05,-2.3))
	await capture("measurement-area")
	check(is_equal_approx(world.get_node("Camera3D")._distance,15.0),"Moving to the measurement station does not zoom the camera")
	paused = false
	root.get_node("MusicManager").stop_music()
	current_scene.queue_free()
	await frames(3)
	print("LEVEL04_LOADING_ART_RESULT %d checks, %d failures" % [checks,failures])
	quit(1 if failures else 0)
