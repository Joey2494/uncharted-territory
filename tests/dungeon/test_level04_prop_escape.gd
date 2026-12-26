extends SceneTree
## Local-only map audit: approach every reachable static prop, then retrace.
const PROFILE = preload("res://scripts/integration/player_profile.gd")
const PROGRESS = preload("res://scripts/integration/campaign_progress.gd")
var level: Node3D
var player: CharacterBody3D
var failures: Array = []
var results := {}
var targets: Array = []
var cases := 0
func _initialize() -> void:
	PROFILE.override_path = "res://.review/prop-audit-profile.cfg"
	PROGRESS.override_path = "res://.review/prop-audit-progress.cfg"
	run.call_deferred()
func frames(n: int) -> void:
	for i in n:
		await physics_frame
		await process_frame
func heading(direction: Vector3) -> void:
	for action in ["move_left","move_right","move_forward","move_backward"]: Input.action_release(action)
	if direction.x < 0: Input.action_press("move_left",-direction.x)
	if direction.x > 0: Input.action_press("move_right",direction.x)
	if direction.z < 0: Input.action_press("move_forward",-direction.z)
	if direction.z > 0: Input.action_press("move_backward",direction.z)
func supported(at: Vector3) -> bool:
	for offset in [Vector3.ZERO,Vector3(0.35,0,0),Vector3(-0.35,0,0),Vector3(0,0,0.35),Vector3(0,0,-0.35)]:
		var ray := PhysicsRayQueryParameters3D.create(at+offset+Vector3.UP*0.015,at+offset+Vector3.DOWN*0.2,1)
		if level.get_world_3d().direct_space_state.intersect_ray(ray).is_empty(): return false
	return true
func valid_start(at: Vector3) -> bool:
	if not supported(at): return false
	var capsule: CollisionShape3D = player.get_node("CollisionShape3D")
	var query := PhysicsShapeQueryParameters3D.new()
	query.shape = capsule.shape
	query.transform = Transform3D(Basis.IDENTITY,at)*capsule.transform
	query.collision_mask = 1
	return level.get_world_3d().direct_space_state.intersect_shape(query,1).is_empty()
func run() -> void:
	level = load("res://scenes/dungeon/level04/Level04World.tscn").instantiate()
	root.add_child(level)
	await frames(12)
	for node in level.find_children("*","Node",true,false):
		node.set_physics_process(false)
		node.set_process(false)
		if node is CharacterBody3D and node != level.player:
			node.collision_layer = 0
			node.collision_mask = 0
	level.set_physics_process(false)
	level.set_process(false)
	player = level.player
	player.set_physics_process(true)
	var seen := {}
	for collision: CollisionShape3D in level.find_children("*","CollisionShape3D",true,false):
		var body := collision.get_parent() as StaticBody3D
		if body == null or collision.disabled or body.collision_layer & 1 == 0: continue
		if str(body.name) == "Deck" or "Gate" in str(body.get_path()): continue
		var bounds: AABB = collision.global_transform*collision.shape.get_debug_mesh().get_aabb()
		if bounds.position.y > 1.7 or bounds.end.y < 0.12: continue
		# Perimeter rail segments are covered by the doorway/route suites.
		if collision.shape is BoxShape3D:
			var size: Vector3 = collision.shape.size
			if is_equal_approx(size.x,0.30) and is_equal_approx(size.y,1.5): continue
		var at := bounds.get_center()
		at.y = 0.05
		var room: String = level.layout.room_at(at)
		if room.is_empty(): continue
		if "--h-only" in OS.get_cmdline_user_args() and room != "H": continue
		var key := "%s/%.1f/%.1f" % [room,at.x,at.z]
		if seen.has(key): continue
		seen[key] = true
		targets.append({"room":room,"at":at,"bounds":bounds,"path":str(body.get_path())})
	for room: String in level.PLAN.CENTERS:
		var count := 0
		var props := 0
		for target in targets:
			if target.room != room: continue
			props += 1
			var samples := 16 if "--dense" in OS.get_cmdline_user_args() else 8
			for n in samples:
				var direction := Vector3(cos(TAU*n/samples),0,sin(TAU*n/samples))
				var extent: Vector3 = target.bounds.size*0.5
				var radius: float = absf(direction.x)*extent.x+absf(direction.z)*extent.z+0.9
				var start: Vector3 = target.at+direction*radius
				if not valid_start(start): continue
				player.global_position = start
				player.velocity = Vector3.ZERO
				heading(-direction)
				await frames(ceili(radius/player.walk_speed*60)+24)
				var contact := player.global_position
				heading(direction)
				await frames(36)
				var distance := Vector2(player.global_position.x-contact.x,player.global_position.z-contact.z).length()
				# Sliding around a pillar can block the opposite vector normally.
				# A real WASD lock must also reject alternate escape directions.
				if distance < 0.4 and player.global_position.y > -0.1:
					for alternate in [Vector3.LEFT,Vector3.RIGHT,Vector3.FORWARD,Vector3.BACK]:
						heading(alternate)
						await frames(18)
						distance = Vector2(player.global_position.x-contact.x,player.global_position.z-contact.z).length()
						if distance >= 0.4: break
				count += 1
				cases += 1
				if distance < 0.4 or player.global_position.y < -0.1:
					var hit := []
					for i in player.get_slide_collision_count():
						var c := player.get_slide_collision(i)
						hit.append({"normal":str(c.get_normal()),"path":str(c.get_collider().get_path())})
					var entry := {"room":room,"target":target.path,"angle":n,"samples":samples,"contact":str(contact-level.layout.room_center(room)),"start":str(start-level.layout.room_center(room)),"end":str(player.global_position-level.layout.room_center(room)),"distance":distance,"hit":hit}
					failures.append(entry)
					print("STUCK ",JSON.stringify(entry))
		results[room] = {"props":props,"cases":count}
		print("ROOM ",room," props=",props," cases=",count," failures_so_far=",failures.size())
	heading(Vector3.ZERO)
	var out := OS.get_environment("PROP_AUDIT_OUTPUT")
	if out.is_empty(): out = "res://.review/prop-audit.json"
	var output_path := ProjectSettings.globalize_path(out)
	if output_path.is_relative_path():
		output_path = ProjectSettings.globalize_path("res://").path_join(output_path)
	var directory_error := DirAccess.make_dir_recursive_absolute(output_path.get_base_dir())
	var file: FileAccess
	if directory_error == OK:
		file = FileAccess.open(output_path, FileAccess.WRITE)
	if file != null:
		file.store_string(JSON.stringify({"rooms":results,"targets":targets.size(),"cases":cases,"failures":failures},"\t"))
		file.close()
	else:
		failures.append({"output":out})
		printerr("FAIL Cannot write the prop audit to ", out)
	print("LEVEL04_PROP_ESCAPE: ",cases," cases, ",failures.size()," failures")
	level.queue_free()
	await frames(3)
	quit(1 if failures.size() else 0)
