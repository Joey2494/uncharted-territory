extends "res://tests/dungeon/test_level04_selected_room_art.gd"
## Original-node/physics audit inherited from the actual campaign art harness.

func room_specific_checks(world: Node3D) -> void:
	var room: Node3D = world.layout.get_node("A")
	var art: Node3D = room.get_node("ArrivalArt")
	var gate: Node3D = art.get_node("MonumentalEntranceArch")
	check(gate.has_node("WestButtressRib") and gate.has_node("EastButtressRib"),"Gate and lantern piers form one connected architectural composition")
	check(art.find_children("*","StaticBody3D",true,false).size() == 19,"Arrival retains the original nineteen scenery collision shells")
	for branch: Node3D in [gate.get_node("WestButtressRib"),gate.get_node("EastButtressRib")]:
		check(branch.find_children("*","CollisionObject3D",true,false).is_empty(),"Buttress rib adds no route blocker")
		for view: MeshInstance3D in branch.get_children():
			check(view.is_in_group("observatory_visual_occluders"),"Architectural rib respects actor visibility")
	for body in room.get_children():
		if not body is StaticBody3D or not body.has_node("Surface"): continue
		var collision := body.get_child(0) as CollisionShape3D
		if collision == null or not collision.shape is BoxShape3D: continue
		if not is_equal_approx(collision.shape.size.x,0.30): continue
		check(is_equal_approx(collision.shape.size.y,1.5) and is_equal_approx(body.position.y,0.30),"Original low perimeter is retained without wall extensions")
		var surface: MeshInstance3D = body.get_node("Surface")
		var material := surface.material_override as StandardMaterial3D
		check(surface.get_meta("arrival_castle_finish",false) and material.normal_enabled and material.albedo_color.get_luminance() < 0.4,"Dark masonry survives the global material pass")
	var deck: MeshInstance3D
	for child in room.get_node("Deck").get_children():
		if child is MeshInstance3D: deck = child
	check(deck != null and deck.material_override.get_shader_parameter("stone_tint") == Color("46545d"),"Dark forecourt paving remains scoped to A")
	check(art.get_node("MechanicalLampWest").has_node("AmberGateLantern") and art.get_node("MechanicalLampEast").has_node("AmberGateLantern"),"Warm lanterns support the dark stone and cool optical glass")
	check(world.layout.room_center("A") == Vector3.ZERO and world.layout.passage_open("A","B"),"Original spawn and north passage remain")
	if "--capture" in OS.get_cmdline_user_args():
		root.mode = Window.MODE_WINDOWED
		root.size = Vector2i(1280,720)
		DirAccess.make_dir_recursive_absolute(OS.get_environment("GODOT_TEST_OUTPUT_DIR"))
		world.set_physics_process(false)
		world.player.set_physics_process(false)
		world.player.global_position = Vector3(0,0.06,-3.65)
		world.get_node("Camera3D").reset_follow()
		await frames(25)
		RenderingServer.force_draw()
		check(root.get_texture().get_image().save_png(OS.get_environment("GODOT_TEST_OUTPUT_DIR").path_join("under-gate.png")) == OK,"Capture actor beneath the pointed gate")

func capture_rooms() -> Array[String]:
	return ["A"]
