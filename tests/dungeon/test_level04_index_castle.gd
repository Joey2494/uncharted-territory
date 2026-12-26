extends "res://tests/dungeon/test_level04_selected_room_art.gd"
## Real campaign regression: grounded console shells and live wing controls.

func room_specific_checks(world: Node3D) -> void:
	var room: Node3D = world.layout.get_node("C")
	var art: Node3D = room.get_node("IndexHallArt")
	var bodies := art.find_children("*","StaticBody3D",true,false)
	check(bodies.size() == 17,"Five three-part piers and two grounded consoles have 17 physical shells")
	for at in [Vector3(-5.3,0,4.8),Vector3(7,0,1.7),Vector3(-6.9,0,1.9),Vector3(-2.95,0,5),Vector3(2.95,0,5)]:
		for spec in [[0.12,Vector3(0.58,0.24,0.58)],[1.0,Vector3(0.39,1.65,0.43)],[1.87,Vector3(0.59,0.14,0.60)]]:
			var matches := 0
			for body: StaticBody3D in bodies:
				var shape: CollisionShape3D = body.get_node("Shape")
				if shape.shape.size.is_equal_approx(spec[1]) and room.to_local(body.global_position).is_equal_approx(at+Vector3.UP*spec[0]): matches += 1
			check(matches == 1,"Original pier collision size and world pose are preserved at "+str(at))
	for spec in [[Vector3(-6.25,0,-0.65),0.13],[Vector3(4.6,0,-0.75),-0.35]]:
		var pose := Transform3D(Basis(Vector3.UP,spec[1]),spec[0])
		# A single floor-supported body prevents getting wedged beneath the sloped lip.
		var expected: Transform3D = room.global_transform*pose*Transform3D(Basis.IDENTITY,Vector3.UP*0.42)
		var matches := 0
		for body: StaticBody3D in bodies:
			var shape := body.get_node("Shape") as CollisionShape3D
			if shape.shape.size.is_equal_approx(Vector3(1.55,0.84,0.85)) and shape.global_transform.is_equal_approx(expected) and not shape.disabled:
				matches += 1
		check(matches == 1,"Each console blocks the full height from the floor through the sloping lip")
	for path: String in ["MeridianMeasuringArch","GreatDividingCircle","InlaidSurveyConnections","OpenSurveyGallery"]:
		check(art.get_node(path).find_children("*","CollisionObject3D",true,false).is_empty(),"New architecture and floor marks add no physical obstruction: "+path)
	var meridian: Node3D = art.get_node("MeridianMeasuringArch/GreatMeridianQuadrant")
	check(meridian.has_node("BrassMeridianAlidade"),"Sight tube is attached to the graduated meridian's central bearing")
	for view: MeshInstance3D in meridian.find_children("*","MeshInstance3D",true,false):
		check(view.is_in_group("observatory_visual_occluders") and view.get_meta("index_castle_finish",false),"Elevated precision equipment supports actor fade and retains its authored finish")
	var lowest_scale := INF
	for view: MeshInstance3D in meridian.get_child(0).find_children("*","MeshInstance3D",true,false):
		lowest_scale = minf(lowest_scale,room.to_local(view.global_position).y)
	check(lowest_scale > 2.5,"Upright meridian graduation stays above the live wing controls")
	check(world.layout._wing_beacons.size() == 2 and world.layout._wing_beacons.all(func(view): return view.visible),"Both original progression beacons remain visible")
	for body in room.get_children():
		if not body is StaticBody3D or not body.has_node("Surface"): continue
		var shape := body.get_child(0) as CollisionShape3D
		if shape == null or not shape.shape is BoxShape3D or not is_equal_approx(shape.shape.size.x,0.30): continue
		check(is_equal_approx(shape.shape.size.y,1.5) and is_equal_approx(body.position.y,0.30),"Original low perimeter height is retained")
		var view: MeshInstance3D = body.get_node("Surface")
		var material := view.material_override as StandardMaterial3D
		check(view.get_meta("index_castle_finish",false) and material.normal_enabled and material.albedo_color.get_luminance() < 0.4,"North and side masonry retain A's dark stone family after global finishing")
	for neighbor: String in ["B","D","E","F"]:
		var path := PLAN.bridge_path("C",neighbor)
		var outward := path[0].direction_to(path[1])
		var axis := Vector2(-outward.y,outward.x)
		# The original side signs and datum piers occupy the doorway's outer edges.
		# Preserve those physical envelopes; audit the existing central walking lane.
		for offset: float in [-0.6,0,0.6]:
			var start := Vector3(path[0].x+axis.x*offset,0.06,path[0].y+axis.y*offset)
			var pose: Transform3D = world.player.global_transform
			pose.origin = start-Vector3(outward.x,0,outward.y)
			var collision := KinematicCollision3D.new()
			var blocked: bool = world.player.test_move(pose,Vector3(outward.x,0,outward.y)*2,collision)
			check(not blocked,"Player capsule retains the original branch walking lane toward "+neighbor+" offset="+str(offset)+( " collider="+str(collision.get_collider().get_path()) if blocked else ""))
	if "--capture" in OS.get_cmdline_user_args():
		root.mode = Window.MODE_WINDOWED
		root.size = Vector2i(1280,720)
		var camera: Camera3D = world.get_node("Camera3D")
		for spec in [["meridian-controls",Vector3(0,0.05,-4.35)],["optical-west",Vector3(-4.4,0.05,-0.4)],["south-approach",Vector3(0,0.05,5.3)]]:
			world.player.global_position = world.layout.room_center("C")+spec[1]
			world.player.velocity = Vector3.ZERO
			camera.reset_follow()
			await frames(25)
			RenderingServer.force_draw()
			check(root.get_texture().get_image().save_png(OS.get_environment("GODOT_TEST_OUTPUT_DIR").path_join(spec[0]+".png")) == OK,"Capture "+spec[0])

func capture_rooms() -> Array[String]:
	return ["C"]
