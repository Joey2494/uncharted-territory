extends SceneTree
## Full-height envelope, doorway clearance, actual capsule travel and reachability.
const PROFILE := preload("res://scripts/integration/player_profile.gd")
const PROGRESS := preload("res://scripts/integration/campaign_progress.gd")
const PLAN := preload("res://scenes/dungeon/level04/observatory_plan.gd")
var checks := 0
var failures := 0
var world: Node3D
var center: Vector3

func _initialize() -> void:
	PROFILE.override_path = "user://exposure-room-profile.cfg"
	PROGRESS.override_path = "user://exposure-room-campaign.cfg"
	run.call_deferred()

func frames(count := 3) -> void:
	for i in count:
		await physics_frame
		await process_frame

func check(ok: bool, label: String) -> void:
	checks += 1
	if not ok:
		failures += 1
		printerr("FAIL ",label)

func travel(points: Array, label: String) -> void:
	var start: Vector2 = points[0]
	world.player.global_position = center+Vector3(start.x,0.06,start.y)
	var clear := true
	for next: Vector2 in points.slice(1):
		var target := center+Vector3(next.x,0.06,next.y)
		while world.player.global_position.distance_to(target) > 0.01:
			var delta: Vector3 = target-world.player.global_position
			if world.player.move_and_collide(delta.limit_length(0.12)) != null:
				clear = false
				break
		if not clear: break
	check(clear,label)

func reachability() -> void:
	# Query the real player capsule, then sweep every cardinal connection.
	# A disconnected pocket indicates a trap even if all door centres are open.
	var shape: CapsuleShape3D = world.player.get_node("CollisionShape3D").shape
	var query := PhysicsShapeQueryParameters3D.new()
	query.shape = shape
	query.collision_mask = 1
	query.margin = 0.015
	var free := {}
	var space := world.get_world_3d().direct_space_state
	for x in range(-33,34):
		for z in range(-27,28):
			var p := Vector2(x,z)*0.25
			if not Geometry2D.is_point_in_polygon(p,PLAN.outline("E")): continue
			query.transform.origin = center+Vector3(p.x,0.96,p.y)
			if space.intersect_shape(query,1).is_empty(): free[Vector2i(x,z)] = true
	var pending: Array[Vector2i] = [Vector2i.ZERO]
	var visited := {Vector2i.ZERO:true}
	var index := 0
	while index < pending.size():
		var cell := pending[index]
		index += 1
		for direction: Vector2i in [Vector2i.LEFT,Vector2i.RIGHT,Vector2i.UP,Vector2i.DOWN]:
			var next := cell+direction
			if not free.has(next) or visited.has(next): continue
			var pose: Transform3D = world.player.global_transform
			pose.origin = center+Vector3(cell.x*0.25,0.06,cell.y*0.25)
			if world.player.test_move(pose,Vector3(direction.x*0.25,0,direction.y*0.25)): continue
			visited[next] = true
			pending.append(next)
	check(free.has(Vector2i.ZERO) and visited.size() == free.size(),"Every capsule-clear floor sample connects to the room centre (%d/%d)" % [visited.size(),free.size()])
	print("EXPOSURE_REACHABLE ",visited.size(),"/",free.size())
	if visited.size() != free.size():
		var unreachable: Array = free.keys().filter(func(cell): return not visited.has(cell))
		printerr("UNREACHABLE ",unreachable.slice(0,12))

