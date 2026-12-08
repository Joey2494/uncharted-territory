extends SceneTree
const PROFILE = preload("res://scripts/integration/player_profile.gd")
const PROGRESS = preload("res://scripts/integration/campaign_progress.gd")
const PLAN = preload("res://scenes/dungeon/level04/observatory_plan.gd")
var checks := 0
var failures := 0
func _initialize() -> void:
	PROFILE.override_path = "user://dome-art-profile.cfg"
	PROGRESS.override_path = "user://dome-art-progress.cfg"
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
	if out.is_empty(): out = "user://dome-art"
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(out))
	RenderingServer.force_draw()
	check(root.get_texture().get_image().save_png(out.path_join(label+".png")) == OK,"Screenshot "+label)
func run() -> void:
	change_scene_to_file("res://scenes/dungeon/Level04Run.tscn")
	await frames(12)
	var host: Node = current_scene
	host._on_run_started()
	host._player._invulnerability_remaining = 100000
	root.size = Vector2i(1280,720)
	var world: Node = host._dungeon
	var room: Node3D = world.layout.get_node("I")
	var island: StaticBody3D = room.get_node("InstrumentIsland")
	check(room.has_node("DomeArt") and island.has_node("AstronomicalEngine"),"Dome and instrument visuals are present")
	for branch: Node3D in [room.get_node("DomeArt"),island.get_node("AstronomicalEngine")]:
		check(branch.find_children("*","CollisionObject3D",true,false).all(func(body): return body is StaticBody3D and body.is_in_group("observatory_art_colliders") and body.collision_layer == 1 and body.collision_mask == 0),"Solid decor uses world collision without adding interaction or enemy bodies")
		for view in branch.find_children("*","MeshInstance3D",true,false):
			check(view.cast_shadow == GeometryInstance3D.SHADOW_CASTING_SETTING_OFF,"Decoration casts no obscuring combat shadows")
	var collider: CollisionShape3D = island.get_child(0)
	check(collider.shape is CylinderShape3D and is_equal_approx(collider.shape.radius,2.30) and is_equal_approx(collider.shape.height,1.74),"Original central cover collision is unchanged")
	check(room.get_node("Deck").get_child(0).polygon == PLAN.outline("I"),"Room footprint follows the current campaign outline")
	for id in ["B","F","H"]: world.combat._cleared[id] = true
	world.puzzles.calibrated = true
	world._refresh_gates()
	await frames(70)
	var camera: Camera3D = world.get_node("Camera3D")
	for spec in [["entrance",Vector3(0,0.05,6)],["combat",Vector3(3.5,0.05,3.5)],["north",Vector3(-4,0.05,-6)]]:
		world.player.position = world.layout.room_center("I")+spec[1]
		world.player.velocity = Vector3.ZERO
		await frames(60)
		camera.reset_follow()
		await frames(3)
		check(is_equal_approx(camera._distance,18.5),"Art preserves the unified camera scale")
		await capture(spec[0])
	check(world.combat.active_room == "I" and world.combat.enemy_count() >= 2,"Actual dome encounter still starts")
	check(not world.layout.passage_open("I","J"),"Boss gate still blocks the exit before clearance")
	var points: PackedVector3Array = camera._actor_visibility_points(camera._get_actors())
	var faded := 0
	for mesh: MeshInstance3D in get_nodes_in_group("observatory_visual_occluders"):
		check(mesh.get_meta("ignore_shutter_overlay",false) and mesh.material_overlay == null,"Roof decoration does not display damage warnings")
		var inverse := mesh.global_transform.affine_inverse()
		for point in points:
			if mesh.get_aabb().grow(0.12).intersects_segment(inverse*camera.get_camera_transform().origin,inverse*point) != null:
				check(camera._faded_meshes.has(mesh.get_instance_id()),"Decorative geometry fades when it covers an actor")
				faded += 1
				break
	print("DOME_OCCLUDERS_FADED ",faded)
	paused = false
	root.get_node("MusicManager").stop_music()
	current_scene.queue_free()
	await frames(3)
	print("LEVEL04_DOME_ART_RESULT %d checks, %d failures" % [checks,failures])
	quit(1 if failures else 0)
