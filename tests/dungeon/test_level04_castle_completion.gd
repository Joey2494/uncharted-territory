extends "res://tests/dungeon/test_level04_unified_ruins.gd"
## Compare the exact production pass with the accepted A/B/C baseline in-place.
const CASTLE := preload("res://scenes/dungeon/level04/observatory_castle_finish.gd")

func run() -> void:
	var host: Node = load("res://scenes/dungeon/Level04Run.tscn").instantiate()
	var placeholder := Node3D.new()
	placeholder.name = "CastleArtFinish"
	host.get_node("DungeonTest").add_child(placeholder)
	root.add_child(host)
	current_scene = host
	await frames(14)
	host._on_run_started()
	var world: Node3D = host._dungeon
	world.set_physics_process(false)
	world.player.set_physics_process(false)
	world.player._invulnerability_remaining = 100000
	for id: String in world.combat.ROSTERS: world.combat._cleared[id] = true
	world.puzzles.calibrated = true
	world.puzzles.film_developed = true
	world.combat.cage_placed = true
	world._refresh_gates()
	await frames(75)
	placeholder.free()
	var old_nodes := originals(world)
	var old_physics := physics(world)
	var physics_preserved := true
	var before_abc := {}
	var floors := {}
	for id: String in ["A","B","C"]:
		for view: MeshInstance3D in world.layout.get_node(id).find_children("*","MeshInstance3D",true,false):
			before_abc[view.get_instance_id()] = view.material_override
	for branch in world.layout.get_children():
		var deck := branch.get_node_or_null("Deck") as Node3D
		if deck == null: continue
		for view in deck.get_children():
			if not view is MeshInstance3D: continue
			var params := {}
			for uniform: Dictionary in view.material_override.shader.get_shader_uniform_list():
				params[uniform.name] = view.material_override.get_shader_parameter(uniform.name)
			floors[str(branch.name)] = [view,view.mesh,view.material_override,params]
	var status: Material = world.layout.get_node("L/NightDarkroomArt")._status
	var indicator_materials := []
	for indicator: Dictionary in world.layout.get_node("G/MailMaintenanceArt").indicators: indicator_materials.append(indicator.material)
	var baseline := "--baseline" in OS.get_cmdline_user_args()
	if not baseline:
		CASTLE.new().apply(world)
		physics_preserved = old_physics == physics(world)
		check(physics_preserved,"Every physics RID, parent, transform, shape property, layer and mask is unchanged")
		var after := originals(world)
		var kept := true
		for id: int in old_nodes:
			if old_nodes[id] != after.get(id): kept = false
		check(kept,"Every original node, mesh, transform, visibility, label, script, process mode, overlay and shadow flag survives")
		var abc_kept := true
		for id: int in before_abc:
			if instance_from_id(id).material_override != before_abc[id]: abc_kept = false
		check(abc_kept,"A/B/C room material resources are not modified by the completion pass")
		var finish: Node3D = world.get_node("CastleArtFinish")
		var corridors: Node3D = world.get_node("CastleCorridorArt")
		check(finish.scopes.size() == 9 and corridors.scopes.size() == 16,"All nine rooms and sixteen actual paths are authored")
		for link: String in PLAN.LINKS:
			var fixture := world.layout.get_node(link).find_child("CastleRouteFitting_"+link,true,false) as Node3D
			check(fixture != null and fixture.get_parent() is StaticBody3D,"Functional route fitting uses the existing rail body "+link)
			var envelope: Vector3 = fixture.get_parent().get_child(0).shape.size
			for view: MeshInstance3D in fixture.find_children("*","MeshInstance3D",true,false):
				var bounds: AABB = fixture.global_transform.affine_inverse()*view.global_transform*view.get_aabb()
				check(bounds.position.x >= -envelope.x/2-0.001 and bounds.end.x <= envelope.x/2+0.001 and bounds.position.z >= -envelope.z/2 and bounds.end.z <= envelope.z/2,"Route fitting remains within the original rail footprint "+link)
		var added: Array[MeshInstance3D] = []
		for id: int in after:
			if old_nodes.has(id): continue
			var node := instance_from_id(id)
			check(node is Node3D and not node is CollisionObject3D and not node is CollisionShape3D and not node is CollisionPolygon3D,"All additions are visual nodes")
			if node is MeshInstance3D: added.append(node)
		for id: String in floors:
			var spec: Array = floors[id]
			check(spec[0].mesh == spec[1] and spec[0].material_override == spec[2],"Original floor mesh and shader resource remain "+id)
			for parameter: String in spec[3]:
				var expected: Variant = spec[3][parameter]
				if CASTLE.ROOM_TINTS.has(id):
					if parameter == "stone_tint": expected = Color(CASTLE.ROOM_TINTS[id])
					elif parameter == "accent_tint": expected = Color("8e774f")
				check(spec[0].material_override.get_shader_parameter(parameter) == expected,"Floor keeps its live masks, outline and projection parameters "+id+"/"+parameter)
		check(status == world.layout.get_node("L/NightDarkroomArt")._status,"Darkroom's changing status keeps its owned resource")
		for i in indicator_materials.size(): check(indicator_materials[i] == world.layout.get_node("G/MailMaintenanceArt").indicators[i].material,"Mail status material remains owned")
		for id: String in ["H","I"]:
			var effect: Material = world.combat._sweeps[id].effect
			for view: MeshInstance3D in finish.scopes[id].find_children("*","MeshInstance3D",true,false):
				if not view.get_meta("ignore_shutter_overlay",false): check(view.material_overlay == effect,"New arena inlays retain live warning overlay "+id)
		# New elevated meshes must leave all original portal walking lanes visually open.
		for room: String in PLAN.CENTERS:
			for link: String in PLAN.LINKS:
				if not link.contains(room): continue
				var path := PLAN.bridge_path(room,link.replace(room,""))
				var outward := path[0].direction_to(path[1])
				var axis := Vector2(-outward.y,outward.x)
				for offset: float in [-1.8,0,1.8]:
					var from := Vector3(path[0].x+axis.x*offset,1.0,path[0].y+axis.y*offset)-Vector3(outward.x,0,outward.y)
					var to := from+Vector3(outward.x,0,outward.y)*2
					var clear := true
					for view: MeshInstance3D in added:
						var inverse := view.global_transform.affine_inverse()
						if view.get_aabb().intersects_segment(inverse*from,inverse*to) != null: clear = false
					check(clear,"No new mesh crosses the original doorway "+room+link+str(offset))
		var count := world.find_children("*","Node",true,false).size()
		finish.apply(world)
		check(count == world.find_children("*","Node",true,false).size() and old_physics == physics(world),"Reapplying the pass is idempotent and cannot alter physics")
		print("CASTLE_PHYSICS_ENTRIES ",old_physics.size())
	if "--capture" in OS.get_cmdline_user_args(): await _captures(world)
	var output := OS.get_environment("GODOT_TEST_OUTPUT_DIR")
	if not output.is_empty():
		var file := FileAccess.open(output.path_join("castle-physics-audit.json"),FileAccess.WRITE)
		# Captures deliberately move the player between all rooms. Record the
		# invariant at application time, before those actor transform changes.
		file.store_string(JSON.stringify({"before":old_physics.size(),"after":physics(world).size(),"identical_during_finish":physics_preserved,"baseline":baseline},"\t"))
	root.get_node("MusicManager").stop_music()
	host.queue_free()
	await frames()
	print("LEVEL04_CASTLE_COMPLETION: %d checks, %d failures" % [checks,failures])
	quit(1 if failures else 0)

