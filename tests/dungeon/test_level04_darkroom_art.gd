extends SceneTree
const PROFILE = preload("res://scripts/integration/player_profile.gd")
const PROGRESS = preload("res://scripts/integration/campaign_progress.gd")
const PLAN = preload("res://scenes/dungeon/level04/observatory_plan.gd")
var checks := 0
var failures := 0
var host: Node
var world: Node
func _initialize() -> void:
	PROFILE.override_path = "user://darkroom-art-profile.cfg"
	PROGRESS.override_path = "user://darkroom-art-campaign.cfg"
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
	if out.is_empty(): out = "user://darkroom-art"
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(out))
	RenderingServer.force_draw()
	check(root.get_texture().get_image().save_png(out.path_join(label+".png")) == OK,"Screenshot "+label)
func go(local: Vector3) -> void:
	world.player.global_position = world.layout.room_center("L")+local
	world.player.velocity = Vector3.ZERO
	await frames(10)
	world.get_node("Camera3D").reset_follow()
	await frames(3)
func use(id: String) -> void:
	var station: Node3D = world.get_node("Stations/"+id)
	world.player.global_position = station.global_position+Vector3(1.1,0.05,0.6)
	world.player.velocity = Vector3.ZERO
	await frames(6)
	check(station.can_interact(world.player) and host._items.try_interact_nearest(),"Nearest E interaction still operates "+id)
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
	var room: Node3D = world.layout.get_node("L")
	var art: Node3D = room.get_node("NightDarkroomArt")
	check(art.racks.size() == 2 and art.hanging_films.size() == 8,"Paired developing racks carry eight abstract translucent negatives")
	check(art.find_children("*","CollisionObject3D",true,false).all(func(body): return body is StaticBody3D and body.is_in_group("observatory_art_colliders") and body.collision_layer == 1 and body.collision_mask == 0),"Solid decor uses world collision without adding interaction or enemy bodies")
	check(room.get_node("Deck").get_child(0).polygon == PLAN.outline("L"),"Original floor footprint is preserved")
	for id in ["p_lightbox","p_print"]:
		var station: Node3D = world.get_node("Stations/"+id)
		check(station.get_node("Body").get_child(0).shape.size == Vector3(0.86,0.54,0.86),"Original station body collision remains unchanged")
	check(world.puzzles.find_children("*","Sprite3D",true,false).size() == 3,"No extra photographic clues are added")
	for i in 3:
		var expected: Vector3 = world.layout.room_center("L")+Vector3((i-1)*3.35,1.23,-4.41)
		var matching := false
		for photo: Sprite3D in world.puzzles.find_children("*","Sprite3D",true,false):
			if photo.global_position.is_equal_approx(expected) and photo.frame == i and photo.texture == world.puzzles.PHOTO: matching = true
		check(matching,"Original photographic clue and atlas frame are retained")
	for film: MeshInstance3D in art.hanging_films:
		check(film.cast_shadow == GeometryInstance3D.SHADOW_CASTING_SETTING_OFF,"Decorative film casts no shadows over photographs")
	for id in ["B","F","H"]: world.combat._cleared[id] = true
	world.puzzles.calibrated = true
	world._refresh_gates()
	await frames(75)
	check(world.layout.passage_open("H","L"),"Original darkroom entrance still opens")
	await go(Vector3(-1.2,0.05,3.5))
	await capture("darkroom-entrance")
	await use("p_negative")
	check(paused and world.puzzles.display == &"p_negative","Original photo inspection still opens its modal")
	world.puzzles.operate(&"close")
	await use("p_lightbox")
	world.puzzles.operate(&"select_mode")
	world.puzzles.operate(&"cabinet_slot", world.puzzles.cabinet.POSITIONS.find("丙4"))
	world.puzzles.operate(&"cabinet_submit")
	check(world.puzzles.display == &"p_lightbox", "Finding the archive negative unlocks the slides")
	world.puzzles.operate(&"plate",0,-1)
	world.puzzles.operate(&"plate",1,1)
	check(not world.puzzles.film_developed and not world.puzzles.available(&"p_print"),"Incomplete alignment never reveals the developed print")
	world.puzzles.operate(&"undo")
	check(world.puzzles.plates == [0,0,0],"Original undo restores the previous plate arrangement")
	world.puzzles.operate(&"close")
	await use("p_lightbox")
	check(world.puzzles.plates == [0,0,0],"Leaving and revisiting preserves plate settings")
	world.puzzles.operate(&"plate",1,1)
	world.puzzles.operate(&"plate",2,2)
	world.puzzles.operate(&"film_submit")
	check(world.puzzles.film_developed and world.puzzles.print_sprite.visible,"Actual plate solution reveals the original print")
	world.puzzles.operate(&"close")
	await go(Vector3(1.4,0.05,3.0))
	await capture("developed-print")
	var gold: int = world.inventory.gold
	await use("p_print")
	check(world.puzzles.film_claimed and world.optional_done("L") and not world.puzzles.print_sprite.visible,"Original one-time print collection still completes the side story")
	check(not world.use_station(&"p_print") and world.inventory.gold == gold,"Repeated collection stays blocked and adds no gold")
	check(world.puzzles.window_photo.frame == 3,"Original lift-window ending photograph still updates")
	await go(Vector3(2.0,0.05,-0.8))
	check(is_equal_approx(world.get_node("Camera3D")._distance,15.0),"Darkroom preserves unified camera scale")
	await capture("night-workshop")
	world.player.global_position = world.layout.room_center("A")
	await frames(3)
	for light: OmniLight3D in art.local_lights: check(not light.visible,"Local darkroom lighting switches off at distance")
	paused = false
	root.get_node("MusicManager").stop_music()
	current_scene.queue_free()
	await frames(3)
	print("LEVEL04_DARKROOM_ART_RESULT %d checks, %d failures" % [checks,failures])
	quit(1 if failures else 0)
