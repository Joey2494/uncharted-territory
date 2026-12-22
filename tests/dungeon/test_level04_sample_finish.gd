extends SceneTree
## In-place physics and original-node invariants, plus optional before/after captures.
const PROFILE := preload("res://scripts/integration/player_profile.gd")
const PROGRESS := preload("res://scripts/integration/campaign_progress.gd")
const FINISH := preload("res://scenes/dungeon/level04/observatory_sample_room_finish.gd")
var checks := 0
var failures := 0

func _initialize() -> void:
	PROFILE.override_path = "user://sample-art-profile.cfg"
	PROGRESS.override_path = "user://sample-art-progress.cfg"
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

func physics_snapshot(world: Node3D) -> Dictionary:
	var result := {}
	for node in world.find_children("*","Node",true,false):
		if not (node is CollisionObject3D or node is CollisionShape3D or node is CollisionPolygon3D): continue
		var values: Array = [node.get_class(),str(node.transform),str(node.global_transform),node.process_mode]
		if node is CollisionObject3D: values.append_array([node.collision_layer,node.collision_mask])
		if node is CollisionShape3D:
			values.append_array([node.disabled,node.shape.get_class(),str(node.shape.get_debug_mesh().get_aabb())])
			for prop: Dictionary in node.shape.get_property_list():
				if prop.usage & PROPERTY_USAGE_STORAGE and prop.name not in ["resource_name","resource_local_to_scene","script"]:
					values.append([prop.name,str(node.shape.get(prop.name))])
		if node is CollisionPolygon3D: values.append_array([node.disabled,str(node.polygon),node.depth])
		result[str(world.get_path_to(node))] = values
	return result

func original_snapshot(world: Node3D) -> Dictionary:
	var result := {}
	for node in world.find_children("*","Node",true,false):
		var values: Array = [node.get_parent(),node.name,node.get_script(),node.process_mode]
		if node is Node3D: values.append_array([node.transform,node.visible])
		if node is MeshInstance3D: values.append_array([node.mesh.get_rid(),node.material_overlay,node.layers])
		if node is CollisionShape3D: values.append(node.shape.get_rid())
		if node is Label3D: values.append_array([node.text,node.font,node.pixel_size])
		result[node.get_instance_id()] = values
	return result

