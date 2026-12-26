extends SceneTree
const PROFILE = preload("res://scripts/integration/player_profile.gd")
const PROGRESS = preload("res://scripts/integration/campaign_progress.gd")
var checks := 0
var failures := 0
var host: Node
var world: Node
func _initialize() -> void:
	PROFILE.override_path = "user://mirror-art-profile.cfg"
	PROGRESS.override_path = "user://mirror-art-campaign.cfg"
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
func use(id: StringName) -> void:
	world.player.global_position = world.get_node("Stations/"+String(id)).global_position+Vector3(1,0.05,0)
	world.player.velocity = Vector3.ZERO
	await frames(4)
	check(world.use_station(id),"Actual station still operates: "+String(id))
	await frames(4)
func capture(label: String) -> void:
	if not "--capture" in OS.get_cmdline_user_args(): return
	var out := OS.get_environment("GODOT_TEST_OUTPUT_DIR")
	if out.is_empty(): out = "user://mirror-art"
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(out))
	RenderingServer.force_draw()
	check(root.get_texture().get_image().save_png(out.path_join(label+".png")) == OK,"Screenshot "+label)
func run() -> void:
	change_scene_to_file("res://scenes/dungeon/Level04Run.tscn")
	await frames(12)
	host = current_scene
	host._on_run_started()
	world = host._dungeon
	world.player._invulnerability_remaining = 100000
	root.size = Vector2i(1280,720)
	var art: Node3D = world.layout.get_node("K/MirrorRoomArt")
	check(art._reflections.size() == 3,"Ancient mirror and both working mirrors have reflections")
	check(art.find_children("*","CollisionObject3D",true,false).all(func(body): return body is StaticBody3D and body.is_in_group("observatory_art_colliders") and body.collision_layer == 1 and body.collision_mask == 0),"Solid decor uses world collision without adding interaction or enemy bodies")
	for head: Node3D in world.puzzles.heads:
		check(head.has_node("CarvedMirrorFrame"),"Fixed mirror stand owns its decorated glass and frame")
		check(not head.get_node("CarvedMirrorFrame").find_children("*","CollisionShape3D",true,false).is_empty(),"Fixed mirror face retains a matching physical shell")
	for mirror: Dictionary in art._reflections:
		check(mirror.camera.cull_mask == 1 and mirror.mesh.layers == art.MIRROR_LAYER,"Reflection excludes all mirror faces to avoid recursive rendering")
		check(mirror.viewport.size.x <= 256 and mirror.viewport.size.y <= 320,"Reflection uses a bounded low-resolution target")
	world.combat._cleared.B = true
	await use(&"p_safe")
	for pair in [[0,2],[1,9],[2,8]]: world.puzzles.operate(&"digit",pair[0],pair[1])
	world.puzzles.operate(&"submit")
	await frames(70)
	check(not world.layout.passage_open("E","K"),"The ledger locks the mirror room after calibration")
	await use(&"p_ledger")
	for i in 4: world.puzzles.operate(&"digit",i,[8,7,5,9][i])
	world.puzzles.operate(&"submit")
	world.puzzles.operate(&"close")
	await frames(70)
	check(world.layout.passage_open("E","K"),"The ledger opens the mirror room")
	var camera: Camera3D = world.get_node("Camera3D")
	for spec in [["entrance",Vector3(-5,0.05,1)],["laboratory",Vector3(0.5,0.05,2)],["antique",Vector3(3.4,0.05,-3.3)]]:
		world.player.global_position = world.layout.room_center("K")+spec[1]
		world.player.velocity = Vector3.ZERO
		await frames(35)
		if world.puzzles.modal_open(): world.puzzles.operate(&"close")
		camera.reset_follow()
		await frames(16)
		check(is_equal_approx(camera._distance,15.0),"Mirror room preserves unified camera scale")
		await capture(spec[0])
	check(not world.has_node("Stations/p_alpha") and not world.has_node("Stations/p_beta"), "No interactive mirror angles")
	check(world.puzzles.mirror_read and world.puzzles.chart.visible,"Room entry reveals inscription and star chart")
	await use(&"p_chart")
	check(world.puzzles.mirror_claimed and world.optional_done("K"),"Star-chart reward and optional completion still work")
	world.puzzles.operate(&"close")
	world.player.global_position = world.layout.room_center("K")+Vector3(0.5,0.05,2)
	await frames(30)
	camera.reset_follow()
	await frames(16)
	await capture("solved")
	for reflection: Dictionary in art._reflections:
		var normal: Vector3 = reflection.plane.global_basis.z.normalized()
		var source_distance: float = (camera.get_camera_transform().origin-reflection.plane.global_position).dot(normal)
		var reflected_distance: float = (reflection.camera.global_position-reflection.plane.global_position).dot(normal)
		check(absf(source_distance+reflected_distance)<0.2,"Reflection camera lies at the mirrored eye position")
	world.player.global_position = world.layout.room_center("K")+Vector3(3.4,0.05,-6.95)
	world.player.velocity = Vector3.ZERO
	await frames(20)
	camera.reset_follow()
	await frames(4)
	var hidden := 0
	var points: PackedVector3Array = camera._actor_visibility_points(camera._get_actors())
	for reflection: Dictionary in art._reflections:
		var mesh: MeshInstance3D = reflection.mesh
		var inverse := mesh.global_transform.affine_inverse()
		var blocked := false
		for point in points:
			if mesh.get_aabb().grow(0.12).intersects_segment(inverse*camera.get_camera_transform().origin,inverse*point) != null: blocked = true
		var opacity: float = mesh.material_override.get_shader_parameter("occlusion_alpha")
		check(is_equal_approx(opacity,0.04 if blocked else 1.0),"Reflective glass respects actor visibility")
		if blocked: hidden += 1
	check(hidden > 0,"Player behind antique mirror triggers glass cutaway")
	world.player.global_position = world.layout.room_center("A")
	await frames(3)
	for reflection: Dictionary in art._reflections: check(reflection.viewport.render_target_update_mode == SubViewport.UPDATE_DISABLED,"Reflection stops updating outside the room")
	paused = false
	root.get_node("MusicManager").stop_music()
	current_scene.queue_free()
	await frames(3)
	print("LEVEL04_MIRROR_ART_RESULT %d checks, %d failures" % [checks,failures])
	quit(1 if failures else 0)
