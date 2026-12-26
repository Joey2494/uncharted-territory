extends SceneTree
const PROFILE = preload("res://scripts/integration/player_profile.gd")
const PROGRESS = preload("res://scripts/integration/campaign_progress.gd")
const PLAN = preload("res://scenes/dungeon/level04/observatory_plan.gd")
const ITEMS = preload("res://data/item_catalog.gd")
var checks := 0
var failures := 0
var host: Node
var world: Node
func _initialize() -> void:
	PROFILE.override_path = "user://mail-art-profile.cfg"
	PROGRESS.override_path = "user://mail-art-campaign.cfg"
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
	if out.is_empty(): out = "user://mail-art"
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(out))
	RenderingServer.force_draw()
	check(root.get_texture().get_image().save_png(out.path_join(label+".png")) == OK,"Screenshot "+label)
func go(local: Vector3) -> void:
	world.player.global_position = world.layout.room_center("G")+local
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
	for frame in 90:
		if not world.player.has_meta("arrival_protection"): break
		await physics_frame
	check(station.can_interact(world.player) and host._items.try_interact_nearest(),"Nearest E interaction still operates "+id)
	await frames(3)
func boot() -> void:
	change_scene_to_file("res://scenes/dungeon/Level04Run.tscn")
	await frames(12)
	host = current_scene
	host._on_run_started()
	world = host._dungeon
	world.player._invulnerability_remaining = 100000
	root.mode = Window.MODE_WINDOWED
	root.size = Vector2i(1280,720)
	for id in ["B","F","H"]: world.combat._cleared[id] = true
	world.puzzles.calibrated = true
	world._refresh_gates()
	await frames(75)
func run() -> void:
	await boot()
	var room: Node3D = world.layout.get_node("G")
	var art: Node3D = room.get_node("MailMaintenanceArt")
	check(art.find_children("*","CollisionObject3D",true,false).all(func(body): return body is StaticBody3D and body.is_in_group("observatory_art_colliders") and body.collision_layer == 1 and body.collision_mask == 0),"Solid decor uses world collision without adding interaction or enemy bodies")
	check(room.get_node("Deck").get_child(0).polygon == PLAN.outline("G"),"Original floor footprint remains unchanged")
	check(art.hooks.size() == 1 and art.drive_gears.size() == 3,"Suspended hook and three drive gears are present")
	check(world.mail.route == PackedVector3Array([world.layout.room_center("G")+Vector3(0,2.2,-1.5),world.layout.room_center("G")+Vector3(0,2.6,-9),world.layout.room_center("H")+Vector3(-5,2.6,4),world.layout.room_center("H")+Vector3(-5,2.6,-4),world.layout.room_center("I")+Vector3(3,2.2,7.4)]),"Exact original five-point transport route is retained")
	await go(Vector3(4.3,0.05,1.0))
	check(is_equal_approx(world.get_node("Camera3D")._distance,15.0),"Workshop preserves unified camera scale")
	await capture("workshop-entrance")
	await go(Vector3(0,0.05,3.3))
	await capture("rail-maintenance")
	var energy: int = world.inventory.get_count(ITEMS.ENERGY_POTION)
	var guards: int = world.inventory.get_count(ITEMS.GUARD_RUNE)
	var cards: int = world.inventory.get_count(ITEMS.REVIVAL_CARD)
	await use("mail_send")
	check(world.mail.state == world.mail.State.TRAVELLING and not world.mail.available(&"mail_take"),"Sending still excludes immediate pickup")
	check(world.inventory.get_count(ITEMS.ENERGY_POTION) == energy and world.inventory.get_count(ITEMS.REVIVAL_CARD) == cards,"Sending does not grant the delivery reward early")
	await frames(18)
	await capture("cart-departure")
	var map: CanvasLayer = host._hud.get_node("LevelObjective").quest_map
	check(map.open_map(),"Original M map can pause transport")
	var position: Vector3 = world.mail.cart.position
	var gear: Quaternion = art.drive_gears[0].node.quaternion
	await frames(15)
	check(position.is_equal_approx(world.mail.cart.position) and gear.is_equal_approx(art.drive_gears[0].node.quaternion),"Cart and decorative drive both stop during pause")
	map.close_map()
	for tick in 600:
		if world.mail.segment == 2: break
		await frames(1)
	check(world.mail.segment == 2 and world.mail.state == world.mail.State.TRAVELLING,"Original H observation checkpoint still stops transport")
	position = world.mail.cart.position
	await frames(12)
	check(position.is_equal_approx(world.mail.cart.position),"Cart does not bypass the unvisited checkpoint")
	world.player.global_position = world.layout.room_center("H")+Vector3(0,0.05,6)
	world.player.velocity = Vector3.ZERO
	await frames(4)
	for frame in 90:
		if not world.player.has_meta("arrival_protection"): break
		await physics_frame
	for tick in 480:
		if world.mail.state == world.mail.State.ARRIVED: break
		await frames(1)
	check(world.mail.state == world.mail.State.ARRIVED and world.mail.cart.position.is_equal_approx(world.mail.route[-1]),"Actual cart reaches the original dome delivery point")
	await use("mail_receive")
	check(world.mail.state == world.mail.State.RECEIVED and not world.mail.cargo.visible,"Actual receipt hides only the original cargo")
	check(world.inventory.get_count(ITEMS.REVIVAL_CARD) == cards+1 and world.inventory.get_count(ITEMS.ENERGY_POTION) == energy and world.inventory.get_count(ITEMS.GUARD_RUNE) == guards,"Delivery trades the local supply bundle for exactly one revival card")
	check(not world.use_station(&"mail_receive"),"Repeated delivery receipt stays blocked")
	await boot()
	energy = world.inventory.get_count(ITEMS.ENERGY_POTION)
	guards = world.inventory.get_count(ITEMS.GUARD_RUNE)
	cards = world.inventory.get_count(ITEMS.REVIVAL_CARD)
	var health: int = world.inventory.get_count(ITEMS.HEALTH_POTION)
	var attacks: int = world.inventory.get_count(ITEMS.ATTACK_RUNE)
	await use("mail_take")
	check(world.mail.state == world.mail.State.TAKEN and not world.mail.cargo.visible,"Immediate pickup still takes the original cargo")
	check(world.inventory.get_count(ITEMS.ENERGY_POTION) == energy+2 and world.inventory.get_count(ITEMS.HEALTH_POTION) == health+3,"Immediate pickup grants three health and two energy potions")
	check(world.inventory.get_count(ITEMS.ATTACK_RUNE) == attacks+10 and world.inventory.get_count(ITEMS.GUARD_RUNE) == guards+10,"Immediate pickup grants ten of each rune")
	check(world.inventory.get_count(ITEMS.REVIVAL_CARD) == cards and not world.use_station(&"mail_send"),"Immediate pickup excludes the revival card and blocks later dispatch")
	paused = false
	root.get_node("MusicManager").stop_music()
	current_scene.queue_free()
	await frames(3)
	print("LEVEL04_MAIL_ART_RESULT %d checks, %d failures" % [checks,failures])
	quit(1 if failures else 0)