func run() -> void:
	var host: Node = load("res://scenes/dungeon/Level04Run.tscn").instantiate()
	# Reserve the finish's idempotence name so the real campaign builds ALL
	# existing scenery first. Apply the exact production finish under audit.
	var placeholder := Node3D.new()
	placeholder.name = "SampleRoomFinish"
	host.get_node("DungeonTest").add_child(placeholder)
	root.add_child(host)
	current_scene = host
	await frames(14)
	host._on_run_started()
	var world: Node3D = host._dungeon
	world.set_physics_process(false)
	world.player.set_physics_process(false)
	world.player._invulnerability_remaining = 100000
	var output := OS.get_environment("GODOT_TEST_OUTPUT_DIR")
	if output.is_empty(): output = ProjectSettings.globalize_path("user://sample-room-finish")
	DirAccess.make_dir_recursive_absolute(output)
	var baseline := "--baseline" in OS.get_cmdline_user_args()
	placeholder.free()
	var physics := physics_snapshot(world)
	var file := FileAccess.open(output.path_join("physics-before.json"),FileAccess.WRITE)
	file.store_string(JSON.stringify(physics,"\t"))
	file.close()
	if not baseline:
		var originals := original_snapshot(world)
		var other_materials := {}
		for branch in world.layout.get_children():
			if branch.name in ["E","D","I"]: continue
			for view: MeshInstance3D in branch.find_children("*","MeshInstance3D",true,false):
				other_materials[view.get_instance_id()] = view.material_override
		FINISH.new().apply(world)
		var after := physics_snapshot(world)
		file = FileAccess.open(output.path_join("physics-after.json"),FileAccess.WRITE)
		file.store_string(JSON.stringify(after,"\t"))
		file.close()
		check(physics == after,"Every original collider path, shape, dimensions, transform, layer, mask and enabled flag is unchanged")
		var finished := original_snapshot(world)
		var preserved := true
		for id: int in originals:
			if finished.get(id) != originals[id]: preserved = false
		check(preserved,"Every original node, parent, transform, visibility, script, mesh RID, shape RID, label and warning overlay survives")
		var other_rooms_unchanged := true
		for id: int in other_materials:
			if instance_from_id(id).material_override != other_materials[id]: other_rooms_unchanged = false
		check(other_rooms_unchanged,"Materials in all other rooms and sixteen passages are unchanged")
		var finish: Node3D = world.get_node("SampleRoomFinish")
		var count := world.find_children("*","Node",true,false).size()
		finish.apply(world)
		check(world.find_children("*","Node",true,false).size() == count,"Finish is idempotent")
		check(physics_snapshot(world) == physics,"Repeated finish cannot mutate physics")
		for path in ["E/ExposureArchiveArt/MechanicalRecordingDesk/RecorderBearingAndPaperFeed","D/CounterweightWellArt/PulleyShaftBearings","I/InstrumentIsland/AstronomicalEngine/EquatorialAxisAndWormDrive"]:
			var detail: Node3D = world.layout.get_node(path)
			check(detail.find_children("*","CollisionObject3D",true,false).is_empty(),"New fittings contain no physics: "+path)
			check(detail.find_children("*","MeshInstance3D",true,false).size() <= 6,"Details are batched by a small shared material set: "+path)
		for kind: String in ["stone","damp","masonry","iron","brass","edge","copper"]:
			var material: StandardMaterial3D = finish.surfaces.material(kind)
			check(material.normal_enabled and material.normal_texture != null and material.roughness_texture != null,"Independent relief and roughness maps: "+kind)
		for id: String in ["E","D","I"]:
			for view in world.layout.get_node(id+"/Deck").get_children():
				if view is MeshInstance3D:
					check(view.material_override.get_shader_parameter("sample_finish") == 1.0,"Scoped floor finish: "+id)
		var sweep: Node3D = world.combat._sweeps.I
		var overlay: Material
		for view in world.layout.get_node("I/Deck").get_children():
			if view is MeshInstance3D: overlay = view.material_overlay
		check(overlay == sweep.effect,"Original dome sweep still owns the floor overlay")
		var weight: Node3D = world.layout.get_node("D/CounterweightWellArt").weights[0].node
		var guide: Node3D = weight.get_node("CounterweightGuideShoes")
		var local := guide.transform
		world.combat.cage_side = 1
		world.layout.get_node("D/CounterweightWellArt")._process(0.1)
		check(guide.transform == local and guide.get_parent() == weight,"Guide shoes inherit the authoritative weight animation")
		world.combat.cage_side = 0
		world.layout.get_node("D/CounterweightWellArt")._process(1.0)
	if "--capture" in OS.get_cmdline_user_args():
		root.mode = Window.MODE_WINDOWED
		root.size = Vector2i(1280,720)
		var camera: Camera3D = world.get_node("Camera3D")
		for id: String in ["E","D","I"]:
			var position := Vector3(3.5,0.05,4.2) if id == "I" else Vector3(0,0.05,2)
			world.player.global_position = world.layout.room_center(id)+position
			world.player.velocity = Vector3.ZERO
			camera.reset_follow()
			await frames(35)
			RenderingServer.force_draw()
			check(root.get_texture().get_image().save_png(output.path_join(id+("-before" if baseline else "-after")+".png")) == OK,"Capture "+id)
			print("SAMPLE_RENDER ",id," draw_calls=",RenderingServer.get_rendering_info(RenderingServer.RENDERING_INFO_TOTAL_DRAW_CALLS_IN_FRAME)," objects=",RenderingServer.get_rendering_info(RenderingServer.RENDERING_INFO_TOTAL_OBJECTS_IN_FRAME))
			if id == "I" and not baseline:
				world.combat._sweeps.I.begin(1,false)
				world.combat._sweeps.I.advance(3.3,[])
				await frames(3)
				RenderingServer.force_draw()
				check(root.get_texture().get_image().save_png(output.path_join("I-warning.png")) == OK,"Capture original combat warning")
				world.combat._sweeps.I.stop()
	root.get_node("MusicManager").stop_music()
	host.queue_free()
	await frames()
	print("LEVEL04_SAMPLE_FINISH: %d checks, %d failures" % [checks,failures])
	quit(1 if failures else 0)
