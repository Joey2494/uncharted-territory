extends "res://tests/dungeon/test_level04_selected_room_art.gd"
## Inherits the real campaign's before/after original-node and collider audit.

func room_specific_checks(world: Node3D) -> void:
	world.set_physics_process(false)
	world.player.set_physics_process(false)
	world.player._invulnerability_remaining = 100000
	var art: Node3D = world.layout.get_node("F/WalkwayArt")
	var audit: Node = world.get_node("SelectedRoomArt")
	var branches: Array[Node3D] = [world.layout.get_node("F")]
	for link: String in PLAN.LINKS:
		if link.contains("F"): branches.append(world.layout.get_node(link))
	var original_count := 0
	var actual_count := 0
	for branch: Node3D in branches:
		for node in branch.find_children("*","Node",true,false):
			if not (node is CollisionObject3D or node is CollisionShape3D or node is CollisionPolygon3D): continue
			actual_count += 1
			if audit.before.has(node.get_instance_id()): original_count += 1
	check(original_count > 0 and actual_count == original_count,"F and all five bridges retain exactly their original physics nodes")
	check(art.optical_devices.size() == 2,"Distinct collimator and prism calibration devices are installed")
	check(art.find_children("*","CollisionObject3D",true,false).is_empty(),"Walkway art adds no collision objects")
	check(art.has_node("MasonrySubstructure"),"Layered masonry supports replace decorative abyss halos")
	for view: MeshInstance3D in art.find_children("*","MeshInstance3D",true,false):
		var bounds: AABB = art.global_transform.affine_inverse()*view.global_transform*view.get_aabb()
		check(bounds.end.y < 2.6,"Art leaves the top open: "+str(view.name))
	for device: Node3D in art.optical_devices:
		check(device.find_children("*","CollisionObject3D",true,false).is_empty(),"Device stays visual: "+str(device.name))
		check(device.get_parent() is StaticBody3D and is_equal_approx(device.position.y,0.82),"Device uses the existing stone pedestal")
		for view: MeshInstance3D in device.get_children():
			check(view.is_in_group("observatory_visual_occluders") and view.get_meta("ignore_shutter_overlay",false),"Optical fittings keep actor fade and warning exclusion")
	for body: StaticBody3D in art.dressed_rails:
		if body.get_parent().name != "F": continue
		check(body.has_node("CarvedBrassRail") and body.get_node("Surface").mesh != null,"Structural rail retains its original body and mesh")
	for view: MeshInstance3D in art.glass_surfaces:
		var is_room: bool = view.get_parent().get_parent().name == "F"
		check(view.material_override.get_shader_parameter("walkway_finish") == is_room,"New floor finish is scoped to the F room")
	check(world.combat._cage.get_parent() == world.combat and is_instance_valid(world.combat._window_lights),"Authoritative cage and reinforcement-window lights remain installed")
	if "--capture" in OS.get_cmdline_user_args():
		root.mode = Window.MODE_WINDOWED
		root.size = Vector2i(1280,720)
		DirAccess.make_dir_recursive_absolute(OS.get_environment("GODOT_TEST_OUTPUT_DIR"))
		for spec in [["collimator",Vector3(-5.2,0.06,2.6)],["prism-cradle",Vector3(5.2,0.06,2.6)]]:
			world.player.global_position = world.layout.room_center("F")+spec[1]
			world.get_node("Camera3D").reset_follow()
			await frames(25)
			RenderingServer.force_draw()
			check(root.get_texture().get_image().save_png(OS.get_environment("GODOT_TEST_OUTPUT_DIR").path_join(spec[0]+".png")) == OK,"Capture "+spec[0])

func capture_rooms() -> Array[String]:
	return ["F"]
