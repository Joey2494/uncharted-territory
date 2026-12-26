extends SceneTree
## Audit the production finish in-place after every existing room is built.
const PROFILE := preload("res://scripts/integration/player_profile.gd")
const PROGRESS := preload("res://scripts/integration/campaign_progress.gd")
const PLAN := preload("res://scenes/dungeon/level04/observatory_plan.gd")
const FINISH := preload("res://scenes/dungeon/level04/observatory_unified_ruins.gd")
var checks := 0
var failures := 0

func _initialize() -> void:
	PROFILE.override_path = "user://unified-ruins-profile.cfg"
	PROGRESS.override_path = "user://unified-ruins-progress.cfg"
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

func originals(world: Node3D) -> Dictionary:
	var result := {}
	for node in world.find_children("*","Node",true,false):
		var values: Array = [node.get_parent(),node.name,node.get_script(),node.process_mode,node.get_groups()]
		if node is Node3D: values.append_array([node.transform,node.global_transform,node.visible])
		if node is MeshInstance3D: values.append_array([node.mesh.get_rid(),node.material_overlay,node.layers,node.cast_shadow])
		if node is Label3D: values.append_array([node.text,node.font,node.pixel_size])
		if node is Sprite3D: values.append_array([node.texture,node.frame,node.hframes,node.vframes])
		result[node.get_instance_id()] = values
	return result

func physics(world: Node3D) -> Dictionary:
	var result := {}
	for node in world.find_children("*","Node",true,false):
		if not (node is CollisionObject3D or node is CollisionShape3D or node is CollisionPolygon3D): continue
		var values: Array = [node.get_instance_id(),node.get_parent().get_instance_id(),str(node.transform),str(node.global_transform),node.get_groups()]
		if node is CollisionObject3D: values.append_array([node.get_rid(),node.collision_layer,node.collision_mask])
		if node is CollisionShape3D:
			values.append_array([node.disabled,node.shape.get_rid()])
			for prop: Dictionary in node.shape.get_property_list():
				if prop.usage & PROPERTY_USAGE_STORAGE: values.append([prop.name,str(node.shape.get(prop.name))])
		if node is CollisionPolygon3D: values.append_array([node.disabled,node.depth,node.polygon.duplicate()])
		result[str(world.get_path_to(node))] = values
	return result