func run() -> void:
	var host: Node = load("res://scenes/dungeon/Level04Run.tscn").instantiate()
	root.add_child(host)
	current_scene = host
	await frames(14)
	host._on_run_started()
	world = host._dungeon
	world.set_physics_process(false)
	world.player.set_physics_process(false)
	world.player._invulnerability_remaining = 100000
	center = world.layout.room_center("E")
	for id: String in world.combat.ROSTERS: world.combat._cleared[id] = true
	world.puzzles.calibrated = true
	world.puzzles.film_developed = true
	world.combat.cage_placed = true
	world._refresh_gates()
	await frames(75)
	var room: Node3D = world.layout.get_node("E")
	var art: Node3D = room.get_node("ExposureArchiveArt")
	check(room.get_node("Deck").get_child(0).polygon == PLAN.outline("E"),"Original room footprint is unchanged")
	check(not room.has_node("ExposureRoomShell"),"Added high walls, corner columns and physical door frames are removed")
	check(room.find_children("ArchiveCeiling*","Node",true,false).is_empty(),"E remains open at the top")
	var doors := 0
	for link: String in PLAN.LINKS:
		if not link.contains("E"): continue
		doors += 1
		var path := PLAN.bridge_path("E",link.replace("E",""))
		var outward := path[0].direction_to(path[1])
		var axis := Vector2(-outward.y,outward.x)
		var at := path[0]-Vector2(PLAN.CENTERS.E)
		# The original bridge rails occupy 0.15 m of each edge; reserve the
		# actual 0.4 m capsule radius plus a small steering margin as well.
		for offset: float in [-1.8,-0.9,0,0.9,1.8]:
			var pose: Transform3D = world.player.global_transform
			pose.origin = center+Vector3(at.x+outward.x+axis.x*offset,0.06,at.y+outward.y+axis.y*offset)
			var hit := KinematicCollision3D.new()
			var blocked: bool = world.player.test_move(pose,Vector3(-outward.x*2,0,-outward.y*2),hit)
			check(not blocked,"Capsule clears door "+link+" offset "+str(offset)+(" by "+str(hit.get_collider().get_path()) if blocked else ""))
	check(doors == 5,"Five original doorways remain")
	for i in [0,2]:
		check(absf(art.cabinets[i].position.z-art.cabinets[i+1].position.z)-1.48 >= 1.2,"Cabinet aisle exceeds 1.2 metres")
	for i in 2:
		check(absf(art.exposure_units[i].position.z-art.exposure_units[i+1].position.z)-1.28 >= 1.2,"Instrument aisle exceeds 1.2 metres")
	await travel([Vector2(-8.1,2),Vector2(-7,2),Vector2(-7,1.7),Vector2(-4.5,1.7),Vector2(0,0)],"Walk west doorway and instrument aisle with the real player")
	await travel([Vector2(0,0),Vector2(-4.5,1.7),Vector2(-7,1.7),Vector2(-7,2),Vector2(-8.1,2)],"Reverse the western route without snagging")
	await travel([Vector2(0,6),Vector2(0,3.8),Vector2(-2.5,3.8),Vector2(-3.8,3.8),Vector2(-4,0),Vector2(0,0)],"Walk past the exposure wheel and southern furniture")
	await travel([Vector2(-7,0),Vector2(-7,-3),Vector2(-6.8,-4.5),Vector2(0,-4.5),Vector2(7,-4.5),Vector2(7,0)],"Walk between the cabinet banks and instrument backs")
	reachability()
	check(world.get_node("Stations/p_dial").global_position == center+Vector3(-2.5,0,2.6) and world.get_node("Stations/p_safe").global_position == center+Vector3(2.7,0,-2),"Both original interaction stations retain their positions")
	if "--capture" in OS.get_cmdline_user_args():
		var output := OS.get_environment("GODOT_TEST_OUTPUT_DIR")
		DirAccess.make_dir_recursive_absolute(output)
		root.mode = Window.MODE_WINDOWED
		root.size = Vector2i(1280,720)
		var camera: Camera3D = world.get_node("Camera3D")
		for view in [["interior",Vector2(0,2)],["west-aisle",Vector2(-6.7,1.7)],["north-wall",Vector2(0,-3.5)],["recording-desk",Vector2(4.8,3.6)]]:
			world.player.global_position = center+Vector3(view[1].x,0.06,view[1].y)
			camera.reset_follow()
			await frames(30)
			RenderingServer.force_draw()
			check(root.get_texture().get_image().save_png(output.path_join(view[0]+".png")) == OK,"Capture "+view[0])
	root.get_node("MusicManager").stop_music()
	host.queue_free()
	await frames()
	print("LEVEL04_EXPOSURE_ROOM: %d checks, %d failures" % [checks,failures])
	quit(1 if failures else 0)
