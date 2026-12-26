extends SceneTree
const PROFILE = preload("res://scripts/integration/player_profile.gd")
const PROGRESS = preload("res://scripts/integration/campaign_progress.gd")
const PLAN = preload("res://scenes/dungeon/level04/observatory_plan.gd")
var checks := 0
var failures := 0

class AuditedFinish:
	extends "res://scenes/dungeon/level04/observatory_background.gd"
	var before: Dictionary
	var after: Dictionary
	func snapshot(level: Node3D) -> Dictionary:
		var result := {}
		for node in level.find_children("*","Node",true,false):
			var properties: Array = [node.get_parent().get_instance_id(),node.name,node.get_class()]
			if node is Node3D: properties.append_array([node.transform,node.visible])
			if node is MeshInstance3D:
				properties.append_array([node.mesh.get_rid(),node.material_overlay,node.layers,node.cast_shadow])
			if node is CollisionObject3D: properties.append_array([node.collision_layer,node.collision_mask])
			if node is CollisionShape3D: properties.append_array([node.shape.get_rid(),node.disabled,node.shape.get_debug_mesh().get_aabb()])
			if node is CollisionPolygon3D: properties.append_array([node.polygon.duplicate(),node.depth,node.disabled])
			if node is Sprite3D: properties.append_array([node.texture,node.frame,node.hframes,node.vframes,node.pixel_size])
			if node is Label3D: properties.append_array([node.text,node.font,node.pixel_size])
			result[node.get_instance_id()] = properties
		return result
	func apply(level: Node3D) -> void:
		before = snapshot(level)
		super.apply(level)
		after = snapshot(level)

func _initialize() -> void:
	PROFILE.override_path = "user://background-art-profile.cfg"
	PROGRESS.override_path = "user://background-art-campaign.cfg"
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
func capture(id: String) -> void:
	if not "--capture" in OS.get_cmdline_user_args(): return
	var out := OS.get_environment("GODOT_TEST_OUTPUT_DIR")
	DirAccess.make_dir_recursive_absolute(out)
	RenderingServer.force_draw()
	check(root.get_texture().get_image().save_png(out.path_join(id+".png")) == OK,"Screenshot "+id)
func run() -> void:
	var host: Node = load("res://scenes/dungeon/Level04Run.tscn").instantiate()
	var audit := AuditedFinish.new()
	host.get_node("DungeonTest/WorldEnvironment").finish = audit
	root.add_child(host)
	current_scene = host
	await frames(12)
	host._on_run_started()
	var world: Node3D = host._dungeon
	world.player._invulnerability_remaining = 100000
	root.mode = Window.MODE_WINDOWED
	root.size = Vector2i(1280,720)
	check(not audit.before.is_empty() and audit.before.size() == audit.after.size(),"Background finishing creates zero scene nodes or decorative models")
	check(audit.before == audit.after,"Every existing node, mesh RID, transform, collider, overlay, clue image and label is unchanged")
	for id: String in PLAN.CENTERS:
		check(world.layout.get_node(id+"/Deck").get_child(0).polygon == PLAN.outline(id),"Original floor and room boundary "+id)
	check(world.layout.get_node("D/Deck").get_child(1).material_override.shader.resource_path.ends_with("counterweight_deck.gdshader"),"Shaft retains its original opening shader")
	check(world.layout.get_node("F/Deck").get_child(1).material_override.shader.resource_path.ends_with("prismatic_walkway.gdshader"),"Walkway retains transparent prism floor shader")
	for id in ["H","I"]:
		check(world.layout.get_node(id+"/Deck").get_child(1).material_overlay == world.combat._sweeps[id].effect,"Real shutter warning overlay remains above the background in "+id)
	var camera: Camera3D = world.get_node("Camera3D")
	# This is a visual survey fixture. Combat tests exercise the unmodified
	# progression separately; no run is completed or player save reused here.
	world.set_physics_process(false)
	for id: String in world.combat.ROSTERS: world.combat._cleared[id] = true
	world.puzzles.calibrated = true
	world._refresh_gates()
	await frames(80)
	var views := {"A":Vector2(0,2),"B":Vector2(0,2.2),"C":Vector2(0,1.1),"D":Vector2(3.0,2.4),"E":Vector2(0,2.0),"F":Vector2(-2.5,1.9),"G":Vector2(0,3.3),"H":Vector2(0,4.7),"I":Vector2(3.5,4.2),"J":Vector2(0,2.2),"K":Vector2(0,2.3),"L":Vector2(0,3.9)}
	for id: String in views:
		var at: Vector2 = views[id]
		world.player.global_position = world.layout.room_center(id)+Vector3(at.x,0.05,at.y)
		world.player.velocity = Vector3.ZERO
		camera.reset_follow()
		await frames(65)
		check(is_equal_approx(camera._distance,15.0),"Background atmosphere never changes camera scale in "+id)
		var environment: Environment = world.get_node("WorldEnvironment").environment
		check(environment.ambient_light_energy >= 0.64 and environment.ambient_light_energy <= 0.74,"Ambient illumination remains bounded for actor and clue readability in "+id)
		await capture(id)
	# Shader changes on original walls must preserve the StandardMaterial path
	# used by the existing occlusion system.
	var wall_count := 0
	var fadeable := true
	for body: Node in world.layout.get_node("A").get_children():
		if not body is StaticBody3D or not body.has_node("Surface"): continue
		wall_count += 1
		fadeable = fadeable and body.get_node("Surface").material_override is StandardMaterial3D
	check(wall_count > 0 and fadeable,"Retextured original walls retain camera fade compatible materials")
	paused = false
	root.get_node("MusicManager").stop_music()
	host.queue_free()
	await frames(3)
	print("LEVEL04_BACKGROUND_ART_RESULT %d checks, %d failures" % [checks,failures])
	quit(1 if failures else 0)
