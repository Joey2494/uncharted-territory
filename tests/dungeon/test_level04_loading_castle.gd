extends "res://tests/dungeon/test_level04_selected_room_art.gd"
## Inherits the actual campaign's original-node and physics preservation audit.

func room_specific_checks(world: Node3D) -> void:
	var room: Node3D = world.layout.get_node("B")
	var art: Node3D = room.get_node("LoadingWorkshopArt")
	var portal: Node3D = art.get_node("GothicFreightPortal")
	var rack: Node3D = art.get_node("InstrumentTransportRack")
	var solids := rack.find_children("*","StaticBody3D",true,false)
	check(solids.size() == 8,"The four legs, three shelves and instrument case are solid")
	var positions := [Vector3(0,1.28,0)]
	for x: float in [-0.70,0.70]:
		for z: float in [-1.22,1.22]: positions.append(Vector3(x,0.99,z))
	for y: float in [0.16,1.05,1.95]: positions.append(Vector3(0,y,0))
	for at: Vector3 in positions:
		var matches := 0
		for body: StaticBody3D in solids:
			var shape := body.get_node("Shape") as CollisionShape3D
			if rack.to_local(shape.global_position).is_equal_approx(at) and not shape.disabled and body.collision_layer == 1:
				matches += 1
		check(matches == 1,"Rack collision remains aligned to the visible part at "+str(at))
	check(portal.find_children("*","CollisionObject3D",true,false).is_empty(),"Freight portal adds no new blocker")
	check(art.get_node("InsetFreightRoute").find_children("*","CollisionObject3D",true,false).is_empty(),"Transport inlays remain purely visual")
	check(art.has_node("HeavyLiftingCrane/HoistDriveAndCableRun/HoistCableRun"),"Drive gears, mast and tip sheave have a continuous cable connection")
	check(art.find_children("GearedHoistPulley*","Node3D",true,false).size() == 3,"The three original hoist stages remain")
	var center: Vector3 = world.layout.room_center("B")
	for x: float in [-1.8,0,1.8]:
		for height: float in [1.0,2.1]:
			var from := center+Vector3(x,height,-6.8)
			var to := center+Vector3(x,height,-9.2)
			var clear := true
			for view: MeshInstance3D in portal.find_children("*","MeshInstance3D",true,false):
				var inverse := view.global_transform.affine_inverse()
				if view.get_aabb().intersects_segment(inverse*from,inverse*to) != null: clear = false
			check(clear,"Freight portal keeps the original approach visually clear")
	for body in room.get_children():
		if not body is StaticBody3D or not body.has_node("Surface"): continue
		var shape := body.get_child(0) as CollisionShape3D
		if shape == null or not shape.shape is BoxShape3D: continue
		if not is_equal_approx(shape.shape.size.x,0.30): continue
		check(is_equal_approx(shape.shape.size.y,1.5) and is_equal_approx(body.position.y,0.30),"B retains the original low perimeter")
		var surface: MeshInstance3D = body.get_node("Surface")
		var material := surface.material_override as StandardMaterial3D
		check(surface.get_meta("loading_castle_finish",false) and material.normal_enabled and material.albedo_color.get_luminance() < 0.4,"B uses A's dark masonry family after global finishing")
	var deck: MeshInstance3D
	for child in room.get_node("Deck").get_children():
		if child is MeshInstance3D: deck = child
	check(deck.material_override.get_shader_parameter("stone_tint") == Color("49575e"),"Dark industrial paving is scoped to B")
	check(rack.position.is_equal_approx(Vector3(8.5,0,3.8)),"Rack and its physical shells retain the original location")
	for view: MeshInstance3D in portal.find_children("*","MeshInstance3D",true,false):
		check(view.is_in_group("observatory_visual_occluders") and view.get_meta("loading_castle_finish",false),"Portal details preserve actor fade and the authored palette")

func capture_rooms() -> Array[String]:
	return ["B"]
