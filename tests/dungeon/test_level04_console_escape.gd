extends SceneTree
## Local regression: real movement frames, blocked approach then retreat.
const PROFILE = preload("res://scripts/integration/player_profile.gd")
const PROGRESS = preload("res://scripts/integration/campaign_progress.gd")
var checks := 0
var failures := 0
func _initialize() -> void:
	PROFILE.override_path = "res://.review/console-regression-profile.cfg"
	PROGRESS.override_path = "res://.review/console-regression-progress.cfg"
	run.call_deferred()
func check(ok: bool, message: String) -> void:
	checks += 1
	if not ok:
		failures += 1
		printerr("FAIL ",message)
func frames(n: int) -> void:
	for i in n:
		await physics_frame
		await process_frame
func input_direction(direction: Vector3) -> void:
	for action in ["move_left","move_right","move_forward","move_backward"]: Input.action_release(action)
	if direction.x < 0: Input.action_press("move_left",-direction.x)
	if direction.x > 0: Input.action_press("move_right",direction.x)
	if direction.z < 0: Input.action_press("move_forward",-direction.z)
	if direction.z > 0: Input.action_press("move_backward",direction.z)
func run() -> void:
	for character in ["knight","lan","iron","astra"]:
		if "--single" in OS.get_cmdline_user_args() and character != "knight": continue
		var level: Node3D = load("res://scenes/dungeon/level04/Level04World.tscn").instantiate()
		level.get_node("Player").character_id = character
		root.add_child(level)
		await frames(12)
		# Keep physics bodies registered; disabling process_mode removes them.
		for node in level.find_children("*","Node",true,false):
			node.set_physics_process(false)
			node.set_process(false)
		level.set_physics_process(false)
		level.set_process(false)
		var player: CharacterBody3D = level.player
		player.set_physics_process(true)
		for target in [["C",Vector3(-6.25,0,-0.65)],["C",Vector3(4.6,0,-0.75)],
			["H",Vector3(-7.35,0,-2.4)],["H",Vector3(6.35,0,4.7)]]:
			var center: Vector3 = level.layout.room_center(target[0])
			var side: Vector3 = target[1]
			if "--single" in OS.get_cmdline_user_args() and (target[0] != "H" or side.x > 0): continue
			for n in 32:
				if "--single" in OS.get_cmdline_user_args() and n != 2: continue
				var direction := Vector3(cos(TAU*n/32),0,sin(TAU*n/32))
				player.global_position = center+side+direction*1.9+Vector3.UP*0.05
				# The west wall leaves no valid standing spot at some angles.
				# Do not seed a capsule through a wall/outside the room polygon.
				var query := PhysicsShapeQueryParameters3D.new()
				var capsule: CollisionShape3D = player.get_node("CollisionShape3D")
				query.shape = capsule.shape
				query.transform = player.global_transform*capsule.transform
				query.collision_mask = 1
				if not level.get_world_3d().direct_space_state.intersect_shape(query,1).is_empty(): continue
				player.velocity = Vector3.ZERO
				input_direction(-direction)
				await frames(90)
				var contact := player.global_position
				check(Vector2(contact.x-center.x-side.x,contact.z-center.z-side.z).length() > 0.6,"Console still blocks "+character+str(side)+" angle="+str(n))
				check(contact.y > -0.01 and contact.y < 0.08,"Feet stay on floor "+character+str(n))
				input_direction(direction)
				await frames(45)
				var escaped := Vector2(player.global_position.x-contact.x,player.global_position.z-contact.z).length()
				if escaped <= 0.5:
					var lift_hit := player.move_and_collide(Vector3.UP*0.005,true)
					print("DIAG ",character," ",target[0]," ",side," angle=",n," at=",player.global_position-center," slides=",player.get_slide_collision_count()," enabled=",player.floor_contact_recovery_enabled," floor=",player.is_on_floor()," lift=",str(lift_hit.get_collider().get_path())+str(lift_hit.get_normal())+str(lift_hit.get_travel()) if lift_hit else "clear")
				check(escaped > 0.5,"Can retreat after contact "+character+str(side)+" angle="+str(n)+" moved="+str(escaped))
		input_direction(Vector3.ZERO)
		level.queue_free()
		await frames(3)
	print("LEVEL04_CONSOLE_ESCAPE: %d checks, %d failures" % [checks,failures])
	quit(1 if failures else 0)