func run() -> void:
	var host: Node = load("res://scenes/dungeon/Level04Run.tscn").instantiate()
	var placeholder := Node3D.new()
	placeholder.name = "UnifiedRuinsArt"
	host.get_node("DungeonTest").add_child(placeholder)
	root.add_child(host)
	current_scene = host
	await frames(14)
	host._on_run_started()
	var world: Node3D = host._dungeon
	world.set_physics_process(false)
	world.player.set_physics_process(false)
	world.player._invulnerability_remaining = 100000
	placeholder.free()
	for id: String in world.combat.ROSTERS: world.combat._cleared[id] = true
	world.puzzles.calibrated = true
	world.puzzles.film_developed = true
	world.combat.cage_placed = true
	world._refresh_gates()
	await frames(75)
	var traversal_before: Array[bool] = []
	for room: String in PLAN.CENTERS:
		for link: String in PLAN.LINKS:
			if not link.contains(room): continue
			var path := PLAN.bridge_path(room,link.replace(room,""))
			var outward := path[0].direction_to(path[1])
			var axis := Vector2(-outward.y,outward.x)
			for offset: float in [-1.8,0,1.8]:
				var pose: Transform3D = world.player.global_transform
				pose.origin = Vector3(path[0].x+outward.x+axis.x*offset,0.06,path[0].y+outward.y+axis.y*offset)
				traversal_before.append(world.player.test_move(pose,Vector3(-outward.x*2,0,-outward.y*2)))
	var old_nodes := originals(world)
	var old_physics := physics(world)
	var status: Material = world.layout.get_node("L/NightDarkroomArt")._status
	var floor_resources := {}
	for branch in world.layout.get_children():
		var deck := branch.get_node_or_null("Deck") as Node3D
		if deck == null: continue
		for view in deck.get_children():
			if view is MeshInstance3D: floor_resources[view.get_instance_id()] = view.material_override
	FINISH.new().apply(world)
	var finish: Node3D = world.get_node("UnifiedRuinsArt")
	var new_nodes := originals(world)
	var kept := true
	for id: int in old_nodes:
		if new_nodes.get(id) != old_nodes[id]: kept = false
	check(kept,"Every original node, transform, script, mesh RID, overlay, render layer, shadow flag and clue is preserved")
	var added_meshes: Array[MeshInstance3D] = []
	var open_top := true
	for node in world.find_children("*","MeshInstance3D",true,false):
		if old_nodes.has(node.get_instance_id()): continue
		added_meshes.append(node)
		var size: Vector3 = node.mesh.get_aabb().size
		if minf(size.x,size.z) > 0.401: open_top = false
	check(open_top and added_meshes.is_empty(),"Material unification adds no walls, posts, door frames or roof geometry")
	var physics_preserved := old_physics == physics(world)
	check(physics_preserved,"Every physics node, parent, RID, shape property, layer, mask and transform is identical")
	print("UNIFIED_PHYSICS_ENTRIES ",old_physics.size())
	var unchanged_floors := true
	for id: int in floor_resources:
		if instance_from_id(id).material_override != floor_resources[id]: unchanged_floors = false
	check(floor_resources.size() == 28 and unchanged_floors,"Twelve specialised floors and sixteen path materials keep their original shader resources")
	check(finish.scopes.size() == 28 and finish.portals.size() == 32,"All twelve rooms, sixteen corridors and thirty-two door ends are finished")
	for id: String in PLAN.CENTERS:
		check(finish.scopes.has(id),"Common architectural scope: "+id)
	for link: String in PLAN.LINKS: check(finish.scopes.has(link),"Common corridor scope: "+link)
	check(finish.find_children("*","CollisionObject3D",true,false).is_empty(),"Unified architecture contains no new collision bodies")
	check(not world.layout.has_node("E/ExposureRoomShell"),"E's added high-wall shell is removed")
	check(not world.layout.get_node("F/WalkwayArt").has_node("ArchiveCeiling"),"F stays open at the top")
	for portal: Dictionary in finish.portals:
		check(is_equal_approx(portal.width,5.0),"Door metadata retains original opening width "+portal.room+portal.link)
	check(status == world.layout.get_node("L/NightDarkroomArt")._status,"Darkroom live status retains its owned material")
	var count: int = world.find_children("*","Node",true,false).size()
	finish.apply(world)
	check(count == world.find_children("*","Node",true,false).size() and old_physics == physics(world),"Repeated application is idempotent and preserves physics")
	var traversal_index := 0
	for portal: Dictionary in finish.portals:
		var path := PLAN.bridge_path(portal.room,portal.link.replace(portal.room,""))
		var outward := path[0].direction_to(path[1])
		for offset: float in [-1.8,0,1.8]:
			var pose: Transform3D = world.player.global_transform
			pose.origin = Vector3(path[0].x+outward.x+portal.axis.x*offset,0.06,path[0].y+outward.y+portal.axis.y*offset)
			var blocked: bool = world.player.test_move(pose,Vector3(-outward.x*2,0,-outward.y*2))
			check(blocked == traversal_before[traversal_index],"Doorway traversal matches the physical baseline "+portal.room+portal.link+str(offset))
			if offset == 0: check(not blocked,"Original doorway centre remains open "+portal.room+portal.link)
			if not traversal_before[traversal_index]:
				var visually_clear := true
				for height: float in [1.0,2.1]:
					var from := pose.origin+Vector3.UP*height
					var to := from+Vector3(-outward.x*2,0,-outward.y*2)
					for view: MeshInstance3D in added_meshes:
						var inverse := view.global_transform.affine_inverse()
						if view.get_aabb().intersects_segment(inverse*from,inverse*to) != null: visually_clear = false
				check(visually_clear,"New wall meshes leave the original open doorway visually clear "+portal.room+portal.link+str(offset))
			traversal_index += 1
	if "--capture" in OS.get_cmdline_user_args():
		var output := OS.get_environment("GODOT_TEST_OUTPUT_DIR")
		DirAccess.make_dir_recursive_absolute(output)
		root.mode = Window.MODE_WINDOWED
		root.size = Vector2i(1280,720)
		var camera: Camera3D = world.get_node("Camera3D")
		var views := {"A":Vector2(0,2),"B":Vector2(0,2),"C":Vector2(0,1.1),"D":Vector2(3,2.4),"E":Vector2(0,2),"F":Vector2(-2.5,1.9),"G":Vector2(0,3.3),"H":Vector2(0,4.7),"I":Vector2(3.5,4.2),"J":Vector2(0,2.2),"K":Vector2(0,2.3),"L":Vector2(0,3.9)}
		for id: String in views:
			world.player.global_position = world.layout.room_center(id)+Vector3(views[id].x,0.06,views[id].y)
			camera.reset_follow()
			await frames(24)
			root.size = Vector2i(1280,720)
			RenderingServer.force_draw()
			check(root.get_texture().get_image().save_png(output.path_join(id+".png")) == OK,"Capture room "+id)
		for link: String in PLAN.LINKS:
			var path := PLAN.bridge_path(link[0],link[1])
			var at := (path[0]+path[1])/2
			world.player.global_position = Vector3(at.x,0.06,at.y)
			camera.reset_follow()
			await frames(15)
			RenderingServer.force_draw()
			check(root.get_texture().get_image().save_png(output.path_join("corridor-"+link+".png")) == OK,"Capture corridor "+link)
		for id: String in ["H","I"]:
			world.player.global_position = world.layout.room_center(id)+Vector3(3,0.06,2)
			camera.reset_follow()
			world.combat._sweeps[id].begin(1,false)
			world.combat._sweeps[id].advance(3.3,[])
			await frames(15)
			RenderingServer.force_draw()
			check(root.get_texture().get_image().save_png(output.path_join(id+"-warning.png")) == OK,"Capture original warning "+id)
			world.combat._sweeps[id].stop()
	var out := OS.get_environment("GODOT_TEST_OUTPUT_DIR")
	if not out.is_empty():
		var file := FileAccess.open(out.path_join("physics-audit.json"),FileAccess.WRITE)
		file.store_string(JSON.stringify({"before":old_physics.size(),"after":physics(world).size(),"unchanged_during_finish":physics_preserved,"scopes":finish.scopes.size(),"portals":finish.portals.size()},"\t"))
	root.get_node("MusicManager").stop_music()
	host.queue_free()
	await frames()
	print("LEVEL04_UNIFIED_RUINS: %d checks, %d failures" % [checks,failures])
	quit(1 if failures else 0)
