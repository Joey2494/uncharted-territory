extends SceneTree
const PROFILE = preload("res://scripts/integration/player_profile.gd")
const PROGRESS = preload("res://scripts/integration/campaign_progress.gd")
const PLAN = preload("res://scenes/dungeon/level04/observatory_plan.gd")
var checks := 0
var failures := 0
var host: Node
var world: Node
func _initialize() -> void:
	PROFILE.override_path = "user://counterweight-art-profile.cfg"
	PROGRESS.override_path = "user://counterweight-art-campaign.cfg"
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
	if out.is_empty(): out = "user://counterweight-art"
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(out))
	RenderingServer.force_draw()
	check(root.get_texture().get_image().save_png(out.path_join(label+".png")) == OK,"Screenshot "+label)
func go(at: Vector3) -> void:
	world.player.global_position = world.layout.room_center("D")+at
	world.player.velocity = Vector3.ZERO
	await frames(18)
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
	root.mode = Window.MODE_WINDOWED
	root.size = Vector2i(1280,720)
	var room: Node3D = world.layout.get_node("D")
	var art: Node3D = room.get_node("CounterweightWellArt")
	check(art.find_children("*","CollisionObject3D",true,false).all(func(body): return body is StaticBody3D and body.is_in_group("observatory_art_colliders") and body.collision_layer == 1 and body.collision_mask == 0),"Solid decor uses world collision without adding interaction or enemy bodies")
	check(room.get_node("Deck").get_child(0).polygon == PLAN.outline("D"),"Original floor collision remains intact below visual shaft")
	check(art.weights.size() == 2 and art.pulleys.size() == 2,"Both iron weights and drive pulleys are present")
	var cover: Node3D = art._opening_cover(room)
	check(cover != null and not cover.visible,"Flat old opening cover is replaced by real shaft depth")
	check(art.find_children("SuspendedMaintenanceDeck*","Node3D",true,false).size() == 4,"Four levels of maintenance decks are present")
	var rail_count := 0
	for body in room.get_children():
		if body is StaticBody3D and body.get_child(0) is CollisionShape3D:
			var shape: Shape3D = body.get_child(0).shape
			if shape is BoxShape3D and shape.size.is_equal_approx(Vector3(0.22,0.94,1.03)): rail_count += 1
	check(rail_count == 14,"All fourteen original shaft safety barriers remain")
	world.combat._cleared.B = true
	world._refresh_gates()
	await frames(70)
	await go(Vector3(6,0.05,0))
	check(world.combat.active_room.is_empty(),"Original entrance observation zone remains safe")
	await capture("entrance")
	await go(Vector3(3,0.05,3))
	check(world.combat.active_room == "D" and world.combat.enemy_count() == 4,"Original counterweight guards still activate")
	check(not world.use_station(&"left"),"Chain wheels stay locked during the original encounter")
	await capture("combat")
	for enemy in world.combat._enemies.duplicate(): enemy.take_damage(999)
	await frames(2)
	if world.after_battle.is_valid(): await preload("res://tests/dungeon/battle_reader_check.gd").confirm(self,host)
	await frames(75)
	check(world.combat.is_clear("D") and world.layout.passage_open("D","C"),"Original clearance reopens the route to the junction")
	await go(Vector3(-4,0.05,3.2))
	check(world.use_station(&"left") and world.combat.cage_side == -1,"Actual left wheel still moves the walkway cage left")
	await frames(8)
	var map: CanvasLayer = host._hud.get_node("LevelObjective").quest_map
	check(map.open_map(),"Existing map can pause decorated shaft")
	var paused_weight: float = art.weights[0].node.position.y
	await frames(10)
	check(is_equal_approx(paused_weight,art.weights[0].node.position.y),"Weight animation respects game pause")
	map.close_map()
	await frames(65)
	check(absf(art.weights[0].node.position.y-(art.weights[0].rest+0.75))<0.03,"Decorative iron weights respond to the authoritative chain-wheel state")
	await capture("chain-wheels")
	await go(Vector3(-4,0.05,-0.8))
	check(world.use_station(&"right") and world.combat.cage_side == 1,"Actual right wheel still moves the walkway cage right")
	await frames(120)
	check(absf(art.weights[0].node.position.y-(art.weights[0].rest-0.75))<0.03,"Weight and pulley movement follows the opposite setting")
	check(world.optional_done("D"),"Original optional completion still registers")
	await go(Vector3(0.6,0.05,4.5))
	check(is_equal_approx(world.get_node("Camera3D")._distance,15.0),"Shaft preserves the unified camera scale")
	await capture("shaft-depth")
	world.player.global_position = world.layout.room_center("A")
	await frames(3)
	check(not art._blue.visible,"Local well light switches off outside the room")
	paused = false
	root.get_node("MusicManager").stop_music()
	current_scene.queue_free()
	await frames(3)
	print("LEVEL04_COUNTERWEIGHT_ART_RESULT %d checks, %d failures" % [checks,failures])
	quit(1 if failures else 0)