func _captures(world: Node3D) -> void:
	var output := OS.get_environment("GODOT_TEST_OUTPUT_DIR")
	DirAccess.make_dir_recursive_absolute(output)
	root.mode = Window.MODE_WINDOWED
	root.size = Vector2i(1280,720)
	var camera: Camera3D = world.get_node("Camera3D")
	var views := {"A":Vector2(0,2),"B":Vector2(0,2),"C":Vector2(0,1.1),"D":Vector2(3,2.4),"E":Vector2(0,2),"F":Vector2(-2.5,1.9),"G":Vector2(0,3.3),"H":Vector2(0,4.7),"I":Vector2(3.5,4.2),"J":Vector2(0,2.2),"K":Vector2(0,2.3),"L":Vector2(0,3.9)}
	for id: String in views:
		world.player.global_position = world.layout.room_center(id)+Vector3(views[id].x,0.06,views[id].y)
		camera.reset_follow()
		await frames(22)
		RenderingServer.force_draw()
		check(root.get_texture().get_image().save_png(output.path_join(id+".png")) == OK,"Capture "+id)
	for link: String in PLAN.LINKS:
		var path := PLAN.bridge_path(link[0],link[1])
		var at := (path[0]+path[1])/2
		world.player.global_position = Vector3(at.x,0.06,at.y)
		camera.reset_follow()
		await frames(16)
		RenderingServer.force_draw()
		check(root.get_texture().get_image().save_png(output.path_join("corridor-"+link+".png")) == OK,"Capture corridor "+link)
	var close_views := {"D":Vector2(3,-2),"E":Vector2(0,-2.8),"F":Vector2(3,1.9),"G":Vector2(-2,-1),"H":Vector2(0,-1.8),"I":Vector2(3.5,-1.8),"J":Vector2(1,-0.8),"K":Vector2(3.4,-3.6),"L":Vector2(0,-1.2)}
	for id: String in close_views:
		world.player.global_position = world.layout.room_center(id)+Vector3(close_views[id].x,0.06,close_views[id].y)
		camera.reset_follow()
		await frames(20)
		RenderingServer.force_draw()
		check(root.get_texture().get_image().save_png(output.path_join("detail-"+id+".png")) == OK,"Capture equipment "+id)
	for id: String in ["H","I"]:
		world.player.global_position = world.layout.room_center(id)+Vector3(3,0.06,2)
		camera.reset_follow()
		world.combat._sweeps[id].begin(1,false)
		world.combat._sweeps[id].advance(3.3,[])
		await frames(16)
		RenderingServer.force_draw()
		check(root.get_texture().get_image().save_png(output.path_join(id+"-warning.png")) == OK,"Capture warning "+id)
		world.combat._sweeps[id].stop()
